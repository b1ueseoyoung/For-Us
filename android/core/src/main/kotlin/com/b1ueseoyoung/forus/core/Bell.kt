package com.b1ueseoyoung.forus.core

import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import kotlinx.serialization.json.putJsonObject

/** Supabase Realtime(Phoenix 1.0.0)의 말 */
internal object Bell {
    enum class Heard { RANG, SHUT, OTHER }
    const val BEAT = """{"topic":"phoenix","event":"heartbeat","payload":{},"ref":"0"}"""

    fun join(topic: String, token: String): String = buildJsonObject {
        put("topic", topic); put("event", "phx_join"); put("ref", "1"); put("join_ref", "1")
        putJsonObject("payload") {
            putJsonObject("config") {
                put("private", true)
                putJsonObject("broadcast") { put("ack", false); put("self", false) }
                putJsonObject("presence") { put("enabled", false) }
            }
            put("access_token", token)
        }
    }.toString()

    fun read(s: String, topic: String): Heard {
        val m = runCatching { Wire.parseToJsonElement(s).jsonObject }.getOrNull() ?: return Heard.OTHER
        fun JsonObject.word(k: String) = runCatching { this[k]?.jsonPrimitive?.contentOrNull }.getOrNull()
        if (m.word("topic") != topic) return Heard.OTHER
        return when (m.word("event")) {
            "broadcast" -> Heard.RANG
            // 들어갔다는 답. 그사이에 온 것이 있을 수 있으니 한 번 울린 것으로 친다
            "phx_reply" -> if ((m["payload"] as? JsonObject)?.word("status") == "ok") Heard.RANG else Heard.SHUT
            "phx_close", "phx_error" -> Heard.SHUT
            else -> Heard.OTHER
        }
    }
}
