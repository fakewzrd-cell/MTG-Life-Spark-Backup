package app.lifespark.mtg.wear

internal object CompanionStore {
    @Volatile var table: CompanionTable? = null
    @Volatile var lastJson: String? = null
    @Volatile var listener: (() -> Unit)? = null

    fun update(json: String?) {
        val parsed = CompanionTable.parse(json) ?: return
        if (!CompanionTable.accept(table, parsed)) return
        table = parsed
        lastJson = json
        listener?.invoke()
    }
}
