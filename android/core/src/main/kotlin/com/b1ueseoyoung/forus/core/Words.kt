package com.b1ueseoyoung.forus.core

import java.text.BreakIterator
import java.text.Normalizer
import java.util.Locale

/** 맥에서 붙여 넣은 풀어 쓴 한글도 같게 읽는다 */
internal val String.whole: String get() = Normalizer.normalize(this, Normalizer.Form.NFC)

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
