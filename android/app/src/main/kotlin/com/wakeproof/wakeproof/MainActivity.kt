package com.wakeproof.wakeproof

import android.app.AlarmManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import com.wakeproof.wakeproof.alarm.AlarmPlaybackService
import com.wakeproof.wakeproof.alarm.AlarmStore
import com.wakeproof.wakeproof.alarm.TriggerPayload
import com.wakeproof.wakeproof.alarm.WakeProofAlarmScheduler
import com.wakeproof.wakeproof.alarm.alarmChannelName
import com.wakeproof.wakeproof.alarm.verificationChannelName
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var alarmScheduler: WakeProofAlarmScheduler
    private lateinit var verificationAnalyzer: VerificationAnalyzer

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        alarmScheduler = WakeProofAlarmScheduler(this)
        verificationAnalyzer = VerificationAnalyzer(this)
        intent?.let { maybePersistPendingTrigger(it) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        maybePersistPendingTrigger(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            alarmChannelName,
        ).setMethodCallHandler { call, result ->
            handleAlarmMethodCall(call, result)
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            verificationChannelName,
        ).setMethodCallHandler { call, result ->
            handleVerificationMethodCall(call, result)
        }
    }

    private fun handleAlarmMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "scheduleExactAlarm" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val alarmManager = getSystemService(AlarmManager::class.java)
                    if (!alarmManager.canScheduleExactAlarms()) {
                        result.error(
                            "EXACT_ALARM_DENIED",
                            "Exact alarm permission is required for WakeProof to ring on time.",
                            null,
                        )
                        return
                    }
                }
                val payload = AlarmStore.alarmFromMap(call.arguments as Map<*, *>)
                alarmScheduler.schedule(payload)
                result.success(null)
            }

            "cancelExactAlarm" -> {
                val alarmId = call.argument<String>("alarmId") ?: ""
                alarmScheduler.cancel(alarmId)
                result.success(null)
            }

            "rescheduleEnabledAlarms" -> {
                val arguments = call.arguments as? Map<*, *>
                @Suppress("UNCHECKED_CAST")
                val rawAlarms = arguments?.get("alarms") as? List<Map<*, *>>
                if (rawAlarms != null) {
                    val alarms = rawAlarms.map(AlarmStore::alarmFromMap)
                    alarmScheduler.storeAndReschedule(alarms)
                } else {
                    alarmScheduler.rescheduleStoredAlarms()
                }
                result.success(null)
            }

            "startAlarmPresentation" -> {
                val trigger = TriggerPayload.fromMap(call.arguments as Map<*, *>)
                AlarmPlaybackService.start(this, trigger)
                alarmScheduler.launchAlarmActivity(trigger)
                result.success(null)
            }

            "stopAlarmPresentation" -> {
                AlarmStore.clearPendingTrigger(this)
                AlarmPlaybackService.stop(this)
                result.success(null)
            }

            "consumePendingAlarmTrigger" -> {
                result.success(AlarmStore.consumePendingTrigger(this)?.toMap())
            }

            "openExactAlarmSettings" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    startActivity(
                        Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        },
                    )
                }
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    private fun handleVerificationMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "startVerificationSession" -> {
                verificationAnalyzer.startSession()
                result.success(null)
            }

            "resetVerificationSession" -> {
                verificationAnalyzer.resetSession()
                result.success(null)
            }

            "disposeVerificationSession" -> {
                verificationAnalyzer.dispose()
                result.success(null)
            }

            "analyzeVerificationFrame" -> {
                val imagePath = call.argument<String>("imagePath")
                if (imagePath.isNullOrBlank()) {
                    result.success(
                        mapOf(
                            "phase"         to "failed",
                            "faceDetected"  to false,
                            "eyesOpen"      to false,
                            "eyesClosed"    to false,
                            "blinkDetected" to false,
                            "failureReason" to "Missing image path.",
                        ),
                    )
                } else {
                    verificationAnalyzer.analyze(imagePath, result)
                }
            }

            else -> result.notImplemented()
        }
    }

    private fun maybePersistPendingTrigger(intent: Intent) {
        val alarmId = intent.getStringExtra("alarmId") ?: return
        val label = intent.getStringExtra("label") ?: "WakeProof Alarm"
        val scheduledAt = intent.getStringExtra("scheduledAt") ?: return
        val triggeredAt = intent.getStringExtra("triggeredAt") ?: return
        AlarmStore.savePendingTrigger(
            this,
            TriggerPayload(
                alarmId = alarmId,
                label = label,
                scheduledAt = scheduledAt,
                triggeredAt = triggeredAt,
                platform = "android",
            ),
        )
    }
}
