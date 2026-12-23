package app.lifespark.mtg.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Test

class LifeCounterTest {
    @Test fun tapAndHoldAreEachOneUndoStep() {
        val counter = LifeCounter()
        assertEquals(40, counter.life)
        counter.adjust(-1)
        counter.adjust(5)
        assertEquals(44, counter.life)
        counter.undo()
        assertEquals(39, counter.life)
        counter.undo()
        counter.undo()
        assertEquals(40, counter.life)
        assertFalse(counter.canUndo)
    }

    @Test fun restoredCounterCanUndoResetAndReturnToNegativeLife() {
        val counter = LifeCounter()
        counter.adjust(-43)
        counter.reset()
        val restored = LifeCounter(counter.save())
        assertEquals(40, restored.life)
        restored.undo()
        assertEquals(-3, restored.life)
    }

    @Test fun limitsDoNotConsumeUndoSteps() {
        val counter = LifeCounter()
        counter.adjust(1000)
        counter.adjust(1)
        assertEquals(999, counter.life)
        counter.undo()
        assertEquals(40, counter.life)
        counter.adjust(-2000)
        assertEquals(-999, counter.life)
    }

    @Test fun historyIsBoundedAcrossRestarts() {
        val counter = LifeCounter()
        repeat(35) { counter.adjust(1) }
        val restored = LifeCounter(counter.save())
        repeat(31) { restored.undo() }
        assertEquals(45, restored.life)
    }

    @Test fun invalidSavesFallBackToFreshCounter() {
        for (saved in listOf("", "40,", "30,no", "-1000", "1,".repeat(31) + "1")) {
            val counter = LifeCounter(saved)
            assertEquals(40, counter.life)
            assertFalse(counter.canUndo)
        }
    }
}
