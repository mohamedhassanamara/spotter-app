package com.hassan.spotter

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import java.io.DataInputStream
import java.io.DataOutputStream
import java.net.Socket
import java.util.concurrent.Executors
import kotlin.concurrent.thread

/**
 * Two emulators talking without Google Play services (docs/WATCH.md, "Testing on emulators"). Only in debug builds, and only after
 * `adb shell settings put global spotter_wire 1`. The watch listens; this side reaches it through the computer.
 */
class DebugWire private constructor() : WearWire {
    private val kept = linkedMapOf<String, ByteArray>()
    private val writer = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    @Volatile private var out: DataOutputStream? = null

    override fun start(onData: (String, ByteArray) -> Unit, onStatus: (WearStatus) -> Unit) {
        main.post { onStatus(WearStatus(paired = true, installed = true)) }
        thread(isDaemon = true) {
            while (true) {
                runCatching {
                    Socket("10.0.2.2", 47601).use { s ->
                        val i = DataInputStream(s.getInputStream())
                        if (i.readUTF() != "watch") return@use
                        out = DataOutputStream(s.getOutputStream())
                        synchronized(kept) { kept.toMap() }.forEach { (p, d) -> write(p, d) }
                        main.post { onStatus(WearStatus(true, true, true)) }
                        while (true) {
                            val path = i.readUTF()
                            val n = i.readInt()
                            if (n >= 0) onData(path, ByteArray(n).also(i::readFully))
                        }
                    }
                }
                if (out != null) main.post { onStatus(WearStatus(paired = true, installed = true)) }
                out = null
                Thread.sleep(1000)
            }
        }
    }

    override fun put(path: String, data: ByteArray) {
        synchronized(kept) { kept[path] = data }
        write(path, data)
    }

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

    override suspend fun launch(): Boolean {
        write("launch", ByteArray(0))
        return out != null
    }

    companion object {
        @JvmStatic
        fun create(context: Context): WearWire? = if (Settings.Global.getInt(context.contentResolver, "spotter_wire", 0) == 1) DebugWire() else null
    }
}
