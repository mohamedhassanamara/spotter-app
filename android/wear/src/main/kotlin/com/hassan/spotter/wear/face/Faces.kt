package com.hassan.spotter.wear.face

import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.util.Log
import androidx.concurrent.futures.CallbackToFutureAdapter
import androidx.wear.protolayout.ActionBuilders
import androidx.wear.protolayout.ColorBuilders.argb
import androidx.wear.protolayout.LayoutElementBuilders.LayoutElement
import androidx.wear.protolayout.ModifiersBuilders.Clickable
import androidx.wear.protolayout.ResourceBuilders
import androidx.wear.protolayout.TimelineBuilders.Timeline
import androidx.wear.protolayout.DeviceParametersBuilders.DeviceParameters
import androidx.wear.protolayout.material3.ColorScheme
import androidx.wear.protolayout.material3.Typography
import androidx.wear.protolayout.material3.materialScope
import androidx.wear.protolayout.material3.CardDefaults
import androidx.wear.protolayout.material3.primaryLayout
import androidx.wear.protolayout.material3.text
import androidx.wear.protolayout.material3.textEdgeButton
import androidx.wear.protolayout.material3.titleCard
import androidx.wear.protolayout.types.layoutString
import androidx.wear.protolayout.types.LayoutColor
import androidx.wear.tiles.RequestBuilders
import androidx.wear.tiles.TileBuilders
import androidx.wear.tiles.TileService
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationText
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.LongTextComplicationData
import androidx.wear.watchface.complications.data.MonochromaticImage
import androidx.wear.watchface.complications.data.MonochromaticImageComplicationData
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import androidx.wear.watchface.complications.datasource.ComplicationRequest
import androidx.wear.watchface.complications.datasource.SuspendingComplicationDataSourceService
import com.google.common.util.concurrent.ListenableFuture
import com.hassan.spotter.wear.R
import com.hassan.spotter.wear.app.Look
import com.hassan.spotter.wear.app.MainActivity
import com.hassan.spotter.wear.app.PhoneLink
import com.hassan.spotter.wear.app.WatchModel
import com.hassan.spotter.wear.app.model
import com.hassan.spotter.wear.core.Show
import com.hassan.spotter.wear.core.ThemeColors
import androidx.compose.ui.graphics.toArgb
import java.time.LocalDate

/** What the watch face and the tile show: the set to do during a workout, else the next workout. */
data class Glance(val title: String, val main: String, val detail: String, val done: Int, val total: Int, val start: Int?, val streak: Int, val colors: ThemeColors, val short: String) {
    companion object {
        fun of(m: WatchModel): Glance {
            val s = m.session
            val p = s?.nextKey?.let(s::position)
            val next = m.deck.plan?.ordered?.firstOrNull()
            val streak = m.deck.plan?.streak?.on(LocalDate.now()) ?: 0
            val colors = m.deck.live.palette ?: ThemeColors()
            return when {
                s != null -> Glance(s.name, p?.let { s.exercises[it.ex].n } ?: "All sets done", p?.let { Show.target(s.at(it)) } ?: "Finish your workout", s.doneCount, s.workingSets.size, null, streak, colors, "${s.doneCount}/${s.workingSets.size}")
                next != null -> Glance("Next workout", next.name, "${next.setCount} sets · ${next.minutes} min", 0, 0, next.id, streak, colors, next.name)
                else -> Glance("Spotter", "Open Spotter", "on your phone", 0, 0, null, streak, colors, "Spotter")
            }
        }
    }
}

private var last: Glance? = null

/** Redraws the watch face and the tile when what they show has changed. */
fun refreshFaces(context: Context, model: WatchModel) {
    val now = Glance.of(model)
    if (now == last) return
    last = now
    try {
        TileService.getUpdater(context).requestUpdate(NextTile::class.java)
        for (c in listOf(NextComplication::class.java, StreakComplication::class.java)) ComplicationDataSourceUpdateRequester.create(context, ComponentName(context, c)).requestUpdateAll()
    } catch (e: Exception) {
        Log.w(PhoneLink.TAG, "the watch face was not told", e)
    }
}

/** The next workout and its Start, one swipe from the watch face. */
class NextTile : TileService() {
    override fun onTileRequest(request: RequestBuilders.TileRequest): ListenableFuture<TileBuilders.Tile> {
        val g = Glance.of(model)
        val tile = TileBuilders.Tile.Builder()
            .setResourcesVersion("1")
            .setTileTimeline(Timeline.fromLayoutElement(layout(this, request.deviceConfiguration, g)))
            .build()
        return now(tile)
    }

