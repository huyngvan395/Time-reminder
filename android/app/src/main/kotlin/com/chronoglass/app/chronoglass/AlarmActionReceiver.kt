package com.chronoglass.app.chronoglass

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

/**
 * Answers an alarm from the floating pill or the notification. Everything is finished here, without
 * Flutter: the database is updated and the next ring scheduled. A running app is only told to reload.
 */
class AlarmActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val payload = NativeAlarmScheduler.payloadFromIntent(intent)
            ?: AlarmRingerController.current
        Log.i(TAG, "${intent?.action} for ${payload?.id}")
        if (payload == null) {
            AlarmRingerController.stopRinging(context)
            return
        }
        when (intent?.action) {
            ACTION_DISMISS -> handleDismiss(context, payload)
            ACTION_SNOOZE -> handleSnooze(context, payload)
        }
    }

    companion object {
        private const val TAG = "ChronoGlassAction"
        const val ACTION_DISMISS = "com.chronoglass.app.chronoglass.ACTION_DISMISS_ALARM"
        const val ACTION_SNOOZE = "com.chronoglass.app.chronoglass.ACTION_SNOOZE_ALARM"

        fun handleDismiss(context: Context, payload: NativeAlarmPayload) {
            stopIfRinging(context, payload)
            finish(context, payload, ReminderDbSync.ANSWER_COMPLETE)
        }

        fun handleSnooze(context: Context, payload: NativeAlarmPayload) {
            if (!payload.canSnooze) return
            stopIfRinging(context, payload)
            val now = System.currentTimeMillis()
            val until = now + payload.snoozeMinutes.coerceAtLeast(1) * 60_000L
            val next = ReminderDbSync.answer(
                context, payload.id, ReminderDbSync.ANSWER_SNOOZE, now, until
            )
            // Even if the database could not be written, a snoozed alarm must ring again.
            NativeAlarmScheduler.schedule(
                context,
                payload.copy(triggerAtMillis = next ?: until, preReminders = emptyList())
            )
            MainActivity.notifyRemindersChanged(payload.id)
        }

        /** Nobody answered, or the time passed while the device was off. */
        fun handleMissed(context: Context, payload: NativeAlarmPayload) {
            finish(context, payload, ReminderDbSync.ANSWER_MISS)
            if (payload.id != ReminderDbSync.TEST_ALARM_ID) {
                AlarmNotifications.showMissed(context, payload)
            }
        }

        private fun finish(context: Context, payload: NativeAlarmPayload, answer: String) {
            val next = ReminderDbSync.answer(context, payload.id, answer)
            if (next != null) {
                val preReminders = when (val row = ReminderDbSync.find(context, payload.id)) {
                    is DbLookup.Found -> row.reminder.preReminders
                    else -> payload.preReminders
                }
                NativeAlarmScheduler.schedule(
                    context,
                    payload.copy(
                        triggerAtMillis = next,
                        canSnooze = true,
                        preReminders = preReminders
                    )
                )
            } else {
                NativeAlarmScheduler.cancel(context, payload.id)
            }
            MainActivity.notifyRemindersChanged(payload.id)
        }

        private fun stopIfRinging(context: Context, payload: NativeAlarmPayload) {
            val ringing = AlarmRingerController.current
            if (ringing == null || ringing.id == payload.id) {
                AlarmRingerController.stopRinging(context)
            }
        }
    }
}
