package com.mpbunce.forge.data

import android.content.Context
import androidx.room.Dao
import androidx.room.Database
import androidx.room.Delete
import androidx.room.Insert
import androidx.room.Query
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.Update
import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase
import com.mpbunce.forge.core.DailyWorkEntry
import com.mpbunce.forge.core.Goal
import com.mpbunce.forge.core.LoggedRun
import com.mpbunce.forge.core.RaceResult
import com.mpbunce.forge.core.RunPlan
import com.mpbunce.forge.core.RunSession
import com.mpbunce.forge.core.DailyWorkItem
import com.mpbunce.forge.core.Cycle
import com.mpbunce.forge.core.ExSet
import com.mpbunce.forge.core.Exercise
import com.mpbunce.forge.core.TrainingDay
import kotlinx.coroutines.flow.Flow

@Dao
interface ForgeDao {
    @Query("SELECT * FROM cycle ORDER BY startDate DESC, id DESC") fun cycles(): Flow<List<Cycle>>
    @Query("SELECT * FROM training_day") fun days(): Flow<List<TrainingDay>>
    @Query("SELECT * FROM exercise") fun exercises(): Flow<List<Exercise>>
    @Query("SELECT * FROM exercise_set") fun sets(): Flow<List<ExSet>>

    @Query("SELECT * FROM daily_work_item ORDER BY sortOrder, id") fun dailyItems(): Flow<List<DailyWorkItem>>
    @Query("SELECT * FROM daily_work_entry") fun dailyEntries(): Flow<List<DailyWorkEntry>>
    @Query("SELECT * FROM daily_work_entry WHERE itemId = :itemId AND day = :day LIMIT 1") suspend fun dailyEntry(itemId: Long, day: Long): DailyWorkEntry?
    @Query("DELETE FROM daily_work_entry WHERE itemId = :itemId") suspend fun deleteEntriesOf(itemId: Long)
    @Query("SELECT * FROM run_plan ORDER BY startDate DESC, id DESC") fun runPlans(): Flow<List<RunPlan>>
    @Query("SELECT * FROM run_session ORDER BY week, number, id") fun runSessions(): Flow<List<RunSession>>
    @Query("SELECT * FROM race_result ORDER BY date DESC, id DESC") fun races(): Flow<List<RaceResult>>
    @Query("SELECT * FROM logged_run ORDER BY date DESC, id DESC") fun runs(): Flow<List<LoggedRun>>
    @Query("DELETE FROM run_session WHERE planId = :planId") suspend fun deleteSessionsOf(planId: Long)
    @Insert suspend fun insert(p: RunPlan): Long
    @Insert suspend fun insertSessions(list: List<RunSession>)
    @Update suspend fun update(s: RunSession)
    @Delete suspend fun delete(p: RunPlan)
    @Insert suspend fun insert(r: RaceResult): Long
    @Delete suspend fun delete(r: RaceResult)
    @Insert suspend fun insert(r: LoggedRun): Long
    @Delete suspend fun delete(r: LoggedRun)
    @Query("SELECT * FROM goal ORDER BY sortOrder, id") fun goals(): Flow<List<Goal>>
    @Query("SELECT COUNT(*) FROM goal") suspend fun goalCount(): Int
    @Insert suspend fun insert(g: Goal): Long
    @Update suspend fun update(g: Goal)
    @Delete suspend fun delete(g: Goal)
    @Insert suspend fun insert(i: DailyWorkItem): Long
    @Insert suspend fun insert(e: DailyWorkEntry): Long
    @Update suspend fun update(i: DailyWorkItem)
    @Update suspend fun update(e: DailyWorkEntry)
    @Delete suspend fun delete(i: DailyWorkItem)

    @Insert suspend fun insert(c: Cycle): Long
    @Insert suspend fun insert(d: TrainingDay): Long
    @Insert suspend fun insert(e: Exercise): Long
    @Insert suspend fun insert(s: ExSet): Long

    @Update suspend fun update(d: TrainingDay)
    @Update suspend fun update(e: Exercise)
    @Update suspend fun update(s: ExSet)
    @Update suspend fun updateSets(s: List<ExSet>)

    @Delete suspend fun delete(s: ExSet)
    @Delete suspend fun delete(e: Exercise)