    override fun onTileResourcesRequest(request: RequestBuilders.ResourcesRequest): ListenableFuture<ResourceBuilders.Resources> =
        now(ResourceBuilders.Resources.Builder().setVersion("1").build())

    private fun <T : Any> now(value: T): ListenableFuture<T> = CallbackToFutureAdapter.getFuture { it.set(value); "tile" }

    private fun layout(context: Context, device: DeviceParameters, g: Glance): LayoutElement {
        val look = Look.of(g.colors)
        fun c(x: androidx.compose.ui.graphics.Color) = LayoutColor(x.toArgb())
        val scheme = ColorScheme(primary = c(look.accent), onPrimary = c(look.onAccent), primaryDim = c(look.accent), surfaceContainer = c(look.panel), onSurface = c(androidx.compose.ui.graphics.Color.White), onSurfaceVariant = c(look.quiet))
        return materialScope(context, device, allowDynamicTheme = false, defaultColorScheme = scheme) {
            primaryLayout(
                titleSlot = { text(g.title.layoutString) },
                mainSlot = {
                    titleCard(
                        onClick = open(null),
                        title = { text(g.main.layoutString, typography = Typography.TITLE_MEDIUM, maxLines = 2) },
                        content = { text(g.detail.layoutString, typography = Typography.BODY_MEDIUM) },
                        height = androidx.wear.protolayout.DimensionBuilders.expand(),
                        colors = with(CardDefaults) { filledTonalCardColors() },
                    )
                },
                bottomSlot = { textEdgeButton(onClick = open(g.start), labelContent = { text((if (g.start != null) "Start" else "Open").layoutString) }) },
            )
        }
    }

    private fun open(routine: Int?): Clickable {
        val activity = ActionBuilders.AndroidActivity.Builder().setPackageName(packageName).setClassName(MainActivity::class.java.name)
        if (routine != null) activity.addKeyToExtraMapping(MainActivity.START, ActionBuilders.intExtra(routine))
        return Clickable.Builder().setId(if (routine == null) "open" else "start").setOnClick(ActionBuilders.LaunchAction.Builder().setAndroidActivity(activity.build()).build()).build()
    }
}

abstract class Complication : SuspendingComplicationDataSourceService() {
    protected fun words(s: String): ComplicationText = PlainComplicationText.Builder(s).build()
    protected fun icon(id: Int) = MonochromaticImage.Builder(Icon.createWithResource(this, id)).build()
    protected fun tap(): PendingIntent = PendingIntent.getActivity(this, 1, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
}

class NextComplication : Complication() {
    override fun getPreviewData(type: ComplicationType) = data(type, Glance("Next workout", "Push", "18 sets · 60 min", 7, 18, 1, 5, ThemeColors(), "Push"))
    override suspend fun onComplicationRequest(request: ComplicationRequest) = data(request.complicationType, Glance.of(model))

    private fun data(type: ComplicationType, g: Glance): ComplicationData? {
        val said = words("${g.title}: ${g.main}, ${g.detail}")
        return when (type) {
            ComplicationType.SHORT_TEXT -> ShortTextComplicationData.Builder(words(g.short), said).setMonochromaticImage(icon(R.drawable.ic_dumbbell)).setTapAction(tap()).build()
            ComplicationType.LONG_TEXT -> LongTextComplicationData.Builder(words("${g.main} · ${g.detail}"), said).setTitle(words(g.title)).setMonochromaticImage(icon(R.drawable.ic_dumbbell)).setTapAction(tap()).build()
            ComplicationType.MONOCHROMATIC_IMAGE -> MonochromaticImageComplicationData.Builder(icon(R.drawable.ic_dumbbell), said).setTapAction(tap()).build()
            else -> null
        }
    }
}

class StreakComplication : Complication() {
    override fun getPreviewData(type: ComplicationType) = data(type, 12)
    override suspend fun onComplicationRequest(request: ComplicationRequest) = data(request.complicationType, Glance.of(model).streak)

    private fun data(type: ComplicationType, days: Int): ComplicationData? {
        val said = words("$days-day streak")
        return when (type) {
            ComplicationType.SHORT_TEXT -> ShortTextComplicationData.Builder(words("$days"), said).setMonochromaticImage(icon(R.drawable.ic_flame)).setTapAction(tap()).build()
            ComplicationType.LONG_TEXT -> LongTextComplicationData.Builder(said, said).setMonochromaticImage(icon(R.drawable.ic_flame)).setTapAction(tap()).build()
            else -> null
        }
    }
}
