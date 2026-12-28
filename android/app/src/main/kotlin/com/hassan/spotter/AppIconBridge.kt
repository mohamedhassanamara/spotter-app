package com.hassan.spotter

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The launcher icon: one activity-alias per icon in the manifest, of which exactly one is enabled. Dart says which it should be
 * ("plate_gold", or null for the main one); [apply] switches when the app leaves the screen.
 */
object AppIconBridge {
    private const val PREFS = "app_icon"
    private const val WANTED = "wanted"
    private const val MAIN = "IconMain"
    private val tiers = listOf("iron", "bronze", "silver", "gold", "platinum", "diamond", "champion", "olympian", "immortal")
    private val all = listOf(MAIN) + listOf("plate", "dumbbell", "bar").flatMap { set -> tiers.map { alias("${set}_$it") } }

    private fun alias(id: String) = "Icon" + id.split("_").joinToString("") { part -> part.replaceFirstChar { it.uppercase() } }

    fun attach(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "spotter/app_icon").setMethodCallHandler { call, result ->
            if (call.method != "set") return@setMethodCallHandler result.notImplemented()
            val name = (call.arguments as? String)?.let(::alias) ?: MAIN
            if (name !in all) return@setMethodCallHandler result.success(false)
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(WANTED, name).apply()
            result.success(true)
        }
    }

    fun apply(context: Context) {
        val wanted = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(WANTED, null)?.takeIf { it in all } ?: return
        val packages = context.packageManager
        fun component(name: String) = ComponentName(context.packageName, "com.hassan.spotter.$name")
        fun isOn(name: String) = when (packages.getComponentEnabledSetting(component(name))) {
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> name == MAIN
            else -> false
        }
        val old = all.filter { it != wanted && isOn(it) }
        if (old.isEmpty() && isOn(wanted)) return
        // The new one first: the app is never without an icon.
        packages.setComponentEnabledSetting(component(wanted), PackageManager.COMPONENT_ENABLED_STATE_ENABLED, PackageManager.DONT_KILL_APP)
        for (name in old) packages.setComponentEnabledSetting(component(name), PackageManager.COMPONENT_ENABLED_STATE_DISABLED, PackageManager.DONT_KILL_APP)
    }
}
