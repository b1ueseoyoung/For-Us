import XCTest

/// 앱을 손으로 쓰듯 움직이며 화면을 찍는다
@MainActor final class ScreenTests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() async throws { continueAfterFailure = false }

    private func open(_ step: String, _ more: String...) { app = XCUIApplication(); app.launchArguments = ["-demo", step] + more; app.launch() }
    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }
    private func pause(_ s: Double) { Thread.sleep(forTimeInterval: s) }
    private func text(_ s: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch }
    private func see(_ e: XCUIElement, _ line: UInt = #line) { XCTAssertTrue(e.waitForExistence(timeout: 6), "\(e) 가 보이지 않는다", line: line) }

    /// 꾹 눌러 메뉴를 연다. 시뮬레이터가 막 켜져 놓칠 때가 있어 한 번 더 누르되, 놓친 화면을 남긴다
    private func lift(_ e: XCUIElement) {
        e.press(forDuration: 0.7)
        if !app.buttons["복사"].waitForExistence(timeout: 6) { shot("99-press-missed"); e.press(forDuration: 1.2) }
    }

    /// AI 를 켜고, 나이를 묻는 화면에서 태어난 해를 고른다
    private func agree(born year: String, _ name: String? = nil) {
        let yes = app.buttons["동의하고 AI로 정리하기"]; see(yes); pause(0.5); if let name { shot(name) }; yes.tap()
        see(text("언제 태어났어요?")); XCTAssertFalse(app.buttons["확인"].isEnabled, "고르지 않고도 넘어갈 수 있다")
        let wheel = app.pickerWheels.matching(NSPredicate(format: "value CONTAINS '년'")).firstMatch; see(wheel); wheel.adjust(toPickerWheelValue: year)
        let done = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH '이에요'", year)).firstMatch; see(done); pause(0.5); if let name { shot(name + "-age") }; done.tap()
    }

    private var field: XCUIElement { app.descendants(matching: .any)["field"].firstMatch }

    func testJoin() {
        open("hello"); see(app.buttons["Apple로 계속하기"]); pause(1.3); shot("1-hello")
        app.buttons["Apple로 계속하기"].tap()
        let name = app.textFields["이름"]; see(name); XCTAssertFalse(app.buttons["다음"].isEnabled)
        name.tap(); name.typeText("지우"); app.buttons["하늘"].tap(); shot("2-name")
        app.buttons["다음"].tap(); see(text("482913")); pause(0.5); shot("3-code")
        let code = app.textFields["받은 코드 6자리"]; code.tap(); code.typeText("482913"); see(text("내 코드예요")); shot("4-code-own")
        code.typeText("135790"); see(text("민호와 연결됐어요")); pause(0.6); shot("5-linked")
    }

    func testChat() {
        open("chat"); see(field); pause(1); shot("6-chat")
        field.tap(); pause(0.6); field.typeText("그때 우동도 먹자"); shot("7-typing")
        app.buttons["보내기"].tap(); see(text("그때 우동도 먹자")); pause(2.8); see(text("읽음")); shot("8-sent")
        XCTAssertTrue(app.keyboards.firstMatch.exists, "보낸 뒤에도 키보드가 남아 있어야 한다. 입력창 선택: \(focused)")
        let bubble = text("그때 우동도 먹자")
        lift(bubble); see(app.buttons["복사"]); pause(0.5); shot("9-press")
        app.buttons["❤️ 반응"].tap(); see(text("내 반응 ❤️")); pause(0.5); shot("10-reacted")
        app.buttons["약속으로 기억하기"].tap(); see(app.buttons["보기"]); shot("11-remembered")
        app.buttons["보기"].tap(); see(text("성수역")); pause(0.5); shot("12-calendar")
        if Calendar.current.component(.day, from: .now) > 1 { text("사진 1장").tap(); pause(0.5); shot("12-calendar-photo") } // 예시 사진은 어제 것이다
        text("메모장").tap(); see(text("산미 없는 커피")); pause(0.4); shot("13-notes")
    }

    private var focused: Bool { field.value(forKey: "hasKeyboardFocus") as? Bool ?? false }

    /// 보낸 뒤 키보드가 가끔 내려간 적이 있다. 여러 번 보내 보고, 어긋나면 입력창이 선택을 잃었는지와 든 글자도 남긴다
    func testKeyboardStays() {
        var odd: [String] = []
        for round in 1...4 {
            open("chat"); see(field); field.tap(); pause(0.6)
            for n in 1...3 {
                field.typeText("\(n)번째")
                let button = app.buttons["보내기"], came = button.waitForExistence(timeout: 10)
                if came { button.tap(); pause(2.5) }
                if came && app.keyboards.firstMatch.exists { continue }
                odd.append("\(round)-\(n) \(came ? "키보드 내려감" : "단추 없음"), 선택 \(focused), 든 글자 '\(field.value as? String ?? "")'")
                shot("20-odd-\(round)-\(n)"); field.tap(); pause(0.6)
            }
        }
        XCTAssertTrue(odd.isEmpty, "12번 중 \(odd.count)번 어긋났다: \(odd)")
    }

    func testPhoto() {
        open("chat"); see(field); app.buttons["사진 보내기"].tap()
        let photos = app.images.matching(identifier: "PXGGridLayout-Info")
        let came = photos.firstMatch.waitForExistence(timeout: 90); pause(3); shot("18-picker"); XCTAssertTrue(came, "사진 고르는 창이 채워지지 않는다") // 창 안은 아이폰이 채운다
        // iOS 가 따로 그리는 화면이라 자리로 누른다. 처음 누른 것이 닿지 않을 때가 있어서 닫힐 때까지 다시 누른다
        for i in 0..<4 where photos.firstMatch.exists {
            let f = photos.element(boundBy: i).frame
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: f.midX, dy: f.midY)).tap()
            _ = photos.firstMatch.waitForNonExistence(timeout: 8)
        }
        XCTAssertFalse(photos.firstMatch.exists, "사진을 고르면 닫혀야 한다")
        see(field)
        // 시뮬레이터는 사진을 읽는 데 오래 걸릴 때가 있다. 걸린 시간을 남겨서 느린 것과 사라진 것을 가른다
        let start = Date.now, mine = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '나, 사진'"))
        var arrived = false, spun = false
        while !arrived && Date.now.timeIntervalSince(start) < 60 && !app.alerts.firstMatch.exists {
            if !spun && app.buttons["사진 불러오는 중"].exists { spun = true; shot("19-photo-loading") }
            arrived = (mine.allElementsBoundByIndex.map(\.frame.midY).max() ?? 0) > app.frame.midY
            if !arrived { pause(0.5) }
        }
        let seconds = Int(Date.now.timeIntervalSince(start)); pause(0.8); shot("19-photo-sent-\(seconds)s")
        XCTAssertFalse(app.alerts.firstMatch.exists, "\(seconds)초 만에 사진을 열 수 없다는 알림이 떴다")
        XCTAssertTrue(arrived, "\(seconds)초를 기다려도 고른 사진이 맨 아래에 없다. 불러오는 표시: \(spun)")
    }

    /// 사진을 누르면 크게 열리고, 두 번 누르면 커지고, 저장되고, 아래로 당기면 닫힌다. 꾹 누르면 반응과 할 일이 뜬다
    func testPhotoPage() {
        open("chat"); see(field); let mine = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '나, 사진'")).firstMatch
        for _ in 0..<4 where !(mine.exists && mine.isHittable) { app.swipeDown(); pause(0.6) }
        see(mine); mine.tap(); let big = app.images.matching(NSPredicate(format: "label BEGINSWITH '사진, 나'")).firstMatch; see(big); pause(0.8); shot("100-photo")
        big.doubleTap(); pause(0.9); shot("101-photo-zoom"); XCTAssertEqual(big.value as? String, "확대함"); big.doubleTap(); pause(0.9); XCTAssertNotEqual(big.value as? String, "확대함")
        app.buttons["저장"].tap()
        let yes = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons.matching(NSPredicate(format: "label IN %@", ["Allow", "허용"] as NSArray)).firstMatch
        if yes.waitForExistence(timeout: 15) { yes.tap() } // 처음 한 번은 아이폰이 묻는다
        XCTAssertTrue(text("사진 앱에 저장했어요").waitForExistence(timeout: 20)); shot("102-photo-saved")
        func at(_ y: Double) -> XCUICoordinate { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y)) }
        at(0.4).press(forDuration: 0.05, thenDragTo: at(0.85)); XCTAssertTrue(big.waitForNonExistence(timeout: 5), "아래로 당겨도 닫히지 않는다"); see(field); pause(0.5)
        mine.press(forDuration: 0.8); see(app.buttons["저장"]); see(app.buttons["공유"]); XCTAssertFalse(big.exists); pause(0.5); shot("103-photo-press")
        app.buttons["닫기"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.95)).tap(); XCTAssertTrue(app.buttons["공유"].waitForNonExistence(timeout: 3), "빈 곳을 눌러도 메뉴가 닫히지 않는다")
        app.buttons["기억함"].tap(); pause(0.6); shot("103-photo-memory"); if Calendar.current.component(.day, from: .now) > 1 { text("사진 1장").tap(); pause(0.5); button("크게 보기").tap(); see(big); app.buttons["닫기"].tap(); XCTAssertTrue(big.waitForNonExistence(timeout: 5)) }
    }

    /// 메뉴를 넣고 돌리면 대화에서 돌아가고, 상대가 돌린 것도 똑같이 보인다
    func testWheel() {
        open("chat", "-play"); see(field); see(text("민호, 룰렛을 돌렸어요, ")); pause(1.6); shot("115-wheel-spinning"); see(app.buttons["한 번 더 돌리기"]); pause(0.6); shot("116-wheel-theirs")
        app.buttons["같이 정하기"].tap(); see(app.buttons["돌리기"]); XCTAssertFalse(app.buttons["돌리기"].isEnabled)
        let box = app.textFields["메뉴나 하고 싶은 거"]; box.tap(); box.typeText("고수 쌀국수, 우동"); app.buttons["넣기"].tap(); see(app.buttons["우동 빼기"]); see(text("못 먹는 거와 겹쳐요: 고수 쌀국수"))
        app.buttons["치킨 넣기"].tap(); app.buttons["피자 넣기"].tap(); app.buttons["고수 쌀국수 빼기"].tap(); pause(0.5); shot("117-wheel-sheet")
        app.buttons["돌리기"].tap(); let mine = text("나, 룰렛을 돌렸어요, "); see(mine); see(app.buttons["한 번 더 돌리기"]); pause(0.6); shot("118-wheel-mine")
        let won = mine.label.components(separatedBy: ", ")[2]; XCTAssertTrue(["우동", "치킨", "피자"].contains(won), mine.label)
        lift(mine); see(app.buttons["복사"]); XCTAssertFalse(app.buttons["기억하기"].exists); pause(0.4); shot("119-wheel-menu")
    }

    /// 할 일을 적으면 사다리가 둘에게 나눠 준다. 정하지 못해 묻는 말 아래에서도 열린다
    func testLadder() {
        open("chat"); see(field); field.tap(); field.typeText("설거지 누가 할래?"); app.buttons["보내기"].tap(); let ask = app.buttons["사다리로 정하기"]; see(ask); pause(1); shot("120-ladder-ask")
        ask.tap(); for x in ["설거지", "빨래", "장보기", "청소", "운전"] { let b = app.buttons["\(x) 넣기"]; see(b); b.tap() }; pause(0.5); shot("121-ladder-sheet")
        app.buttons["사다리 타기"].tap(); see(text("나, 사다리를 탔어요")); pause(1.6); shot("122-ladder-going"); see(app.buttons["한 번 더 타기"]); pause(0.6); shot("123-ladder-five")
        app.buttons["같이 정하기"].tap(); app.buttons["사다리타기"].tap(); app.buttons["밥값 넣기"].tap(); app.buttons["사다리 타기"].tap(); pause(1); see(app.buttons["한 번 더 타기"]); pause(0.6); shot("124-ladder-one"); see(text("통과"))
    }

    /// 갈 곳을 적으면 순서와 시각을 짜 주고, 대화로 보낸 뒤 두 사람 달력에 넣는다
    func testCourse() {
        open("chat", "-ai"); see(field); app.buttons["같이 정하기"].tap(); app.buttons["데이트 코스"].tap(); let box = app.textFields["가고 싶은 곳"]; see(box); XCTAssertFalse(app.buttons["순서 짜기"].isEnabled)
        box.tap(); box.typeText("우동집, 성수 카페, 서울숲, 비밀 장소"); app.buttons["넣기"].tap(); see(app.buttons["비밀 장소 빼기"]); app.buttons["비밀 장소 빼기"].tap(); pause(0.5); shot("125-course-sheet")
        app.buttons["순서 짜기"].tap(); agree(born: "1998년", "126-course-consent")
        see(app.buttons["대화에 보내기"]); see(text("AI가 정한 순서예요")); pause(0.6); shot("127-course-result")
        app.buttons["우동집 앞으로 옮기기"].tap(); see(text("직접 바꾼 순서예요")); app.buttons["대화에 보내기"].tap()
        let book = app.buttons["두 사람 달력에 넣기"]; see(text("나, 데이트 코스를 짰어요")); see(book); pause(0.8); shot("128-course-chat")
        lift(text("나, 데이트 코스를 짰어요")); see(app.buttons["복사"]); see(book); XCTAssertFalse(app.buttons["기억하기"].exists); pause(0.5); shot("128-course-menu") // 권하는 단추가 사라진 뒤에도 꾹 눌러 넣을 수 있다
        book.tap(); see(app.buttons["보기"]); XCTAssertFalse(book.exists); shot("129-course-booked"); app.buttons["보기"].tap(); see(text("서울숲 데이트")); pause(0.5); shot("130-course-calendar")
    }
    func testCourseWithoutAI() {
        open("chat"); see(field); field.tap(); field.typeText("토요일에 어디 갈까?"); app.buttons["보내기"].tap(); let ask = app.buttons["데이트 코스 짜기"]; see(ask); ask.tap()
        let box = app.textFields["가고 싶은 곳"]; see(box); pause(0.8); box.tap() // 시트가 다 올라온 뒤에 누른다
        if !app.keyboards.firstMatch.waitForExistence(timeout: 5) { shot("131-course-no-keyboard"); box.tap(); see(app.keyboards.firstMatch) }
        box.typeText("서울숲, 남산, 성수 카페, 모르는 곳"); app.buttons["넣기"].tap(); app.buttons["순서 짜기"].tap(); see(text("가까운 순서로 정했어요")); see(text("찾지 못한 곳: 모르는 곳")); pause(0.6); shot("131-course-near")
    }

    /// 글을 쓰는 동안 위쪽 띠가 접히고, 키보드를 내리면 돌아온다
    func testBandFolds() {
        open("chat"); let band = button("민호", "칼퇴"), last = text("토요일 7시에 성수역에서 볼까?"); see(band); let low = last.frame.minY
        field.tap(); XCTAssertTrue(band.waitForNonExistence(timeout: 5), "글을 쓰는데 띠가 접히지 않는다"); field.typeText("그때 우동도 먹자"); pause(0.6); shot("113-folded"); XCTAssertLessThan(last.frame.minY, low)
        app.buttons["보내기"].tap(); pause(1.5); XCTAssertFalse(band.exists, "보낸 뒤에도 키보드가 있으면 접혀 있어야 한다")
        lower(); see(band); XCTAssertFalse(app.keyboards.firstMatch.exists); pause(0.6); shot("114-unfolded")
        field.tap(); XCTAssertTrue(band.waitForNonExistence(timeout: 5)); app.buttons["기억함"].tap(); see(band); app.buttons["채팅"].tap(); see(field); see(band) // 다른 탭에 다녀와도 펴져 있다
        app.buttons["내 프로필"].tap(); let line = app.textFields["한마디"]; see(line); line.tap(); line.typeText("집\n"); back(); see(band)
    }

    /// 리턴은 줄을 바꾸고, 보내기를 눌러야 간다
    func testManyLines() {
        open("chat"); see(field); field.tap(); field.typeText("장 볼 거\n우유\n달걀 한 판"); pause(0.5); shot("104-lines")
        XCTAssertEqual(field.value as? String, "장 볼 거\n우유\n달걀 한 판"); app.buttons["보내기"].tap(); see(app.buttons.matching(NSPredicate(format: "label BEGINSWITH '나, 장 볼 거'")).firstMatch); pause(2); shot("105-lines-sent")
    }

    /// 둘이 같은 색을 골랐을 때, 색감이 서로 반대일 때, 화면이 좁을 때
    func testOddPairs() {
        open("chat", "-tints", "sky,sky"); see(text("좋아")); pause(0.8); shot("106-same-chat"); app.buttons["내 프로필"].tap(); see(app.textFields["이름"]); pause(0.6); shot("107-same-me")
        app.terminate(); open("chat", "-tints", "navy,navy"); see(text("좋아")); pause(0.8); shot("108-same-navy")
        app.terminate(); open("chat", "-tints", "lilac,lime"); see(text("좋아")); app.buttons["기억함"].tap(); pause(0.8); shot("109-opposite")
        app.terminate(); open("chat", "-width", "320"); see(text("좋아")); pause(0.8); shot("110-narrow")
        let mine = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '나, 사진'")).firstMatch; for _ in 0..<4 where !(mine.exists && mine.isHittable) { app.swipeDown(); pause(0.6) }
        see(mine); shot("111-narrow-photo"); XCTAssertLessThanOrEqual(mine.frame.width, 290, "사진이 좁은 화면을 넘친다"); app.buttons["기억함"].tap(); pause(0.6); shot("112-narrow-memory")
    }

    func testScrollStartingOnBubble() {
        open("chat"); let last = text("토요일 7시에 성수역에서 볼까?"); see(last); let y = last.frame.midY
        app.swipeDown(); pause(0.8); shot("14-scrolled")
        XCTAssertFalse(app.buttons["복사"].exists, "넘기는 동안 꾹 누르기가 열리면 안 된다")
        XCTAssertTrue(!last.isHittable || last.frame.midY > y + 100, "말풍선 위에서 시작해도 넘어가야 한다")
        app.swipeUp(); app.swipeUp(); pause(0.8); see(last)
        lift(last); see(app.buttons["기억하기"]); app.buttons["닫기"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.95)).tap(); pause(0.5)
        XCTAssertFalse(app.buttons["복사"].exists)
    }

    func testDark() {
        open("chat", "-dark"); see(text("좋아")); pause(1); shot("15-dark-chat")
        lift(text("토요일 7시에 성수역에서 볼까?")); see(app.buttons["기억하기"]); pause(0.5); shot("16-dark-press")
        app.buttons["기억하기"].tap(); see(app.buttons["보기"]); app.buttons["기억함"].tap(); pause(0.6); shot("17-dark-memory")
    }

    /// 딥 블루와 차콜은 어두워서 글자가 희어진다
    func testCalmColors() {
        open("chat", "-tints", "navy,charcoal"); see(field); field.tap(); field.typeText("좋아"); shot("92-calm-chat")
        app.buttons["보내기"].tap(); pause(2.8); app.buttons["내 프로필"].tap(); see(app.textFields["이름"]); app.swipeUp(); pause(0.6); shot("93-calm-me"); back()
        pause(0.8); shot("93-calm-back"); XCTAssertFalse(app.keyboards.firstMatch.exists, "다녀온 뒤에 키보드가 저절로 올라와 입력칸을 덮지 않는다"); XCTAssertTrue(field.isHittable)
        button("민호", "칼퇴").tap(); see(app.textFields["내가 부르는 이름"]); pause(0.6); shot("94-calm-partner"); back()
        app.buttons["기억함"].tap(); pause(0.6); shot("95-calm-memory"); app.terminate()
        open("chat", "-dark", "-tints", "charcoal,sky"); see(field); pause(1); shot("96-calm-dark")
        button("민호", "칼퇴").tap(); see(app.textFields["내가 부르는 이름"]); pause(0.6); shot("97-calm-dark-partner")
    }

    /// 앱을 켜자마자 꾹 눌러도 메뉴가 열려야 한다. 네 번 새로 켜서 본다
    func testPressRightAfterLaunch() {
        let came = (1...4).map { n in
            open("chat"); let bubble = text("토요일 7시에 성수역에서 볼까?"); see(bubble); bubble.press(forDuration: 0.7)
            let ok = app.buttons["복사"].waitForExistence(timeout: 5); if !ok { shot("98-launch-missed-\(n)") }
            app.terminate(); return ok
        }
        XCTAssertEqual(came, [true, true, true, true], "켜자마자 누른 것을 놓친다")
    }

    private func button(_ parts: String...) -> XCUIElement { app.buttons.matching(NSCompoundPredicate(andPredicateWithSubpredicates: parts.map { NSPredicate(format: "label CONTAINS %@", $0) })).firstMatch }
    /// 대화를 끌어내려 키보드를 내린다
    private func lower() {
        guard app.keyboards.firstMatch.exists else { return }
        text("토요일 7시에 성수역에서 볼까?").coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))); pause(0.8)
    }
    private func back() { app.navigationBars.buttons.firstMatch.tap(); pause(0.7) }

    func testProfile() {
        open("chat"); see(field); app.buttons["내 프로필"].tap()
        let line = app.textFields["한마디"]; see(line); pause(0.6); shot("21-me")
        line.tap(); line.typeText("집 가는 중\n"); app.buttons["하늘"].tap(); pause(0.6); shot("22-me-changed")
        button("생일").tap(); see(app.buttons["저장"]); pause(0.6); shot("23-birthday")
        app.buttons["저장"].tap(); see(button("생일", "2000년 1월 1일")); back()
        button("민호", "칼퇴").tap(); let nick = app.textFields["내가 부르는 이름"]; see(nick); pause(0.6); shot("24-partner")
        nick.tap(); nick.typeText("밍\n"); back(); see(button("밍", "칼퇴")); shot("25-changed-home")
        button("일째").tap(); see(text("다가오는 날")); see(text("내 생일")); pause(0.4); shot("26-us")
        button("사귄 날").tap(); see(app.buttons["저장"]); pause(0.6); shot("27-first-day")
    }

    func testMemo() {
        open("chat"); see(field); app.buttons["기억함"].tap(); button("메모장").tap()
        button("민호 메모", "고치기").tap(); let lines = app.textViews.matching(identifier: "메모 한 줄"); see(lines.firstMatch); pause(0.5); shot("28-memo")
        XCTAssertEqual(app.textViews.firstMatch.value as? String, "좋아하는 거")
        lines.element(boundBy: 2).tap(); pause(0.5); app.typeText("\n"); pause(0.5); app.typeText("바닐라 라떼"); pause(0.5); shot("29-memo-line") // 셋째 줄 뒤에 넷째 줄
        XCTAssertEqual(lines.element(boundBy: 3).value as? String, "바닐라 라떼")
        app.typeText("\n"); pause(0.3); app.typeText(XCUIKeyboardKey.delete.rawValue); pause(0.3); app.typeText("!") // 빈 줄에서 지우면 앞줄 끝으로
        XCTAssertEqual(lines.element(boundBy: 3).value as? String, "바닐라 라떼!"); app.buttons["완료"].tap(); pause(0.5)
        app.buttons["제목 직접 쓰기"].tap(); pause(0.6); app.typeText("신발 사이즈\n"); pause(0.5); app.typeText("275"); pause(0.5); shot("30-memo-topic")
        app.buttons["완료"].tap(); pause(0.4)
        button("어느 대화에서").tap(); see(app.buttons["지우기"]); pause(0.6); shot("31-memo-source")
        app.buttons["지우기"].tap(); see(app.buttons["되돌리기"]); shot("32-memo-deleted"); app.buttons["되돌리기"].firstMatch.tap(); see(button("어느 대화에서"))
        back(); see(text("바닐라 라떼!")); see(text("275")); shot("33-notes-after")
    }

    func testPlan() {
        open("chat"); see(field); app.buttons["약속으로 기억하기"].tap(); see(app.buttons["보기"]); app.buttons["보기"].tap()
        button("성수역", "오후").tap(); see(app.buttons["고치기"]); pause(0.6); shot("34-plan")
        app.buttons["고치기"].tap(); let name = app.textFields["약속 이름"]; see(name); pause(0.5); shot("35-plan-edit")
        name.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.5)).tap(); name.typeText(" 산책\n"); app.buttons["저장"].tap(); see(app.buttons["대화에서 보기"]); see(text("성수역 산책")); pause(0.4)
        app.buttons["대화에서 보기"].tap(); see(field); pause(1.2); shot("36-jumped"); XCTAssertTrue(text("토요일 7시에 성수역에서 볼까?").isHittable)
        app.buttons["기억함"].tap(); button("성수역 산책", "오후").tap(); see(app.buttons["캘린더에 추가"]); pause(0.5); app.buttons["캘린더에 추가"].tap()
        // 시스템이 따로 띄우는 화면이라 늦게 나온다
        let there = app.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS %@ OR label CONTAINS %@", "성수역 산책", "New Event")).firstMatch.waitForExistence(timeout: 30)
        pause(1); shot("37-calendar-add"); XCTAssertTrue(there, "캘린더 화면이 비어 있다")
    }

    func testWritePlan() {
        open("chat"); see(field); app.buttons["기억함"].tap(); see(app.buttons["약속 적기"]); app.buttons["약속 적기"].tap()
        let name = app.textFields["약속 이름"]; see(name); XCTAssertFalse(app.buttons["적기"].isEnabled); pause(0.5); shot("40-plan-new")
        name.tap(); name.typeText("영화 보기\n"); app.switches["시간 정하기"].firstMatch.tap(); see(app.staticTexts["몇 시"]); pause(0.5); shot("41-plan-new-time")
        app.buttons["적기"].tap(); see(app.buttons["캘린더에 추가"]); see(button("영화 보기", "오후 12:00")); pause(0.5); shot("42-plan-added")
    }

    func testDarkPages() {
        open("chat", "-dark"); see(field); app.buttons["내 프로필"].tap(); see(app.textFields["이름"]); pause(0.6); shot("38-dark-me"); back()
        app.buttons["기억함"].tap(); button("메모장").tap(); button("민호 메모", "고치기").tap(); see(app.textViews.firstMatch); pause(0.6); shot("39-dark-memo")
    }

    /// 장면마다의 그림은 ReportTests 가 찍는다. 여기서는 열고, 고르고, 넘기고, 보내고, 지우는 것을 본다
    func testReport() {
        open("chat", "-past", "1", "-season", "autumn"); see(field); app.buttons["기억함"].tap()
        let card = button("가을 리포트가"), next = app.buttons["다음 장면"], again = app.buttons["처음부터 다시"], guess = button("민호일 것 같아요")
        see(card); pause(2.6); shot("43-banner"); card.tap(); see(next); pause(3); shot("44-report-cover")
        for _ in 0..<12 where !again.exists {
            if guess.exists { shot("45-report-quiz"); guess.tap(); XCTAssertTrue(guess.waitForNonExistence(timeout: 3)); pause(2.2); shot("46-report-answer") }
            next.tap(); pause(1.1)
        }
        see(again); pause(2); shot("47-report-end"); app.buttons["사진 고르고 공유"].tap()
        see(app.buttons["티켓"]); pause(1.5); shot("48-studio"); app.buttons["티켓"].tap(); pause(1.2); shot("48-studio-ticket")
        app.buttons["폴라로이드"].tap(); app.buttons["반응 받은 말"].tap(); pause(1.2); shot("48-studio-polaroid")
        app.buttons["2번째 사진을 맨 앞에 쓰기"].tap(); pause(1); app.buttons["이미지로 공유"].tap()
        func act(_ names: [String]) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", names as NSArray)).firstMatch }
        let copy = act(["Copy", "복사"]), save = act(["Save Image", "이미지 저장"]), from = Date.now, came = copy.waitForExistence(timeout: 90), took = Int(Date.now.timeIntervalSince(from)); pause(2); shot("48-report-share-\(took)s") // 창 안은 아이폰이 채운다. 몇 초 걸렸는지 이름에 남긴다
        let seen = app.debugDescription.split(separator: "\n").filter { $0.contains("ctivity") || $0.contains("Copy") || $0.contains("Save") }.joined(separator: " | ")
        XCTAssertTrue(came && copy.isHittable, "공유 창이 보이지 않는다: \(seen.prefix(1500))")
        if !(save.exists && save.isHittable) { app.swipeUp(); pause(1.5) }
        if save.exists { save.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); pause(3); shot("48-report-save"); XCTAssertNotEqual(app.state, .notRunning, "그림을 저장하면 앱이 꺼진다") }
        app.terminate(); app.launch(); see(field); app.buttons["기억함"].tap(); see(card); card.tap(); see(next); app.buttons["닫기"].tap(); see(card)
        app.buttons["가을 리포트 배너 지우기"].tap(); see(app.buttons["되돌리기"]); XCTAssertTrue(card.waitForNonExistence(timeout: 3)); app.buttons["되돌리기"].firstMatch.tap(); see(card)
        button("사진 1장").tap(); pause(1); shot("43-banner-day"); XCTAssertLessThan(app.buttons["약속 적기"].frame.maxY, app.frame.maxY - 8, "누른 날이 화면 아래에 가려진다")
        app.buttons["내 프로필"].tap(); button("지난 리포트").tap(); see(button("9월부터 11월까지")); pause(1.6); shot("49-past-reports")
        button("9월부터 11월까지").tap(); see(next)
    }

    /// AI 를 처음 쓸 때 묻고, 설정에서 끄고, 구독하고, 연결을 끊는다
    func testSettings() {
        open("chat", "-ai"); see(field); field.tap(); see(app.keyboards.firstMatch); app.buttons["약속으로 기억하기"].tap()
        agree(born: "1998년", "61-ai-consent")
        pause(1); shot("62-ai-working"); XCTAssertFalse(app.keyboards.firstMatch.exists); XCTAssertTrue(field.isHittable); see(app.buttons["보기"]); app.buttons["보기"].tap(); see(button("성수역에서 저녁 데이트")); pause(0.5); shot("63-ai-plan")
        app.buttons["내 프로필"].tap(); see(app.textFields["이름"]); app.swipeUp(); button("설정").tap()
        let ai = app.switches["AI로 정리하기"].firstMatch; see(ai); see(text("이번 달 11번")); pause(0.5); shot("64-settings")
        ai.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap(); see(text("이 휴대폰 안에서만")); ai.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap(); let again = app.buttons["동의하고 AI로 정리하기"]; see(again); again.tap(); see(text("이번 달 11번")) // 나이는 한 번만 묻는다
        button("ForUS Pro").tap(); see(button("1년")); pause(0.5); shot("65-pro"); app.buttons["구독하기"].tap(); see(text("구독 중")); pause(0.4); shot("66-pro-on")
        app.buttons["개인정보 처리방침"].firstMatch.tap(); see(text("모으는 것과 쓰는 까닭")); pause(0.5); shot("67-privacy"); back(); back(); see(text("마음껏"))
        button("연결 끊기").tap(); see(text("되돌릴 수 없어요")); pause(0.5); shot("68-unlink")
        app.alerts.buttons["연결 끊기"].tap(); see(text("초대 코드예요")); pause(0.6); shot("69-unlinked")
    }

    /// 받은 말을 신고한다. 내 말에는 신고가 없고, 신고한 뒤에 연결도 끊을 수 있다
    func testFlag() {
        // 뒤에 가려진 설정 화면에도 같은 이름의 단추가 있다
        func front(_ name: String) { let one = app.buttons.matching(identifier: name).allElementsBoundByIndex.first { $0.isHittable && $0.isEnabled }; XCTAssertNotNil(one, "\(name) 를 누를 수 없다"); one?.tap() }
        open("chat"); see(field); let theirs = text("토요일 7시에 성수역에서 볼까?"); see(theirs); lift(theirs); see(app.buttons["신고"]); pause(0.5); shot("72-flag-menu"); app.buttons["신고"].tap()
        let send = app.buttons["신고하기"]; see(send); XCTAssertFalse(send.isEnabled, "이유를 고르지 않고도 보낼 수 있다"); pause(0.5); shot("73-flag"); button("협박하거나 괴롭혀요").tap(); send.tap()
        see(text("신고를 받았어요")); see(text("1366")); pause(0.5); shot("74-flagged"); app.buttons["확인"].tap(); see(field); pause(0.6)
        app.buttons["내 프로필"].tap(); see(app.textFields["이름"]); app.swipeUp(); button("설정").tap(); see(button("신고하기")); button("이용약관").tap(); see(text("하면 안 되는 것")); pause(0.4); shot("75-terms"); back()
        button("신고하기").tap(); see(text("대화는 보내지 않아요")); pause(0.4); shot("76-flag-person"); button("다른 이유예요").tap(); front("신고하기")
        see(text("신고를 받았어요")); pause(0.4); front("연결 끊기"); see(app.alerts.buttons["연결 끊기"]); pause(0.4); shot("77-flag-unlink"); app.alerts.buttons["연결 끊기"].tap(); see(text("초대 코드예요"))
    }

    /// 만 18세가 되지 않았으면 AI 없이 정리하고, 켤 수도 구독할 수도 없다
    func testYoung() {
        open("chat", "-ai"); see(field); app.buttons["약속으로 기억하기"].tap(); agree(born: "\(Calendar.current.component(.year, from: .now) - 15)년")
        see(text("만 18세부터 쓸 수 있어요")); pause(0.5); shot("70-young"); app.buttons["확인"].tap(); see(app.buttons["보기"])
        app.buttons["내 프로필"].tap(); see(app.textFields["이름"]); app.swipeUp(); button("설정").tap(); let ai = app.switches["AI로 정리하기"].firstMatch; see(ai); XCTAssertFalse(ai.isEnabled); see(text("만 18세부터")); XCTAssertFalse(button("ForUS Pro").exists); pause(0.4); shot("71-young-settings")
    }

    /// 글자 크기, 밝기, 알림, 화면 잠금
    func testLook() {
        func flip(_ name: String, _ on: Bool, _ line: UInt = #line) {
            let s = app.switches[name].firstMatch; see(s, line); s.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap(); pause(1.2)
            XCTAssertEqual(s.value as? String, on ? "1" : "0", name, line: line)
        }
        open("chat"); see(field); app.buttons["내 프로필"].tap(); see(app.textFields["이름"]); app.swipeUp(); button("설정").tap(); see(app.switches["화면 잠금"].firstMatch); pause(0.5); shot("80-settings")
        button("화면과 글자").tap(); let size = app.sliders["대화 글자 크기"]; see(size); pause(0.5); shot("81-look")
        size.coordinate(withNormalizedOffset: CGVector(dx: 0.34, dy: 0.5)).press(forDuration: 0.2, thenDragTo: size.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))); see(text("가장 크게")); pause(0.4); shot("82-look-big")
        app.buttons["어둡게"].tap(); pause(0.8); shot("83-look-dark"); app.buttons["아이폰 설정대로"].tap(); pause(0.8); shot("84-look-phone"); back()
        flip("새 메시지 알림", false); flip("새 메시지 알림", true); flip("알림과 위젯에 내용 보이기", false); flip("화면 잠금", true); shot("85-settings-changed")
        back(); back(); see(field); pause(0.6); shot("86-chat-big")
        field.tap(); field.typeText("그때 우동도 먹자"); app.buttons["보내기"].tap(); let mine = text("그때 우동도 먹자"); see(mine); pause(2.8); shot("87-sent-big"); lift(mine); see(app.buttons["복사"]); pause(0.5); shot("88-press-big")
        XCUIDevice.shared.press(.home); pause(1.5); app.activate(); pause(2); let freed = app.buttons["잠금 풀기"].waitForNonExistence(timeout: 10); shot("89-back"); XCTAssertTrue(freed, "확인한 뒤에도 잠겨 있다"); see(field)
    }

    func testLock() {
        open("chat", "-locked"); let open = app.buttons["잠금 풀기"]; see(open); pause(1); shot("90-locked"); XCTAssertFalse(field.isHittable, "잠긴 화면 아래의 대화가 눌린다")
        open.tap(); XCTAssertTrue(open.waitForNonExistence(timeout: 5)); see(field); pause(0.6); XCTAssertTrue(field.isHittable); shot("91-unlocked")
    }

    func testEnded() {
        open("chat", "-ended"); see(app.buttons["새로 연결하기"]); see(text("연결을 끊었어요")); pause(0.6); shot("70-ended")
        app.buttons["새로 연결하기"].tap(); see(app.alerts.buttons["지우고 연결하기"]); pause(0.4); shot("71-ended-ask"); app.alerts.buttons["지우고 연결하기"].tap(); see(text("초대 코드예요"))
    }

    /// 앱 밖에서 보이는 알림과 위젯. 맥이 알림을 계속 보내 주는 동안에만 돌린다
    func testOutside() {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func press(_ names: String..., wait: Double = 10) -> Bool {
            let e = board.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", names as NSArray)).firstMatch
            guard e.waitForExistence(timeout: wait) else { return false }
            e.tap(); return true
        }
        open("chat", "-glance"); _ = board.buttons.matching(NSPredicate(format: "label IN %@", ["Allow", "허용"] as NSArray)).firstMatch.waitForExistence(timeout: 20); shot("72-ask-notify")
        XCTAssertTrue(press("Allow", "허용"), "알림을 받을지 묻지 않는다"); see(field); pause(1.5); XCUIDevice.shared.press(.home)
        let note = board.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "집 도착했어")).firstMatch, came = note.waitForExistence(timeout: 60); shot("73-notification")
        XCTAssertTrue(came, "알림이 오지 않는다") // 이름을 바꿔 적는 확장은 시뮬레이터의 가짜 알림에서 돌지 않아서 GlanceViewTests 가 따로 본다
        pause(8); board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.68)).press(forDuration: 2); pause(1); shot("74-home-edit")
        guard press("Edit", "편집"), press("Add Widget", "위젯 추가") else { shot("74-home-stuck"); return XCTFail("위젯을 넣는 화면을 열지 못했다") }
        let find = board.searchFields.firstMatch; guard find.waitForExistence(timeout: 20) else { shot("75-gallery-stuck"); return XCTFail("위젯을 찾는 칸이 없다") }
        find.tap(); find.typeText("ForUS"); pause(3); shot("75-gallery"); XCTAssertTrue(press("ForUS")); pause(3); shot("76-gallery-forus")
        XCTAssertTrue(press(" Add Widget", "Add Widget", "위젯 추가")); pause(3); XCUIDevice.shared.press(.home); pause(4); shot("77-widget")
    }

    /// 다섯 배 느리게 돌려서 녹화한다. 모션을 한 장씩 보기 위한 것
    func testMotion() {
        open("chat", "-speed", "0.2")
        see(field); field.tap(); field.typeText("벌써 기대돼"); pause(1)
        app.buttons["보내기"].tap(); pause(4)
        text("벌써 기대돼").press(forDuration: 2.2); pause(3)
        app.buttons["닫기"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.12)).tap(); pause(2)
        app.buttons["약속으로 기억하기"].tap(); pause(5)
    }
}
