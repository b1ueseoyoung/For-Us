package com.b1ueseoyoung.forus

import android.content.ContentValues
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Point
import android.net.Uri
import android.os.Bundle
import android.provider.MediaStore
import android.view.View
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityNodeInfo.AccessibilityAction
import android.widget.FrameLayout
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.uiautomator.By
import androidx.test.uiautomator.BySelector
import androidx.test.uiautomator.StaleObjectException
import androidx.test.uiautomator.UiDevice
import androidx.test.uiautomator.UiObject2
import com.b1ueseoyoung.forus.core.Glance
import com.b1ueseoyoung.forus.core.Tint
import com.b1ueseoyoung.forus.core.When
import com.b1ueseoyoung.forus.core.start
import java.io.File
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.test.fail
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TestWatcher
import org.junit.runner.Description

/** 앱을 손으로 쓰듯 움직이며 화면을 찍는다. 번호는 아이폰 검사와 같다 */
class ScreenTest {
    private val inst = InstrumentationRegistry.getInstrumentation()
    private val app = inst.targetContext
    private val phone = UiDevice.getInstance(inst)
    private val dir = app.getExternalFilesDir("shots")!!
    private val wide get() = phone.displayWidth
    private val high get() = phone.displayHeight

    @get:Rule val watch = object : TestWatcher() {
        override fun failed(e: Throwable, d: Description) { shot("00-failed-${d.methodName}"); runCatching { phone.dumpWindowHierarchy(File(dir, "00-failed-${d.methodName}.xml")) } }
    }

    // MARK: 도구

