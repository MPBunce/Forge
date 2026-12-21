package com.mpbunce.forge.core

import androidx.room.Entity
import androidx.room.Ignore
import androidx.room.PrimaryKey
import java.util.Locale

enum class RaceDistance(val title: String, val km: Double, val topFiveSeconds: Int) {
    FiveK("5K", 5.0, 21 * 60), TenK("10K", 10.0, 44 * 60), Half("Half Marathon", 21.0975, 96 * 60), Marathon("Marathon", 42.195, 200 * 60);

    companion object { fun from(raw: String?) = values().firstOrNull { it.name == raw } ?: FiveK }
}

object RaceTime {
    /** Parses "25:30", "1:05:30" or plain minutes ("45") into seconds; null when it isn't a time. */
    fun parse(text: String): Int? {
        val parts = text.trim().split(":").map { it.trim().toIntOrNull() }
        if (parts.isEmpty() || parts.any { it == null || it < 0 }) return null
        val v = parts.filterNotNull()
        val total = when (v.size) {
            1 -> v[0] * 60
            2 -> if (v[1] < 60) v[0] * 60 + v[1] else return null
            3 -> if (v[1] < 60 && v[2] < 60) v[0] * 3600 + v[1] * 60 + v[2] else return null
            else -> return null
        }
        return total.takeIf { it > 0 }
    }

    /** "21:30" or "1:36:00". */
    fun format(seconds: Int): String =
        if (seconds >= 3600) String.format(Locale.US, "%d:%02d:%02d", seconds / 3600, seconds % 3600 / 60, seconds % 60)
        else String.format(Locale.US, "%d:%02d", seconds / 60, seconds % 60)

    /** "5:12 /km" for a time over a distance. */
    fun pace(seconds: Int, km: Double): String? {
        if (km <= 0 || seconds <= 0) return null
        val perKm = Math.round(seconds / km).toInt()
        return String.format(Locale.US, "%d:%02d /km", perKm / 60, perKm % 60)
    }
}

@Entity(tableName = "race_result")
class RaceResult {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var distanceRaw: String = RaceDistance.FiveK.name
    var seconds: Int = 0
    var date: Long = 0
    var name: String = ""
    var distance: RaceDistance
        get() = RaceDistance.from(distanceRaw)
        set(v) { distanceRaw = v.name }
    val pace: String get() = RaceTime.pace(seconds, distance.km) ?: ""
}

/** A one-off run outside any plan. */
@Entity(tableName = "logged_run")
class LoggedRun {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var date: Long = 0
    var kilometres: Double = 0.0
    var seconds: Int? = null
}

/** The two goals per race distance: finish one, then run a top-5% time. Both tick themselves off from logged races. */
object RaceGoals {
    fun best(results: List<RaceResult>) = results.minByOrNull { it.seconds }
    fun firstFinish(results: List<RaceResult>) = results.minByOrNull { it.date }
    fun targetHit(d: RaceDistance, results: List<RaceResult>) = results.filter { it.seconds <= d.topFiveSeconds }.minByOrNull { it.date }
}

enum class SegmentKind(val title: String, val isRunning: Boolean) {
    WarmUp("Warm-up walk", false), Run("Run", true), Walk("Walk", false), CoolDown("Cool-down walk", false), Tempo("Tempo run", true)
}

data class Segment(val kind: SegmentKind, val seconds: Int? = null, val km: Double? = null) {
    val label: String get() = if (km != null) "${kind.title} ${formatKm(km)}" else "${kind.title} ${formatDuration(seconds ?: 0)}"

    companion object {
        fun run(s: Int) = Segment(SegmentKind.Run, s)
        fun walk(s: Int) = Segment(SegmentKind.Walk, s)
        fun tempo(s: Int) = Segment(SegmentKind.Tempo, s)
        fun runKm(km: Double) = Segment(SegmentKind.Run, km = km)
        val warmUp = Segment(SegmentKind.WarmUp, 300)
        val coolDown = Segment(SegmentKind.CoolDown, 300)

        /** Short intervals read better in seconds: "90 sec" rather than "1:30 min". */
        fun formatDuration(s: Int): String = when {
            s < 120 -> "$s sec"
            s % 60 == 0 -> "${s / 60} min"
            else -> String.format(Locale.US, "%d:%02d min", s / 60, s % 60)
        }

        fun formatKm(km: Double): String = (if (km == Math.rint(km)) km.toInt().toString() else String.format(Locale.US, "%.1f", km)) + " km"

        /** Stored as `kind,seconds,km;kind,seconds,km`. */
        fun encode(list: List<Segment>) = list.joinToString(";") { "${it.kind.name},${it.seconds ?: ""},${it.km ?: ""}" }
        fun decode(text: String): List<Segment> = text.split(";").mapNotNull { part ->
            val p = part.split(",")
            val kind = SegmentKind.values().firstOrNull { it.name == p.getOrNull(0) } ?: return@mapNotNull null
            Segment(kind, p.getOrNull(1)?.toIntOrNull(), p.getOrNull(2)?.toDoubleOrNull())
        }
    }
}

