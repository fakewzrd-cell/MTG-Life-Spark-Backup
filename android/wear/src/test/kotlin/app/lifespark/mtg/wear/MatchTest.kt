package app.lifespark.mtg.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MatchTest {
    @Test fun setupClampsPlayersAndKeepsStartingLife() {
        val match = Match.fresh(9, 25)
        assertEquals(6, match.playerCount)
        assertEquals(25, match.startingLife)
        assertEquals(25, match.life)
        assertEquals(40, Match.fresh(0, 7).startingLife)
        assertEquals(1, Match.fresh(0, 7).playerCount)
    }

    @Test fun switchingSeatsKeepsIndependentLifeAndUndo() {
        val match = Match.fresh(3, 40)
        match.adjust(-1)
        match.select(2)
        match.adjust(-5)
        assertEquals(39, match.seatLife(0))
        assertEquals(35, match.seatLife(2))
        match.undo()
        assertEquals(40, match.seatLife(2))
        assertEquals(2, match.selected)
        match.undo()
        assertEquals(40, match.seatLife(0))
        assertEquals(0, match.selected)
        assertFalse(match.canUndo)
    }

    @Test fun resetOnlyAffectsTheFocusedSeat() {
        val match = Match.fresh(2, 30)
        match.adjust(-4)
        match.select(1)
        match.adjust(-8)
        match.resetSeat()
        assertEquals(30, match.seatLife(1))
        assertEquals(26, match.seatLife(0))
        match.undo()
        assertEquals(22, match.seatLife(1))
    }

    @Test fun roundTripKeepsFocusAndHistory() {
        val match = Match.fresh(4, 40)
        match.adjust(1)
        match.select(3)
        match.adjust(-2)
        val restored = Match.restore(match.save())
        assertEquals(4, restored.playerCount)
        assertEquals(3, restored.selected)
        assertEquals(38, restored.life)
        restored.undo()
        assertEquals(40, restored.life)
        assertEquals(3, restored.selected)
        restored.undo()
        assertEquals(40, restored.seatLife(0))
        assertEquals(0, restored.selected)
    }

    @Test fun legacySingleCounterBecomesAOneSeatMatch() {
        val match = Match.restore(null, null, null, "40,39,44")
        assertEquals(1, match.playerCount)
        assertEquals(44, match.life)
        match.undo()
        assertEquals(39, match.life)
        match.undo()
        assertEquals(40, match.life)
        assertFalse(match.canUndo)
    }

    @Test fun invalidSavesStartAFreshFourPlayerTable() {
        for (saved in listOf("", "v2|", "v2|7|40|0|40,40,40,40,40,40,40|", "v2|2|40|0|40|", "v3|", "v4|")) {
            val match = Match.restore(saved)
            assertEquals(4, match.playerCount)
            assertEquals(40, match.life)
            assertFalse(match.canUndo)
        }
        assertTrue(Match.restore("nope", null, null, "40,").playerCount == 4)
    }

    @Test fun historyIsBoundedAcrossRestarts() {
        val match = Match.fresh(1, 40)
        repeat(35) { match.adjust(1) }
        val restored = Match.restore(match.save())
        repeat(31) { restored.undo() }
        assertEquals(45, restored.life)
    }

    @Test fun poisonStaysOnTheFocusedSeatAndStopsAtZero() {
        val match = Match.fresh(2, 40)
        match.adjustPoison(3)
        match.adjustPoison(-9)
        assertEquals(0, match.poison)
        match.select(1)
        match.adjustPoison(10)
        assertEquals(10, match.poison)
        assertTrue(match.lethal)
        assertEquals(0, match.seatPoison(0))
        match.undo()
        assertEquals(0, match.poison)
        assertFalse(match.lethal)
    }

    @Test fun commanderDamageIsPartnerSpecificAndLifeLinked() {
        val match = Match.fresh(3, 40)
        match.adjustCommander(1, 0, 4)
        match.adjustCommander(1, 1, 2)
        match.adjustCommander(0, 0, 5)
        assertEquals(4, match.commander(1, 0))
        assertEquals(2, match.commander(1, 1))
        assertEquals(0, match.commander(0, 0))
        assertEquals(34, match.life)
        assertEquals(4, match.maxCommander())
        match.undo()
        assertEquals(0, match.commander(1, 1))
        assertEquals(36, match.life)
        match.adjustCommander(1, 0, -9)
        assertEquals(0, match.commander(1, 0))
        assertEquals(40, match.life)
    }

    @Test fun countersAndCommanderDamageSurviveRestart() {
        val match = Match.fresh(2, 40)
        match.adjustCounter(Match.COUNTER_TAX, 2)
        match.adjustCounter(Match.COUNTER_TREASURE, 5)
        match.adjustCounter(Match.COUNTER_RADIATION, 3)
        match.adjustCommander(1, 1, 21)
        assertTrue(match.lethal)
        val restored = Match.restore(match.save())
        assertEquals(2, restored.counter(Match.COUNTER_TAX))
        assertEquals(5, restored.counter(Match.COUNTER_TREASURE))
        assertEquals(3, restored.counter(Match.COUNTER_RADIATION))
        assertEquals(21, restored.commander(1, 1))
        assertEquals(19, restored.life)
        restored.undo()
        assertEquals(0, restored.commander(1, 1))
        assertEquals(40, restored.life)
    }

    @Test fun fourCounterSavesGainRadiationWithoutLosingPoison() {
        val seat = "40,3,2,5,1,4,0,0,0,0"
        val restored = Match.restore("v4|2|40|0|0|0|1|0|-1|$seat#$seat||")
        assertEquals(2, restored.playerCount)
        assertEquals(3, restored.poison)
        assertEquals(2, restored.counter(Match.COUNTER_TAX))
        assertEquals(5, restored.counter(Match.COUNTER_TREASURE))
        assertEquals(1, restored.counter(Match.COUNTER_ENERGY))
        assertEquals(4, restored.counter(Match.COUNTER_EXPERIENCE))
        assertEquals(0, restored.counter(Match.COUNTER_RADIATION))
    }

    @Test fun batchTwoSavesMigrateWithoutLosingLifeUndo() {
        val match = Match.restore(null, null, "v2|2|30|1|28,22|0:30,30;1:28,30")
        assertEquals(2, match.playerCount)
        assertEquals(30, match.startingLife)
        assertEquals(1, match.selected)
        assertEquals(22, match.life)
        assertEquals(0, match.poison)
        match.undo()
        assertEquals(30, match.seatLife(1))
        assertEquals(28, match.seatLife(0))
        match.undo()
        assertEquals(30, match.seatLife(0))
        assertEquals(0, match.selected)
        assertFalse(match.trackTurns)
    }

    @Test fun attacksApplyOnceAndUndoTheWholeVolley() {
        val match = Match.fresh(3, 40)
        match.applyAttack(listOf(1, 2), 3, Match.ATTACK_DAMAGE, 0)
        assertEquals(37, match.seatLife(1))
        assertEquals(37, match.seatLife(2))
        assertEquals(40, match.seatLife(0))
        match.undo()
        assertEquals(40, match.seatLife(0))
        assertEquals(40, match.seatLife(1))
        match.applyAttack(listOf(1), 4, Match.ATTACK_COMMANDER, 1)
        assertEquals(36, match.seatLife(1))
        match.select(1)
        assertEquals(4, match.commander(0, 1))
        match.select(0)
        match.applyAttack(listOf(2), 2, Match.ATTACK_INFECT, 0)
        assertEquals(2, match.seatPoison(2))
        assertEquals(40, match.seatLife(2))
    }

    @Test fun turnsStayOffUntilAMatchEnablesThem() {
        val quiet = Match.fresh(3, 40)
        quiet.passTurn()
        quiet.toggleTimer(1_000)
        assertEquals(0, quiet.turn)
        assertFalse(quiet.timerRunning)
        val tracked = Match.fresh(3, 40, true)
        tracked.toggleTimer(1_000)
        assertTrue(tracked.timerRunning)
        tracked.passTurn()
        assertEquals(1, tracked.turn)
        assertEquals(1, tracked.round)
        tracked.passTurn()
        tracked.passTurn()
        assertEquals(0, tracked.turn)
        assertEquals(2, tracked.round)
        tracked.undo()
        assertEquals(2, tracked.turn)
        assertEquals(1, tracked.round)
    }

    @Test fun historyAndTurnsSurviveRestart() {
        val match = Match.fresh(2, 40, true)
        match.adjust(-1)
        match.passTurn()
        val restored = Match.restore(match.save())
        assertTrue(restored.trackTurns)
        assertEquals(1, restored.turn)
        assertEquals(39, restored.seatLife(0))
        assertEquals("Turn S1", restored.history.first())
        restored.undo()
        assertEquals(0, restored.turn)
        assertEquals(39, restored.seatLife(0))
        restored.undo()
        assertEquals(40, restored.seatLife(0))
    }

    @Test fun batchThreeSavesMigrateWithTurnsOff() {
        val seat = "40,0,0,0,0,0,0,0,0,0"
        val hurt = "38,0,0,0,0,0,0,0,0,0"
        val match = Match.restore("v3|2|40|0|$hurt#$seat|0:$seat#$seat")
        assertEquals(2, match.playerCount)
        assertEquals(38, match.life)
        assertFalse(match.trackTurns)
        match.undo()
        assertEquals(40, match.life)
    }
}
