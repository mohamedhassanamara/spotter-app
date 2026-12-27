package com.hassan.spotter.wear.core

import kotlinx.serialization.Serializable
import java.time.LocalDate
import java.time.temporal.ChronoUnit

/** The streak on [day] ("2026-12-27"), as the phone knew it. */
@Serializable
data class StreakInfo(
    val days: Int,
    val day: String,
    val trained: Boolean,
    /** The last day a workout still keeps it; null without a streak. */
    val chance: String? = null,
    val trainedDays: List<String> = emptyList(),
) {
    /** The streak as it stands on [date] even when the phone has said nothing since: a rest day counts once it is over, and the streak is gone the
     * day after the last chance. */
    fun on(date: LocalDate): Int {
        val today = date.toString()
        if (days <= 0 || chance == null || today > chance) return if (today in trainedDays) days else 0
        val passed = runCatching { ChronoUnit.DAYS.between(LocalDate.parse(day), date).toInt() }.getOrDefault(0)
        return if (passed <= 0) days else days + passed - (if (trained) 1 else 0)
    }
}
