package app.lifespark.mtg.wear

import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.WearableListenerService

class CompanionListenerService : WearableListenerService() {
    override fun onDataChanged(dataEvents: DataEventBuffer) {
        for (event in dataEvents) {
            if (event.type != DataEvent.TYPE_CHANGED) continue
            if (event.dataItem.uri.path != "/lifespark/oneview/table") continue
            val json = DataMapItem.fromDataItem(event.dataItem).dataMap.getString("json")
            CompanionStore.update(json)
        }
    }

    override fun onMessageReceived(messageEvent: MessageEvent) {
        if (messageEvent.path != "/lifespark/oneview/ack") return
        CompanionClient.onAck(messageEvent.data.toString(Charsets.UTF_8))
    }
}
