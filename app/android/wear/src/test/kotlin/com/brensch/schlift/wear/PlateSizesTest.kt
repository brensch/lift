package com.brensch.schlift.wear

import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertTrue
import org.junit.Test
import workout.v1.Wearable.WearPlate

class PlateSizesTest {
    private fun load(vararg plates: Double): List<WearPlate> =
        plates.map {
            WearPlate
                .newBuilder()
                .setLabel(if (it % 1 == 0.0) "${it.toInt()}" else "$it")
                .setSize((it / plates.max()).toFloat())
                .build()
        }

    private val loads =
        listOf(
            load(),
            load(2.5),
            load(45.0),
            load(45.0, 45.0, 45.0),
            load(45.0, 25.0, 10.0, 5.0, 2.5),
            load(45.0, 35.0, 25.0, 10.0, 5.0, 2.5, 1.25),
            load(45.0, 45.0, 45.0, 45.0, 45.0, 45.0, 45.0, 45.0, 35.0, 25.0, 10.0, 5.0, 2.5, 1.25),
            load(*DoubleArray(12) { 45.0 }),
            load(25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 2.0, 1.5, 1.25, 1.0, 0.5),
        )

    @Test
    fun `any load fits across and down any face`() {
        for (d in listOf(186.dp, 204.dp, 228.dp, 240.dp)) {
            for (round in listOf(true, false)) {
                for (plates in loads) {
                    val lines = plateCounts(plates).ifEmpty { listOf("Empty bar") }
                    val s = PlateSizes(d, round, plates, lines)
                    val name = "$lines on $d"
                    val across: Dp = s.lead + halfBarWidth(plates, s.bar) + s.text * MONO_ADVANCE * lines.maxOf { it.length } + s.end
                    assertTrue("$name: $across", across <= d)
                    assertTrue("$name is ${s.text * LINE_PITCH * lines.size} tall", s.text * LINE_PITCH * lines.size <= d * 0.57f)
                    assertTrue("$name bar ${s.bar}", s.bar <= d * 0.57f)
                    // Never smaller than it was on the fixed page.
                    assertTrue("$name text ${s.text / d}", s.text >= d * 0.045f)
                }
            }
        }
    }

    @Test
    fun `a usual load is bigger than it was`() {
        for (plates in loads.subList(2, 5)) {
            val s = PlateSizes(228.dp, true, plates, plateCounts(plates))
            assertTrue("bar ${s.bar / 228.dp}", s.bar > 228.dp * 0.32f)
            assertTrue("text ${s.text / 228.dp}", s.text > 228.dp * 0.062f)
        }
    }
}
