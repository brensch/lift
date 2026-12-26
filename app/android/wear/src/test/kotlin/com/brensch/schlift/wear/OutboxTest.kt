package com.brensch.schlift.wear

import org.junit.Assert.assertEquals
import org.junit.Test
import workout.v1.Wearable.WearSensorBatch
import workout.v1.WorkoutOuterClass.WorkoutHeartRatePoint

class OutboxTest {
    private fun batch(
        id: String,
        readings: IntRange,
        workout: String = "w",
    ): WearSensorBatch =
        WearSensorBatch
            .newBuilder()
            .setBatchId(id)
            .setWorkoutId(workout)
            .addAllHeartRate(
                readings.map {
                    WorkoutHeartRatePoint
                        .newBuilder()
                        .setSampledAtMs(it.toLong())
                        .setBpm(90f)
                        .build()
                },
            ).build()

    private fun List<WearSensorBatch>.times() = map { b -> b.heartRateList.map { it.sampledAtMs.toInt() } }

    @Test
    fun `readings join the last batch while it is open`() {
        val kept = listOf(batch("a", 1..2)).adding(batch("b", 3..4), open = "a")
        assertEquals(listOf("a"), kept.map { it.batchId })
        assertEquals(listOf(listOf(1, 2, 3, 4)), kept.times())
    }

    @Test
    fun `one already sent is left as it was`() {
        val kept = listOf(batch("a", 1..2)).adding(batch("b", 3..4), open = null)
        assertEquals(listOf("a", "b"), kept.map { it.batchId })
        assertEquals(listOf(listOf(1, 2), listOf(3, 4)), kept.times())
    }

    @Test
    fun `another workout's readings are a batch of their own`() {
        val kept = listOf(batch("a", 1..2)).adding(batch("b", 3..4, workout = "x"), open = "a")
        assertEquals(listOf("w", "x"), kept.map { it.workoutId })
    }

    @Test
    fun `an hour and a half out of reach is a few batches, with every reading`() {
        var kept = emptyList<WearSensorBatch>()
        var open: String? = null
        for (i in 0 until 540) {
            val next = batch("b$i", i * 5 until i * 5 + 5)
            val joined = kept.adding(next, open)
            if (joined.size > kept.size) open = next.batchId
            kept = joined
        }
        assertEquals(3, kept.size)
        assertEquals((0 until 2700).toList(), kept.times().flatten())
    }
}
