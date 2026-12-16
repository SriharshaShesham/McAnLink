package dev.mcanlink.app.service

import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import org.json.JSONObject

/**
 * Process-wide state shared between the UI, the companion service and the
 * notification listener. Deliberately tiny; a real store arrives with Phase 1.
 */
object LinkState {
    val serviceRunning = MutableStateFlow(false)
    val listeningPort = MutableStateFlow(0)
    val connectedMacName = MutableStateFlow<String?>(null)
    val connectedMacId = MutableStateFlow<String?>(null)

    /** A screen MainActivity should open, e.g. "control_setup" from a Mac's request. */
    val openRequest = MutableStateFlow<String?>(null)

    /** Device ids of Macs to disconnect now (emitted when a Mac is unlinked). */
    val disconnectRequests = MutableSharedFlow<String>(extraBufferCapacity = 8)

    /** Outbound envelopes (JSON in Phase 0) for every connected Mac. */
    val outbound = MutableSharedFlow<JSONObject>(extraBufferCapacity = 256)
}
