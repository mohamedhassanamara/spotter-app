package com.hassan.spotter

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.KeyEvent
import androidx.wear.remote.interactions.RemoteActivityHelper
import com.google.android.gms.wearable.CapabilityClient
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.PutDataRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.guava.await
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await
import org.json.JSONArray
import org.json.JSONObject
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.zip.DeflaterOutputStream
import java.util.zip.InflaterInputStream

/** How bytes travel to the watch and back. */
interface WearWire {
    fun start(onData: (path: String, data: ByteArray) -> Unit, onStatus: (WearStatus) -> Unit)

    /** Kept until the watch has it, also when it is away now; a newer one under the same path replaces it. */
    fun put(path: String, data: ByteArray)

    /** Opens the watch app. */
    suspend fun launch(): Boolean
}

data class WearStatus(val paired: Boolean = false, val installed: Boolean = false, val reachable: Boolean = false)

/**
 * The phone's native end of the link with a Wear OS watch (wear/ is the watch app; the iPhone's is WatchBridge.swift). It lives as long as the
 * process, carries messages, and keeps the watch's commands safe on disk until Dart has carried them out; what they mean is decided in
 * lib/features/watch/data/watch_sync.dart.
 */
class WearHub private constructor(private val context: Context) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val main = Handler(Looper.getMainLooper())
    private val wire: WearWire = debugWire(context) ?: DataLayerWire(context, scope)
    private val file = File(context.filesDir, "watch-inbox.json")
    private var background: Pair<FlutterEngine, WearBridge>? = null

    /** The app has a screen: its own Dart carries the commands out, now or as soon as it has started. */
    var appOpen = false

    var status = WearStatus()
        private set

    /** The running app, when there is one. */
    var listener: ((Map<String, Any?>) -> Unit)? = null

    init {
        wire.start(::received) {
            status = it
            emit(statusEvent())
        }
    }

    fun statusEvent() = statusMap() + ("type" to "status")
    fun statusMap() = mapOf("supported" to true, "paired" to status.paired, "installed" to status.installed, "reachable" to status.reachable)

    fun push(live: String?, plan: String?) {
        // The plan first: a watch that hears a workout is over shows the next one at once.
        if (plan != null) wire.put(PLAN, pack(plan))
        if (live != null) wire.put(LIVE, pack(live))
    }

    fun launchWatch(done: (Boolean) -> Unit) {
        scope.launch { done(runCatching { wire.launch() }.getOrDefault(false)) }
    }

    // ---- the inbox ----

    @Synchronized
    fun inbox(): List<String> = try {
        JSONArray(file.readText()).let { a -> List(a.length()) { a.getString(it) } }
    } catch (_: Exception) {
        emptyList()
    }

    @Synchronized
    private fun write(list: List<String>) {
        val part = File(file.path + ".part")
        part.writeText(JSONArray(list).toString())
        part.renameTo(file)
    }

    @Synchronized
    fun ack(ids: Set<String>) = write(inbox().filter { JSONObject(it).optString("id") !in ids })

    /** Every message carries all the commands the watch still waits for, so none can overtake another. */
    @Synchronized
    private fun keep(text: String) {
        val all = inbox().toMutableList()
        val known = all.mapTo(mutableSetOf()) { JSONObject(it).optString("id") }
        val new = JSONObject(text).getJSONArray("commands")
        for (i in 0 until new.length()) {
            val c = new.getJSONObject(i)
            if (known.add(c.getString("id"))) all += c.toString()
        }
        write(all)
    }

    /** Something came from the watch. When the app is closed, Dart is started without a screen to carry it out. */
    fun received(path: String, data: ByteArray) {
        try {
            when (path) {
                COMMANDS -> {
                    keep(unpack(data))
                    wake(mapOf("type" to "inbox"))
                }
                // Straight to the player: no Dart, so it also works with the app closed.
                MEDIA -> press(context, String(data))
                HELLO -> wake(mapOf("type" to "hello"))
                BEAT -> {
                    val b = JSONObject(String(data))
                    emit(b.keys().asSequence().associateWith { b.get(it) } + ("type" to "beat"))
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "could not read $path", e)
        }
    }

    private fun emit(event: Map<String, Any?>) {
        main.post { listener?.invoke(event) }
    }

    private fun wake(event: Map<String, Any?>) {
        main.post {
            val l = listener
            if (l != null) l(event) else if (!appOpen) startBackground()
        }
    }

    // ---- Dart without a screen ----

    private fun startBackground() {
        if (background != null) return
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context)
        loader.ensureInitializationComplete(context, null)
        val engine = FlutterEngine(context)
        background = engine to WearBridge(context, engine.dartExecutor.binaryMessenger)
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "watchMain"))
    }

    /** The app is opening: only one of the two may have the database. */
    fun stopBackground() {
        val (engine, bridge) = background ?: return
        background = null
        bridge.dispose()
        engine.destroy()
    }

    companion object {
        const val TAG = "SpotterWear"
        const val LIVE = "/spotter/live"
        const val PLAN = "/spotter/plan"
        const val COMMANDS = "/spotter/commands"
        const val HELLO = "/spotter/hello"
        const val BEAT = "/spotter/beat"
        const val MEDIA = "/spotter/media"

        @Volatile private var one: WearHub? = null
        fun of(context: Context): WearHub = one ?: synchronized(this) { one ?: WearHub(context.applicationContext).also { one = it } }

        fun pack(text: String): ByteArray = ByteArrayOutputStream().also { o -> DeflaterOutputStream(o).use { it.write(text.toByteArray()) } }.toByteArray()
        fun unpack(data: ByteArray): String = InflaterInputStream(ByteArrayInputStream(data)).use { String(it.readBytes()) }

        /** Emulators cannot be paired without a Google account: a debug build can be told to use a plain socket (src/debug/DebugWire.kt). */
        private fun debugWire(context: Context): WearWire? = runCatching {
            Class.forName("com.hassan.spotter.DebugWire").getMethod("create", Context::class.java).invoke(null, context) as WearWire?
        }.getOrNull()
    }
}

