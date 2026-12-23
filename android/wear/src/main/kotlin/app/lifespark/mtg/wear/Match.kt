package app.lifespark.mtg.wear

/**
 * Standalone watch match. Seats are local labels, never phone identities.
 * Undo restores the whole table, including which seat was focused.
 * Track Turns stays off unless a new match enables it.
 */
internal class Match private constructor(
    val startingLife: Int,
    val trackTurns: Boolean,
    private val seats: Array<Seat>,
    var selected: Int,
    var turn: Int,
    var round: Int,
    var timerElapsed: Long,
    var timerStart: Long,
    private val undo: MutableList<Snapshot>,
    private val log: MutableList<String>,
) {
    companion object {
        const val MIN_PLAYERS = 1
        const val MAX_PLAYERS = 6
        const val DEFAULT_LIFE = 40
        const val POISON_KO = 10
        const val COMMANDER_KO = 21
        const val COUNTER_TAX = 0
        const val COUNTER_TREASURE = 1
        const val COUNTER_ENERGY = 2
        const val COUNTER_EXPERIENCE = 3
        const val COUNTER_RADIATION = 4
        const val COUNTER_COUNT = 5
        private const val LEGACY_COUNTER_COUNT = 4
        const val ATTACK_DAMAGE = 0
        const val ATTACK_COMMANDER = 1
        const val ATTACK_INFECT = 2
        val STARTING_LIFE = intArrayOf(20, 25, 30, 40, 60)
        private const val MAX_UNDO = 30
        private const val MAX_LOG = 30
        private val lifeRange = -999..999
        private val poisonRange = 0..99
        private val counterRange = 0..999
        private val cmdRange = 0..99
        private val attackRange = 0..999

        fun fresh(
            players: Int = 4,
            startingLife: Int = DEFAULT_LIFE,
            trackTurns: Boolean = false,
        ): Match {
            val count = players.coerceIn(MIN_PLAYERS, MAX_PLAYERS)
            val start = if (startingLife in STARTING_LIFE) startingLife else DEFAULT_LIFE
            return Match(
                start,
                trackTurns,
                Array(count) { Seat.fresh(start, count) },
                0,
                0,
                1,
                0,
                -1,
                mutableListOf(),
                mutableListOf(),
            )
        }

        fun restore(
            primary: String?,
            secondary: String? = null,
            tertiary: String? = null,
            legacy: String? = null,
        ): Match {
            for (saved in listOf(primary, secondary, tertiary)) {
                parseV4(saved)?.let { return it }
                parseV3(saved)?.let { return it }
                parseV2(saved)?.let { return it }
            }
            migrate(legacy)?.let { return it }
            return fresh()
        }

        private fun parseV4(saved: String?): Match? {
            if (saved.isNullOrBlank() || !saved.startsWith("v4|")) return null
            val parts = saved.split('|')
            if (parts.size < 11) return null
            val players = parts[1].toIntOrNull() ?: return null
            val start = parts[2].toIntOrNull() ?: return null
            val selected = parts[3].toIntOrNull() ?: return null
            val turns = parts[4].toIntOrNull() ?: return null
            val turn = parts[5].toIntOrNull() ?: return null
            val round = parts[6].toIntOrNull() ?: return null
            val elapsed = parts[7].toLongOrNull() ?: return null
            val timerStart = parts[8].toLongOrNull() ?: return null
            if (players !in MIN_PLAYERS..MAX_PLAYERS || start !in STARTING_LIFE) return null
            if (selected !in 0 until players || turns !in 0..1) return null
            if (turn !in 0 until players || round < 1 || elapsed < 0 || timerStart < -1) return null
            val seats = parseSeats(parts[9], players) ?: return null
            val undo = parseUndoV4(parts[10], players) ?: return null
            val log = if (parts.size > 11 && parts[11].isNotEmpty()) {
                parts[11].split(';').toMutableList()
            } else {
                mutableListOf()
            }
            if (log.size > MAX_LOG || log.any { it.contains('|') }) return null
            return Match(
                start,
                turns == 1,
                seats,
                selected,
                turn,
                round,
                elapsed,
                -1,
                undo,
                log,
            )
        }

        private fun parseV3(saved: String?): Match? {
            if (saved.isNullOrBlank() || !saved.startsWith("v3|")) return null
            val parts = saved.split('|')
            if (parts.size < 5) return null
            val players = parts[1].toIntOrNull() ?: return null
            val start = parts[2].toIntOrNull() ?: return null
            val selected = parts[3].toIntOrNull() ?: return null
            if (players !in MIN_PLAYERS..MAX_PLAYERS || start !in STARTING_LIFE) return null
            if (selected !in 0 until players) return null
            val seats = parseSeats(parts[4], players) ?: return null
            val undo = if (parts.size > 5) parseUndoV3(parts[5], players) ?: return null else mutableListOf()
            return Match(start, false, seats, selected, 0, 1, 0, -1, undo, mutableListOf())
        }

        private fun parseV2(saved: String?): Match? {
            if (saved.isNullOrBlank() || !saved.startsWith("v2|")) return null
            val parts = saved.split('|')
            if (parts.size < 5) return null
            val players = parts[1].toIntOrNull() ?: return null
            val start = parts[2].toIntOrNull() ?: return null
            val selected = parts[3].toIntOrNull() ?: return null
            val lives = parts[4].split(',').map { it.toIntOrNull() }
            if (players !in MIN_PLAYERS..MAX_PLAYERS || start !in STARTING_LIFE) return null
            if (selected !in 0 until players || lives.size != players) return null
            if (lives.any { it == null || it !in lifeRange }) return null
            val seats = Array(players) { Seat.fresh(lives[it]!!, players) }
            val undo = mutableListOf<Snapshot>()
            if (parts.size > 5 && parts[5].isNotEmpty()) {
                for (entry in parts[5].split(';')) {
                    val snap = snapshotV2(entry, players) ?: return null
                    undo.add(snap)
                }
                if (undo.size > MAX_UNDO) return null
            }
            return Match(start, false, seats, selected, 0, 1, 0, -1, undo, mutableListOf())
        }

        private fun migrate(legacy: String?): Match? {
            val values = legacy?.split(',')?.map { it.toIntOrNull() } ?: return null
            if (values.isEmpty() || values.size > MAX_UNDO + 1) return null
            if (values.any { it == null || it !in lifeRange }) return null
            val history = values.filterNotNull()
            val undo = history.dropLast(1).map { life ->
                Snapshot(arrayOf(Seat.fresh(life, 1)), 0, 0, 1, 0, -1, emptyList())
            }.toMutableList()
            return Match(
                DEFAULT_LIFE,
                false,
                arrayOf(Seat.fresh(history.last(), 1)),
                0,
                0,
                1,
                0,
                -1,
                undo,
                mutableListOf(),
            )
        }

        private fun parseUndoV4(raw: String, players: Int): MutableList<Snapshot>? {
            val undo = mutableListOf<Snapshot>()
            if (raw.isEmpty()) return undo
            for (entry in raw.split(';')) {
                val bits = entry.split(':', limit = 2)
                if (bits.size != 2) return null
                val meta = bits[0].split(',')
                if (meta.size != 5) return null
                val selected = meta[0].toIntOrNull() ?: return null
                val turn = meta[1].toIntOrNull() ?: return null
                val round = meta[2].toIntOrNull() ?: return null
                val elapsed = meta[3].toLongOrNull() ?: return null
                val timerStart = meta[4].toLongOrNull() ?: return null
                if (selected !in 0 until players || turn !in 0 until players || round < 1) return null
                val seats = parseSeats(bits[1], players) ?: return null
                undo.add(Snapshot(seats, selected, turn, round, elapsed, timerStart, emptyList()))
            }
            if (undo.size > MAX_UNDO) return null
            return undo
        }

        private fun parseUndoV3(raw: String, players: Int): MutableList<Snapshot>? {
            val undo = mutableListOf<Snapshot>()
            if (raw.isEmpty()) return undo
            for (entry in raw.split(';')) {
                val snap = snapshotV3(entry, players) ?: return null
                undo.add(snap)
            }
            if (undo.size > MAX_UNDO) return null
            return undo
        }

        private fun parseSeats(raw: String, players: Int): Array<Seat>? {
            val chunks = raw.split('#')
            if (chunks.size != players) return null
            return Array(players) { index ->
                parseSeat(chunks[index], players) ?: return null
            }
        }

        private fun parseSeat(raw: String, players: Int): Seat? {
            val values = raw.split(',').map { it.toIntOrNull() }
            val current = 2 + COUNTER_COUNT + players * 2
            val legacy = 2 + LEGACY_COUNTER_COUNT + players * 2
            if (values.size != current && values.size != legacy || values.any { it == null }) return null
            val nums = values.filterNotNull()
            val storedCounters = if (values.size == legacy) LEGACY_COUNTER_COUNT else COUNTER_COUNT
            if (nums[0] !in lifeRange || nums[1] !in poisonRange) return null
            if (nums.subList(2, 2 + storedCounters).any { it !in counterRange }) return null
            val counters = IntArray(COUNTER_COUNT)
            nums.subList(2, 2 + storedCounters).forEachIndexed { index, value -> counters[index] = value }
            val cmd = Array(players) { IntArray(2) }
            var cursor = 2 + storedCounters
            for (source in 0 until players) {
                val a = nums[cursor++]
                val b = nums[cursor++]
                if (a !in cmdRange || b !in cmdRange) return null
                cmd[source][0] = a
                cmd[source][1] = b
            }
            return Seat(nums[0], nums[1], counters, cmd)
        }

        private fun snapshotV3(entry: String, players: Int): Snapshot? {
            val bits = entry.split(':', limit = 2)
            if (bits.size != 2) return null
            val selected = bits[0].toIntOrNull() ?: return null
            if (selected !in 0 until players) return null
            val seats = parseSeats(bits[1], players) ?: return null
            return Snapshot(seats, selected, 0, 1, 0, -1, emptyList())
        }

        private fun snapshotV2(entry: String, players: Int): Snapshot? {
            val bits = entry.split(':')
            if (bits.size != 2) return null
            val selected = bits[0].toIntOrNull() ?: return null
            val lives = bits[1].split(',').map { it.toIntOrNull() }
            if (selected !in 0 until players || lives.size != players) return null
            if (lives.any { it == null || it !in lifeRange }) return null
            return Snapshot(
                Array(players) { Seat.fresh(lives[it]!!, players) },
                selected,
                0,
                1,
                0,
                -1,
                emptyList(),
            )
        }
    }

    val playerCount: Int get() = seats.size
    val life: Int get() = seats[selected].life
    val poison: Int get() = seats[selected].poison
    val canUndo: Boolean get() = undo.isNotEmpty()
    val lethal: Boolean get() = life <= 0 || poison >= POISON_KO || maxCommander() >= COMMANDER_KO
    val timerRunning: Boolean get() = timerStart >= 0
    val history: List<String> get() = log

    fun seatLife(index: Int): Int = seats[index].life
    fun seatPoison(index: Int): Int = seats[index].poison
    fun seatMaxCommander(index: Int): Int = seats[index].maxCmd()
    fun counter(index: Int): Int = seats[selected].counters[index]
    fun commander(source: Int, partner: Int): Int = seats[selected].cmd[source][partner]
    fun maxCommander(): Int = seats[selected].maxCmd()

    fun elapsed(now: Long): Long =
        timerElapsed + if (timerStart >= 0) (now - timerStart).coerceAtLeast(0) else 0

    fun select(index: Int) {
        if (index in seats.indices) selected = index
    }

    fun adjust(delta: Int) {
        val next = (life + delta).coerceIn(lifeRange)
        if (next == life) return
        remember("S$selected life ${signed(next - life)}")
        seats[selected].life = next
    }

    fun adjustPoison(delta: Int) {
        val next = (poison + delta).coerceIn(poisonRange)
        if (next == poison) return
        remember("S$selected poison ${signed(next - poison)}")
        seats[selected].poison = next
    }

    fun adjustCounter(index: Int, delta: Int) {
        if (index !in 0 until COUNTER_COUNT) return
        val current = seats[selected].counters[index]
        val next = (current + delta).coerceIn(counterRange)
        if (next == current) return
        remember("S$selected C$index ${signed(next - current)}")
        seats[selected].counters[index] = next
    }

    fun adjustCommander(source: Int, partner: Int, delta: Int) {
        if (source !in seats.indices || source == selected || partner !in 0..1) return
        val current = seats[selected].cmd[source][partner]
        val next = (current + delta).coerceIn(cmdRange)
        val actual = next - current
        if (actual == 0) return
        remember("S$selected cmd ${signed(actual)} from S$source ${if (partner == 0) "A" else "B"}")
        seats[selected].cmd[source][partner] = next
        seats[selected].life = (life - actual).coerceIn(lifeRange)
    }

    fun applyAttack(
        targets: Collection<Int>,
        amount: Int,
        kind: Int,
        partner: Int,
    ) {
        val unique = targets.filter { it in seats.indices && it != selected }.distinct()
        val hit = amount.coerceIn(attackRange)
        if (unique.isEmpty() || hit == 0 || kind !in 0..2 || partner !in 0..1) return
        remember("Attack $hit x${unique.size}")
        for (target in unique) {
            val seat = seats[target]
            if (kind == ATTACK_INFECT) {
                seat.poison = (seat.poison + hit).coerceIn(poisonRange)
            } else {
                seat.life = (seat.life - hit).coerceIn(lifeRange)
                if (kind == ATTACK_COMMANDER) {
                    val current = seat.cmd[selected][partner]
                    seat.cmd[selected][partner] = (current + hit).coerceIn(cmdRange)
                }
            }
        }
    }

    fun passTurn() {
        if (!trackTurns) return
        remember("Turn S${(turn + 1) % playerCount}")
        turn = (turn + 1) % playerCount
        if (turn == 0) round += 1
        timerElapsed = 0
        if (timerStart >= 0) timerStart = System.currentTimeMillis()
    }

    fun toggleTimer(now: Long = System.currentTimeMillis()) {
        if (!trackTurns) return
        remember(if (timerStart >= 0) "Timer paused" else "Timer started")
        if (timerStart >= 0) {
            timerElapsed = elapsed(now)
            timerStart = -1
        } else {
            timerStart = now
        }
    }

    fun resetSeat() = adjust(startingLife - life)

    fun undo() {
        val previous = undo.removeLastOrNull() ?: return
        previous.seats.forEachIndexed { index, seat -> seats[index] = seat.copy() }
        selected = previous.selected
        turn = previous.turn
        round = previous.round
        timerElapsed = previous.timerElapsed
        timerStart = previous.timerStart
        if (previous.log.isNotEmpty()) {
            log.clear()
            log.addAll(previous.log)
        } else if (log.isNotEmpty()) {
            log.removeAt(0)
        }
    }

    fun save(): String {
        val body = seats.joinToString("#") { it.encode() }
        val historyUndo = undo.joinToString(";") { snap ->
            "${snap.selected},${snap.turn},${snap.round},${snap.timerElapsed},${snap.timerStart}:${snap.seats.joinToString("#") { it.encode() }}"
        }
        val events = log.joinToString(";")
        val pausedElapsed = elapsed(System.currentTimeMillis())
        return "v4|$playerCount|$startingLife|$selected|${if (trackTurns) 1 else 0}|$turn|$round|$pausedElapsed|-1|$body|$historyUndo|$events"
    }

    private fun remember(label: String) {
        undo.add(
            Snapshot(
                Array(seats.size) { seats[it].copy() },
                selected,
                turn,
                round,
                timerElapsed,
                timerStart,
                log.toList(),
            ),
        )
        if (undo.size > MAX_UNDO) undo.removeAt(0)
        log.add(0, label.replace('|', ' ').replace(';', ' '))
        if (log.size > MAX_LOG) log.removeAt(log.lastIndex)
    }

    private fun signed(delta: Int) = if (delta > 0) "+$delta" else "$delta"

    private class Seat(
        var life: Int,
        var poison: Int,
        val counters: IntArray,
        val cmd: Array<IntArray>,
    ) {
        fun maxCmd(): Int = cmd.maxOf { maxOf(it[0], it[1]) }

        fun copy() = Seat(life, poison, counters.copyOf(), Array(cmd.size) { cmd[it].copyOf() })

        fun encode(): String {
            val cmdBits = cmd.joinToString(",") { "${it[0]},${it[1]}" }
            return "$life,$poison,${counters.joinToString(",")},$cmdBits"
        }

        companion object {
            fun fresh(life: Int, players: Int) = Seat(
                life,
                0,
                IntArray(COUNTER_COUNT),
                Array(players) { IntArray(2) },
            )
        }
    }

    private data class Snapshot(
        val seats: Array<Seat>,
        val selected: Int,
        val turn: Int,
        val round: Int,
        val timerElapsed: Long,
        val timerStart: Long,
        val log: List<String>,
    )
}
