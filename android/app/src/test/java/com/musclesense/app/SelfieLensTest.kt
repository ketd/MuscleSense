package com.musclesense.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SelfieLensTest {
    @Test fun noExtraFieldOfViewKeepsStandardCamera() {
        assertNull(widestSelfie(listOf(SelfieLens("default", 1f, 1f), SelfieLens("narrow", 1.5f, 1f))))
        assertNull(widestSelfie(emptyList<SelfieLens<Int>>()))
    }

    @Test fun logicalZoomOutAndNativeLensesAreComparedOnSameScale() {
        val logical = SelfieLens("primary", 1f, .70f)
        val separate = SelfieLens("second", .80f, 1f)
        val physical = SelfieLens("ultra-wide", .60f, 1f)
        assertEquals(logical, widestSelfie(listOf(separate, logical)))
        assertEquals(physical, widestSelfie(listOf(logical, separate, physical)))
        // A physical lens opens at its own native zoom, not at its relative ranking factor.
        assertEquals(1f, widestSelfie(listOf(physical))!!.zoom, 0f)
    }

    @Test fun invalidMetadataDoesNotAdvertiseAWideLens() {
        assertNull(widestSelfie(listOf(
            SelfieLens("missing", 0f, 1f), SelfieLens("unknown", Float.NaN, .6f),
            SelfieLens("negative", -.5f, 1f), SelfieLens("broken", 1f, 0f),
            SelfieLens("invalid", .5f, Float.POSITIVE_INFINITY)
        )))
    }
}
