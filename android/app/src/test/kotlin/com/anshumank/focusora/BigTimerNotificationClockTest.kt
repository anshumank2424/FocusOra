package com.anshumank.focusora

import org.junit.Assert.assertEquals
import org.junit.Test

class BigTimerNotificationClockTest {
    @Test
    fun convertsEpochDeadlineIntoElapsedRealtimeBase() {
        val endEpochMs = 1_900_000_000_000L
        val wallClockEpochMs = endEpochMs - 24_000L
        val elapsedRealtimeMs = 845_000L

        assertEquals(
            869_000L,
            countdownChronometerBase(
                endEpochMs = endEpochMs,
                wallClockEpochMs = wallClockEpochMs,
                elapsedRealtimeMs = elapsedRealtimeMs,
            ),
        )
    }

    @Test
    fun supportsAnAlreadyExpiredDeadlineWithoutChangingTheFormula() {
        assertEquals(
            1_200L,
            countdownChronometerBase(
                endEpochMs = 980L,
                wallClockEpochMs = 1_000L,
                elapsedRealtimeMs = 1_220L,
            ),
        )
    }
}
