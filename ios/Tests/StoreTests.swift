import ForUSCore
import SwiftData
import SwiftUI
import XCTest
@testable import ForUS

/// 두 기기를 가짜 우체국 하나로 이어서, 시제품의 두 휴대폰처럼 검사한다
@MainActor final class StoreTests: XCTestCase {
    private var post: Post!
    private var a: Store!, b: Store!

    override func setUp() async throws {
        post = Post()
        a = try make(0, "지우", .apricot); b = try make(1, "민호", .lilac)
        try await b.accept(await a.invite()); await settle()
    }
    private func make(_ i: Int, _ name: String, _ tint: Tint, ai: Bool = false) throws -> Store {
        let box = try ModelContainer(for: Schema(Store.models), configurations: ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true))
        let s = Store(relay: Post.Window(post: post, me: i, thinks: ai), container: box)
        s.edit { $0.signed = true }; s.introduce(name: name, tint: tint)
        return s
    }
    private func settle() async { for _ in 0..<3 { await a.sync(); await b.sync() } }

    func testLinkSharesNameAndColor() async {
        XCTAssertEqual(a.pair.you.name, "민호"); XCTAssertEqual(b.pair.you.name, "지우")
        XCTAssertEqual(a.pair.you.tint, .lilac); XCTAssertEqual(b.pair.you.tint, .apricot)
        XCTAssertNotNil(a.pair.start); XCTAssertEqual(a.pair.start, b.pair.start)
    }

    func testMessageIsDeliveredThenRead() async {
        let m = a.send(text: "안녕"); await settle()
        XCTAssertEqual(b.messages.map(\.text), ["안녕"]); XCTAssertFalse(b.messages[0].mine); XCTAssertEqual(m.stage, .got)
        b.see(); await settle(); XCTAssertEqual(m.stage, .read)
        b.react(b.messages[0], "❤️"); await settle(); XCTAssertEqual(m.yourEmoji, "❤️")
        b.react(b.messages[0], "❤️"); await settle(); XCTAssertNil(m.yourEmoji)
        let left = await post.count; XCTAssertEqual(left, 0, "배달한 봉투는 서버에 남지 않는다")
    }

    func testBothPhonesSeeTheSamePlay() async {
        let m = a.send(play: .wheel(["우동", "피자", "치킨"])), n = a.send(play: .ladder(["설거지", "빨래", "장보기"])); await settle()
        let x = b.messages.first { $0.id == m.id }!, y = b.messages.first { $0.id == n.id }!
        XCTAssertEqual(x.play, m.play); XCTAssertEqual(b.result(x), a.result(m)); XCTAssertFalse(x.played, "상대 휴대폰에서도 처음부터 돌아간다"); XCTAssertEqual(x.text, "룰렛을 돌렸어요", "결과는 알림에 미리 나오지 않는다")
        XCTAssertEqual(Set(a.result(n)!.split(separator: "\n")), Set(b.result(y)!.split(separator: "\n")), "누가 무엇을 맡는지 두 휴대폰이 같다")
        b.finish(x); XCTAssertTrue(x.played); XCTAssertFalse(m.played)
        b.see(); await settle(); XCTAssertEqual(m.stage, .read)
    }

    func testNothingIsLostOrDoubledWhenTheLineDrops() async {
        await post.cut(true)
        for i in 1...3 { a.send(text: "\(i)") }
        await settle()
        XCTAssertFalse(a.online); XCTAssertEqual(b.messages.count, 0); XCTAssertEqual(a.messages.map(\.stage), [.waiting, .waiting, .waiting])
        await post.cut(false); await settle()
        XCTAssertEqual(b.messages.reversed().map(\.text), ["1", "2", "3"])
        // 받은 뒤 지우기 전에 끊겨서 같은 봉투가 다시 와도 한 번만 들어간다
        await post.loseAck(true); a.send(text: "4"); await settle()
        await post.loseAck(false); await settle()
        XCTAssertEqual(b.messages.reversed().map(\.text), ["1", "2", "3", "4"]); XCTAssertEqual(a.messages.first?.stage, .got)
    }

    func testAStormKeepsEveryMessageOnceInTheSameOrder() async {
        await post.storm(true)
        for i in 0..<60 {
            let from: Store = i % 3 == 1 ? b : a
            if i % 10 == 4 { from.send(photo: Data("사진 \(i)".utf8), ratio: 1) } else { from.send(text: "\(i)") }
            if i % 12 == 5 { await post.cut(true) }
            if i % 12 == 11 { await post.cut(false) }
            await a.sync(); await b.sync(); await a.develop(); await b.develop()
        }
        await post.storm(false); await post.cut(false)
        await until { let mail = await post.count, album = await post.photos; return mail == 0 && album == 0 && a.messages.count == 60 && b.messages.count == 60 && (a.messages + b.messages).allSatisfy { !$0.missing && $0.stage >= .got } }
        let drops = await post.drops; XCTAssertGreaterThan(drops, 20)
        XCTAssertEqual(Set(a.messages.map(\.id)).count, 60); XCTAssertEqual(a.messages.map(\.id), b.messages.map(\.id), "두 휴대폰에 같은 순서로 놓인다"); XCTAssertEqual(a.messages.map(\.at), b.messages.map(\.at))
        for (x, y) in zip(a.messages, b.messages) { XCTAssertEqual(x.text, y.text); XCTAssertEqual(x.photo, y.photo) }
        for mine in [true, false] { let n = a.messages.filter { $0.mine == mine }.compactMap { $0.text.flatMap(Int.init) }; XCTAssertEqual(n, n.sorted(by: >), "한 사람이 쓴 순서는 바뀌지 않는다") }
    }

    func testQuietPhoneAsksLessOften() async {
        await settle(); await post.forget()
        let work = Task { await a.run(every: 0.01) } // 한 박자가 2초 대신 0.01초
        try? await Task.sleep(for: .seconds(2)); let quiet = await post.asked
        XCTAssertTrue((8...45).contains(quiet), "200박자 동안 \(quiet)번 물었다. 쉬지 않으면 200번이다")
        let m = b.send(text: "자?"); await until { a.message(m.id) != nil }
        await post.forget(); try? await Task.sleep(for: .milliseconds(300)); let soon = await post.asked
        XCTAssertGreaterThanOrEqual(soon, 2, "새것이 오면 다시 자주 묻는다")
        work.cancel()
    }

    func testManyReadsFitInEnvelopes() async {
        for i in 0..<450 { a.send(text: "\(i)") }
        await until { await post.count == 0 && a.messages.allSatisfy { $0.stage >= .got } }
        for _ in 0..<5 { b.older() }
        b.see(); XCTAssertEqual(b.messages.count, 450); XCTAssertTrue(b.messages.allSatisfy(\.seen))
        for _ in 0..<5 { a.older() }
        await until { a.messages.allSatisfy { $0.stage == .read } }
        XCTAssertEqual(a.messages.count, 450)
    }

    func testPlansAreSharedAndNotesAreNot() async {
        let m = a.send(text: "토요일 7시에 성수역에서 볼까?"), n = a.send(text: "나 복숭아 알레르기 있잖아"); await settle()
        let plan = a.remember(m)!; XCTAssertNil(a.remember(m), "같은 말은 한 번만 기억한다")
        let note = b.remember(b.messages.first { $0.id == n.id }!)!; await settle()
        XCTAssertEqual(plan.name, "성수역"); XCTAssertEqual(b.memories.first { $0.day != nil }?.id, plan.id); XCTAssertNotNil(b.memory(of: b.messages.first { $0.id == m.id }!))
        XCTAssertEqual(note.list, "못 먹는 거"); XCTAssertEqual(note.title, "복숭아 (알레르기)"); XCTAssertFalse(note.aboutMe, "민호 폰에서는 상대(지우)의 메모")
        XCTAssertEqual(a.memories.count, 1)
        b.forget(b.memories.first { $0.day != nil }!); await settle(); XCTAssertEqual(a.memories.count, 0)
    }

    private var plans: (a: Memory?, b: Memory?) { (a.memories.first { $0.day != nil }, b.memories.first { $0.day != nil }) }
    private func plan() async { a.remember(a.send(text: "토요일 7시에 성수역에서 볼까?")); await settle() }
    private func when(_ days: Int) -> When { When(at: Calendar.current.date(byAdding: .day, value: days, to: .now)!, hasTime: true) }

    func testEditedPlanChangesOnBothPhones() async {
        await plan(); b.change(plans.b!.id, name: "성수 산책", when: when(3), place: "서울숲"); await settle()
        XCTAssertEqual(plans.a?.name, "성수 산책"); XCTAssertEqual(plans.a?.when, plans.b?.when); XCTAssertEqual(plans.a?.place, "서울숲")
        XCTAssertEqual(plans.a?.mine, true, "고쳐도 누가 넣었는지는 그대로"); XCTAssertEqual(plans.b?.mine, false); XCTAssertEqual(a.memories.count, 1)
    }

    func testPlanWrittenByHandIsShared() async {
        let x = b.plan("영화 보기", when: when(2), place: nil); await settle()
        XCTAssertEqual(plans.a?.id, x.id); XCTAssertEqual(plans.a?.name, "영화 보기"); XCTAssertEqual(plans.a?.when, x.when); XCTAssertEqual(plans.a?.mine, false); XCTAssertNil(plans.a?.from)
    }

    func testDeletedPlanComesBackOnBothPhones() async {
        await plan(); let undo = b.forget(plans.b!); XCTAssertNil(plans.b)
        undo(); await settle() // 지운 것과 되돌린 것이 한꺼번에 도착한다
        XCTAssertNotNil(plans.a); XCTAssertNotNil(plans.b); XCTAssertEqual(plans.a?.mine, true); XCTAssertEqual(plans.b?.mine, false)
        let again = b.forget(plans.b!); await settle(); XCTAssertNil(plans.a)
        again(); await settle(); XCTAssertEqual(plans.a?.mine, true); XCTAssertEqual(a.memories.count, 1)
    }

    func testBothPhonesAgreeWhenTheyChangeTheSamePlanAtOnce() async {
        await plan(); await post.cut(true)
        a.change(plans.a!.id, name: "먼저", when: when(1), place: nil); b.change(plans.b!.id, name: "나중", when: when(2), place: nil)
        await settle(); await post.cut(false); await settle()
        XCTAssertEqual(plans.a?.name, "나중"); XCTAssertEqual(plans.b?.name, "나중"); XCTAssertEqual(plans.a?.when, plans.b?.when)
        // 한쪽이 고친 뒤에 다른 쪽이 지웠으면 둘 다 지워지고, 지운 뒤에 고쳤으면 둘 다 남는다
        await post.cut(true); a.change(plans.a!.id, name: "고침", when: when(1), place: nil); let undo = b.forget(plans.b!)
        await settle(); await post.cut(false); await settle(); XCTAssertNil(plans.a); XCTAssertNil(plans.b)
        undo(); await settle(); await post.cut(true); a.forget(plans.a!); b.change(plans.b!.id, name: "마지막", when: when(1), place: nil)
        await settle(); await post.cut(false); await settle(); XCTAssertEqual(plans.a?.name, "마지막"); XCTAssertEqual(plans.b?.name, "마지막")
    }

    func testPadIsSavedAsWritten() async {
        b.remember(b.send(text: "너 고수 못 먹지")); XCTAssertEqual(b.memories.count, 1)
        let me = b.memories[0].aboutMe; var pad = b.pad(aboutMe: me); let kept = pad[0].lines[0]
        pad[0].lines.insert(.init(text: " 가지 "), at: 0); pad[0].lines.append(.init(text: "  ")); pad.append(Topic(name: "신발 사이즈", lines: [.init(text: "240")])); pad.append(Topic(name: "", lines: [.init(text: "제목 없음")]))
        b.write(pad, aboutMe: me)
        let now = b.pad(aboutMe: me)
        XCTAssertEqual(now.map(\.name), [pad[0].name, "기억할 것", "신발 사이즈"]); XCTAssertEqual(now[0].lines.map(\.text), ["가지", kept.text]); XCTAssertEqual(now[0].lines[1].from, kept.from, "어느 말에서 왔는지 잊지 않는다")
        XCTAssertTrue(b.pad(aboutMe: !me).isEmpty)
        b.write([], aboutMe: me); XCTAssertTrue(b.memories.isEmpty)
        await settle(); XCTAssertTrue(a.memories.isEmpty, "메모는 상대에게 가지 않는다")
    }

    func testProfileReachesPartnerOnceEditingEnds() async {
        a.editing = true; a.edit { $0.me.name = "지"; $0.me.line = "퇴근 중" }; await settle(); XCTAssertEqual(b.pair.you.name, "지우")
        let birth = Date(timeIntervalSince1970: 800_000_000)
        a.edit { $0.me.name = "지우개"; $0.me.tint = .sky; $0.me.birth = birth }; a.editing = false; await settle()
        XCTAssertEqual(b.pair.you, Card(name: "지우개", tint: .sky, line: "퇴근 중", birth: birth))
        b.edit { $0.nick = "우리 지우" }; await settle(); XCTAssertEqual(b.partner, "우리 지우"); XCTAssertEqual(a.pair.me.name, "지우개")
        let left = await post.count; XCTAssertEqual(left, 0)
    }

    func testFirstDayIsShared() async {
        let day = Calendar.current.date(byAdding: .day, value: -99, to: Calendar.current.startOfDay(for: .now))!
        b.since(day); await settle(); XCTAssertEqual(a.pair.start, day); XCTAssertEqual(a.dayNumber, 100); XCTAssertEqual(b.dayNumber, 100)
    }

    func testOldMessageCanBeFoundAgain() async {
        let first = a.send(text: "처음"); for i in 0..<120 { a.send(text: "\(i)") }
        XCTAssertFalse(a.messages.contains { $0.id == first.id }); XCTAssertTrue(a.reveal(first.id)); XCTAssertTrue(a.messages.contains { $0.id == first.id }); XCTAssertFalse(a.reveal(UUID()))
    }

    func testPrivateNumbersAreHiddenInMemory() async {
        let x = a.remember(a.send(text: "내일 3시에 010-1234-5678 로 전화"))!
        XCTAssertFalse(x.title.contains("1234")); XCTAssertTrue(x.title.contains("가림"))
        // 혼자 보는 메모에는 적힌 그대로 남는다. AI 가 가린 글로 제목을 지어 와도 같다
        XCTAssertEqual(a.remember(a.send(text: "현관 비번 1234*"))?.title, "현관 비번 1234*")
        let m = a.send(text: "우리 집 비번 9876*"), t = Thought(kind: "note", list: "기억할 것", title: "집 비밀번호", about: "speaker", place: nil)
        XCTAssertEqual(a.remember(m, as: Remember.item(Mask.apply(m.text!).text, at: m.at, thought: t))?.title, "우리 집 비번 9876*")
    }

    func testOnlyRecentMessagesAreLoaded() async {
        for i in 0..<100 { a.send(text: "\(i)") }
        XCTAssertEqual(a.messages.count, 90); XCTAssertTrue(a.hasOlder); XCTAssertEqual(a.messages[0].text, "99")
        a.older(); XCTAssertEqual(a.messages.count, 100); XCTAssertFalse(a.hasOlder)
    }

    func testSettingsStayOnThisPhone() async throws {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        func open() throws -> Store { Store(relay: Post.Window(post: post, me: 0, thinks: false), container: try ModelContainer(for: Schema(Store.models), configurations: ModelConfiguration(UUID().uuidString, isStoredInMemoryOnly: true)), defaults: defaults) }
        let s = try open(); XCTAssertEqual(s.prefs, Store.Prefs()); XCTAssertFalse(s.shut)
        s.prefer { $0.size = 3; $0.shade = .dark; $0.lock = true }; try await s.unlink()
        let again = try open(); XCTAssertEqual(again.prefs, s.prefs, "연결을 끊어도 고른 설정은 남는다"); XCTAssertTrue(again.shut, "잠가 두었으면 잠긴 채로 열린다")
        defaults.set(Data(#"{"size":2}"#.utf8), forKey: "prefs"); let old = try open()
        XCTAssertEqual(old.prefs.size, 2, "설정이 늘어도 전에 고른 것은 남는다"); XCTAssertTrue(old.prefs.bell)
        XCTAssertEqual(DynamicTypeSize.large.moved(4), .accessibility1); XCTAssertEqual(DynamicTypeSize.xSmall.moved(-2), .xSmall)
    }

    func testNotificationsFollowTheSettings() async throws {
        a.phone("ab"); try await Task.sleep(for: .milliseconds(200)); var phones = await post.phones; XCTAssertEqual(phones, ["ab": true])
        try await a.notify(bell: true, shows: false); phones = await post.phones; XCTAssertEqual(phones, ["ab": false])
        try await a.notify(bell: false, shows: false); phones = await post.phones; XCTAssertEqual(phones, [:])
        await post.cut(true); do { try await a.notify(bell: true, shows: true); XCTFail("닿지 못했는데 바뀌었다") } catch {}
        XCTAssertFalse(a.prefs.bell, "서버에 적지 못하면 되돌린다")
    }

    func testLockedScreenDoesNotReadMessages() async {
        b.shut = true; let m = a.send(text: "안녕"); await settle(); b.see(); await settle(); XCTAssertEqual(m.stage, .got)
        b.shut = false; b.see(); await settle(); XCTAssertEqual(m.stage, .read)
    }

    func testEverythingSurvivesRestart() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID()).store"), defaults = UserDefaults(suiteName: UUID().uuidString)!
        func open() throws -> Store { Store(relay: Post.Window(post: post, me: 0, thinks: false), container: try ModelContainer(for: Schema(Store.models), configurations: ModelConfiguration(url: url)), defaults: defaults) }
        await post.cut(true)
        do {
            let s = try open(), pair = a.pair; s.edit { $0 = pair }
            s.remember(s.send(text: "나 고수 못 먹어")); s.send(photo: Data([1, 2, 3]), ratio: 1.5); await s.sync()
        }
        await post.cut(false)
        let s = try open()
        XCTAssertEqual(s.pair, a.pair); XCTAssertEqual(s.messages.map(\.text), [nil, "나 고수 못 먹어"]); XCTAssertEqual(s.messages[0].photo, Data([1, 2, 3])); XCTAssertEqual(s.memories.map(\.title), ["고수"])
        XCTAssertEqual(s.photos(from: .now.addingTimeInterval(-60), to: .now.addingTimeInterval(60)).count, 1)
        await s.sync(); await b.sync(); XCTAssertEqual(b.messages.map(\.text), ["나 고수 못 먹어"], "꺼지기 전에 못 보낸 말도 다시 켜면 간다")
    }

    private func until(_ line: UInt = #line, _ done: () async -> Bool) async {
        for _ in 0..<200 { if await done() { return }; await settle(); await a.develop(); await b.develop(); try? await Task.sleep(for: .milliseconds(10)) }
        XCTFail("기다려도 되지 않는다", line: line)
    }

    func testPhotoReachesTheOtherPhoneAndLeavesTheServer() async {
        let m = a.send(photo: Data([1, 2, 3]), ratio: 0.5); a.send(text: "봐 봐")
        await until { b.messages.contains { $0.photo == Data([1, 2, 3]) } && m.stage == .got }
        let got = b.messages.first { $0.isPhoto }!; XCTAssertEqual(got.id, m.id); XCTAssertEqual(got.ratio, 0.5); XCTAssertFalse(got.missing)
        await until { await post.photos == 0 }
        XCTAssertEqual(b.photos(from: .now.addingTimeInterval(-60), to: .now.addingTimeInterval(60)).count, 1)
    }

    func testPhotoThatExpiredIsNotCounted() async {
        await post.expire(true); a.send(photo: Data([1]), ratio: 1)
        await until { b.messages.first?.lost == true }
        XCTAssertNil(b.messages[0].photo); XCTAssertFalse(b.messages[0].missing); XCTAssertEqual(b.photos(from: .distantPast, to: .distantFuture).count, 0)
    }

    func testLeavingClearsOnlyMyPhone() async throws {
        a.send(text: "안녕"); await plan(); try await b.unlink()
        XCTAssertFalse(b.home); XCTAssertTrue(b.pair.signed); XCTAssertEqual(b.pair.me.name, "민호"); XCTAssertEqual(b.messages.count, 0); XCTAssertEqual(b.memories.count, 0)
        a.send(text: "거기 있어?"); await a.sync(); XCTAssertEqual(a.pair.ended, true); XCTAssertTrue(a.home); XCTAssertEqual(a.messages.count, 3, "남은 사람의 대화는 그대로")
        try await a.unlink(); XCTAssertFalse(a.home); XCTAssertNil(a.pair.ended); XCTAssertEqual(a.messages.count, 0)
    }

    func testOnlyTheSamePersonGetsTheTalkBack() async {
        let me = UUID(); await a.entered(me); a.send(text: "안녕"); await settle()
        await a.logout(); XCTAssertFalse(a.home); await a.entered(me); XCTAssertTrue(a.home); XCTAssertEqual(a.messages.count, 1)
        await a.logout(); await a.entered(UUID()); XCTAssertEqual(a.messages.count, 0); XCTAssertEqual(a.pair.me.name, "")
    }

    func testNewPhoneGetsNamesAndPlansBack() async throws {
        a.plan("영화 보기", when: when(2), place: nil); let day = Calendar.current.date(byAdding: .day, value: -100, to: .now)!; b.since(day); await settle()
        let new = try make(0, "지우", .sky); for _ in 0..<3 { await new.sync(); await b.sync() }
        XCTAssertEqual(new.pair.you.name, "민호"); XCTAssertEqual(new.pair.start, day); XCTAssertEqual(new.memories.map(\.name), ["영화 보기"]); XCTAssertEqual(new.memories.first?.mine, true); XCTAssertEqual(b.pair.you.tint, .sky)
    }

    func testAIHearsOnlyWhatWasAllowed() async throws {
        let s = try make(0, "지우", .apricot, ai: true); await s.sync()
        let m = s.send(text: "토요일 7시에 성수역에서 봐. 내 번호 010-1234-5678")
        XCTAssertTrue(s.shouldAsk); var x = await s.think(m); XCTAssertNil(x)
        s.edit { $0.ai = false }; XCTAssertFalse(s.shouldAsk); x = await s.think(m); XCTAssertNil(x); var said = await post.said; XCTAssertEqual(said, [], "동의하기 전에는 보내지 않는다")
        s.edit { $0.ai = true }; x = await s.think(m); XCTAssertNil(x); XCTAssertNil(s.adult); s.edit { $0.grown = .now.addingTimeInterval(86_400) }; XCTAssertEqual(s.adult, false); XCTAssertFalse(s.sends)
        x = await s.think(m); XCTAssertNil(x); let (_, by) = await s.route(["서울숲", "우동집"], from: .now); XCTAssertEqual(by, .off); said = await post.said; XCTAssertEqual(said, [], "만 18세가 되기 전에는 보내지 않는다")
        s.edit { $0.grown = .now }; XCTAssertTrue(s.sends); x = await s.think(m); said = await post.said; XCTAssertEqual(said.count, 1); XCTAssertFalse(said[0].contains("1234")); XCTAssertEqual(s.plus.left, 0)
        let plan = try XCTUnwrap(s.remember(m, as: x)); XCTAssertEqual(plan.name, "성수 데이트"); XCTAssertNotNil(plan.day); XCTAssertEqual(plan.place, "성수역")
        x = await s.think(s.send(text: "나 고수 못 먹어")); XCTAssertNil(x, "다 쓰면 휴대폰의 규칙으로"); XCTAssertEqual(s.plus.left, 0)
    }

    func testCourseIsMade() async throws {
        let s = try make(0, "지우", .apricot, ai: true), start = Calendar.current.date(byAdding: .day, value: 2, to: .now)!; await s.sync()
        var (xs, by) = await s.route(["서울숲", "우동집"], from: start); XCTAssertEqual(by, .off, "동의하기 전에는 보내지 않는다"); XCTAssertEqual(xs.map(\.name), ["서울숲", "우동집"])
        s.edit { $0.ai = true; $0.grown = .distantPast }; (xs, by) = await s.route(["서울숲", "우리 집 010-1234-5678"], from: start); XCTAssertEqual(by, .ai); XCTAssertEqual(xs.map(\.name), ["우리 집 010-1234-5678", "서울숲"], "보여 주는 이름은 적은 그대로")
        let said = await post.said; XCTAssertFalse(said.joined().contains("1234"), "번호는 가려서 보낸다"); (xs, by) = await s.route(["가", "나"], from: start); XCTAssertEqual(by, .used); XCTAssertEqual(xs.map(\.name), ["가", "나"])
    }
    func testGrownOnTheEighteenthBirthday() {
        let cal = Calendar.current; func day(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d))! }
        XCTAssertEqual(Dates.grown(day(2008, 12, 30).addingTimeInterval(50_000)), day(2026, 12, 30)); XCTAssertEqual(Dates.grown(day(2008, 2, 29)), day(2026, 3, 1)); XCTAssertEqual(Dates.grown(day(2010, 3, 1)), day(2028, 3, 1))
    }
    func testCourseGoesOnBothCalendars() async throws {
        let m = a.send(play: .course(Course.build([.init("서울숲"), .init("우동집")], from: .now.addingTimeInterval(200_000)))); await settle()
        let got = b.messages.first { $0.id == m.id }!; let x = try XCTUnwrap(b.book(got)); XCTAssertNil(b.book(got), "한 번만 넣는다"); await settle()
        XCTAssertEqual(x.name, "서울숲 데이트"); XCTAssertEqual(plans.a?.name, "서울숲 데이트"); XCTAssertEqual(plans.a?.place, "서울숲, 우동집"); XCTAssertNotNil(a.memory(of: m), "보낸 쪽에서도 넣은 것으로 보인다")
    }

    /// Apple 지도가 우리나라 장소를 얼마나 찾는지 적어 둔다. 바깥 서비스라서 결과로 실패시키지는 않는다
    func testMapFindsKoreanPlaces() async {
        let names = ["서울숲", "성수역", "남산서울타워", "어니언 성수", "대림창고", "코엑스", "해운대", "북촌한옥마을", "성수동 카페", "롯데월드타워"], found = await AppleAtlas().find(names)
        for (n, p) in zip(names, found) { print("MAP \(n): \(p.count)곳 \(p.prefix(2).map { String(format: "%.4f,%.4f", $0.lat, $0.lng) })") }
        let picked = Course.settle(found); print("MAP 고른 곳: \(zip(names, picked).map { "\($0)=\($1 == nil ? "없음" : "있음")" })")
    }

    func testLinksOpenTheRightPlace() throws {
        let s = try make(0, "지우", .apricot); s.visit(URL(string: "forus://join/482913")!); XCTAssertEqual(s.invited, "482913"); s.visit(URL(string: "forus://chat")!); XCTAssertEqual(s.knocks, 1)
        a.visit(URL(string: "forus://join/482913")!); XCTAssertNil(a.invited, "이미 이어진 사람은 링크를 눌러도 그대로")
    }

    func testPhotoIsShrunk() throws {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let big = UIGraphicsImageRenderer(size: CGSize(width: 3000, height: 2000), format: f).pngData { UIColor.orange.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 3000, height: 2000)) }
        let small = try XCTUnwrap(Shrink.photo(big)), image = try XCTUnwrap(UIImage(data: small.data))
        XCTAssertEqual(image.size.width * image.scale, 1280); XCTAssertEqual(small.ratio, 1.5, accuracy: 0.01)
        XCTAssertNil(Shrink.photo(Data("글".utf8)))
    }
}

