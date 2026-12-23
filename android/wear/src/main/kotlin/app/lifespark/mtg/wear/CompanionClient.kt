package app.lifespark.mtg.wear

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.android.gms.wearable.Wearable
import org.json.JSONObject
import java.util.UUID

internal class CompanionClient(private val context: Context) {
    fun refresh() {
        Wearable.getDataClient(context).dataItems.addOnSuccessListener { items ->
            for (item in items) {
                if (item.uri.path == "/lifespark/oneview/table") {
                    val json = com.google.android.gms.wearable.DataMapItem
                        .fromDataItem(item)
                        .dataMap
                        .getString("json")
                    CompanionStore.update(json)
                }
            }
            items.release()
        }
    }

    fun send(
        table: CompanionTable,
        playerId: String,
        op: String,
        delta: Int,
        counter: String? = null,
        fromPlayerId: String? = null,
        partner: Boolean = false,
        done: (Boolean) -> Unit,
    ) {
        val matchId = table.matchId
        if (table.spectator || playerId.isBlank() || matchId.isNullOrBlank()) {
            done(false)
            return
        }
        val requestId = UUID.randomUUID().toString()
        val payload = JSONObject()
            .put("matchId", matchId)
            .put("requestId", requestId)
            .put("playerId", playerId)
            .put("op", op)
            .put("delta", delta)
        if (counter != null) payload.put("counter", counter)
        if (fromPlayerId != null) payload.put("fromPlayerId", fromPlayerId)
        if (op != "turn") payload.put("partner", partner)
        val bytes = payload.toString().toByteArray()
        Wearable.getNodeClient(context).connectedNodes.addOnSuccessListener { nodes ->
            val phone = nodes.firstOrNull()
            if (phone == null) {
                done(false)
                return@addOnSuccessListener
            }
            beginAck(requestId, done)
            Wearable.getMessageClient(context)
                .sendMessage(phone.id, "/lifespark/oneview/cmd", bytes)
                .addOnFailureListener { finishAck(requestId, false) }
        }.addOnFailureListener { done(false) }
    }

    companion object {
        private val main = Handler(Looper.getMainLooper())
        private var pendingId: String? = null
        private var pendingDone: ((Boolean) -> Unit)? = null
        private val timeout = Runnable { finishAck(pendingId, false) }

        fun onAck(json: String) {
            val parsed = try {
                JSONObject(json)
            } catch (_: Exception) {
                return
            }
            val requestId = parsed.optString("requestId")
            val expected = pendingId ?: return
            if (requestId.isNotBlank() && requestId != expected) return
            finishAck(expected, parsed.optBoolean("ok"))
        }

        @Synchronized
        private fun beginAck(requestId: String, done: (Boolean) -> Unit) {
            completeLocked(pendingId, false)
            pendingId = requestId
            pendingDone = done
            main.removeCallbacks(timeout)
            main.postDelayed(timeout, 4_000)
        }

        private fun finishAck(requestId: String?, ok: Boolean) {
            val done: ((Boolean) -> Unit)?
            synchronized(this) {
                if (requestId == null || pendingId != requestId) return
                main.removeCallbacks(timeout)
                done = pendingDone
                pendingId = null
                pendingDone = null
            }
            if (done != null) main.post { done.invoke(ok) }
        }

        private fun completeLocked(requestId: String?, ok: Boolean) {
            if (requestId == null || pendingId != requestId) return
            main.removeCallbacks(timeout)
            val done = pendingDone
            pendingId = null
            pendingDone = null
            if (done != null) main.post { done.invoke(ok) }
        }
    }
}
