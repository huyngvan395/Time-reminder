package com.chronoglass.app.chronoglass

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.os.Build
import android.os.UserManager
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

/** The parts of a `reminders` row the native side needs. */
data class DbReminder(
    val id: String,
    val title: String,
    val notes: String,
    val categoryId: String,
    val scheduledAtMs: Long,
    val snoozedUntilMs: Long?,
    val isActive: Boolean,
    val isCompleted: Boolean,
    val snoozeMinutes: Int,
    val maxSnoozeCount: Int,
    val snoozeCount: Int,
    val challenge: String,
    val preReminders: List<Int>,
    val checklistJson: String?,
    val rule: RecurrenceRule
) {
    val triggerAtMs: Long get() = snoozedUntilMs ?: scheduledAtMs
    val isPending: Boolean get() = isActive && !isCompleted
    val canSnooze: Boolean get() = snoozeCount < maxSnoozeCount
}

sealed interface DbLookup {
    /** No database yet, or the device has not been unlocked since boot. */
    data object Unavailable : DbLookup
    data object Missing : DbLookup
    data class Found(val reminder: DbReminder) : DbLookup
}

/**
 * Applies alarm answers straight to Flutter's chronoglass.db, so they count even when the app is
 * closed. Mirrors `reminder_transitions.dart`. Answers given before the first unlock after a reboot
 * are queued and applied once the database can be opened.
 */
object ReminderDbSync {
    private const val TAG = "ChronoGlassDb"
    const val TEST_ALARM_ID = "chronoglass_test_5s_alarm"

    const val ANSWER_COMPLETE = "complete"
    const val ANSWER_SNOOZE = "snooze"
    const val ANSWER_MISS = "miss"

    // Index of Dart's HistoryActionStatus
    private const val STATUS_COMPLETED = 0
    private const val STATUS_SNOOZED = 1
    private const val STATUS_MISSED = 2

    private val challengeNames = listOf("slide", "hold3Sec", "quickMath")

    fun isUserUnlocked(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return true
        val um = context.getSystemService(Context.USER_SERVICE) as UserManager
        return um.isUserUnlocked
    }