/** A button of the watch's music page, as if it were pressed on a headset: whatever plays answers, and no permission is needed. */
private fun press(context: Context, key: String) {
    val audio = context.getSystemService(AudioManager::class.java)
    val code = when (key) {
        "toggle" -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
        "next" -> KeyEvent.KEYCODE_MEDIA_NEXT
        "previous" -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
        "louder" -> return audio.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_RAISE, 0)
        "quieter" -> return audio.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_LOWER, 0)
        else -> return
    }
    audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, code))
    audio.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, code))
}

/** Google's Wearable Data Layer. Phones without Google Play services simply have no watch. */
private class DataLayerWire(private val context: Context, private val scope: CoroutineScope) : WearWire {
    private val data = Wearable.getDataClient(context)
    private val capabilities = Wearable.getCapabilityClient(context)
    private var watches = emptySet<String>()
    private var tell: (WearStatus) -> Unit = {}

    override fun start(onData: (String, ByteArray) -> Unit, onStatus: (WearStatus) -> Unit) {
        tell = onStatus
        attempt("listening") {
            capabilities.addListener({ look() }, WATCH).await()
            look()
        }
        // What came while nothing here was running and Google Play services could not start the listener.
        attempt("reading") {
            val items = data.getDataItems(Uri.Builder().scheme(PutDataRequest.WEAR_URI_SCHEME).authority("*").path(WearHub.COMMANDS).build()).await()
            try {
                items.forEach { item -> item.data?.let { onData(WearHub.COMMANDS, it) } }
            } finally {
                items.release()
            }
        }
    }

    private fun look() = attempt("looking for a watch") {
        val all = capabilities.getCapability(WATCH, CapabilityClient.FILTER_ALL).await().nodes
        val near = capabilities.getCapability(WATCH, CapabilityClient.FILTER_REACHABLE).await().nodes
        val any = all.isNotEmpty() || Wearable.getNodeClient(context).connectedNodes.await().isNotEmpty()
        watches = near.mapTo(mutableSetOf()) { it.id }
        tell(WearStatus(paired = any, installed = all.isNotEmpty(), reachable = near.isNotEmpty()))
    }

    override fun put(path: String, data: ByteArray) = attempt("sending") {
        this.data.putDataItem(PutDataRequest.create(path).setData(data).setUrgent()).await()
    }

    override suspend fun launch(): Boolean {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse("spotter://watch/workout")).addCategory(Intent.CATEGORY_BROWSABLE)
        val helper = RemoteActivityHelper(context)
        watches.forEach { helper.startRemoteActivity(intent, it).await() }
        return watches.isNotEmpty()
    }

    private fun attempt(what: String, f: suspend () -> Unit) {
        scope.launch {
            try {
                f()
            } catch (e: Exception) {
                Log.i(WearHub.TAG, "$what: ${e.message}")
            }
        }
    }

    private companion object {
        const val WATCH = "spotter_watch"
    }
}

/** Google Play services starts this for the watch's news, also when the app is closed. */
class WearLinkService : WearableListenerService() {
    override fun onCreate() {
        super.onCreate()
        WearHub.of(this)
    }

    override fun onDataChanged(events: DataEventBuffer) {
        val hub = WearHub.of(this)
        var came = false
        for (e in events) if (e.type == DataEvent.TYPE_CHANGED) e.dataItem.data?.let {
            hub.received(e.dataItem.uri.path ?: "", it)
            came = true
        }
        // This runs on a thread of its own, and the process may be frozen soon after it returns: stay until Dart has done its part.
        val until = System.currentTimeMillis() + 15_000
        while (came && hub.inbox().isNotEmpty() && System.currentTimeMillis() < until) Thread.sleep(200)
    }

    override fun onMessageReceived(m: MessageEvent) = WearHub.of(this).received(m.path, m.data)
}
