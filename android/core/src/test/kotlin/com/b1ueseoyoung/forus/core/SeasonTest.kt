package com.b1ueseoyoung.forus.core

import java.time.Instant
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNull

/** 아이폰의 SeasonTests.swift 와 같은 경우를 검사한다 */
class SeasonTest {
    private fun recap(talks: List<Talk>, from: Instant, to: Instant, season: Season = Season.SUMMER, plans: List<Recap.Walk> = emptyList()) = Recap(talks, plans, Term(season, 2026, from, to), seoul)

    @Test fun splitsTheYearIntoSeasons() {
        val now = at(2026, 12, 24, 17); val four = (0..3).map { Term.at(now, it, seoul) }
        assertEquals(listOf("겨울", "가을", "여름", "봄"), four.map { it.season.label }); assertEquals(at(2026, 12, 1), four[0].from); assertEquals(now, four[0].to); assertEquals(at(2026, 12, 1), four[1].to)
        val feb = Term.at(at(2027, 2, 10), zone = seoul); assertEquals(at(2026, 12, 1), feb.from, "겨울은 해를 넘긴다"); assertEquals(2026, feb.year)
        val may = Term.at(at(2027, 5, 10), 1, seoul); assertEquals(Season.WINTER, may.season); assertEquals(at(2027, 3, 1), may.to)
        assertEquals(at(2027, 3, 1), Term.at(now, -1, seoul).from, "이번 계절의 리포트가 나오는 날")
        val today = Term.today(now, seoul); assertEquals(at(2026, 12, 24), today.from); assertEquals(now, today.to); assertEquals(Season.WINTER, today.season)
    }

    @Test fun newsStaysForTwoWeeks() {
        for ((d, name) in listOf(at(2026, 12, 3, 17) to "가을", at(2026, 12, 14, 23) to "가을", at(2026, 12, 15, 1) to null, at(2027, 2, 10) to null, at(2027, 3, 2) to "겨울")) assertEquals(name, Term.fresh(d, seoul)?.season?.label, "$d")
        assertEquals(listOf("2026가을", "2026여름", "2026봄", "2025겨울", "2025가을", "2025여름", "2025봄", "2024겨울"), Term.past(at(2026, 12, 24), at(2025, 1, 20), seoul).map { "${it.year}${it.season.label}" })
        assertEquals(emptyList(), Term.past(at(2026, 12, 24), at(2026, 12, 2), seoul))
    }

    @Test fun countsWhatEachSeasonTells() {
        fun m(d: Int, h: Int, min: Int, mine: Boolean, text: String) = Talk(mine, at(2026, 7, d, h, min), text)
        val r = recap(listOf(m(1, 9, 0, true, "일어났어?"), m(1, 9, 3, false, "응"), m(1, 9, 4, true, "감기 조심해"), m(1, 9, 14, false, "조심히 와"), m(1, 9, 20, true, "도착"),
            m(2, 1, 30, false, "잘 자"), m(2, 1, 40, true, "너도 푹 자 내일 봐"), m(9, 8, 0, false, "좋은 아침")), at(2026, 7, 1), at(2026, 7, 10, 12))
        assertEquals(Both(1, 1), r.opener, "새벽 1시 반은 전날에 이어진 대화다")
        assertEquals(Both(2, 2), r.care); assertEquals(listOf("감기 조심해", "조심히 와", "잘 자", "푹 자"), r.warm)
        assertEquals(Both<Int?>(6, null), r.reply); assertEquals(1, r.nights); assertEquals(10, r.daily.size); assertEquals(listOf(7, 1), r.weeks.map { it.n.sum })
        assertEquals(at(2026, 7, 1).day(seoul), r.hot?.at); assertEquals("너도 푹 자 내일 봐", r.long?.text); assertEquals("일어났어?", r.hello?.text); assertEquals(1 + 4 + 2 + 4, r.chars.yours)
        assertEquals(at(2026, 7, 2, 1, 40), r.latest)
    }

