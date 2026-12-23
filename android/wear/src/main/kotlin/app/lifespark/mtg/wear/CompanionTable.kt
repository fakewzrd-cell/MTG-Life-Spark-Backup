package app.lifespark.mtg.wear

import org.json.JSONObject

/** Public One View snapshot from the phone. No decks, claims, or credentials. */
internal data class CompanionSeat(
    val playerId: String,
    val name: String,
    val life: Int,
    val poison: Int,
    val commanderDamageTotal: Int,
    val eliminated: Boolean,
    val hasPartner: Boolean,
    val cardArtUrl: String?,
    val counters: Map<String, Int>,
    val commanderDamageFrom: Map<String, Int>,
    val partnerDamageFrom: Map<String, Int>,
)

internal data class CompanionTable(
    val sharing: Boolean,
    val started: Boolean,
    val matchId: String?,
    val seq: Long,
    val role: String,
    val assignedPlayerId: String?,
    val trackTurns: Boolean,
    val activePlayerId: String?,
    val startingLife: Int,
    val seats: List<CompanionSeat>,
    val receivedAt: Long,
) {
    val spectator: Boolean get() = role != "player"
    val assigned: CompanionSeat? get() = seats.firstOrNull { it.playerId == assignedPlayerId }
    val activeSeat: CompanionSeat? get() = seats.firstOrNull { it.playerId == activePlayerId }

    /** Keep a tapped seat only while it is still at this table. */
    fun seatForView(viewId: String?): CompanionSeat? {
        viewId?.let { id -> seats.firstOrNull { it.playerId == id } }?.let { return it }
        return assigned ?: seats.firstOrNull()
    }
    val canEndTurn: Boolean
        get() = trackTurns && !spectator && !activePlayerId.isNullOrBlank()

    fun stale(now: Long, timeoutMs: Long = 12_000): Boolean =
        sharing && started && now - receivedAt > timeoutMs

    companion object {
        fun parse(json: String?, now: Long = System.currentTimeMillis()): CompanionTable? {
            if (json.isNullOrBlank()) return null
            return try {
                val root = JSONObject(json)
                if (root.optInt("v") != 1) return null
                val seatsJson = root.optJSONArray("seats")
                val seats = mutableListOf<CompanionSeat>()
                if (seatsJson != null) {
                    for (i in 0 until seatsJson.length()) {
                        val seat = seatsJson.optJSONObject(i) ?: continue
                        val playerId = seat.optString("playerId")
                        if (playerId.isBlank()) continue
                        seats.add(
                            CompanionSeat(
                                playerId = playerId,
                                name = seat.optString("name").ifBlank { playerId },
                                life = seat.optInt("life"),
                                poison = seat.optInt("poison"),
                                commanderDamageTotal = seat.optInt("commanderDamageTotal"),
                                eliminated = seat.optBoolean("eliminated"),
                                hasPartner = seat.optBoolean("hasPartner"),
                                cardArtUrl = seat.optString("cardArtUrl").takeIf {
                                    it.isNotBlank() && it != "null"
                                },
                                counters = intMap(seat.optJSONObject("counters")),
                                commanderDamageFrom = intMap(seat.optJSONObject("commanderDamageFrom")),
                                partnerDamageFrom = intMap(seat.optJSONObject("partnerDamageFrom")),
                            ),
                        )
                    }
                }
                CompanionTable(
                    sharing = root.optBoolean("sharing"),
                    started = root.optBoolean("started"),
                    matchId = root.optString("matchId").takeIf { it.isNotBlank() && it != "null" },
                    seq = root.optLong("seq"),
                    role = root.optString("role", "spectator"),
                    assignedPlayerId = root.optString("assignedPlayerId").takeIf {
                        it.isNotBlank() && it != "null"
                    },
                    trackTurns = root.optBoolean("trackTurns"),
                    activePlayerId = root.optString("activePlayerId").takeIf {
                        it.isNotBlank() && it != "null"
                    },
                    startingLife = root.optInt("startingLife", 40).coerceIn(1, 999),
                    seats = seats,
                    receivedAt = now,
                )
            } catch (_: Exception) {
                null
            }
        }

        fun accept(previous: CompanionTable?, next: CompanionTable): Boolean {
            if (previous == null) return true
            if (previous.matchId != null && previous.matchId == next.matchId && next.seq < previous.seq) {
                return false
            }
            return true
        }

        private fun intMap(obj: JSONObject?): Map<String, Int> {
            if (obj == null) return emptyMap()
            val out = mutableMapOf<String, Int>()
            val keys = obj.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                out[key] = obj.optInt(key)
            }
            return out
        }
    }
}
