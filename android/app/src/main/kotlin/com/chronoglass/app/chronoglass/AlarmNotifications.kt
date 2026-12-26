package com.chronoglass.app.chronoglass

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Quiet notifications around an alarm: heads-up beforehand, and a note when one was missed. */
object AlarmNotifications {
    private const val CHANNEL_PRE_REMINDER = "chronoglass_pre_reminder_channel"
    private const val CHANNEL_MISSED = "chronoglass_missed_channel"

    fun showPreReminder(context: Context, payload: NativeAlarmPayload, minutes: Int) {
        val vi = payload.isVi
        post(
            context,
            channelId = CHANNEL_PRE_REMINDER,
            channelName = if (vi) "Nhắc trước" else "Early reminders",
            tag = "pre",
            id = payload.id,
            title = payload.title,
            text = if (vi) "Bắt đầu sau ${duration(minutes, true)}, lúc ${clock(payload)}"
            else "Starts in ${duration(minutes, false)}, at ${clock(payload)}"
        )
    }

    fun showMissed(context: Context, payload: NativeAlarmPayload) {
        val vi = payload.isVi
        post(
            context,
            channelId = CHANNEL_MISSED,
            channelName = if (vi) "Nhắc nhở bị lỡ" else "Missed reminders",
            tag = "missed",
            id = payload.id,
            title = if (vi) "Bạn đã lỡ: ${payload.title}" else "Missed: ${payload.title}",
            text = if (vi) "Đã reo lúc ${clock(payload)}. Chạm để xem."
            else "Was due at ${clock(payload)}. Tap to view."
        )
    }

    private fun clock(payload: NativeAlarmPayload): String =
        SimpleDateFormat("HH:mm", Locale.US).format(Date(payload.triggerAtMillis))

    private fun duration(minutes: Int, vi: Boolean): String = when {
        minutes % 1440 == 0 -> "${minutes / 1440} " + if (vi) "ngày" else "d"
        minutes % 60 == 0 -> "${minutes / 60} " + if (vi) "giờ" else "h"
        else -> "$minutes " + if (vi) "phút" else "min"
    }

    private fun post(
        context: Context,
        channelId: String,
        channelName: String,
        tag: String,
        id: String,
        title: String,
        text: String
    ) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(channelId, channelName, NotificationManager.IMPORTANCE_HIGH)
            )
        }
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java).addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            ),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        nm.notify(
            tag,
            NativeAlarmScheduler.requestCodeFor(id),
            NotificationCompat.Builder(context, channelId)
                .setSmallIcon(R.drawable.ic_stat_alarm)
                .setContentTitle(title)
                .setContentText(text)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setAutoCancel(true)
                .setContentIntent(open)
                .build()
        )
    }
}
