package app.lifespark.mtg.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class CompanionTableTest {
    @Test fun spectatorSnapshotIsReadOnly() {
        val table = CompanionTable.parse(
            """
            {"v":1,"sharing":true,"started":true,"matchId":"m1","seq":2,"role":"spectator",
             "assignedPlayerId":null,"trackTurns":false,
             "seats":[{"playerId":"p0","name":"Host","life":40,"poison":0,"commanderDamageTotal":0,
             "eliminated":false,"hasPartner":false,"counters":{},"commanderDamageFrom":{},"partnerDamageFrom":{}}]}
            """.trimIndent(),
            1_000,
        )!!
        assertTrue(table.spectator)
        assertNull(table.assigned)
        assertEquals(1, table.seats.size)
        assertFalse(table.trackTurns)
        assertFalse(table.canEndTurn)
        assertEquals(40, table.startingLife)
        assertNull(table.seats.first().cardArtUrl)
        assertEquals("Host", table.seatForView("missing-seat")?.name)
        assertEquals("Host", table.seatForView(null)?.name)
    }

    @Test fun tableWatchCanEndTurnWheneverTurnsAreOn() {
        val live = CompanionTable.parse(
            """
            {"v":1,"sharing":true,"started":true,"matchId":"m1","seq":2,"role":"player",
             "assignedPlayerId":null,"trackTurns":true,"activePlayerId":"p0",
             "seats":[{"playerId":"p0","name":"Host","life":40,"poison":0,"commanderDamageTotal":0,
             "eliminated":false,"hasPartner":false,"counters":{},"commanderDamageFrom":{},"partnerDamageFrom":{}}]}
            """.trimIndent(),
            1_000,
        )!!
        assertFalse(live.spectator)
        assertTrue(live.canEndTurn)
        assertEquals("Host", live.activeSeat?.name)
        val spectator = CompanionTable.parse(
            """
            {"v":1,"sharing":true,"started":true,"matchId":"m1","seq":3,"role":"spectator",
             "assignedPlayerId":null,"trackTurns":true,"activePlayerId":"p1",
             "seats":[{"playerId":"p0","name":"Host","life":40,"poison":0,"commanderDamageTotal":0,
             "eliminated":false,"hasPartner":false,"counters":{},"commanderDamageFrom":{},"partnerDamageFrom":{}},
             {"playerId":"p1","name":"Alex","life":40,"poison":0,"commanderDamageTotal":0,
             "eliminated":false,"hasPartner":false,"counters":{},"commanderDamageFrom":{},"partnerDamageFrom":{}}]}
            """.trimIndent(),
            1_000,
        )!!
        assertTrue(spectator.spectator)
        assertFalse(spectator.canEndTurn)
        assertEquals("Alex", spectator.activeSeat?.name)
    }

    @Test fun commanderArtUrlIsParsedWithoutPrivateFields() {
        val table = CompanionTable.parse(
            """
            {"v":1,"sharing":true,"started":true,"matchId":"m1","seq":2,"role":"player",
             "assignedPlayerId":"p0","trackTurns":false,"startingLife":30,
             "seats":[{"playerId":"p0","name":"Host","life":30,"poison":0,"commanderDamageTotal":0,
             "eliminated":false,"hasPartner":false,"cardArtUrl":"https://cards.example/art.jpg",
             "counters":{},"commanderDamageFrom":{},"partnerDamageFrom":{}}]}
            """.trimIndent(),
            1_000,
        )!!
        assertEquals(30, table.startingLife)
        assertEquals("https://cards.example/art.jpg", table.seats.first().cardArtUrl)
    }

    @Test fun olderSequenceForTheSameMatchIsRejected() {
        val first = CompanionTable.parse(
            """{"v":1,"sharing":true,"started":true,"matchId":"m1","seq":4,"role":"player","assignedPlayerId":"p0","trackTurns":false,"seats":[]}""",
            1_000,
        )!!
        val older = CompanionTable.parse(
            """{"v":1,"sharing":true,"started":true,"matchId":"m1","seq":3,"role":"player","assignedPlayerId":"p0","trackTurns":false,"seats":[]}""",
            2_000,
        )!!
        val nextMatch = CompanionTable.parse(
            """{"v":1,"sharing":true,"started":true,"matchId":"m2","seq":1,"role":"spectator","assignedPlayerId":null,"trackTurns":false,"seats":[]}""",
            3_000,
        )!!
        assertFalse(CompanionTable.accept(first, older))
        assertTrue(CompanionTable.accept(first, nextMatch))
        val restarted = CompanionTable.parse(
            """{"v":1,"sharing":true,"started":true,"matchId":"m1","seq":1730000000000,"role":"player","assignedPlayerId":"p0","trackTurns":false,"seats":[]}""",
            4_000,
        )!!
        assertTrue(CompanionTable.accept(first, restarted))
        assertEquals(1_730_000_000_000, restarted.seq)
    }

    @Test fun staleAfterTimeoutAndClearedWhenSharingStops() {
        val live = CompanionTable.parse(
            """{"v":1,"sharing":true,"started":true,"matchId":"m1","seq":1,"role":"player","assignedPlayerId":"p0","trackTurns":false,"seats":[]}""",
            1_000,
        )!!
        assertFalse(live.stale(5_000))
        assertTrue(live.stale(20_000))
        val cleared = CompanionTable.parse(
            """{"v":1,"sharing":false,"started":false,"matchId":null,"seq":2,"role":"spectator","assignedPlayerId":null,"trackTurns":false,"seats":[]}""",
            21_000,
        )!!
        assertFalse(cleared.sharing)
        assertFalse(cleared.stale(40_000))
    }
}