    private fun <T> withDb(context: Context, block: (SQLiteDatabase) -> T): T? {
        if (!isUserUnlocked(context)) return null
        return try {
            val file = context.getDatabasePath("chronoglass.db")
            if (!file.exists()) return null
            SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE).use(block)
        } catch (e: Exception) {
            Log.w(TAG, "Database access failed: ${e.message}")
            null
        }
    }

    fun find(context: Context, id: String): DbLookup =
        withDb(context) { db -> query(db, id)?.let { DbLookup.Found(it) } ?: DbLookup.Missing }
            ?: DbLookup.Unavailable

    fun pendingReminders(context: Context): List<DbReminder>? = withDb(context) { db ->
        db.rawQuery("SELECT * FROM reminders WHERE is_active = 1 AND is_completed = 0", null).use { c ->
            buildList { while (c.moveToNext()) add(read(c)) }
        }
    }

    /**
     * Records an answer and returns when the reminder rings next, or null if it is finished.
     * [atMs] is when the user answered; for a snooze, [snoozeUntilMs] is the new ring time.
     */
    fun answer(
        context: Context,
        id: String,
        answer: String,
        atMs: Long = System.currentTimeMillis(),
        snoozeUntilMs: Long = 0L
    ): Long? {
        if (id == TEST_ALARM_ID) return snoozeUntilMs.takeIf { answer == ANSWER_SNOOZE }
        if (!isUserUnlocked(context)) {
            AlarmStorageHelper.queueAnswer(context, JSONObject().apply {
                put("id", id)
                put("answer", answer)
                put("atMs", atMs)
                put("snoozeUntilMs", snoozeUntilMs)
            })
            return snoozeUntilMs.takeIf { answer == ANSWER_SNOOZE }
        }
        return withDb(context) { db -> applyAnswer(db, id, answer, atMs, snoozeUntilMs) }
    }

    fun flushQueuedAnswers(context: Context) {
        if (!isUserUnlocked(context)) return
        for (item in AlarmStorageHelper.takeQueuedAnswers(context)) {
            answer(
                context,
                item.optString("id"),
                item.optString("answer"),
                item.optLong("atMs"),
                item.optLong("snoozeUntilMs")
            )
        }
    }

    private fun applyAnswer(
        db: SQLiteDatabase,
        id: String,
        answer: String,
        atMs: Long,
        snoozeUntilMs: Long
    ): Long? {
        db.beginTransaction()
        try {
            val r = query(db, id) ?: return null
            // Already answered elsewhere: answering again would skip an occurrence.
            if (!r.isPending || r.triggerAtMs > atMs + EARLY_TOLERANCE_MS) {
                return r.triggerAtMs.takeIf { r.isPending }
            }
            val now = System.currentTimeMillis()
            val values = ContentValues().apply { put("updated_at_ms", now) }
            val next: Long?
            if (answer == ANSWER_SNOOZE) {
                next = snoozeUntilMs
                // The column is missing until Flutter has migrated a pre-v2 database.
                val column = if (hasSnoozeColumn(db)) "snoozed_until_ms" else "scheduled_at_ms"
                values.put(column, snoozeUntilMs)
                values.put("current_snooze_count", r.snoozeCount + 1)
            } else {
                next = RecurrenceEngine.next(r.rule, r.scheduledAtMs, maxOf(now, r.scheduledAtMs))
                values.put("current_snooze_count", 0)
                if (hasSnoozeColumn(db)) values.putNull("snoozed_until_ms")
                if (next != null) {
                    values.put("scheduled_at_ms", next)
                    values.put("checklist_json", resetChecklist(r.checklistJson))
                } else {
                    values.put("is_active", 0)
                    if (answer == ANSWER_COMPLETE) values.put("is_completed", 1)
                }
            }
            db.update("reminders", values, "id = ?", arrayOf(id))

            db.insert("history_logs", null, ContentValues().apply {
                put("id", UUID.randomUUID().toString())
                put("reminder_id", r.id)
                put("reminder_title", r.title)
                put("category_id", r.categoryId)
                put(
                    "status",
                    when (answer) {
                        ANSWER_SNOOZE -> STATUS_SNOOZED
                        ANSWER_MISS -> STATUS_MISSED
                        else -> STATUS_COMPLETED
                    }
                )
                put("scheduled_at_ms", r.scheduledAtMs)
                put("action_at_ms", atMs)
                if (answer == ANSWER_SNOOZE) {
                    put("note", "+${Math.round((snoozeUntilMs - atMs) / 60_000.0)}m")
                }
            })
            db.setTransactionSuccessful()
            return next
        } finally {
            db.endTransaction()
        }
    }

    private fun hasSnoozeColumn(db: SQLiteDatabase): Boolean =
        db.rawQuery("SELECT * FROM reminders LIMIT 0", null)
            .use { it.getColumnIndex("snoozed_until_ms") >= 0 }

    private fun resetChecklist(json: String?): String {
        val items = try {
            JSONArray(json ?: "[]")
        } catch (_: Exception) {
            return "[]"
        }
        for (i in 0 until items.length()) items.optJSONObject(i)?.put("isDone", false)
        return items.toString()
    }

    private fun query(db: SQLiteDatabase, id: String): DbReminder? =
        db.rawQuery("SELECT * FROM reminders WHERE id = ? LIMIT 1", arrayOf(id))
            .use { if (it.moveToFirst()) read(it) else null }

    private fun read(c: Cursor): DbReminder {
        fun index(name: String) = c.getColumnIndex(name).takeIf { it >= 0 && !c.isNull(it) }
        fun text(name: String) = index(name)?.let(c::getString)
        fun int(name: String) = index(name)?.let(c::getInt)
        fun long(name: String) = index(name)?.let(c::getLong)
        fun ints(name: String): List<Int> = try {
            val array = JSONArray(text(name) ?: "[]")
            List(array.length()) { array.getInt(it) }
        } catch (_: Exception) {
            emptyList()
        }

        return DbReminder(
            id = text("id") ?: "",
            title = text("title") ?: "ChronoGlass",
            notes = text("notes") ?: "",
            categoryId = text("category_id") ?: "personal",
            scheduledAtMs = long("scheduled_at_ms") ?: 0L,
            snoozedUntilMs = long("snoozed_until_ms"),
            isActive = int("is_active") == 1,
            isCompleted = int("is_completed") == 1,
            snoozeMinutes = int("snooze_interval_minutes")?.takeIf { it > 0 } ?: 10,
            maxSnoozeCount = int("max_snooze_count") ?: 3,
            snoozeCount = int("current_snooze_count") ?: 0,
            challenge = challengeNames.getOrElse(int("dismiss_challenge") ?: 0) { "slide" },
            preReminders = ints("pre_reminders_json"),
            checklistJson = text("checklist_json"),
            rule = RecurrenceRule(
                type = int("recurrence_type") ?: RecurrenceType.ONCE,
                weeklyDays = ints("weekly_days_json"),
                monthlyDay = int("monthly_day"),
                monthlyLastDay = int("monthly_last_day") == 1,
                intervalValue = int("custom_interval_value") ?: 1,
                intervalInHours = int("custom_interval_unit") == 1
            )
        )
    }

    /** Some devices deliver alarms slightly early; treat this much as on time. */
    const val EARLY_TOLERANCE_MS = 10_000L
}
