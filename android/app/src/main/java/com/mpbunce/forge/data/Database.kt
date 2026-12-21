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

@Database(entities = [Cycle::class, TrainingDay::class, Exercise::class, ExSet::class], version = 1, exportSchema = false)
abstract class ForgeDatabase : RoomDatabase() {
    abstract fun dao(): ForgeDao

    companion object {
        @Volatile private var instance: ForgeDatabase? = null
        fun get(context: Context): ForgeDatabase = instance ?: synchronized(this) {
            instance ?: Room.databaseBuilder(context.applicationContext, ForgeDatabase::class.java, "forge.db").build().also { instance = it }
        }
    }
}
