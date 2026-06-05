package com.wakeproof.wakeproof.alarm

const val alarmChannelName = "wakeproof/alarm"
const val verificationChannelName = "wakeproof/verification"

data class AlarmPayload(
    val id: String,
    val hour: Int,
    val minute: Int,
    val repeatDays: List<Int>,
    val label: String,
    val enabled: Boolean,
    val difficulty: String,
    val createdAt: String,
) {
    fun toMap(): Map<String, Any> {
        return mapOf(
            "id" to id,
            "hour" to hour,
            "minute" to minute,
            "repeatDays" to repeatDays,
            "label" to label,
            "enabled" to enabled,
            "difficulty" to difficulty,
            "createdAt" to createdAt,
        )
    }
}

data class TriggerPayload(
    val alarmId: String,
    val label: String,
    val scheduledAt: String,
    val triggeredAt: String,
    val platform: String,
) {
    fun toMap(): Map<String, Any> {
        return mapOf(
            "alarmId" to alarmId,
            "label" to label,
            "scheduledAt" to scheduledAt,
            "triggeredAt" to triggeredAt,
            "platform" to platform,
        )
    }

    companion object {
        fun fromMap(map: Map<*, *>): TriggerPayload {
            return TriggerPayload(
                alarmId = map["alarmId"] as String,
                label = map["label"] as String,
                scheduledAt = map["scheduledAt"] as String,
                triggeredAt = map["triggeredAt"] as String,
                platform = map["platform"] as? String ?: "android",
            )
        }
    }
}
