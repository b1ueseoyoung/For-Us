package com.b1ueseoyoung.forus.core

import java.io.File
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter
import kotlin.test.Test
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put

/** 정답을 붙인 문장(eval/)에 휴대폰 안의 규칙이 뭐라고 답하는지 적는다. 점수는 eval/score.mjs 가 낸다. 아이폰의 EvalTests.swift 와 같다 */
class EvalTest {
    private val out = System.getenv("FORUS_EVAL")?.let(::File)
    private fun rows(name: String) = File("../../eval/$name").readLines().filter { it.isNotBlank() }.map { Wire.parseToJsonElement(it).jsonObject }
    private val JsonObject.said get() = getValue("said").jsonPrimitive.content
    private fun write(name: String, rows: List<JsonObject>) { out?.run { mkdirs(); resolve(name).writeText(rows.joinToString("\n") + "\n") } }

    @Test fun answers() = write("phone.jsonl", rows("remember.jsonl").map { row ->
        val said = row.said; val at = LocalDateTime.parse(row.getValue("at").jsonPrimitive.content).atZone(seoul).toInstant()
        val x = Remember.item(said, at, seoul); val plan = x.kind == Remember.Kind.PLAN
        buildJsonObject {
            put("said", said); put("suggest", Remember.detect(said, at, seoul) != null); put("kind", if (plan) "plan" else "note")
            put("title", if (plan) Remember.brief(said) else x.title)
            if (!plan) { put("list", x.list); put("about", if (x.aboutListener) "listener" else "speaker") }
            put("date", x.time?.at?.day(seoul)?.toString())
            put("time", x.time?.takeIf { it.hasTime }?.at?.atZone(seoul)?.format(DateTimeFormatter.ofPattern("HH:mm")))
            put("place", x.place)
        }
    })

    @Test fun masks() = write("mask.jsonl", rows("mask.jsonl").map { row -> buildJsonObject { put("said", row.said); put("text", Mask.apply(row.said).text) } })
}