    @Query("DELETE FROM exercise_set WHERE exerciseId IN (SELECT id FROM exercise WHERE dayId IN (SELECT id FROM training_day WHERE cycleId = :cycleId))")
    suspend fun deleteSetsOfCycle(cycleId: Long)
    @Query("DELETE FROM exercise WHERE dayId IN (SELECT id FROM training_day WHERE cycleId = :cycleId)")
    suspend fun deleteExercisesOfCycle(cycleId: Long)
    @Query("DELETE FROM training_day WHERE cycleId = :cycleId") suspend fun deleteDaysOfCycle(cycleId: Long)
    @Query("DELETE FROM cycle WHERE id = :cycleId") suspend fun deleteCycle(cycleId: Long)
    @Query("DELETE FROM exercise_set WHERE exerciseId = :exerciseId") suspend fun deleteSetsOf(exerciseId: Long)
}

@Database(entities = [Cycle::class, TrainingDay::class, Exercise::class, ExSet::class, DailyWorkItem::class, DailyWorkEntry::class, Goal::class, RunPlan::class, RunSession::class, RaceResult::class, LoggedRun::class], version = 4, exportSchema = false)
abstract class ForgeDatabase : RoomDatabase() {
    abstract fun dao(): ForgeDao

    companion object {
        /** Adds running: plans, their sessions, race results and one-off runs. Only new tables. */
        private val MIGRATION_3_4 = object : Migration(3, 4) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("CREATE TABLE IF NOT EXISTS `run_plan` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `name` TEXT NOT NULL, `startDate` INTEGER NOT NULL)")
                db.execSQL("CREATE TABLE IF NOT EXISTS `run_session` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `planId` INTEGER NOT NULL, `week` INTEGER NOT NULL, `number` INTEGER NOT NULL, `title` TEXT NOT NULL, `segmentsRaw` TEXT NOT NULL, `completedDate` INTEGER, `loggedKm` REAL, `loggedSeconds` INTEGER)")
                db.execSQL("CREATE TABLE IF NOT EXISTS `race_result` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `distanceRaw` TEXT NOT NULL, `seconds` INTEGER NOT NULL, `date` INTEGER NOT NULL, `name` TEXT NOT NULL)")
                db.execSQL("CREATE TABLE IF NOT EXISTS `logged_run` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `date` INTEGER NOT NULL, `kilometres` REAL NOT NULL, `seconds` INTEGER)")
            }
        }

        /** Adds strength goals. Only a new table, so nothing already logged is touched. */
        private val MIGRATION_2_3 = object : Migration(2, 3) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("CREATE TABLE IF NOT EXISTS `goal` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `text` TEXT NOT NULL, `isCompleted` INTEGER NOT NULL, `completionDate` INTEGER, `sortOrder` INTEGER NOT NULL, `autoLift` TEXT, `targetLbs` REAL)")
            }
        }

        /** Adds daily work. Only new tables, so every existing cycle, set and workout is kept. */
        private val MIGRATION_1_2 = object : Migration(1, 2) {
            override fun migrate(db: SupportSQLiteDatabase) {
                db.execSQL("CREATE TABLE IF NOT EXISTS `daily_work_item` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `name` TEXT NOT NULL, `methodRaw` TEXT NOT NULL, `reps` INTEGER NOT NULL, `setCount` INTEGER NOT NULL, `sortOrder` INTEGER NOT NULL, `createdAt` INTEGER NOT NULL)")
                db.execSQL("CREATE TABLE IF NOT EXISTS `daily_work_entry` (`id` INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL, `itemId` INTEGER NOT NULL, `day` INTEGER NOT NULL, `reps` INTEGER NOT NULL)")
                db.execSQL("CREATE UNIQUE INDEX IF NOT EXISTS `index_daily_work_entry_itemId_day` ON `daily_work_entry` (`itemId`, `day`)")
            }
        }

        @Volatile private var instance: ForgeDatabase? = null
        fun get(context: Context): ForgeDatabase = instance ?: synchronized(this) {
            instance ?: Room.databaseBuilder(context.applicationContext, ForgeDatabase::class.java, "forge.db").addMigrations(MIGRATION_1_2, MIGRATION_2_3, MIGRATION_3_4).build().also { instance = it }
        }
    }
}
