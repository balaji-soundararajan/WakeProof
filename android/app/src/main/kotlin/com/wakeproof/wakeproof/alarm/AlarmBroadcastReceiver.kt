package com.wakeproof.wakeproof.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.time.LocalDateTime
import java.time.format.DateTimeFormatter

class AlarmBroadcastReceiver : BroadcastReceiver() {
    private val formatter = DateTimeFormatter.ISO_LOCAL_DATE_TIME

    override fun onReceive(context: Context, intent: Intent) {
        val alarmId = intent.getStringExtra("alarmId") ?: return
        val alarm = AlarmStore.getAlarm(context, alarmId) ?: return
        val scheduledAt = intent.getStringExtra("scheduledAt")
            ?: LocalDateTime.now().format(formatter)
        val trigger = TriggerPayload(
            alarmId = alarm.id,
            label = alarm.label,
            scheduledAt = scheduledAt,
            triggeredAt = LocalDateTime.now().format(formatter),
            platform = "android",
        )

        AlarmStore.savePendingTrigger(context, trigger)
        AlarmPlaybackService.start(context, trigger)
        WakeProofAlarmScheduler(context).launchAlarmActivity(trigger)

        if (alarm.repeatDays.isNotEmpty()) {
            // Repeating alarm: re-schedule its next occurrence.
            WakeProofAlarmScheduler(context).schedule(alarm)
        } else {
            // Once alarm: mark it disabled so it is not re-scheduled on boot.
            AlarmStore.disableAlarm(context, alarm.id)
        }
    }
}
