package com.b1ueseoyoung.forus.core

import java.text.BreakIterator
import java.text.Normalizer
import java.util.Locale

/** 맥에서 붙여 넣은 풀어 쓴 한글도 같게 읽는다 */
internal val String.whole: String get() = Normalizer.normalize(this, Normalizer.Form.NFC)

// 줄여 쓰거나 소리 나는 대로 쓴 말
private val slang = listOf(
    Regex("""(?<![가-힣])낼(?![게께까래]|\s?(?:거야|거지|거니|거임|수\s|지\s))""") to "내일",
    Regex("""(?<=[먹가보하갖사])구\s?싶""") to "고 싶",
    Regex("""[고구]\s?시[퍼포펑]""") to "고 싶어",
    Regex("""[고구]\s?시픈""") to "고 싶은",
    Regex("""(?<=[먹가보하갖])고\s?파(?=[\s.,!?~ㅋㅎㅠㅜ]|$)""") to "고 싶어",
    Regex("""[조죠]아(?![리려])|[조죠좋]앙""") to "좋아",
    Regex("""(?<![마드보하])시러""") to "싫어",
    Regex("""머거""") to "먹어",
    Regex("""머글(?=[래까게])""") to "먹을",
    Regex("""(?<![가-힣])[머모](?=\s?[먹해])""") to "뭐",
    Regex("""(?<=[가-힣])쟈(?=[\s.,!?~ㅋㅎㅠㅜ]|$)""") to "자",
    Regex("""(?<=만나|먹|놀)장(?=[\s.,!?~ㅋㅎㅠㅜ]|$)""") to "자",
    Regex("""봥""") to "봐",
    Regex("""(?<![가-힣])울집""") to "우리집",
)
/** 규칙이 읽기 좋게 고친 말. "낼 가고시퍼" 는 "내일 가고 싶어" 다 */
internal val String.tidy: String get() = slang.fold(whole) { s, (rx, to) -> rx.swap(s, to) }

/** 여러 줄을 한 줄로 잇는다 */
val String.oneLine: String get() = split('\n', '\r', '\u2028', '\u2029').filter { it.isNotEmpty() }.joinToString(" ")

// 눈에 보이는 글자로 센다. 이모지 하나가 여러 칸을 차지해도 아이폰과 같은 수가 된다
private fun plain(s: String) = s.all { it < '\u0300' || it in '\u3000'..'\u9FFF' || it in '\uAC00'..'\uD7A3' }
private fun edges(s: String): BreakIterator = BreakIterator.getCharacterInstance(Locale.ROOT).apply { setText(s) }

val String.letters: Int
    get() {
        if (plain(this)) return length
        val b = edges(this); var n = 0
        while (b.next() != BreakIterator.DONE) n++
        return n
    }

/** 앞에서 most 칸까지. 그림 글자는 여러 칸을 차지하고, 반으로 자르지 않는다 */
fun String.fit(most: Int): String = if (length <= most) this else substring(0, edges(this).preceding(most + 1).coerceAtLeast(0))
/** 앞에서 n 글자. 이모지를 반으로 자르지 않는다 */
fun String.cut(n: Int): String {
    if (plain(this)) return take(n)
    val b = edges(this)
    repeat(n) { if (b.next() == BreakIterator.DONE) return this }
    return substring(0, b.current())
}

internal fun Regex.test(s: String) = containsMatchIn(s)
internal fun Regex.swap(s: String, with: String) = replace(s, Regex.escapeReplacement(with))
internal fun MatchResult.group(i: Int): String? = groups[i]?.value
internal fun MatchResult.int(i: Int): Int? = groups[i]?.value?.toIntOrNull()
