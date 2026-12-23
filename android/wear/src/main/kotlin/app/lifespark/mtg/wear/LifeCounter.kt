package app.lifespark.mtg.wear

/** Local watch history, oldest first. Never sent to a paired table. */
internal class LifeCounter(saved: String? = null) {
    companion object {
        const val START = 40
        private const val MAX_UNDO = 30
        private val range = -999..999
    }

    private val history = mutableListOf(START)
    val life: Int get() = history.last()
    val canUndo: Boolean get() = history.size > 1

    init {
        val values = saved?.split(',')?.map { it.toIntOrNull() }
        if (values != null && values.size <= MAX_UNDO + 1 &&
            values.all { it != null && it in range }
        ) {
            history.clear()
            history.addAll(values.filterNotNull())
        }
    }

    fun adjust(delta: Int) {
        val next = (life + delta).coerceIn(range)
        if (next == life) return
        history.add(next)
        if (history.size > MAX_UNDO + 1) history.removeAt(0)
    }

    fun reset() = adjust(START - life)

    fun undo() {
        if (canUndo) history.removeAt(history.lastIndex)
    }

    fun save(): String = history.joinToString(",")
}
