package com.hassan.spotter.wear.app

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.ServerSocket
import java.util.concurrent.Executors
import kotlin.concurrent.thread

/**
 * Two emulators talking without Google Play services (docs/WATCH.md, "Testing on emulators"). Only in debug builds, and only after
 * `adb shell settings put global spotter_wire 1`. This side listens; the phone reaches it through the computer.
 */
class DebugWire private constructor(private val context: Context, private val scope: CoroutineScope) : Wire {
    private val kept = linkedMapOf<String, ByteArray>()
    private val writer = Executors.newSingleThreadExecutor()
    @Volatile private var out: DataOutputStream? = null

    override fun start(onData: (String, ByteArray) -> Unit, onReachable: (Boolean) -> Unit) {
        thread(isDaemon = true) {
            val server = ServerSocket(47601)
            while (true) {
                runCatching {
                    server.accept().use { s ->
                        out = DataOutputStream(s.getOutputStream()).apply { writeUTF("watch"); flush() }
                        synchronized(kept) { kept.toMap() }.forEach { (p, d) -> write(p, d) }
                        scope.launch { onReachable(true) }
                        val i = DataInputStream(s.getInputStream())
                        while (true) {
                            val path = i.readUTF()
                            val data = ByteArray(i.readInt()).also(i::readFully)
                            if (path == "launch") context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("spotter://watch/workout")).setPackage(context.packageName).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                            else onData(path, data)
                        }
                    }
                }
                out = null
                scope.launch { onReachable(false) }
            }
        }
    }

    override fun put(path: String, data: ByteArray?) {
        synchronized(kept) { if (data == null) kept.remove(path) else kept[path] = data }
        if (data != null) write(path, data)
    }

    override fun message(path: String, data: ByteArray) = write(path, data)

    private fun write(path: String, data: ByteArray) {
        writer.execute {
            runCatching {
                out?.run {
                    writeUTF(path)
                    writeInt(data.size)
                    write(data)
                    flush()
                }
            }
        }
    }

    companion object {
        @JvmStatic
        fun create(context: Context, scope: CoroutineScope): Wire? = if (Settings.Global.getInt(context.contentResolver, "spotter_wire", 0) == 1) DebugWire(context, scope) else null
    }
}
