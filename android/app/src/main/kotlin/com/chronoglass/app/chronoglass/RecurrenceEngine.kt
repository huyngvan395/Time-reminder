package com.chronoglass.app.chronoglass

import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.temporal.ChronoUnit

/** Values match the index of Dart's `RecurrenceType`. */
object RecurrenceType {
    const val ONCE = 0
    const val WEEKLY = 1
    const val MONTHLY = 2
    const val YEARLY = 3
    const val CUSTOM_INTERVAL = 4
}

data class RecurrenceRule(
    val type: Int,
    /** 1 = Monday .. 7 = Sunday */
    val weeklyDays: List<Int> = emptyList(),
    val monthlyDay: Int? = null,
    val monthlyLastDay: Boolean = false,
    val intervalValue: Int = 1,
    val intervalInHours: Boolean = false
)

/**
 * Kotlin port of `recurrence_calculator.dart`, used when an alarm is answered while Flutter is not
 * running. Both are checked against test/fixtures/recurrence_cases.txt; change them together.
 */
object RecurrenceEngine {
    /** Next occurrence strictly after [afterMs], or null for one-time reminders. */
    fun next(
        rule: RecurrenceRule,
        baseMs: Long,
        afterMs: Long,
        zone: ZoneId = ZoneId.systemDefault()
    ): Long? {
        val base = Instant.ofEpochMilli(baseMs).atZone(zone)
        val refDate = Instant.ofEpochMilli(afterMs).atZone(zone).toLocalDate()
        val time = LocalTime.of(base.hour, base.minute)
        fun at(date: LocalDate): Long = date.atTime(time).atZone(zone).toInstant().toEpochMilli()

        return when (rule.type) {
            RecurrenceType.WEEKLY -> {
                val days = rule.weeklyDays.ifEmpty { listOf(base.dayOfWeek.value) }
                (0L..7L).map { refDate.plusDays(it) }
                    .filter { days.contains(DayOfWeek.from(it).value) }
                    .map(::at)
                    .firstOrNull { it > afterMs }
            }

            RecurrenceType.MONTHLY -> (0L..12L).map { offset ->
                val month = refDate.withDayOfMonth(1).plusMonths(offset)
                val max = month.lengthOfMonth()
                val day = if (rule.monthlyLastDay) max
                else (rule.monthlyDay ?: base.dayOfMonth).coerceIn(1, max)
                at(month.withDayOfMonth(day))
            }.firstOrNull { it > afterMs }

            RecurrenceType.YEARLY -> (0..2).map { offset ->
                val month = LocalDate.of(refDate.year + offset, base.monthValue, 1)
                val day = (rule.monthlyDay ?: base.dayOfMonth).coerceIn(1, month.lengthOfMonth())
                at(month.withDayOfMonth(day))
            }.firstOrNull { it > afterMs }

            RecurrenceType.CUSTOM_INTERVAL -> {
                val value = rule.intervalValue.coerceIn(1, 3650).toLong()
                if (baseMs > afterMs) {
                    baseMs
                } else if (rule.intervalInHours) {
                    val step = value * 3_600_000L
                    baseMs + ((afterMs - baseMs) / step + 1) * step
                } else {
                    val baseDate = base.toLocalDate()
                    val jumps = ChronoUnit.DAYS.between(baseDate, refDate) / value
                    val candidate = at(baseDate.plusDays(jumps * value))
                    if (candidate > afterMs) candidate
                    else at(baseDate.plusDays((jumps + 1) * value))
                }
            }

            else -> null
        }
    }
}