/// 서버와 같은 규칙으로 움직이는 우체국. 줄을 끊거나 지웠다는 답을 잃어버릴 수 있다
actor Post {
    private var day: Date?, box: [(to: Int, mail: Envelope)] = [], down = false, deaf = false, album: [UUID: Data] = [:], gone = false, left = 1, adult = false
    var said: [String] = []
    /// 알림을 받는 휴대폰과 내용을 보일지
    private(set) var phones: [String: Bool] = [:]
    var photos: Int { album.count }
    /// 사진이 7일을 넘겨 지워진 것처럼
    func expire(_ on: Bool) { gone = on }
    var count: Int { box.count }
    /// 물어본 횟수
    private(set) var asked = 0
    func forget() { asked = 0 }
    /// 넷에 한 번씩 끊긴다. 서버에 닿기 전일 수도, 닿은 뒤에 답만 잃을 수도 있다
    private var dice: UInt64?, last = Date.distantPast
    private(set) var drops = 0
    func storm(_ on: Bool) { dice = on ? 7 : nil }
    func shake() throws {
        guard let d = dice else { return }
        let next = d &* 6364136223846793005 &+ 1442695040888963407; dice = next
        if (next >> 33) % 4 == 0 { drops += 1; throw RelayError.offline }
    }
    private func stamp() -> Date { last = max(.now, last.addingTimeInterval(0.001)); return last }
    func cut(_ on: Bool) { down = on }
    func loseAck(_ on: Bool) { deaf = on }
    private func line() throws { if down { throw RelayError.offline }; try shake() }

    struct Window: Relay {
        let post: Post, me: Int, thinks: Bool
        func invite() async throws -> String { "123456" }
        func accept(_ code: String) async throws { try await post.link() }
        func linked() async throws -> Date? { try await post.when() }
        func send(_ id: UUID, _ body: Envelope.Body) async throws { try await post.put(1 - me, id, body); try await post.shake() }
        func pull() async throws -> [Envelope] { try await post.take(me) }
        func ack(_ ids: [UUID]) async throws { try await post.drop(me, ids); try await post.shake() }
        func put(_ id: UUID, _ photo: Data) async throws { try await post.keep(id, photo); try await post.shake() }
        func fetch(_ id: UUID) async throws -> Data { try await post.show(id) }
        func drop(_ id: UUID) async throws { await post.toss(id) }
        func leave() async throws { try await post.part() }
        func device(_ token: String, shows: Bool?) async throws { try await post.phone(token, shows) }
        func grown() async throws { await post.vouch() }
        func think(_ text: String, at: Date) async throws -> (Thought, left: Int?) { try await post.think(text) }
        func route(_ places: [String], _ gaps: [[Int]], at: Date) async throws -> ([Course.Leg], left: Int?) { let (_, left) = try await post.think(places.joined(separator: " ")); return (places.indices.reversed().map { .init(i: $0, stay: 60, tip: nil) }, left) }
    }
    private func keep(_ id: UUID, _ photo: Data) throws { try line(); if !gone { album[id] = photo } }
    private func show(_ id: UUID) throws -> Data { try line(); guard let p = album[id] else { throw RelayError.notFound }; return p }
    private func phone(_ token: String, _ shows: Bool?) throws { try line(); phones[token] = shows }
    private func toss(_ id: UUID) { album[id] = nil }
    private func part() throws { try line(); day = nil; box = [] }
    private func vouch() { adult = true }
    private func think(_ text: String) throws -> (Thought, left: Int?) {
        if !adult { throw RelayError.age }
        if left == 0 { throw RelayError.usedUp }
        left -= 1; said.append(text); return (Thought(kind: "plan", list: "기억할 것", title: "성수 데이트", about: "speaker", place: "성수역"), left)
    }
    private func link() throws { try line(); day = .now }
    private func when() throws -> Date? { try line(); return day }
    private func put(_ to: Int, _ id: UUID, _ body: Envelope.Body) throws { try line(); if day == nil { throw RelayError.notLinked }; if !box.contains(where: { $0.mail.id == id }) { box.append((to, Envelope(id: id, at: stamp(), body: body))) } }
    private func take(_ me: Int) throws -> [Envelope] { asked += 1; try line(); return Array(box.filter { $0.to == me }.map(\.mail).prefix(200)) }
    private func drop(_ me: Int, _ ids: [UUID]) throws { if deaf { throw RelayError.offline }; try line(); box.removeAll { $0.to == me && ids.contains($0.mail.id) } }
}
