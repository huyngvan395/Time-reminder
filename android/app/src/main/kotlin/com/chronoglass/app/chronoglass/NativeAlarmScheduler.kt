package com.chronoglass.app.chronoglass

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import org.json.JSONObject

/**
 * Schedules alarms for an exact epoch time with AlarmManager.setAlarmClock, plus their
 * pre-reminders, and asks vendor power-off RTC drivers (Qualcomm) to wake the device if it is off.
 */
object NativeAlarmScheduler {
    private const val TAG = "ChronoGlassScheduler"
    private const val RTC_POWEROFF_WAKEUP = 5

    /** Same as `AppConstants.maxPreReminders` in Dart. */
    private const val MAX_PRE_REMINDERS = 8

    fun requestCodeFor(id: String): Int = (id.hashCode() and 0x7FFFFFFF)

    fun schedule(context: Context, payload: NativeAlarmPayload) {
        if (payload.id.isEmpty()) return
        AlarmStorageHelper.saveAlarm(context, payload)

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val showIntent = PendingIntent.getActivity(
            context,
            requestCodeFor(payload.id),
            Intent(context, MainActivity::class.java).addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            ),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val ring = ringIntent(context, payload.id, payload)

        try {
            if (canScheduleExact(alarmManager)) {
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(payload.triggerAtMillis, showIntent),
                    ring
                )
            } else {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    payload.triggerAtMillis,
                    ring
                )
                Log.w(TAG, "Exact alarm permission missing; ${payload.id} may ring late")
            }
            Log.i(TAG, "Scheduled ${payload.id} at ${payload.triggerAtMillis}")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to schedule ${payload.id}: ${e.message}", e)
        }

        schedulePreReminders(context, alarmManager, payload)
        schedulePowerOffRtc(context, alarmManager, payload)
    }

    fun cancel(context: Context, id: String) {
        if (id.isEmpty()) return
        val existing = AlarmStorageHelper.getAlarm(context, id)
        AlarmStorageHelper.removeAlarm(context, id)

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.cancel(ringIntent(context, id, null))
        alarmManager.cancel(powerOffIntent(context, id, null))
        cancelPreReminders(context, alarmManager, id)

        if (existing != null) {
            sendPowerOffBroadcast(context, "CANCEL_ALARM", existing.triggerAtMillis)
        }
        Log.i(TAG, "Cancelled $id")
    }

    private fun canScheduleExact(alarmManager: AlarmManager): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()

    private fun broadcast(
        context: Context,
        requestKey: String,
        action: String,
        payload: NativeAlarmPayload?,
        extras: Intent.() -> Unit = {}
    ): PendingIntent = PendingIntent.getBroadcast(
        context,
        requestCodeFor(requestKey),
        Intent(context, AlarmReceiver::class.java).apply {
            this.action = action
            if (payload != null) putPayload(payload)
            extras()
        },
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun ringIntent(context: Context, id: String, payload: NativeAlarmPayload?) =
        broadcast(context, id, AlarmReceiver.ACTION_TRIGGER_ALARM, payload)

    // --- Pre-reminders ---

    private fun preReminderIntent(
        context: Context,
        id: String,
        slot: Int,
        payload: NativeAlarmPayload?,
        minutes: Int
    ) = broadcast(context, "$id#pre$slot", AlarmReceiver.ACTION_PRE_REMINDER, payload) {
        putExtra(AlarmReceiver.EXTRA_PRE_MINUTES, minutes)
    }

    private fun schedulePreReminders(
        context: Context,
        alarmManager: AlarmManager,
        payload: NativeAlarmPayload
    ) {
        cancelPreReminders(context, alarmManager, payload.id)
        val now = System.currentTimeMillis()
        payload.preReminders.distinct().take(MAX_PRE_REMINDERS).forEachIndexed { slot, minutes ->
            val at = payload.triggerAtMillis - minutes * 60_000L
            if (minutes <= 0 || at <= now) return@forEachIndexed
            val intent = preReminderIntent(context, payload.id, slot, payload, minutes)
            try {
                if (canScheduleExact(alarmManager)) {
                    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
                } else {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
                }
            } catch (e: Exception) {
                Log.w(TAG, "Pre-reminder for ${payload.id} not scheduled: ${e.message}")
            }
        }
    }

    private fun cancelPreReminders(context: Context, alarmManager: AlarmManager, id: String) {
        for (slot in 0 until MAX_PRE_REMINDERS) {
            alarmManager.cancel(preReminderIntent(context, id, slot, null, 0))
        }
    }

    // --- Vendor power-off alarm ---

    /** Uses its own request code: sharing the ring intent would replace the setAlarmClock entry. */
    private fun powerOffIntent(context: Context, id: String, payload: NativeAlarmPayload?) =
        broadcast(context, "$id#rtc", AlarmReceiver.ACTION_TRIGGER_ALARM, payload)

    private fun schedulePowerOffRtc(
        context: Context,
        alarmManager: AlarmManager,
        payload: NativeAlarmPayload
    ) {
        sendPowerOffBroadcast(context, "SET_ALARM", payload.triggerAtMillis)
        try {
            alarmManager.setExactAndAllowWhileIdle(
                RTC_POWEROFF_WAKEUP,
                payload.triggerAtMillis,
                powerOffIntent(context, payload.id, payload)
            )
        } catch (_: Exception) {
            // Stock Android rejects this vendor-only alarm type.
        }
    }

    private fun sendPowerOffBroadcast(context: Context, action: String, timeMs: Long) {
        try {
            context.sendBroadcast(Intent("org.codeaurora.poweroffalarm.action.$action").apply {
                setPackage("com.qualcomm.qti.poweroffalarm")
                putExtra("time", timeMs)
            })
        } catch (_: Exception) {
        }
    }

    // --- Payload in intents ---

    fun Intent.putPayload(payload: NativeAlarmPayload) {
        putExtra(AlarmReceiver.EXTRA_ID, payload.id)
        putExtra(AlarmReceiver.EXTRA_PAYLOAD, payload.toJson().toString())
    }

    fun payloadFromIntent(intent: Intent?): NativeAlarmPayload? {
        val raw = intent?.getStringExtra(AlarmReceiver.EXTRA_PAYLOAD) ?: return null
        return try {
            NativeAlarmPayload.fromJson(JSONObject(raw)).takeIf { it.id.isNotEmpty() }
        } catch (_: Exception) {
            null
        }
    }
}
