package com.chronoglass.app.chronoglass

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import androidx.core.content.ContextCompat
import com.chronoglass.app.chronoglass.NativeAlarmScheduler.putPayload

/**
 * Entry point for alarm triggers, pre-reminders, and everything that wipes or shifts scheduled
 * alarms: reboot, app update, clock and time zone changes.
 */
class AlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        Log.i(TAG, "onReceive $action")
        when (action) {
            ACTION_TRIGGER_ALARM, ACTION_QCOM_POWER_OFF_ALARM -> onTrigger(context, intent)
            ACTION_PRE_REMINDER -> onPreReminder(context, intent)
            in RECOVERY_ACTIONS -> recoverAlarms(context)
        }
    }

    private fun onTrigger(context: Context, intent: Intent) {
        var payload = NativeAlarmScheduler.payloadFromIntent(intent)
            ?: intent.getStringExtra(EXTRA_ID)?.let { AlarmStorageHelper.getAlarm(context, it) }
            ?: findDueAlarm(context)
            ?: return

        // Some vendors fire far too early; put the alarm back instead of ringing on the wrong day.
        val latest = System.currentTimeMillis() + ReminderDbSync.EARLY_TOLERANCE_MS
        if (payload.triggerAtMillis > latest) {
            Log.w(TAG, "${payload.id} fired early, rescheduling")
            NativeAlarmScheduler.schedule(context, payload)
            return
        }
        if (AlarmRingerController.current?.id == payload.id) return

        if (payload.id != ReminderDbSync.TEST_ALARM_ID) {
            when (val row = ReminderDbSync.find(context, payload.id)) {
                // Before first unlock the database is unreadable; ringing is the safe choice.
                DbLookup.Unavailable -> Unit
                DbLookup.Missing -> {
                    Log.i(TAG, "${payload.id} no longer exists")
                    AlarmStorageHelper.removeAlarm(context, payload.id)
                    return
                }
                is DbLookup.Found -> {
                    if (!row.reminder.isPending || row.reminder.triggerAtMs > latest) {
                        Log.i(TAG, "${payload.id} was already answered or moved")
                        return
                    }
                    payload = payload.copy(canSnooze = row.reminder.canSnooze)
                }
            }
        }
        ring(context, payload)
    }

    private fun ring(context: Context, payload: NativeAlarmPayload) {
        AlarmRingerController.startRinging(context, payload)
        try {
            ContextCompat.startForegroundService(
                context,
                Intent(context, AlarmForegroundService::class.java).apply { putPayload(payload) }
            )
        } catch (e: Exception) {
            Log.w(TAG, "Foreground service not started, ringing without it: ${e.message}")
        }
    }

    private fun onPreReminder(context: Context, intent: Intent) {
        val payload = NativeAlarmScheduler.payloadFromIntent(intent) ?: return
        val row = ReminderDbSync.find(context, payload.id)
        if (row is DbLookup.Missing || (row is DbLookup.Found && !row.reminder.isPending)) return
        AlarmNotifications.showPreReminder(
            context,
            payload,
            intent.getIntExtra(EXTRA_PRE_MINUTES, 0)
        )
    }

    /** Vendor power-off broadcasts carry no payload, so look for the alarm that is due. */
    private fun findDueAlarm(context: Context): NativeAlarmPayload? {
        val now = System.currentTimeMillis()
        return AlarmStorageHelper.getAllAlarms(context)
            .filter {
                it.triggerAtMillis <= now + ReminderDbSync.EARLY_TOLERANCE_MS &&
                    now - it.triggerAtMillis <= MISSED_WINDOW_MS
            }
            .maxByOrNull { it.triggerAtMillis }
    }

    private fun recoverAlarms(context: Context) {
        ReminderDbSync.flushQueuedAnswers(context)

        val now = System.currentTimeMillis()
        val stored = AlarmStorageHelper.getAllAlarms(context).associateBy { it.id }
        // The database is authoritative; stored payloads only add the resolved ringtone and locale.
        val alarms = ReminderDbSync.pendingReminders(context)?.map { r ->
            val known = stored[r.id]
            NativeAlarmPayload(
                id = r.id,
                triggerAtMillis = r.triggerAtMs,
                title = r.title,
                body = known?.body ?: r.notes,
                ringtonePath = known?.ringtonePath ?: AlarmRingerController.DEFAULT_RINGTONE,
                isAsset = known?.isAsset ?: true,
                dismissChallenge = r.challenge,
                snoozeMinutes = r.snoozeMinutes,
                canSnooze = r.canSnooze,
                preReminders = if (r.snoozedUntilMs == null) r.preReminders else emptyList(),
                locale = known?.locale ?: "vi"
            )
        } ?: stored.values.toList()

        val (future, past) = alarms
            .filter { it.id != AlarmRingerController.current?.id }
            .partition { it.triggerAtMillis > now }
        future.forEach { NativeAlarmScheduler.schedule(context, it) }

        val toRing = past.filter { now - it.triggerAtMillis <= MISSED_WINDOW_MS }
            .maxByOrNull { it.triggerAtMillis }
        past.filter { it !== toRing }.forEach { AlarmActionReceiver.handleMissed(context, it) }

        // Ring through a real alarm: Android 15 forbids starting a media foreground service
        // straight from BOOT_COMPLETED.
        if (toRing != null) {
            Log.i(TAG, "Ringing ${toRing.id}, missed while the device was off")
            NativeAlarmScheduler.schedule(
                context,
                toRing.copy(triggerAtMillis = now + 3_000L, preReminders = emptyList())
            )
        }
    }

    companion object {
        private const val TAG = "ChronoGlassReceiver"
        const val ACTION_TRIGGER_ALARM = "com.chronoglass.app.chronoglass.ACTION_TRIGGER_ALARM"
        const val ACTION_PRE_REMINDER = "com.chronoglass.app.chronoglass.ACTION_PRE_REMINDER"
        private const val ACTION_QCOM_POWER_OFF_ALARM = "org.codeaurora.poweroffalarm.action.ALARM"

        private val RECOVERY_ACTIONS = setOf(
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_LOCKED_BOOT_COMPLETED,
            Intent.ACTION_REBOOT,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            "android.intent.action.QUICKBOOT_POWERON",
            "com.htc.intent.action.QUICKBOOT_POWERON",
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED"
        )

        /** Same as `AppConstants.missedWindow` in Dart. */
        private const val MISSED_WINDOW_MS = 12L * 60L * 60L * 1000L

        const val EXTRA_ID = "id"
        const val EXTRA_PAYLOAD = "payload"
        const val EXTRA_PRE_MINUTES = "preMinutes"
    }
}