    @Test fun tellsTheStoryOfTalks() {
        val from = at(2026, 12, 22); val to = at(2026, 12, 23)
        fun m(h: Int, min: Int, mine: Boolean, text: String?) = Talk(mine, at(2026, 12, 22, h, min), text)
        val r = recap(listOf(m(22, 0, true, "치킨 먹을까"), m(22, 1, false, "ㅋㅋㅋ 라면도"), m(22, 2, true, "김밥 추가"), m(9, 0, false, "좋아"), m(23, 0, false, null), Talk(true, at(2026, 12, 13), "지난주 말")), from, to, Season.SPRING)
        assertEquals(Both(2, 3), r.by); assertEquals("밤 10시", r.peak); assertEquals(Both(2, 1), r.hours[22]); assertEquals("ㅋㅋㅋ", r.giggle); assertEquals(true, r.funny)
        assertEquals(listOf("치킨", "라면", "김밥"), r.words); assertEquals("야식 원정대", r.persona.name); assertEquals("먹는 얘기", r.topics.first().label); assertEquals(1, r.photos.size); assertEquals(1, r.days); assertEquals(emptyList(), r.walks)
        val empty = recap(emptyList(), from, to, Season.SPRING); assertEquals("조용한 단짝", empty.persona.name); assertNull(empty.peak); assertNull(empty.hello)
        val miss = recap(listOf(m(11, 0, true, "보고 싶어"), m(11, 5, false, "나도 보고싶다")), from, to, Season.SPRING); assertEquals(listOf("보고 싶다"), miss.words); assertEquals("오전 11시", miss.peak)
        for (x in listOf("점심은 밥", "만나자", "회의", "사랑해", "넷플릭스", "비행기", "졸려", "게임", "헬스", "택배", "노래")) assertNotEquals("조용한 단짝", recap(listOf(m(12, 0, true, x)), from, to, Season.SPRING).persona.name, x)
    }

    @Test fun nicknamesFollowTheSeason() {
        val from = at(2026, 3, 1); val to = at(2026, 6, 1); val plans = (1..3).map { Recap.Walk(at(2026, 4, it, 19), "${it}번째") }
        assertEquals("봄볕 산책단", recap(emptyList(), from, to, Season.SPRING, plans).persona.name); assertEquals("조용한 단짝", recap(emptyList(), from, to, Season.WINTER, plans).persona.name)
        val r = recap(listOf(Talk(true, at(2026, 4, 9, 13)), Talk(false, at(2026, 4, 9, 14), "성수 사람 많다", listOf("❤️"))), from, to, Season.SPRING, plans)
        assertEquals(listOf("1번째", "2번째", "3번째", "성수"), r.walks.map { it.label }); assertEquals("❤️", r.loved?.emoji); assertEquals(92, r.daily.size)
    }

    /** 많이 떠드는 커플이 모두 같은 별명을 받지 않게, 횟수가 아니라 유난히 많이 한 것을 본다 */
    @Test fun nicknameIsWhatStandsOut() {
        fun name(season: Season, vararg parts: Pair<String, Int>, times: Double = 1.0): String {
            val from = at(2026, if (season == Season.WINTER) 1 else season.ordinal * 3, 1)
            val talks = parts.flatMap { (s, n) -> List((n * times).toInt()) { s } }.mapIndexed { i, t -> Talk(i % 2 == 0, from.plusSeconds(i % 90 * 86400L + 12 * 3600 + i / 90 * 60), t) }
            return recap(talks, from, from.plusSeconds(90 * 86400L), season).persona.name
        }
        for (k in listOf(0.2, 1.0, 5.0)) {
            assertEquals("정주행 메이트", name(Season.WINTER, "응" to 940, "영화 보는 중" to 45, "잘 자" to 15, times = k), "챙기는 말이 열 번을 넘어도 유난하지 않으면 핫팩이 아니다. 대화량 ${k}배")
            assertEquals("인간 핫팩 한 쌍", name(Season.WINTER, "응" to 840, "영화 보는 중" to 45, "잘 자" to 115, times = k), "대화량 ${k}배")
        }
        assertEquals("벌써 떠난 둘", name(Season.AUTUMN, "응" to 840, "밥 맛있다" to 100, "여행 가고 싶다" to 60), "먹는 얘기가 제일 많아도 유난한 것은 여행이다")
        assertEquals("천고마비 클럽", name(Season.AUTUMN, "응" to 640, "밥 맛있다" to 300, "여행 가고 싶다" to 60))
        assertEquals("봄볕 산책단", name(Season.SPRING, "응" to 960, "산책 갈까?" to 40), "산책은 운동 메이트로 세지 않는다"); assertEquals("운동 메이트", name(Season.SPRING, "응" to 960, "헬스 끝" to 40))
        assertEquals("웃음 버튼 한 쌍", name(Season.SUMMER, "응" to 400, "ㅋㅋㅋ" to 600)); assertEquals("한 판만 더 클럽", name(Season.AUTUMN, "응" to 700, "ㅋㅋㅋ" to 250, "한 판 더" to 30))
    }
}