@Entity(tableName = "run_session")
class RunSession {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var planId: Long = 0
    var week: Int = 1
    var number: Int = 1
    var title: String = ""
    var segmentsRaw: String = ""
    var completedDate: Long? = null
    /** Distance actually run, as entered; the planned distance counts when this is blank. */
    var loggedKm: Double? = null
    var loggedSeconds: Int? = null

    val segments: List<Segment> get() = Segment.decode(segmentsRaw)
    val isCompleted: Boolean get() = completedDate != null

    /** Plan sessions that are a race, so finishing them can log the result. */
    val raceDistance: RaceDistance?
        get() = when { title.contains("Half Marathon") -> RaceDistance.Half; title.contains("10K Run") -> RaceDistance.TenK; else -> null }

    val runningKm: Double get() = segments.filter { it.kind.isRunning }.sumOf { it.km ?: 0.0 }
    val coveredKm: Double get() = if (isCompleted) loggedKm ?: runningKm else 0.0
    val isTimed: Boolean get() = segments.all { it.seconds != null }
    val totalSeconds: Int get() = segments.sumOf { it.seconds ?: 0 }

    /** One line, e.g. "Run 60 sec / walk 90 sec × 8" or "Run 10 km". */
    val summary: String
        get() {
            val segs = segments
            if (!isTimed) return "Run ${Segment.formatKm(runningKm)}"
            val core = segs.filter { it.kind == SegmentKind.Run || it.kind == SegmentKind.Walk || it.kind == SegmentKind.Tempo }
            if (core.size >= 4 && core.size % 2 == 0) {
                val pair = core.take(2); val repeats = core.size / 2
                if ((0 until repeats).all { core.subList(it * 2, it * 2 + 2) == pair }) {
                    return "${pair[0].label.lowercase().cap()} / ${pair[1].label.lowercase()} × $repeats"
                }
            }
            if (core.size == 1) return core[0].label
            return core.joinToString(", ") { it.label.lowercase() }.cap()
        }
    private fun String.cap() = replaceFirstChar { it.uppercase() }
}

@Entity(tableName = "run_plan")
class RunPlan {
    @PrimaryKey(autoGenerate = true) var id: Long = 0
    var name: String = ""
    var startDate: Long = 0
    @Ignore var sessions: List<RunSession> = emptyList()

    val nextSession: RunSession? get() = sessions.firstOrNull { !it.isCompleted }
    val completedCount: Int get() = sessions.count { it.isCompleted }
    val isCompleted: Boolean get() = sessions.isNotEmpty() && sessions.all { it.isCompleted }
    val coveredKm: Double get() = sessions.sumOf { it.coveredKm }
}

