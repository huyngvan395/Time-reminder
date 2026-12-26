package com.chronoglass.app.chronoglass

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.time.LocalDateTime
import java.time.ZoneId

/** Runs the cases shared with Dart's recurrence_calculator_test.dart. */
class RecurrenceEngineTest {
    private fun ms(text: String, zone: ZoneId) =
        LocalDateTime.parse(text).atZone(zone).toInstant().toEpochMilli()

    @Test
    fun sharedCases() {
        val types = listOf("once", "weekly", "monthly", "yearly", "custom")
        val cases = File("../../test/fixtures/recurrence_cases.txt").readLines()
            .filter { it.isNotBlank() && !it.startsWith("#") }
            .map { line -> line.split("|").map { it.trim() } }
        assertTrue(cases.isNotEmpty())

        val zone = ZoneId.of("Asia/Ho_Chi_Minh")
        for (c in cases) {
            val rule = RecurrenceRule(
                type = types.indexOf(c[1]),
                weeklyDays = c[2].split(",").filter { it.isNotEmpty() }.map { it.toInt() },
                monthlyDay = c[3].toIntOrNull(),
                monthlyLastDay = c[4] == "yes",
                intervalValue = c[5].toInt(),
                intervalInHours = c[6] == "hours"
            )
            val expected = if (c[9] == "none") null else ms(c[9], zone)
            assertEquals(c[0], expected, RecurrenceEngine.next(rule, ms(c[7], zone), ms(c[8], zone), zone))
        }
    }

    @Test
    fun keepsTimeOfDayAcrossDaylightSaving() {
        val zone = ZoneId.of("America/New_York")
        val daily = RecurrenceRule(RecurrenceType.CUSTOM_INTERVAL, intervalValue = 1)
        assertEquals(
            ms("2026-03-08T09:00", zone),
            RecurrenceEngine.next(daily, ms("2026-03-07T09:00", zone), ms("2026-03-07T09:00", zone), zone)
        )
    }
}
