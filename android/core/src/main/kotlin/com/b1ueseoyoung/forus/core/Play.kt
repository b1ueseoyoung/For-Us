package com.b1ueseoyoung.forus.core

import kotlin.random.Random
import kotlinx.serialization.Serializable

/**
 * 둘이 같이 정하는 것. 결과는 시작한 휴대폰이 정해서 보내고, 두 휴대폰이 같은 결과를 같은 움직임으로 보여 준다.
 * kind 는 문자열로 둔다. 새 버전이 보낸 모르는 놀이는 함께 온 글만 보여 준다
 */
@Serializable
data class Play(
    val kind: String,
    /** 룰렛은 고를 것, 사다리는 맨 아래에 왼쪽부터 놓인 것, 코스는 가는 순서대로 장소 이름 */
    val items: List<String>,
    /** 룰렛이 멈추는 자리. 0 이상 1 미만 */
    val turn: Double? = null,
    /** 사다리의 가로줄, 위에서부터. 값은 그 줄이 시작하는 왼쪽 세로줄의 번호 */
    val rungs: List<Int>? = null,
    /** 사다리의 세로줄마다 누가 출발하는지. true 면 시작한 사람 */
    val owners: List<Boolean>? = null,
    val stops: List<Course.Stop>? = null,
) {
    enum class Way(val key: String, val most: Int) { WHEEL("wheel", 8), LADDER("ladder", 5), COURSE("course", Course.MOST) }

    val way: Way? get() = Way.entries.find { it.key == kind }
    /** 놀이를 모르는 버전과 알림, 위젯에 보이는 글. 결과는 열어 봐야 안다 */
    val say: String get() = when (way) { Way.LADDER -> "사다리를 탔어요"; Way.COURSE -> "데이트 코스를 짰어요"; else -> "룰렛을 돌렸어요" }

    /** 같은 것으로 한 번 더 */
    fun again(r: Random = Random): Play? = when (way) { Way.WHEEL -> wheel(items, r); Way.LADDER -> ladder(items.filter { it != PASS }, r); else -> null }

    /** 그릴 수 있는 것인지. 상대가 보낸 값은 믿지 않고 확인한다 */
    val fine: Boolean
        get() = items.size in 2..12 && items.all { it.isNotEmpty() && it.letters <= 40 } && when (way) {
            Way.WHEEL -> turn != null && turn >= 0 && turn < 1
            Way.LADDER -> owners?.size == items.size && rungs != null && rungs.size <= 60 && rungs.all { it in 0 until items.size - 1 }
            Way.COURSE -> stops != null && stops.map { it.name } == items && items.size <= Course.MOST && items.toSet().size == items.size && stops.all { (it.tip?.letters ?: 0) <= 60 && (it.move ?: 0) in 0..1440 }
            null -> false
        }
    val pick: Int get() = minOf(((turn ?: 0.0) * items.size).toInt(), items.size - 1)

    /** 그 세로줄에서 출발해 가로줄을 만날 때마다 옮겨 간 자리. 첫 값은 출발한 줄, 마지막 값은 도착한 줄 */
    fun path(lane: Int): List<Int> = (rungs ?: emptyList()).runningFold(lane) { k, g -> if (k == g) k + 1 else if (k == g + 1) k - 1 else k }
    /** 사다리로 정해진 것. starter 면 시작한 사람의 것, 왼쪽부터 */
    fun share(starter: Boolean): List<String> = (owners ?: emptyList()).indices.filter { owners!![it] == starter }.map { path(it).last() }.sorted().map { items[it] }

    companion object {
        const val PASS = "통과"
        const val LONGEST = 14

        /** 적은 글을 하나씩 나눈다. 쉼표로 이어 적어도 된다 */
        fun items(typed: String, longest: Int = LONGEST): List<String> =
            typed.whole.split(',', '、', '\n', '\r').map { it.trim().cut(longest).trim() }.filter { it.isNotEmpty() }

        // 금 위에 멈추면 어느 쪽인지 헷갈려서 칸의 가운데쯤에서 멈춘다
        fun wheel(items: List<String>, r: Random = Random): Play = Play(Way.WHEEL.key, items, turn = (r.nextInt(items.size) + r.nextDouble(0.2, 0.8)) / items.size)

        /** 할 일을 번갈아 나눈다. 하나뿐이면 한 사람은 통과다. 아래에 놓는 순서를 고르게 섞으므로 가로줄이 어떻게 놓여도 공평하다 */
        fun ladder(chores: List<String>, r: Random = Random): Play {
            val items = (if (chores.size == 1) chores + PASS else chores).shuffled(r)
            val n = items.size
            val first = r.nextBoolean()
            var rungs: List<Int>
            if (n == 2) rungs = List(r.nextInt(3, 7)) { 0 } else do {
                rungs = buildList { repeat((n - 1) * 2 + 1) { add((0 until n - 1).filter { it != lastOrNull() }.random(r)) } }
            } while (rungs.toSet().size < n - 1)
            return Play(Way.LADDER.key, items, rungs = rungs, owners = List(n) { (it % 2 == 0) == first })
        }

        fun course(stops: List<Course.Stop>): Play = Play(Way.COURSE.key, stops.map { it.name }, stops = stops)

        private val hungry = Regex("""(?:뭐|뭘|무엇을?)\s?(?:먹지|먹을까|먹을래|먹을지|먹자|시킬까|시키지|시켜\s?먹)|(?:메뉴|점심|저녁|야식)\s?(?:뭐\s?하지|뭘로|뭐로|골라|추천|정하)""")
        private val chore = Regex("""누가\s?(?:할래|할까|하지|할\s?거|낼래|낼까|내지|살래|살까|사지|치울|갈래|가지|운전)|(?:설거지|빨래|청소|분리수거|장보기|밥값|커피값|운전)(?:는|은)?\s?누가""")
        private val outing = Regex("""어디(?:로|를)?\s?(?:갈까|가지|갈래|갈지|가\s?볼까)|데이트\s?(?:뭐|어디|코스)|뭐\s?하고\s?놀""")

        /** 정하지 못해 묻는 말이면 어울리는 놀이 */
        fun asks(raw: String): Way? {
            val text = raw.whole
            return if (hungry.test(text)) Way.WHEEL else if (chore.test(text)) Way.LADDER else if (outing.test(text)) Way.COURSE else null
        }

        /** 고른 것 가운데 못 먹는 거로 적어 둔 것이 든 것 */
        fun clash(items: List<String>, avoid: List<String>): List<String> {
            val foods = avoid.map { it.substringBefore('(').trim() }.filter { it.isNotEmpty() }
            return items.filter { x -> foods.any { f -> if (f.length > 1) f in x else x.startsWith(f) || x.endsWith(f) } }
        }
    }
}
