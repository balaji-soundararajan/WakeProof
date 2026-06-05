package com.wakeproof.wakeproof.alarm

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

object AlarmStore {
    private const val preferencesName = "wakeproof_alarm_store"
    private const val alarmsKey = "alarms"
    private const val pendingTriggerKey = "pending_trigger"

    fun alarmFromMap(map: Map<*, *>): AlarmPayload {
        @Suppress("UNCHECKED_CAST")
        val repeatDays = (map["repeatDays"] as? List<*>)?.map { (it as Number).toInt() } ?: emptyList()
        return AlarmPayload(
            id = map["id"] as String,
            hour = (map["hour"] as Number).toInt(),
            minute = (map["minute"] as Number).toInt(),
            repeatDays = repeatDays,
            label = map["label"] as String,
            enabled = map["enabled"] as Boolean,
            difficulty = map["difficulty"] as String,
            createdAt = map["createdAt"] as String,
        )
    }

    fun clearPendingTrigger(context: Context) {
        preferences(context).edit().remove(pendingTriggerKey).apply()
    }

    fun consumePendingTrigger(context: Context): TriggerPayload? {
        val raw = preferences(context).getString(pendingTriggerKey, null) ?: return null
        preferences(context).edit().remove(pendingTriggerKey).apply()
        return triggerFromJson(JSONObject(raw))
    }

    fun getAlarm(context: Context, alarmId: String): AlarmPayload? {
        val raw = alarmsJson(context).optJSONObject(alarmId) ?: return null
        return alarmFromJson(raw)
    }

    fun getStoredAlarms(context: Context): List<AlarmPayload> {
        val json = alarmsJson(context)
        return json.keys().asSequence().mapNotNull { key ->
            json.optJSONObject(key)?.let(::alarmFromJson)
        }.toList()
    }

    fun removeAlarm(context: Context, alarmId: String) {
        val json = alarmsJson(context)
        json.remove(alarmId)
        preferences(context).edit().putString(alarmsKey, json.toString()).apply()
    }

    fun saveAlarm(context: Context, alarm: AlarmPayload) {
        val json = alarmsJson(context)
        json.put(alarm.id, alarmToJson(alarm))
        preferences(context).edit().putString(alarmsKey, json.toString()).apply()
    }

    /** Marks a stored alarm as disabled (enabled = false) without removing it. */
    fun disableAlarm(context: Context, alarmId: String) {
        val json = alarmsJson(context)
        val alarmJson = json.optJSONObject(alarmId) ?: return
        alarmJson.put("enabled", false)
        json.put(alarmId, alarmJson)
        preferences(context).edit().putString(alarmsKey, json.toString()).apply()
    }

    fun savePendingTrigger(context: Context, trigger: TriggerPayload) {
        preferences(context).edit().putString(
            pendingTriggerKey,
            triggerToJson(trigger).toString(),
        ).apply()
    }

    private fun alarmFromJson(json: JSONObject): AlarmPayload {
        val repeatDaysJson = json.optJSONArray("repeatDays") ?: JSONArray()
        val repeatDays = buildList {
            for (index in 0 until repeatDaysJson.length()) {
                add(repeatDaysJson.optInt(index))
            }
        }
        return AlarmPayload(
            id = json.getString("id"),
            hour = json.getInt("hour"),
            minute = json.getInt("minute"),
            repeatDays = repeatDays,
            label = json.optString("label", "WakeProof Alarm"),
            enabled = json.optBoolean("enabled", true),
            difficulty = json.optString("difficulty", "normal"),
            createdAt = json.optString("createdAt"),
        )
    }

    private fun alarmToJson(alarm: AlarmPayload): JSONObject {
        return JSONObject().apply {
            put("id", alarm.id)
            put("hour", alarm.hour)
            put("minute", alarm.minute)
            put("repeatDays", JSONArray(alarm.repeatDays))
            put("label", alarm.label)
            put("enabled", alarm.enabled)
            put("difficulty", alarm.difficulty)
            put("createdAt", alarm.createdAt)
        }
    }

    private fun alarmsJson(context: Context): JSONObject {
        val raw = preferences(context).getString(alarmsKey, "{}") ?: "{}"
        return JSONObject(raw)
    }

    private fun preferences(context: Context) =
        context.getSharedPreferences(preferencesName, Context.MODE_PRIVATE)

    private fun triggerFromJson(json: JSONObject): TriggerPayload {
        return TriggerPayload(
            alarmId = json.getString("alarmId"),
            label = json.getString("label"),
            scheduledAt = json.getString("scheduledAt"),
            triggeredAt = json.getString("triggeredAt"),
            platform = json.optString("platform", "android"),
        )
    }

    private fun triggerToJson(trigger: TriggerPayload): JSONObject {
        return JSONObject().apply {
            put("alarmId", trigger.alarmId)
            put("label", trigger.label)
            put("scheduledAt", trigger.scheduledAt)
            put("triggeredAt", trigger.triggeredAt)
            put("platform", trigger.platform)
        }
    }
}
