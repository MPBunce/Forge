package com.mpbunce.forge.core

/**
 * Where today's step count stands. Android's step counter only reports a running total since the phone
 * booted, so a day's steps are the total now minus the total when the day began ([baseline]).
 */
data class StepState(val day: Long = -1, val baseline: Long = 0, val lastReading: Long = -1, val today: Int = 0)

object StepTracker {
    /** Folds one reading of the counter into the state. [day] is today's epoch day. */
    fun update(prev: StepState, reading: Long, day: Long): StepState {
        if (prev.day < 0) return StepState(day, reading, reading, 0)
        if (day != prev.day) {
            // A new day. If the last look was yesterday, the steps since then count toward today;
            // after a longer gap or a reboot there's no way to know, so start from zero.
            val carry = day - prev.day == 1L && reading >= prev.lastReading
            val base = if (carry) prev.lastReading else reading
            return StepState(day, base, reading, (reading - base).toInt())
        }
        if (reading < prev.lastReading) {
            // The phone restarted and the counter began again from zero: keep what was counted before.
            val base = -prev.today.toLong()
            return StepState(day, base, reading, (reading - base).toInt())
        }
        return prev.copy(lastReading = reading, today = (reading - prev.baseline).toInt())
    }
}

/** Daily step totals kept for the week chart, stored as `day:steps;day:steps`. */
object StepHistory {
    fun decode(text: String?): Map<Long, Int> =
        (text ?: "").split(";").mapNotNull { part ->
            val p = part.split(":")
            val d = p.getOrNull(0)?.toLongOrNull(); val s = p.getOrNull(1)?.toIntOrNull()
            if (d != null && s != null) d to s else null
        }.toMap()

    /** Keeps the last 30 days so the stored text stays small. */
    fun encode(map: Map<Long, Int>, today: Long): String =
        map.filterKeys { it > today - 30 }.entries.sortedBy { it.key }.joinToString(";") { "${it.key}:${it.value}" }

    /** Seven values, oldest first, ending with [today]; days with no reading count as zero. */
    fun week(map: Map<Long, Int>, today: Long): List<Int> = (today - 6..today).map { map[it] ?: 0 }
}
