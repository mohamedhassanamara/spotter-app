package com.hassan.spotter.wear.app

import android.app.Application
import android.content.Context

class SpotterWear : Application() {
    val model by lazy { WatchModel(this) }

    override fun onCreate() {
        super.onCreate()
        model.launch()
    }
}

val Context.model get() = (applicationContext as SpotterWear).model
