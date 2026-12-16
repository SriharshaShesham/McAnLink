package dev.mcanlink.app.net

import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Build
import android.util.Log

/**
 * Advertises this phone over Bonjour / DNS-SD so the Mac's NWBrowser finds it.
 *
 * Service type `_mcanlink._tcp`, TXT records `id` (device id) and `v`
 * (protocol version). Discovery is only a hint: trust comes from the pinned
 * key after the TLS handshake, never from what the advertisement says.
 */
class Discovery(context: Context) {

    private val nsd = context.getSystemService(NsdManager::class.java)
    private var registered: NsdManager.RegistrationListener? = null

    fun advertise(port: Int, deviceId: String) {
        val info = NsdServiceInfo().apply {
            serviceName = "McAnLink ${Build.MODEL}".take(63)
            serviceType = SERVICE_TYPE
            this.port = port
            setAttribute("id", deviceId)
            setAttribute("v", Frames.PROTOCOL_VERSION.toString())
        }
        val listener = object : NsdManager.RegistrationListener {
            override fun onServiceRegistered(serviceInfo: NsdServiceInfo) {
                Log.i(TAG, "advertising as ${serviceInfo.serviceName}")
            }
            override fun onRegistrationFailed(serviceInfo: NsdServiceInfo, errorCode: Int) {
                Log.w(TAG, "registration failed: $errorCode")
            }
            override fun onServiceUnregistered(serviceInfo: NsdServiceInfo) = Unit
            override fun onUnregistrationFailed(serviceInfo: NsdServiceInfo, errorCode: Int) = Unit
        }
        registered = listener
        nsd.registerService(info, NsdManager.PROTOCOL_DNS_SD, listener)
    }

    fun stop() {
        registered?.let { runCatching { nsd.unregisterService(it) } }
        registered = null
    }

    companion object {
        const val SERVICE_TYPE = "_mcanlink._tcp."
        private const val TAG = "Discovery"
    }
}