class RunPlanTemplate(val id: String, val name: String, val summary: String, val duration: String, val make: () -> List<RunSession>) {
    companion object {
        private fun session(week: Int, number: Int, title: String, segs: List<Segment>) =
            RunSession().also { it.week = week; it.number = number; it.title = title; it.segmentsRaw = Segment.encode(segs) }

        val all: List<RunPlanTemplate> by lazy { listOf(couchTo5K, fiveToTenK, halfMarathon, hybridRuns) }

        /** The NHS Couch to 5K: 9 weeks, 3 runs a week, each with a 5 minute warm-up and cool-down walk. */
        val couchTo5K = RunPlanTemplate("couch-to-5k", "Couch to 5K", "From no running to 30 minutes non-stop", "9 weeks · 3 runs a week") {
            fun rep(p: List<Segment>, n: Int) = (1..n).flatMap { p }
            val m = 60
            val weeks: List<List<List<Segment>>> = listOf(
                List(3) { rep(listOf(Segment.run(60), Segment.walk(90)), 8) },
                List(3) { rep(listOf(Segment.run(90), Segment.walk(120)), 6) },
                List(3) { rep(listOf(Segment.run(90), Segment.walk(90), Segment.run(3 * m), Segment.walk(3 * m)), 2) },
                List(3) { listOf(Segment.run(5 * m), Segment.walk(150), Segment.run(5 * m), Segment.walk(150), Segment.run(5 * m)) },
                listOf(listOf(Segment.run(5 * m), Segment.walk(3 * m), Segment.run(5 * m), Segment.walk(3 * m), Segment.run(5 * m)),
                    listOf(Segment.run(8 * m), Segment.walk(5 * m), Segment.run(8 * m)), listOf(Segment.run(20 * m))),
                listOf(listOf(Segment.run(5 * m), Segment.walk(3 * m), Segment.run(8 * m), Segment.walk(3 * m), Segment.run(5 * m)),
                    listOf(Segment.run(10 * m), Segment.walk(3 * m), Segment.run(10 * m)), listOf(Segment.run(25 * m))),
                List(3) { listOf(Segment.run(25 * m)) }, List(3) { listOf(Segment.run(28 * m)) }, List(3) { listOf(Segment.run(30 * m)) },
            )
            weeks.flatMapIndexed { w, runs -> runs.mapIndexed { r, core -> session(w + 1, r + 1, "Week ${w + 1} · Run ${r + 1}", listOf(Segment.warmUp) + core + listOf(Segment.coolDown)) } }
        }

        /** Easy time-based runs building from a 30-minute 5K to a 10K-length run. */
        val fiveToTenK = RunPlanTemplate("5k-to-10k", "5K to 10K", "Build from 30 minutes to a 10K", "6 weeks · 3 runs a week") {
            val minutes = listOf(listOf(30, 30, 35), listOf(30, 35, 40), listOf(35, 35, 45), listOf(35, 40, 50), listOf(40, 40, 55), listOf(40, 30, 65))
            minutes.flatMapIndexed { w, runs ->
                runs.mapIndexed { r, len ->
                    val isLong = r == runs.size - 1; val isRace = w == minutes.size - 1 && isLong
                    session(w + 1, r + 1, if (isRace) "Week 6 · 10K Run" else "Week ${w + 1} · ${if (isLong) "Long" else "Easy"} Run",
                        listOf(Segment.warmUp, Segment.run(len * 60), Segment.coolDown))
                }
            }
        }

        /** Two easy runs and a long run each week, tapering into race week. */
        val halfMarathon = RunPlanTemplate("half-marathon", "Half Marathon", "Beginner plan for 21.1 km", "12 weeks · 3 runs a week") {
            val long = listOf(6.0, 7.0, 8.0, 9.0, 10.0, 8.0, 12.0, 13.0, 14.0, 16.0, 12.0, 21.1)
            val easy = listOf(4.0, 4.0, 5.0, 5.0, 5.0, 5.0, 6.0, 6.0, 6.0, 7.0, 6.0, 5.0)
            long.indices.flatMap { i ->
                val week = i + 1; val race = week == long.size
                listOf(
                    session(week, 1, "Week $week · Easy Run", listOf(Segment.runKm(easy[i]))),
                    session(week, 2, "Week $week · Easy Run", listOf(Segment.runKm(if (race) 3.0 else easy[i]))),
                    session(week, 3, if (race) "Race Day · Half Marathon" else "Week $week · Long Run", listOf(Segment.runKm(long[i]))),
                )
            }
        }

        /** An easy run Tuesday, a tempo run Thursday and a long run Saturday, building over 7 weeks with an easier 8th. */
        val hybridRuns = RunPlanTemplate("hybrid-runs", "Hybrid Runs", "Easy, tempo and long runs alongside lifting", "8 weeks · 3 runs a week") {
            val easy = listOf(35, 35, 40, 40, 40, 45, 45, 35); val tempo = listOf(15, 15, 18, 18, 20, 20, 22, 15); val long = listOf(60, 65, 70, 75, 80, 85, 90, 60)
            easy.indices.flatMap { i ->
                val w = i + 1
                listOf(
                    session(w, 1, "Week $w · Tue · Easy Run", listOf(Segment.run(easy[i] * 60))),
                    session(w, 2, "Week $w · Thu · Tempo Run", listOf(Segment.run(600), Segment.tempo(tempo[i] * 60), Segment.run(600))),
                    session(w, 3, "Week $w · Sat · Long Run", listOf(Segment.run(long[i] * 60))),
                )
            }
        }
    }
}
