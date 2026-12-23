package app.lifespark.mtg

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/** Phone-side Wear Data Layer bridge. Flutter remains authoritative. */
object WearBridge {
    const val TABLE_PATH = "/lifespark/oneview/table"
    const val COMMAND_PATH = "/lifespark/oneview/cmd"
    private val main = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var appContext: Context? = null
    private var lastJson: String? = null
    private val heartbeat = object : Runnable {
        override fun run() {
            val context = appContext ?: return
            val json = lastJson ?: return
            if (!json.contains("\"sharing\":true")) return
            put(context, json)
            main.postDelayed(this, 5_000)
        }
    }

    fun attach(channel: MethodChannel) {
        this.channel = channel
    }

    fun detach() {
        channel = null
    }

    fun publish(context: Context, json: String) {
        appContext = context.applicationContext
        lastJson = json
        put(context, json)
        main.removeCallbacks(heartbeat)
        if (json.contains("\"sharing\":true")) {
            main.postDelayed(heartbeat, 5_000)
        }
    }

    fun clear(context: Context) {
        lastJson = null
        main.removeCallbacks(heartbeat)
        put(
            context,
            """{"v":1,"sharing":false,"started":false,"matchId":null,"seq":0,"role":"spectator","assignedPlayerId":null,"trackTurns":false,"activePlayerId":null,"seats":[]}""",
        )
    }

    private fun put(context: Context, json: String) {
        val request = PutDataMapRequest.create(TABLE_PATH).apply {
            dataMap.putString("json", json)
            dataMap.putLong("updatedAt", System.currentTimeMillis())
        }.asPutDataRequest().setUrgent()
        Wearable.getDataClient(context).putDataItem(request)
    }

    private fun encodeReply(result: Any?): String {
        return when (result) {
            null -> """{"ok":true}"""
            is String -> result
            is Map<*, *> -> {
                val obj = JSONObject()
                for ((key, value) in result) {
                    if (key != null) obj.put(key.toString(), value ?: JSONObject.NULL)
                }
                obj.toString()
            }
            else -> result.toString()
        }
    }

    private fun unavailable(json: String, reason: String): String {
        val requestId = Regex("\"requestId\"\\s*:\\s*\"([^\"]+)\"").find(json)?.groupValues?.getOrNull(1)
        return if (requestId.isNullOrBlank()) {
            """{"ok":false,"reason":"$reason"}"""
        } else {
            """{"ok":false,"reason":"$reason","requestId":"$requestId"}"""
        }
    }

    fun deliverCommand(json: String, reply: (String) -> Unit) {
        main.post {
            val current = channel
            if (current == null) {
                reply(unavailable(json, "phoneUnavailable"))
                return@post
            }
            current.invokeMethod(
                "command",
                json,
                object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        reply(encodeReply(result))
                    }

                    override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                        reply(unavailable(json, "phoneError"))
                    }

                    override fun notImplemented() {
                        reply(unavailable(json, "phoneUnavailable"))
                    }
                },
            )
        }
    }
}
