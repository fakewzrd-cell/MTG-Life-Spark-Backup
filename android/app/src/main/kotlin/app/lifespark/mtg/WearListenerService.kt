package app.lifespark.mtg

import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.WearableListenerService

class WearListenerService : WearableListenerService() {
    override fun onMessageReceived(messageEvent: MessageEvent) {
        if (messageEvent.path != WearBridge.COMMAND_PATH) return
        val json = messageEvent.data.toString(Charsets.UTF_8)
        WearBridge.deliverCommand(json) { reply ->
            com.google.android.gms.wearable.Wearable.getMessageClient(this)
                .sendMessage(messageEvent.sourceNodeId, "/lifespark/oneview/ack", reply.toByteArray())
        }
    }
}
