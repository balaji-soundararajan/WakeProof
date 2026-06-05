package com.wakeproof.wakeproof.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        WakeProofAlarmScheduler(context).rescheduleStoredAlarms()
    }
}
