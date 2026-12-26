package com.chronoglass.app.chronoglass

import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import com.chronoglass.app.chronoglass.NativeAlarmScheduler.putPayload
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * In-process singleton that IMMEDIATELY executes when AlarmReceiver fires:
 * 1. Acquires CPU & Screen WakeLocks so the device wakes from Deep Doze / Lockscreen
 * 2. Posts the alarm notification; it pops up only when neither the pill nor the alarm page is shown
 * 3. Plays looping USAGE_ALARM ringtone via MediaPlayer (with volume ramp & silent-mode bypass) + Vibrator
 * 4. Smart UX Routing:
 *    - Screen OFF or LOCKED -> Wakes screen & launches FullScreenAlarmScreen over the lockscreen
 *    - Screen ON & UNLOCKED (user on Home Screen or in another app) -> Displays the sleek floating dark
 *      pill popup banner (AlarmOverlayManager, or the same pill as a heads-up notification) with Snooze & Stop!
 */
object AlarmRingerController {
    private const val TAG = "ChronoGlassRinger"
    const val CHANNEL_ID = "chronoglass_alarm_pill_v4"
    const val NOTIFICATION_ID = 994411

    const val DEFAULT_RINGTONE = "assets/sounds/morning_marimba.wav"

    /** Same as `AppConstants.autoSilenceAfter` in Dart. */
    private const val AUTO_SILENCE_MS = 10 * 60_000L

    /** The alarm ringing right now. */
    @Volatile
    var current: NativeAlarmPayload? = null
        private set

    val isRinging: Boolean get() = current != null

    private var currentNotification: Notification? = null

    private var appContext: Context? = null

    /** Alarm volume to put back afterwards if it had to be raised from zero. */
    private var volumeToRestore: Int? = null

    private val autoSilenceRunnable = Runnable {
        val context = appContext ?: return@Runnable
        val payload = current ?: return@Runnable
        Log.i(TAG, "No answer, silencing ${payload.id}")
        stopRinging(context)
        AlarmActionReceiver.handleMissed(context, payload)
    }

    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var cpuWakeLock: PowerManager.WakeLock? = null
    private var screenWakeLock: PowerManager.WakeLock? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var currentVolume = 0.40f

    private val volumeRampRunnable = object : Runnable {
        override fun run() {
            if (!isRinging || mediaPlayer == null) return
            currentVolume = (currentVolume + 0.10f).coerceAtMost(1.0f)
            try {
                mediaPlayer?.setVolume(currentVolume, currentVolume)
            } catch (_: Exception) {
            }
            if (currentVolume < 1.0f) {
                mainHandler.postDelayed(this, 700L)
            }
        }
    }

    @Synchronized
    fun startRinging(context: Context, payload: NativeAlarmPayload): Notification {
        val appCtx = context.applicationContext
        appContext = appCtx
        val previous = current
        if (previous?.id == payload.id) {
            // AlarmReceiver starts the ringing, then the service asks for the notification.
            currentNotification?.let { return it }
        }
        Log.i(TAG, "startRinging id=${payload.id}, title=${payload.title}")

        val pm = appCtx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val km = appCtx.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        val isScreenOffOrLocked = !pm.isInteractive || km.isKeyguardLocked

        acquireWakeLocks(appCtx)
        AlarmStorageHelper.saveRingingAlarm(appCtx, payload)
        AlarmStorageHelper.removeAlarm(appCtx, payload.id)

        // Cancel any stray notification for this ID
        try {
            val nm = appCtx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NativeAlarmScheduler.requestCodeFor(payload.id))
        } catch (_: Exception) {
        }

        ensureNotificationChannel(appCtx)
        val inApp = !isScreenOffOrLocked && MainActivity.isForeground
        val showPill = !isScreenOffOrLocked && !inApp && AlarmOverlayManager.canDrawOverlays(appCtx)
        // With the pill or the alarm page on screen, a heads-up popup would only cover it.
        val notification =
            buildPopupAlarmNotification(appCtx, payload, headsUp = !inApp && !showPill)
        currentNotification = notification
        postNotification(appCtx, notification)

        current = payload
        if (previous?.id != payload.id) {
            startNativeAudio(appCtx, payload)
            startNativeVibration(appCtx)
            mainHandler.removeCallbacks(autoSilenceRunnable)
            mainHandler.postDelayed(autoSilenceRunnable, AUTO_SILENCE_MS)
            // A second alarm takes over; the first one went unanswered.
            if (previous != null) AlarmActionReceiver.handleMissed(appCtx, previous)
        }

        if (isScreenOffOrLocked) {
            // Screen is OFF or LOCKED: launch FullScreenAlarmScreen right over the lockscreen!
            if (ReminderDbSync.isUserUnlocked(appCtx)) launchFullScreenActivity(appCtx, payload)
            MainActivity.deliverAlarmToFlutter(payload)
        } else if (inApp) {
            // User is currently inside ChronoGlass: show FullScreenAlarmScreen directly!
            MainActivity.deliverAlarmToFlutter(payload)
        } else if (showPill) {
            // User is on Home Screen or using another app:
            // Show the sleek floating dark pill popup banner at the top of the screen (with Snooze & Stop)!
            AlarmOverlayManager.show(appCtx, payload) {
                if (current?.id == payload.id) {
                    postNotification(
                        appCtx,
                        buildPopupAlarmNotification(appCtx, payload, headsUp = true)
                    )
                }
            }
        }

