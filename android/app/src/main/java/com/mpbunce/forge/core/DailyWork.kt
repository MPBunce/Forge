package com.mpbunce.forge.core

import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

/** Bodyweight work done every day, outside the lifting cycle. */
enum class DailyWorkMethod(val title: String) {
    /** Hit a total number of reps, spread across the day. */
    TotalReps("Total reps"),
    /** Climb 1, 2, 3 ... up to a peak rung. */
    Ladder("Ladder"),
    /** A fixed number of sets of a fixed number of reps. */
    Sets("Sets");

    /**
     * The reps to show after switching from [old] to this method, keeping roughly the same day's total:
     * 50 total reps becomes 5 × 10 as sets, or a ladder to 10 (55 reps).
     */
    fun repsKeepingTotalOf(old: DailyWorkMethod, reps: Int, setCount: Int): Int {
        val total = when (old) {
            TotalReps -> reps
            Ladder -> reps * (reps + 1) / 2
            Sets -> reps * setCount
        }
        return when (this) {
            TotalReps -> maxOf(1, total)
            Sets -> maxOf(1, Math.round(total.toDouble() / maxOf(1, setCount)).toInt())
            Ladder -> maxOf(1, Math.round((Math.sqrt(8.0 * total + 1) - 1) / 2).toInt())
        }
    }

    companion object { fun from(raw: String?) = values().firstOrNull { it.name == raw } ?: TotalReps }
}

@Entity(tableName = "daily_work_item")
class DailyWorkItem {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var name: String = ""
    var methodRaw: String = DailyWorkMethod.TotalReps.name
    /** Total reps for TotalReps, the peak rung for Ladder, reps per set for Sets. */
    var reps: Int = 50
    /** Only used by Sets. */
    var setCount: Int = 5
    var sortOrder: Int = 0
    var createdAt: Long = 0

    var method: DailyWorkMethod
        get() = DailyWorkMethod.from(methodRaw)
        set(v) { methodRaw = v.name }

    /** Reps needed to call the day done. */
    val dailyTarget: Int
        get() = when (method) {
            DailyWorkMethod.TotalReps -> reps
            DailyWorkMethod.Ladder -> reps * (reps + 1) / 2
            DailyWorkMethod.Sets -> reps * setCount
        }

    val prescription: String
        get() = when (method) {
            DailyWorkMethod.TotalReps -> "$reps reps across the day"
            DailyWorkMethod.Ladder -> "Ladder 1 to $reps ($dailyTarget reps)"
            DailyWorkMethod.Sets -> "$setCount × $reps"
        }

    /** Reps added by the quick-log button: one set, or a chunk of the daily total. */
    val quickAddAmount: Int
        get() = when (method) {
            DailyWorkMethod.TotalReps -> maxOf(1, minOf(10, reps / 5))
            else -> reps
        }

    companion object {
        class Preset(val name: String, val method: DailyWorkMethod, val reps: Int)

        val presets = listOf(
            Preset("Chin-ups/Pull-ups", DailyWorkMethod.TotalReps, 25),
            Preset("Chin-up Negatives", DailyWorkMethod.TotalReps, 10),
            Preset("Push-ups", DailyWorkMethod.TotalReps, 50),
            Preset("Dips", DailyWorkMethod.TotalReps, 30),
            Preset("Bodyweight Squats", DailyWorkMethod.TotalReps, 50),
            Preset("Sit-ups", DailyWorkMethod.TotalReps, 50),
        )
    }
}

/** Reps logged for one daily-work item on one calendar day ([day] is an epoch day). */
@Entity(tableName = "daily_work_entry", indices = [Index(value = ["itemId", "day"], unique = true)])
class DailyWorkEntry {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var itemId: Long = 0
    var day: Long = 0
    var reps: Int = 0
}
