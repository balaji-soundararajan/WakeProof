package com.wakeproof.wakeproof.alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import com.wakeproof.wakeproof.MainActivity
import java.time.DayOfWeek
import java.time.LocalDateTime
import java.time.ZoneId
import java.time.format.DateTimeFormatter

class WakeProofAlarmScheduler(private val context: Context) {
    private val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    private val formatter = DateTimeFormatter.ISO_LOCAL_DATE_TIME

    fun cancel(alarmId: String) {
        val pendingIntent = pendingIntentForAlarm(alarmId, 0L)
        alarmManager.cancel(pendingIntent)
        pendingIntent.cancel()
        AlarmStore.removeAlarm(context, alarmId)
    }

    fun launchAlarmActivity(trigger: TriggerPayload) {
        context.startActivity(
            Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                putExtra("alarmId", trigger.alarmId)
                putExtra("label", trigger.label)
                putExtra("scheduledAt", trigger.scheduledAt)
                putExtra("triggeredAt", trigger.triggeredAt)
            },
        )
    }

    fun rescheduleStoredAlarms() {
        AlarmStore.getStoredAlarms(context)
            .filter { it.enabled }
            .forEach(::schedule)
    }

    fun schedule(alarm: AlarmPayload) {
        AlarmStore.saveAlarm(context, alarm)
        val nextTriggerTime = nextTriggerFor(alarm, LocalDateTime.now()) ?: return
        val triggerIntent = Intent(context, AlarmBroadcastReceiver::class.java).apply {
            putExtra("alarmId", alarm.id)
            putExtra("label", alarm.label)
            putExtra("scheduledAt", nextTriggerTime.format(formatter))
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            alarm.id.hashCode(),
            triggerIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarmManager.setExactAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            nextTriggerTime.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli(),
            pendingIntent,
        )
    }

    fun storeAndReschedule(alarms: List<AlarmPayload>) {
        alarms.forEach(::schedule)
    }

    private fun nextTriggerFor(
        alarm: AlarmPayload,
        now: LocalDateTime,
    ): LocalDateTime? {
        if (!alarm.enabled) {
            return null
        }

        val todayCandidate = now.withHour(alarm.hour).withMinute(alarm.minute).withSecond(0).withNano(0)
        if (alarm.repeatDays.isEmpty()) {
            return if (todayCandidate.isAfter(now)) {
                todayCandidate
            } else {
                todayCandidate.plusDays(1)
            }
        }

        for (offset in 0..7) {
            val candidate = todayCandidate.plusDays(offset.toLong())
            val weekday = candidate.dayOfWeek.value
            if (!alarm.repeatDays.contains(weekday)) {
                continue
            }
            if (offset == 0 && !candidate.isAfter(now)) {
                continue
            }
            return candidate
        }
        return todayCandidate.plusWeeks(1)
    }

    private fun pendingIntentForAlarm(alarmId: String, scheduledAtMillis: Long): PendingIntent {
        val intent = Intent(context, AlarmBroadcastReceiver::class.java).apply {
            putExtra("alarmId", alarmId)
            if (scheduledAtMillis > 0L) {
                putExtra("scheduledAtMillis", scheduledAtMillis)
            }
        }
        return PendingIntent.getBroadcast(
            context,
            alarmId.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
