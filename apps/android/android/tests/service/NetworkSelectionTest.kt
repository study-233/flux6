package com.follow.clash.service

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class NetworkSelectionTest {
    @Test
    fun lateEventsCannotResetNewNetworkOrReplaceItsDns() {
        val state = NetworkSelection<String, String>()
        state.available("wifi")
        state.update("wifi", "wifi-dns")
        assertFalse(state.publish())
        state.available("cell")
        assertNull(state.properties)
        state.update("cell", "cell-dns")
        state.lost("wifi")
        state.update("wifi", "wrong-dns")
        assertEquals("cell-dns", state.properties)
        assertTrue(state.publish())
        assertFalse(state.publish())
        state.lost("cell")
        assertFalse(state.publish())
        state.available("cell")
        assertFalse(state.publish())
    }
}