        return notification
    }

    /** The alarm page is on screen: take away the pill or popup that would cover it. */
    @Synchronized
    fun onAlarmPageShown(context: Context) {
        val payload = current ?: return
        val appCtx = context.applicationContext
        AlarmOverlayManager.dismiss(appCtx)
        val quiet = buildPopupAlarmNotification(appCtx, payload, headsUp = false)
        currentNotification = quiet
        postNotification(appCtx, quiet)
    }

    private fun postNotification(context: Context, notification: Notification) {
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIFICATION_ID, notification)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to post popup notification: ${e.message}", e)
        }
    }

    fun ensureNotificationChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL_ID) != null) return

            val channel = NotificationChannel(
                CHANNEL_ID,
                "Báo thức nổi ChronoGlass",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Hiển thị popup báo thức nổi và đánh thức màn hình khóa"
                // Sound handled by MediaPlayer (USAGE_ALARM) so it plays the exact selected ringtone
                // without conflicting with channel sound
                setSound(null, null)
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 600, 400, 800, 500)
                enableLights(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setBypassDnd(true)
            }
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildPopupAlarmNotification(
        context: Context,
        payload: NativeAlarmPayload,
        headsUp: Boolean
    ): Notification {
        val reqCode = NativeAlarmScheduler.requestCodeFor(payload.id)

        val fullScreenIntent = Intent(context, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            putPayload(payload)
        }

        val fullScreenPendingIntent = PendingIntent.getActivity(
            context,
            reqCode,
            fullScreenIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val dismissIntent = Intent(context, AlarmActionReceiver::class.java).apply {
            action = AlarmActionReceiver.ACTION_DISMISS
            putPayload(payload)
        }
        val dismissPending = PendingIntent.getBroadcast(
            context,
            reqCode xor 0x1111,
            dismissIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozeIntent = Intent(context, AlarmActionReceiver::class.java).apply {
            action = AlarmActionReceiver.ACTION_SNOOZE
            putPayload(payload)
        }
        val snoozePending = PendingIntent.getBroadcast(
            context,
            reqCode xor 0x2222,
            snoozeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val timeStr = SimpleDateFormat("HH:mm", Locale.getDefault())
            .format(Date(System.currentTimeMillis()))
        val displayTitle = payload.title.trim().ifEmpty { "Nhắc nhở" }

        // Custom dark pill RemoteViews showing the reminder title clearly without extra prefix
        fun alarmViews(layout: Int) = RemoteViews(context.packageName, layout).apply {
            setTextViewText(R.id.alarm_pill_time, timeStr)
            setTextViewText(R.id.alarm_pill_subtitle, displayTitle)
            setOnClickPendingIntent(R.id.alarm_pill_root, fullScreenPendingIntent)
            setOnClickPendingIntent(R.id.alarm_pill_snooze, snoozePending)
            setOnClickPendingIntent(
                R.id.alarm_pill_stop,
                if (payload.canStopDirectly) dismissPending else fullScreenPendingIntent
            )
            setViewVisibility(
                R.id.alarm_pill_snooze,
                if (payload.canSnooze) View.VISIBLE else View.GONE
            )
        }

        val bodyText = if (payload.body.isNotBlank()) payload.body else displayTitle

        return NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_alarm)
            .setContentTitle(displayTitle)
            .setContentText(bodyText)
            .setCustomContentView(alarmViews(R.layout.notification_alarm_compact))
            .setCustomHeadsUpContentView(alarmViews(R.layout.overlay_alarm_pill))
            .setCustomBigContentView(alarmViews(R.layout.overlay_alarm_pill))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(fullScreenPendingIntent)
            .apply {
                // Flutter's storage is locked until the first unlock after a reboot; until then
                // the alarm is answered from this notification.
                if (!headsUp) {
                    setSilent(true)
                } else if (ReminderDbSync.isUserUnlocked(context)) {
                    setFullScreenIntent(fullScreenPendingIntent, true)
                }
            }
            .build()
    }

    private fun acquireWakeLocks(context: Context) {
        try {
            val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            if (cpuWakeLock?.isHeld != true) {
                cpuWakeLock = pm.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "ChronoGlass:RingerCpuWakeLock"
                ).apply {
                    setReferenceCounted(false)
                    acquire(AUTO_SILENCE_MS + 60_000L)
                }
            }
            if (screenWakeLock?.isHeld != true) {
                @Suppress("DEPRECATION")
                screenWakeLock = pm.newWakeLock(
                    PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
                        PowerManager.ACQUIRE_CAUSES_WAKEUP or
                        PowerManager.ON_AFTER_RELEASE,
                    "ChronoGlass:RingerScreenWakeLock"
                ).apply {
                    setReferenceCounted(false)
                    acquire(45_000L)
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "WakeLock acquire warning: ${e.message}")
        }
    }

    private fun startNativeAudio(context: Context, payload: NativeAlarmPayload) {
        stopNativeAudio()

        // Ensure STREAM_ALARM volume is audible even if alarm volume was turned to 0
        try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val maxVol = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            val curVol = am.getStreamVolume(AudioManager.STREAM_ALARM)
            if (curVol == 0 && maxVol > 0) {
                volumeToRestore = curVol
                am.setStreamVolume(AudioManager.STREAM_ALARM, (maxVol * 0.7).toInt().coerceAtLeast(1), 0)
            }
        } catch (_: Exception) {
        }

        val player = MediaPlayer()
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        player.setAudioAttributes(attrs)

        var configured = false
        try {
            if (payload.isAsset) {
                val normalized = if (payload.ringtonePath.startsWith("assets/")) {
                    "flutter_assets/${payload.ringtonePath}"
                } else {
                    "flutter_assets/assets/${payload.ringtonePath}"
                }
                context.assets.openFd(normalized).use { afd ->
                    player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                    configured = true
                }
            } else if (payload.ringtonePath.isNotEmpty() && File(payload.ringtonePath).exists()) {
                player.setDataSource(payload.ringtonePath)
                configured = true
            }
        } catch (e: Exception) {
            Log.w(TAG, "Primary asset/file ringtone warning: ${e.message}")
        }

        if (!configured) {
            try {
                context.assets.openFd("flutter_assets/assets/sounds/morning_marimba.wav").use { afd ->
                    player.reset()
                    player.setAudioAttributes(attrs)
                    player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                    configured = true
                }
            } catch (_: Exception) {
            }
        }

        if (!configured) {
            try {
                val rawUri = Uri.parse("android.resource://${context.packageName}/raw/aurora_chime")
                player.reset()
                player.setAudioAttributes(attrs)
                player.setDataSource(context, rawUri)
                configured = true
            } catch (_: Exception) {
            }
        }

        if (!configured) {
            try {
                val defaultUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                    ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                if (defaultUri != null) {
                    player.reset()
                    player.setAudioAttributes(attrs)
                    player.setDataSource(context, defaultUri)
                    configured = true
                }
            } catch (e: Exception) {
                Log.e(TAG, "System default alarm ringtone fallback failed: ${e.message}")
            }
        }

        if (configured) {
            try {
                player.isLooping = true
                currentVolume = 0.40f
                player.setVolume(currentVolume, currentVolume)
                player.prepare()
                player.start()
                mediaPlayer = player
                mainHandler.postDelayed(volumeRampRunnable, 700L)
                Log.i(TAG, "MediaPlayer started looping USAGE_ALARM audio")
            } catch (e: Exception) {
                Log.e(TAG, "MediaPlayer start failed: ${e.message}")
            }
        }
    }

    private fun restoreAlarmVolume(context: Context) {
        val volume = volumeToRestore ?: return
        volumeToRestore = null
        try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            am.setStreamVolume(AudioManager.STREAM_ALARM, volume, 0)
        } catch (_: Exception) {
        }
    }

    private fun stopNativeAudio() {
        mainHandler.removeCallbacks(volumeRampRunnable)
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null
    }

    private fun startNativeVibration(context: Context) {
        stopNativeVibration()
        try {
            val vib = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            if (!vib.hasVibrator()) return
            val pattern = longArrayOf(0, 600, 400, 800, 500)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val attrs = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .build()
                @Suppress("DEPRECATION")
                vib.vibrate(VibrationEffect.createWaveform(pattern, 0), attrs)
            } else {
                @Suppress("DEPRECATION")
                vib.vibrate(pattern, 0)
            }
            vibrator = vib
        } catch (e: Exception) {
            Log.w(TAG, "Vibration warning: ${e.message}")
        }
    }

    private fun stopNativeVibration() {
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }
        vibrator = null
    }

    private fun launchFullScreenActivity(context: Context, payload: NativeAlarmPayload) {
        try {
            val activityIntent = Intent(context, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                )
                putPayload(payload)
            }
            context.startActivity(activityIntent)
        } catch (e: Exception) {
            Log.w(TAG, "Direct startActivity deferred to FullScreenIntent: ${e.message}")
        }
    }

    @Synchronized
    fun stopRinging(context: Context) {
        val appCtx = context.applicationContext
        current = null
        currentNotification = null
        mainHandler.removeCallbacks(autoSilenceRunnable)
        stopNativeAudio()
        restoreAlarmVolume(appCtx)
        stopNativeVibration()
        AlarmOverlayManager.dismiss(appCtx)
        AlarmStorageHelper.clearRingingAlarm(appCtx)

        try {
            if (cpuWakeLock?.isHeld == true) cpuWakeLock?.release()
        } catch (_: Exception) {
        }
        try {
            if (screenWakeLock?.isHeld == true) screenWakeLock?.release()
        } catch (_: Exception) {
        }

        try {
            val nm = appCtx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIFICATION_ID)
        } catch (_: Exception) {
        }

        try {
            appCtx.stopService(Intent(appCtx, AlarmForegroundService::class.java))
        } catch (_: Exception) {
        }
    }
}
