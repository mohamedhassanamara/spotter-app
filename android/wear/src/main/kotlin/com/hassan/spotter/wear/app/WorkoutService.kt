package com.hassan.spotter.wear.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.wear.ongoing.OngoingActivity
import androidx.wear.ongoing.Status
import com.hassan.spotter.wear.R
import com.hassan.spotter.wear.core.Show
import com.hassan.spotter.wear.core.WatchSession

/** Keeps the app running from the start of a workout to its end, and shows it on the watch face and among the open apps. */
class WorkoutService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val s = model.session ?: model.tracked?.session
        try {
            ServiceCompat.startForeground(this, ID, notification(this, s), if (Build.VERSION.SDK_INT >= 34) ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH else 0)
        } catch (e: Exception) {
            Log.w(PhoneLink.TAG, "no foreground service", e)
        }
        if (s == null) stopSelf()
        // Without an intent the system brings back an app it had closed in the middle of a workout.
        else if (intent == null) model.recover()
        return START_STICKY
    }

    companion object {
        private const val ID = 1
        private const val CHANNEL = "workout"
        private var shown: String? = null

        fun start(context: Context) {
            shown = null
            try {
                context.startForegroundService(Intent(context, WorkoutService::class.java))
            } catch (e: Exception) {
                Log.w(PhoneLink.TAG, "could not start the workout service", e)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, WorkoutService::class.java))
        }

        fun update(context: Context, s: WatchSession) {
            val at = s.run?.at(System.currentTimeMillis())
            val what = "${at?.index} ${at?.isOver} ${s.run?.pausedAt} ${s.run?.skipped} ${s.nextKey} ${s.restEnd} ${s.doneCount} ${s.sets.size}"
            if (what == shown) return
            shown = what
            context.getSystemService(NotificationManager::class.java).notify(ID, notification(context, s))
        }

        private fun notification(context: Context, s: WatchSession?): Notification {
            context.getSystemService(NotificationManager::class.java)
                .createNotificationChannel(NotificationChannel(CHANNEL, "Workout in progress", NotificationManager.IMPORTANCE_LOW))
            val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            val p = s?.nextKey?.let(s::position)
            val now = System.currentTimeMillis()
            val run = s?.run
            val step = run?.at(now)
            val next = if (step != null) (if (run.isPaused) "Paused" else if (step.isOver) "All done" else step.step.n) else if (s == null || p == null) "All sets done" else "${s.exercises[p.ex].n} ${Show.target(s.at(p))}"
            val b = NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_dumbbell)
                .setContentTitle(s?.name ?: "Workout")
                .setContentText(next)
                .setContentIntent(open)
                .setCategory(NotificationCompat.CATEGORY_WORKOUT)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
            if (s != null) {
                fun clock(at: Long) = at - System.currentTimeMillis() + SystemClock.elapsedRealtime()
                val rest = s.restEnd?.takeIf { it > System.currentTimeMillis() }
                val status = if (run != null && step != null) Status.Builder().apply {
                    if (run.isPaused || step.isOver) addTemplate("#next#") else addTemplate("#time# #next#").addPart("time", Status.TimerPart(clock(now + step.secondsLeft * 1000L)))
                }.addPart("next", Status.TextPart(next)).build()
                else if (rest != null) Status.Builder().addTemplate("Rest #time#").addPart("time", Status.TimerPart(clock(rest))).build()
                else Status.Builder().addTemplate("#time# #next#").addPart("time", Status.StopwatchPart(clock(s.start))).addPart("next", Status.TextPart(next)).build()
                OngoingActivity.Builder(context, ID, b).setStaticIcon(R.drawable.ic_dumbbell).setTouchIntent(open).setTitle(s.name).setStatus(status).build().apply(context)
            }
            return b.build()
        }
    }
}
