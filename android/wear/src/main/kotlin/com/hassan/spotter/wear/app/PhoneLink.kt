package com.hassan.spotter.wear.app

import android.content.Context
import android.net.Uri
import android.util.Log
import com.google.android.gms.wearable.CapabilityClient
import com.google.android.gms.wearable.CapabilityInfo
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.PutDataRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import com.hassan.spotter.wear.BuildConfig
import com.hassan.spotter.wear.core.Beat
import com.hassan.spotter.wear.core.Command
import com.hassan.spotter.wear.core.Commands
import com.hassan.spotter.wear.core.LiveState
import com.hassan.spotter.wear.core.MediaKey
import com.hassan.spotter.wear.core.Plan
import com.hassan.spotter.wear.core.json
import com.hassan.spotter.wear.core.pack
import com.hassan.spotter.wear.core.unpack
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withContext

/** How bytes travel between the two devices. */
interface Wire {
    fun start(onData: (path: String, data: ByteArray) -> Unit, onReachable: (Boolean) -> Unit)

    /** Kept until the other side has it, also when it is away now; a newer one under the same path replaces it. Null takes it back. */
    fun put(path: String, data: ByteArray?)

    /** Only for a phone that is there now. */
    fun message(path: String, data: ByteArray)
}

/**
 * The watch's end of the link. Everything the phone has not confirmed goes out together, in order, as one data item that Google Play services
 * delivers as soon as the phone is near.
 */
class PhoneLink(private val context: Context, private val scope: CoroutineScope) {
    var onLive: (LiveState) -> Unit = {}
    var onPlan: (Plan) -> Unit = {}
    var onReachable: (Boolean) -> Unit = {}

    private val wire: Wire = debugWire(context, scope) ?: DataLayerWire(context, scope)
    private var sent = false

    fun start() = wire.start(::received) { onReachable(it) }

    fun hello() = wire.message(HELLO, ByteArray(0))

    fun send(commands: List<Command>) {
        if (commands.isEmpty()) {
            if (sent) wire.put(COMMANDS, null)
            sent = false
        } else {
            sent = true
            wire.put(COMMANDS, pack(json.encodeToString(Commands.serializer(), Commands(commands))))
        }
    }

    fun beat(b: Beat) = wire.message(BEAT, json.encodeToString(Beat.serializer(), b).toByteArray())

    fun media(key: MediaKey) = wire.message(MEDIA, key.word.toByteArray())

    fun received(path: String, data: ByteArray) {
        scope.launch {
            try {
                when (path) {
                    PLAN -> onPlan(withContext(Dispatchers.Default) { json.decodeFromString(Plan.serializer(), unpack(data)) })
                    LIVE -> onLive(withContext(Dispatchers.Default) { json.decodeFromString(LiveState.serializer(), unpack(data)) })
                }
            } catch (e: Exception) {
                Log.w(TAG, "could not read $path", e)
            }
        }
    }

    companion object {
        const val TAG = "Spotter"
        const val LIVE = "/spotter/live"
        const val PLAN = "/spotter/plan"
        const val COMMANDS = "/spotter/commands"
        const val HELLO = "/spotter/hello"
        const val BEAT = "/spotter/beat"
        const val MEDIA = "/spotter/media"

        /** Emulators cannot be paired without a Google account: a debug build can be told to use a plain socket (src/debug/DebugWire.kt). */
        private fun debugWire(context: Context, scope: CoroutineScope): Wire? {
            if (!BuildConfig.DEBUG) return null
            return runCatching {
                Class.forName("com.hassan.spotter.wear.app.DebugWire").getMethod("create", Context::class.java, CoroutineScope::class.java).invoke(null, context, scope) as Wire?
            }.getOrNull()
        }
    }
}

/** Google's Wearable Data Layer. */
private class DataLayerWire(context: Context, private val scope: CoroutineScope) : Wire {
    private val data = Wearable.getDataClient(context)
    private val messages = Wearable.getMessageClient(context)
    private val capabilities = Wearable.getCapabilityClient(context)
    private var phones = emptyList<String>()
    private var found: (Boolean) -> Unit = {}

    override fun start(onData: (String, ByteArray) -> Unit, onReachable: (Boolean) -> Unit) {
        found = onReachable
        attempt("listening") {
            capabilities.addListener({ take(it) }, PHONE).await()
            take(capabilities.getCapability(PHONE, CapabilityClient.FILTER_REACHABLE).await())
        }
        // What came while this app was not running (what comes from now on arrives at LinkService).
        attempt("reading") {
            for (path in listOf(PhoneLink.PLAN, PhoneLink.LIVE)) {
                val items = data.getDataItems(Uri.Builder().scheme(PutDataRequest.WEAR_URI_SCHEME).authority("*").path(path).build()).await()
                try {
                    items.forEach { item -> item.data?.let { onData(path, it) } }
                } finally {
                    items.release()
                }
            }
        }
    }

    private fun take(info: CapabilityInfo) {
        phones = info.nodes.map { it.id }
        found(phones.isNotEmpty())
    }

    override fun put(path: String, data: ByteArray?) = attempt("sending") {
        if (data == null) this.data.deleteDataItems(Uri.Builder().scheme(PutDataRequest.WEAR_URI_SCHEME).path(path).build()).await()
        else this.data.putDataItem(PutDataRequest.create(path).setData(data).setUrgent()).await()
    }

    override fun message(path: String, data: ByteArray) = attempt("telling") { phones.forEach { messages.sendMessage(it, path, data).await() } }

    /** Without Google Play services, or with the phone gone in the middle, the workout goes on; what was not delivered is sent again. */
    private fun attempt(what: String, f: suspend () -> Unit) {
        scope.launch {
            try {
                f()
            } catch (e: Exception) {
                Log.w(PhoneLink.TAG, "$what failed: ${e.message}")
            }
        }
    }

    private companion object {
        const val PHONE = "spotter_phone"
    }
}

/** Wakes the app for the phone's news, also when it is closed, so the watch face and the tile are current. */
class LinkService : WearableListenerService() {
    override fun onDataChanged(events: DataEventBuffer) {
        for (e in events) if (e.type == DataEvent.TYPE_CHANGED) e.dataItem.data?.let { model.link.received(e.dataItem.uri.path ?: "", it) }
    }
}