    private fun open(step: String, vararg more: Pair<String, String>) {
        val i = app.packageManager.getLaunchIntentForPackage(app.packageName)!!.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TASK or Intent.FLAG_ACTIVITY_NEW_TASK).putExtra("demo", step)
        more.forEach { (k, v) -> i.putExtra(k, v) }
        app.startActivity(i)
    }
    private fun shot(name: String) { phone.waitForIdle(1000); phone.takeScreenshot(File(dir, "$name.png")) }
    private fun pause(s: Double) = Thread.sleep((s * 1000).toLong())
    private fun <T : Any> until(wait: Double = 15.0, look: () -> T?): T? {
        val end = System.nanoTime() + (wait * 1e9).toLong()
        while (true) {
            try { look()?.let { return it } } catch (_: StaleObjectException) {}
            if (System.nanoTime() > end) return null
            pause(0.12)
        }
    }
    private fun some(s: String, whole: Boolean): List<UiObject2> = phone.findObjects(if (whole) By.text(s) else By.textContains(s)) + phone.findObjects(if (whole) By.desc(s) else By.descContains(s))
    private fun find(s: String, whole: Boolean = false): UiObject2? = try { some(s, whole).firstOrNull() } catch (_: StaleObjectException) { null }
    private fun see(s: String, whole: Boolean = false, wait: Double = 15.0): UiObject2 = until(wait) { some(s, whole).firstOrNull() } ?: fail("‘$s’ 가 보이지 않는다")
    private fun see(s: BySelector, wait: Double = 15.0): UiObject2 = until(wait) { phone.findObject(s) } ?: fail("$s 가 보이지 않는다")
    private fun gone(s: String, whole: Boolean = false, wait: Double = 6.0) = until(wait) { if (find(s, whole) == null) true else null } == true
    private fun again(run: () -> Unit) { for (n in 1..4) try { return run() } catch (e: StaleObjectException) { if (n == 4) throw e; pause(0.2) } }
    /** 이름이 똑같은 단추를 누른다 */
    private fun tap(s: String) = again { see(s, true).click() }
    /** 이름에 이 말이 든 것을 누른다 */
    private fun tapOn(s: String) = again { see(s).click() }
    /** 같은 말이 여러 곳에 있을 때 가장 위나 가장 아래에 있는 것을 누른다 */
    private fun tapTop(s: String) = again { (until { some(s, false).minByOrNull { it.visibleBounds.top } } ?: fail("‘$s’ 가 보이지 않는다")).click() }
    private fun tapLow(s: String) = again { (until { some(s, false).maxByOrNull { it.visibleBounds.top } } ?: fail("‘$s’ 가 보이지 않는다")).click() }
    /** 화면이 자리를 다 잡을 때까지 기다린다 */
    private fun rest() { phone.waitForIdle(3000); pause(0.8) }
    private fun line(o: UiObject2) = generateSequence(o) { it.parent }.take(4)
    private fun enabled(s: String): Boolean = until { find(s, true)?.let { o -> line(o).all { it.isEnabled } } } == true
    private fun checked(s: String): Boolean = until { find(s, true)?.let { o -> line(o).firstOrNull { it.isCheckable }?.isChecked } } ?: fail("‘$s’ 는 켜고 끄는 것이 아니다")
    private val field get() = see(By.res("field"))
    private val typed: String get() = this.field.text.orEmpty()
    /** 칸을 눌러 적는다. 이미 적힌 것 뒤에 잇지 않고 새로 적는다 */
    private fun write(box: () -> UiObject2, s: String) { again { box().click() }; pause(0.5); again { see(By.clazz("android.widget.EditText").focused(true)).text = s }; pause(0.2) }
    /** 두 번 이어서 누른다. 너무 붙여 누르면 한 번으로 친다 */
    private fun twice(at: Point) { phone.click(at.x, at.y); pause(0.08); phone.click(at.x, at.y); pause(0.8) }
    private fun say(s: String) { write({ field }, s); tap("보내기") }
    private val keys: Boolean get() = "mInputShown=true" in phone.executeShellCommand("dumpsys input_method")
    private fun swipe(x0: Double, y0: Double, x1: Double, y1: Double, steps: Int = 24) = phone.swipe((wide * x0).toInt(), (high * y0).toInt(), (wide * x1).toInt(), (high * y1).toInt(), steps)
    /** 아래쪽을 보려고 밀어 올린다 */
    private fun up() { swipe(0.5, 0.72, 0.5, 0.3); pause(0.5) }
    private fun down() { swipe(0.5, 0.35, 0.5, 0.75); pause(0.5) }
    private fun reach(s: String, whole: Boolean = false): UiObject2 { repeat(5) { find(s, whole)?.let { return it }; up() }; return see(s, whole, 3.0) }
    /** 꾹 눌러 메뉴를 연다 */
    private fun lift(s: String) { again { see(s).click(700) }; see("복사", true) }
    private fun back() { tap("뒤로"); pause(0.6) }
    /** 돌려 고르는 칸이나 막대를 n 번째로 옮긴다 */
    private fun turn(label: String, n: Int) {
        fun look(o: AccessibilityNodeInfo?): AccessibilityNodeInfo? = o?.let { if (it.contentDescription?.toString() == label) it else (0 until it.childCount).firstNotNullOfOrNull { i -> look(it.getChild(i)) } }
        val node = until { inst.uiAutomation.windows.firstNotNullOfOrNull { look(it.root) } } ?: fail("‘$label’ 이 보이지 않는다")
        assertTrue(node.performAction(AccessibilityAction.ACTION_SET_PROGRESS.id, Bundle().apply { putFloat(AccessibilityNodeInfo.ACTION_ARGUMENT_PROGRESS_VALUE, n.toFloat()) }), "‘$label’ 이 움직이지 않는다")
        pause(0.4)
    }
    /** AI 를 켜고, 나이를 묻는 화면에서 태어난 해를 고른다 */
    private fun agree(born: Int, name: String? = null) {
        see("동의하고 AI로 정리하기", true); pause(0.5); if (name != null) shot(name); tap("동의하고 AI로 정리하기")
        see("언제 태어났어요?"); assertFalse(enabled("확인"), "고르지 않고도 넘어갈 수 있다")
        turn("년", born - 1930); see("${born}년"); pause(0.4); if (name != null) shot("$name-age"); tapOn("이에요")
    }
    private val nextMonthOK = LocalDate.now().dayOfMonth > 1 // 예시 사진은 어제 것이다

    // MARK: 가입과 대화

    @Test fun join() {
        open("hello"); see("카카오로 계속하기"); pause(0.5); shot("1-hello"); tap("카카오로 계속하기")
        see("이름과 색을"); assertFalse(enabled("다음")); write({ see(By.res("name")) }, "지우"); tap("하늘"); pause(0.3); shot("2-name")
        tap("다음"); see("482913"); pause(0.5); shot("3-code")
        write({ see(By.res("code")) }, "482913"); see("내 코드예요"); shot("4-code-own")
        write({ see(By.res("code")) }, "135790"); see("민호와 연결됐어요"); pause(0.6); shot("5-linked")
    }

    @Test fun chat() {
        open("chat"); field; see("좋아"); pause(0.8); shot("6-chat")
        write({ field }, "그때 우동도 먹자"); shot("7-typing"); tap("보내기"); see("나, 그때 우동도 먹자"); pause(2.4); see("읽음"); shot("8-sent")
        assertTrue(keys, "보낸 뒤에도 키보드가 남아 있어야 한다")
        lift("그때 우동도 먹자"); pause(0.4); shot("9-press"); tap("❤️ 반응"); see("내 반응 ❤️"); pause(0.4); shot("10-reacted")
        tap("약속으로 기억하기"); see("보기", true); shot("11-remembered"); tap("보기"); see("성수역"); pause(0.4); shot("12-calendar")
        if (nextMonthOK) { tapOn("사진 1장"); pause(0.5); shot("12-calendar-photo"); down() }
        tapOn("메모장"); see("산미 없는 커피"); pause(0.4); shot("13-notes")
    }

    @Test fun manyLines() {
        open("chat"); write({ field }, "장 볼 거\n우유\n달걀 한 판"); pause(0.4); shot("104-lines"); assertEquals("장 볼 거\n우유\n달걀 한 판", typed)
        tap("보내기"); see("나, 장 볼 거"); pause(1.6); shot("105-lines-sent")
    }

    @Test fun scrollStartingOnBubble() {
        open("chat"); val y = see("토요일 7시에 성수역에서 볼까?").visibleCenter.y; down(); down(); pause(0.4); shot("14-scrolled")
        assertNull(find("복사", true), "넘기는 동안 꾹 누르기가 열리면 안 된다")
        assertTrue((find("토요일 7시에 성수역에서 볼까?")?.visibleCenter?.y ?: high) > y + 100, "말풍선 위에서 시작해도 넘어가야 한다")
        repeat(4) { up() }; lift("토요일 7시에 성수역에서 볼까?"); see("기억하기", true); phone.click((wide * 0.92).toInt(), (high * 0.93).toInt()); assertTrue(gone("복사", true))
    }

    /** 앱을 켜자마자 꾹 눌러도 메뉴가 열려야 한다 */
    @Test fun pressRightAfterLaunch() = repeat(3) { open("chat"); lift("토요일 7시에 성수역에서 볼까?") }

    /** 글을 쓰는 동안 위쪽 띠가 접히고, 키보드를 내리면 돌아온다 */
    @Test fun bandFolds() {
        open("chat"); see("오늘은 칼퇴"); again { field.click() }; assertTrue(gone("오늘은 칼퇴"), "글을 쓰는데 띠가 접히지 않는다"); pause(0.4); shot("113-folded")
        phone.pressBack(); see("오늘은 칼퇴"); assertFalse(keys); pause(0.4); shot("114-unfolded")
        again { field.click() }; assertTrue(gone("오늘은 칼퇴")); tap("기억함"); see("오늘은 칼퇴"); tap("채팅"); field; see("오늘은 칼퇴")
    }

    @Test fun photo() {
        repeat(3) { n ->
            val b = Bitmap.createBitmap(900, 1200, Bitmap.Config.ARGB_8888).apply { eraseColor(intArrayOf(-0x8f5a3d, -0x3d6f8f, -0x6f8f3d)[n]) }
            val uri = app.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, ContentValues().apply { put(MediaStore.Images.Media.DISPLAY_NAME, "forus-test-$n.jpg"); put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg") })!!
            app.contentResolver.openOutputStream(uri)!!.use { b.compress(Bitmap.CompressFormat.JPEG, 90, it) }
        }
        open("chat"); field; val before = phone.findObjects(By.descStartsWith("나, 사진")).size; tap("사진 보내기")
        val cell = until(40.0) { phone.findObjects(By.descContains("Photo taken")).firstOrNull() ?: phone.findObject(By.res(java.util.regex.Pattern.compile(".*icon_thumbnail"))) }
        pause(1.0); shot("18-picker"); cell ?: fail("사진 고르는 창이 채워지지 않는다")
        phone.click(cell.visibleCenter.x, cell.visibleCenter.y); pause(1.0)
        until(2.0) { phone.findObject(By.text(java.util.regex.Pattern.compile("Add.*|Done|Select"))) }?.click()
        until(30.0) { if (phone.findObjects(By.descStartsWith("나, 사진")).size > before) true else null } ?: fail("고른 사진이 대화에 없다")
        pause(1.0); shot("19-photo-sent")
    }

    /** 사진을 누르면 크게 열리고, 두 번 누르면 커지고, 저장되고, 아래로 당기면 닫힌다 */
    @Test fun photoPage() {
        open("chat"); field; repeat(4) { if (find("나, 사진") == null) down() }; pause(0.4)
        tapOn("나, 사진"); see("사진, 나"); pause(0.8); shot("100-photo")
        val at = Point(wide / 2, high / 2); twice(at); shot("101-photo-zoom"); twice(at)
        tap("저장"); see("사진 앱에 저장했어요"); shot("102-photo-saved")
        swipe(0.5, 0.4, 0.5, 0.85, 12); assertTrue(gone("사진, 나"), "아래로 당겨도 닫히지 않는다"); field; pause(0.4)
        again { see("나, 사진").click(800) }; see("저장", true); see("공유", true); pause(0.4); shot("103-photo-press"); phone.pressBack(); assertTrue(gone("공유", true), "뒤로 가도 메뉴가 닫히지 않는다")
    }

    // MARK: 같이 정하기

    @Test fun wheel() {
        open("chat", "play" to "1"); see("민호, 룰렛을 돌렸어요"); see("한 번 더 돌리기"); pause(0.6); shot("116-wheel-theirs")
        tap("같이 정하기"); see("돌리기", true); assertFalse(enabled("돌리기"))
        write({ see("메뉴나 하고 싶은 거", true) }, "고수 쌀국수, 우동"); tap("넣기"); see("우동 빼기", true); see("못 먹는 거와 겹쳐요")
        rest(); tap("치킨 넣기"); rest(); tap("피자 넣기"); rest(); tap("고수 쌀국수 빼기"); pause(0.5); shot("117-wheel-sheet"); reach("돌리기", true); tap("돌리기")
        val won = see("나, 룰렛을 돌렸어요, ").contentDescription.split(", ")[2]; assertTrue(won in listOf("우동", "치킨", "피자"), won); pause(0.8); shot("118-wheel-mine")
        lift("나, 룰렛을 돌렸어요, "); assertNull(find("기억하기", true)); pause(0.4); shot("119-wheel-menu")
    }

    @Test fun ladder() {
        open("chat"); say("설거지 누가 할래?"); see("사다리로 정하기"); pause(0.8); shot("120-ladder-ask"); tap("사다리로 정하기")
        listOf("설거지", "빨래", "장보기", "청소", "운전").forEach { tap("$it 넣기"); see("$it 빼기", true); rest() }; shot("121-ladder-sheet"); reach("사다리 타기", true); tap("사다리 타기")
        see("나, 사다리를 탔어요"); see("한 번 더 타기"); pause(0.8); shot("123-ladder-five")
    }

    /** 갈 곳을 적으면 순서와 시각을 짜 주고, 대화로 보낸 뒤 두 사람 달력에 넣는다 */
    @Test fun course() {
        open("chat", "ai" to "1"); tap("같이 정하기"); tap("데이트 코스"); see("가고 싶은 곳", true); assertFalse(enabled("순서 짜기"))
        write({ see("가고 싶은 곳", true) }, "우동집, 성수 카페, 서울숲, 비밀 장소"); tap("넣기"); rest(); tap("비밀 장소 빼기"); pause(0.5); shot("125-course-sheet")
        reach("순서 짜기", true); tap("순서 짜기"); agree(1998, "126-course-consent"); see("AI가 정한 순서예요"); pause(0.6); shot("127-course-result")
        tap("우동집 앞으로 옮기기"); see("직접 바꾼 순서예요"); reach("대화에 보내기", true); tap("대화에 보내기"); see("나, 데이트 코스를 짰어요"); see("두 사람 달력에 넣기"); pause(0.8); shot("128-course-chat")
        lift("나, 데이트 코스를 짰어요"); assertNull(find("기억하기", true)); pause(0.4); shot("128-course-menu"); tap("두 사람 달력에 넣기"); see("보기", true); shot("129-course-booked"); tap("보기"); see("서울숲 데이트"); pause(0.5); shot("130-course-calendar")
    }
    @Test fun courseWithoutAI() {
        open("chat"); say("토요일에 어디 갈까?"); tap("데이트 코스 짜기"); write({ see("가고 싶은 곳", true) }, "서울숲, 남산, 성수 카페, 모르는 곳"); tap("넣기"); reach("순서 짜기", true); tap("순서 짜기")
        see("가까운 순서로 정했어요"); see("찾지 못한 곳: 모르는 곳"); pause(0.6); shot("131-course-near")
    }

    // MARK: 색과 밝기

    @Test fun pairs() {
        open("chat", "tints" to "sky,sky"); see("좋아"); pause(0.6); shot("106-same-chat"); open("chat", "tints" to "lilac,lime"); see("좋아"); tap("기억함"); pause(0.6); shot("109-opposite")
        open("chat", "tints" to "navy,charcoal"); say("좋아요"); pause(2.0); shot("92-calm-chat"); phone.pressBack(); tap("내 프로필"); see("한마디"); pause(0.5); shot("93-calm-me"); back()
        tapOn("오늘은 칼퇴"); see("내가 부르는 이름"); pause(0.5); shot("94-calm-partner"); back(); tap("기억함"); pause(0.6); shot("95-calm-memory")
    }
    @Test fun dark() {
        open("chat", "dark" to "1"); see("좋아"); pause(0.8); shot("15-dark-chat"); lift("토요일 7시에 성수역에서 볼까?"); pause(0.4); shot("16-dark-press"); tap("기억하기"); see("보기", true)
        tap("기억함"); pause(0.6); shot("17-dark-memory"); tapOn("메모장"); tapOn("민호 메모"); pause(0.8); shot("39-dark-memo"); back(); tap("내 프로필"); see("한마디"); pause(0.5); shot("38-dark-me")
    }

    // MARK: 프로필, 메모, 약속

    @Test fun profile() {
        open("chat"); tap("내 프로필"); see("한마디"); pause(0.6); shot("21-me"); write({ see(By.desc("한마디")) }, "집 가는 중"); phone.pressBack(); reach("하늘", true); tap("하늘"); pause(0.5); shot("22-me-changed")
        reach("생일"); tapOn("생일"); see("저장", true); pause(0.6); shot("23-birthday"); tap("저장"); see("2000년 1월 1일"); back()
        tapOn("오늘은 칼퇴"); see("내가 부르는 이름"); pause(0.5); shot("24-partner"); write({ see(By.desc("내가 부르는 이름")) }, "밍"); back(); see("밍", true); pause(0.4); shot("25-changed-home")
        tapTop("일째"); see("다가오는 날"); pause(0.4); shot("26-us"); tapOn("사귄 날"); see("저장", true); pause(0.6); shot("27-first-day")
    }

    @Test fun memo() {
        open("chat"); tap("기억함"); tapOn("메모장"); tapOn("민호 메모"); val lines = { phone.findObjects(By.res("메모 한 줄")) }; until { lines().firstOrNull() } ?: fail("메모가 열리지 않는다"); pause(0.5); shot("28-memo")
        again { lines()[2].click() }; pause(0.6); phone.pressEnter(); pause(0.6); again { lines()[3].text = "라떼" }; pause(0.5); shot("29-memo-line"); assertEquals("라떼", lines()[3].text)
        phone.pressEnter(); pause(0.4); phone.pressDelete(); pause(0.4); inst.sendStringSync("1"); pause(0.4); assertEquals("라떼1", lines()[3].text, "빈 줄에서 지우면 앞줄 끝으로 간다")
        tap("완료"); pause(0.6); back(); see("라떼1"); shot("33-notes-after")
    }

    @Test fun plan() {
        open("chat"); tap("약속으로 기억하기"); tap("보기"); see("다가오는 약속"); rest(); tapLow("성수역"); see("고치기", true); pause(0.5); shot("34-plan")
        tap("고치기"); pause(0.5); shot("35-plan-edit"); write({ see(By.desc("이름")) }, "성수역 산책"); phone.pressBack(); reach("저장", true); tap("저장"); see("대화에서 보기"); see("성수역 산책"); pause(0.4)
        tap("대화에서 보기"); field; pause(1.0); shot("36-jumped"); see("토요일 7시에 성수역에서 볼까?"); tap("기억함"); see("다가오는 약속"); rest(); tapLow("성수역 산책"); tap("캘린더에 추가"); pause(4.0); shot("37-calendar-add")
    }
    @Test fun writePlan() {
        open("chat"); tap("기억함"); reach("약속 적기", true); tap("약속 적기"); see(By.desc("이름")); assertFalse(enabled("적기")); pause(0.4); shot("40-plan-new")
        write({ see(By.desc("이름")) }, "영화 보기"); phone.pressBack(); pause(0.4); tap("시간 정하기"); see("몇 시"); pause(0.4); shot("41-plan-new-time"); reach("적기", true); tap("적기"); see("캘린더에 추가"); see("영화 보기"); pause(0.4); shot("42-plan-added")
    }

    // MARK: 계절 리포트

    @Test fun report() {
        open("chat", "past" to "1", "season" to "autumn"); field; tap("기억함"); see("가을 리포트가"); pause(1.6); shot("43-banner"); tapOn("가을 리포트가"); see("다음 장면"); pause(2.0); shot("44-report-cover")
        for (n in 1..14) {
            if (find("처음부터 다시") != null) break
            if (find("민호일 것 같아요") != null) { shot("45-report-quiz"); again { see("민호일 것 같아요").click() }; assertTrue(gone("민호일 것 같아요")); pause(0.5); shot("46-report-answer") }
            again { see("다음 장면").click() }; pause(0.6); shot("44-report-$n")
        }
        see("처음부터 다시"); pause(0.8); shot("47-report-end"); tap("사진 고르고 공유"); see("티켓", true); pause(2.5); shot("48-studio"); tap("티켓"); pause(2.0); shot("48-studio-ticket")
        tap("폴라로이드"); pause(1.0); swipe(0.8, 0.787, 0.2, 0.787); tap("반응 받은 말"); pause(2.5); shot("48-studio-polaroid"); tap("2번째 사진을 맨 앞에 쓰기"); pause(2.0); tap("이미지로 공유"); pause(4.0); shot("48-report-share"); phone.pressBack(); pause(0.6)
        tap("사진 앱에 저장"); see("사진 앱에 저장했어요"); tap("확인"); tap("닫기"); see("처음부터 다시"); tap("닫기"); see("가을 리포트가")
        tap("가을 리포트 배너 지우기"); see("되돌리기"); assertTrue(gone("가을 리포트가")); tap("되돌리기"); see("가을 리포트가")
        tap("내 프로필"); reach("지난 리포트"); tapOn("지난 리포트"); see("9월부터 11월까지"); pause(1.5); shot("49-past-reports")
    }
    /** 다른 계절도 장면마다 찍는다. 겨울은 예시 대화에 지난겨울이 없어서 ReportTest 가 그린다 */
    private fun season(name: String) {
        open("chat", "past" to "1", "season" to name); field; tap("기억함"); tapOn("리포트가"); see("다음 장면"); pause(2.0)
        for (n in 0..14) { if (find("처음부터 다시") != null) break; find("민호일 것 같아요")?.let { again { it.click() }; pause(0.5) }; shot("50-$name-$n"); again { see("다음 장면").click() }; pause(0.6) }
        see("처음부터 다시"); pause(0.6); shot("50-$name-end")
    }
    @Test fun spring() = season("spring")
    @Test fun summer() = season("summer")

    // MARK: 설정

    @Test fun settings() {
        open("chat", "ai" to "1"); tap("약속으로 기억하기"); agree(1998, "61-ai-consent"); see("보기", true); tap("보기"); see("성수역에서 저녁 데이트"); pause(0.4); shot("63-ai-plan")
        tap("내 프로필"); reach("설정", true); tap("설정"); see("이번 달 11번"); pause(0.4); shot("64-settings"); tap("AI로 정리하기"); see("이 휴대폰 안에서만"); tap("AI로 정리하기"); tap("동의하고 AI로 정리하기"); see("이번 달 11번")
        tap("ForUS Pro"); see("1년"); pause(0.4); shot("65-pro"); reach("구독하기", true); tap("구독하기"); see("구독 중"); pause(0.4); shot("66-pro-on"); back()
        tap("개인정보 처리방침"); see("모으는 것과 쓰는 까닭"); pause(0.4); shot("67-privacy"); back(); see("마음껏"); reach("연결 끊기", true); tap("연결 끊기"); see("되돌릴 수 없어요"); pause(0.4); shot("68-unlink")
        again { some("연결 끊기", true).last().click() }; see("초대 코드예요"); pause(0.5); shot("69-unlinked")
    }
    /** 받은 말을 신고한다. 신고한 뒤에 연결도 끊을 수 있다 */
    @Test fun flag() {
        open("chat"); lift("토요일 7시에 성수역에서 볼까?"); see("신고", true); pause(0.4); shot("72-flag-menu"); tap("신고")
        see("어떤 점이 불편했어요?"); assertFalse(enabled("신고하기"), "이유를 고르지 않고도 보낼 수 있다"); pause(0.4); shot("73-flag"); tap("협박하거나 괴롭혀요"); tap("신고하기")
        see("신고를 받았어요"); see("1366"); pause(0.4); shot("74-flagged"); tap("확인"); assertTrue(gone("신고를 받았어요")); field
        tap("내 프로필"); reach("설정", true); tap("설정"); reach("이용약관", true); tap("이용약관"); see("하면 안 되는 것"); pause(0.4); shot("75-terms"); back()
        reach("신고하기", true); tap("신고하기"); see("대화는 보내지 않아요"); pause(0.4); shot("76-flag-person"); tap("다른 이유예요"); again { some("신고하기", true).last().click() }
        see("신고를 받았어요"); again { some("연결 끊기", true).last().click() }; see("되돌릴 수 없어요"); pause(0.4); shot("77-flag-unlink"); again { some("연결 끊기", true).last().click() }; see("초대 코드예요")
    }
    @Test fun young() {
        open("chat", "ai" to "1"); tap("약속으로 기억하기"); agree(LocalDate.now().year - 15); see("만 18세부터 쓸 수 있어요"); pause(0.4); shot("70-young"); tap("확인"); see("보기", true)
        tap("내 프로필"); reach("설정", true); tap("설정"); see("만 18세부터"); assertFalse(enabled("AI로 정리하기")); assertNull(find("ForUS Pro")); shot("71-young-settings")
    }
    /** 글자 크기, 밝기, 알림, 화면 잠금 */
    @Test fun look() {
        fun flip(name: String, on: Boolean) { tap(name); until(4.0) { if (checked(name) == on) true else null } ?: fail("‘$name’ 이 바뀌지 않는다") }
        open("chat"); tap("내 프로필"); reach("설정", true); tap("설정"); see("화면 잠금"); pause(0.4); shot("80-settings"); tap("화면과 글자"); see("대화 글자 크기"); pause(0.4); shot("81-look")
        turn("대화 글자 크기", 6); see("가장 크게"); shot("82-look-big"); tap("어둡게"); pause(0.6); shot("83-look-dark"); tap("휴대폰 설정대로"); back()
        flip("새 메시지 알림", false); flip("새 메시지 알림", true); flip("알림과 위젯에 내용 보이기", false); flip("화면 잠금", true); shot("85-settings-changed"); back(); back(); field; pause(0.4); shot("86-chat-big")
        say("그때 우동도 먹자"); pause(2.0); shot("87-sent-big"); lift("나, 그때 우동도 먹자"); pause(0.4); shot("88-press-big"); phone.pressBack(); pause(0.4)
        phone.pressHome(); pause(1.5); app.startActivity(app.packageManager.getLaunchIntentForPackage(app.packageName)!!.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); field; assertTrue(gone("잠금 풀기"), "확인한 뒤에도 잠겨 있다")
    }
    @Test fun lock() {
        open("chat", "locked" to "1"); see("잠금 풀기"); pause(1.0); shot("90-locked"); assertNull(phone.findObject(By.res("field")), "잠긴 화면 아래의 대화가 보인다"); tap("잠금 풀기"); assertTrue(gone("잠금 풀기")); field; pause(0.4); shot("91-unlocked")
    }
    @Test fun ended() {
        open("chat", "ended" to "1"); see("새로 연결하기"); see("연결을 끊었어요"); pause(0.5); shot("70-ended"); tap("새로 연결하기"); see("지우고 연결하기", true); pause(0.4); shot("71-ended-ask"); tap("지우고 연결하기"); see("초대 코드예요")
    }

    // MARK: 앱 밖

    @Test fun link() {
        open("code"); see("482913"); app.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("forus://join/135790")).setPackage(app.packageName).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)); see("받은 코드로 연결할까요?"); pause(0.4); shot("94-link"); tap("연결하기"); see("민호와 연결됐어요")
    }
    @Test fun notice() {
        phone.executeShellCommand("pm grant ${app.packageName} android.permission.POST_NOTIFICATIONS"); open("chat"); field; pause(0.5)
        val home = app.applicationContext as ForUS
        phone.pressHome(); inst.runOnMainSync { Notify.show(home, home.store(null), "a", "집 도착했어. 잘 자") }
        phone.openNotification(); see("집 도착했어. 잘 자"); see("민호"); pause(1.0); shot("95-notice"); tapOn("집 도착했어. 잘 자"); field
    }
    /** 홈 화면에 붙는 그대로 그려 본다 */
    @Test fun widget() {
        val now = Instant.now()
        val soon = Glance.Coming("성수역에서 저녁 데이트", When(LocalDate.now().plusDays(1).atTime(19, 0).atZone(ZoneId.systemDefault()).toInstant(), true))
        val g = Glance("민호", Tint.APRICOT, Tint.LILAC, LocalDate.now().minusDays(284).start(), Glance.Said("집 도착했어. 잘 자", now), listOf(soon))
        val long = g.copy(partner = "세상에서 제일 다정한 사람", start = LocalDate.now().minusDays(12345).start(), last = Glance.Said("오늘 저녁은 진짜 맛있는 거 먹자. 지난번에 못 간 그 우동집 어때? 예약은 내가 해 둘게. 늦지 않게 갈게", now))
        fun draw(name: String, g: Glance?, w: Int, h: Int, night: Boolean = false) = inst.runOnMainSync {
            val at = app.createConfigurationContext(Configuration(app.resources.configuration).apply { uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or if (night) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO })
            val d = app.resources.displayMetrics.density
            val v = Widget.view(at, g, now, w, h).apply(at, FrameLayout(at))
            fun px(n: Int) = View.MeasureSpec.makeMeasureSpec((n * d).toInt(), View.MeasureSpec.EXACTLY)
            v.measure(px(w), px(h)); v.layout(0, 0, v.measuredWidth, v.measuredHeight)
            val b = Bitmap.createBitmap(v.width + 60, v.height + 60, Bitmap.Config.ARGB_8888)
            android.graphics.Canvas(b).apply { drawColor(0xFF8D9BA8.toInt()); translate(30f, 30f); v.draw(this) }
            File(dir, "$name.png").outputStream().use { b.compress(Bitmap.CompressFormat.PNG, 100, it) }
        }
        draw("w1-small", g, 170, 180); draw("w2-small-dark", g, 170, 180, true); draw("w3-small-plan", g.copy(last = null), 170, 180); draw("w4-small-long", long, 130, 120); draw("w5-empty", null, 170, 180)
        draw("w6-medium", g, 350, 180); draw("w7-medium-dark", long, 350, 180, true); draw("w8-medium-quiet", g.copy(last = null, plans = emptyList()), 300, 110)
    }
}
