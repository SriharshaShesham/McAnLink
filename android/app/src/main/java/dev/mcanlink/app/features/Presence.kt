package dev.mcanlink.app.features

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothManager
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.ParcelUuid
import android.util.Base64
import android.util.Log
import androidx.core.content.ContextCompat
import dev.mcanlink.app.settings.Feature
import dev.mcanlink.app.settings.SettingsStore
import java.nio.ByteBuffer
import java.util.UUID
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/**
 * Bluetooth LE presence for "connect when near" and "lock when away".
 *
 * Android rotates its Bluetooth address, so the Mac recognises the phone by
 * a token instead: the first 8 bytes of HMAC-SHA256(advKey, epoch), where
 * advKey was shared during pairing and the epoch changes every 5 minutes.
 * Only a paired Mac can link two adverts to the same phone.
 */
object Presence {
    private const val TAG = "Presence"
    val SERVICE_UUID: UUID = UUID.fromString("8f3a6c1e-7b2d-4e5f-9a10-6d61636e6472")
    const val EPOCH_MS = 5 * 60_000L

    private var callback: AdvertiseCallback? = null
    private val rotate = Runnable { restart(appContext ?: return@Runnable) }
    private var appContext: Context? = null

    fun token(advKey: ByteArray, epoch: Long): ByteArray {
        val mac = Mac.getInstance("HmacSHA256").apply { init(SecretKeySpec(advKey, "HmacSHA256")) }
        return mac.doFinal(ByteBuffer.allocate(8).putLong(epoch).array()).copyOf(8)
    }

    fun canAdvertise(context: Context): Boolean =
        Build.VERSION.SDK_INT < 31 ||
            ContextCompat.checkSelfPermission(context, Manifest.permission.BLUETOOTH_ADVERTISE) == PackageManager.PERMISSION_GRANTED

    @SuppressLint("MissingPermission")
    fun restart(context: Context) {
        appContext = context.applicationContext
        stop(context)
        if (!SettingsStore.isEnabled(Feature.PRESENCE) || !canAdvertise(context)) return
        val mac = SettingsStore.linkedMacs().filter { it.advKey.isNotEmpty() }.maxByOrNull { it.lastSeen } ?: return
        val advertiser = context.getSystemService(BluetoothManager::class.java)?.adapter?.bluetoothLeAdvertiser ?: return
        val epoch = System.currentTimeMillis() / EPOCH_MS
        val data = AdvertiseData.Builder()
            .setIncludeDeviceName(false)
            .setIncludeTxPowerLevel(false)
            .addServiceData(ParcelUuid(SERVICE_UUID), token(Base64.decode(mac.advKey, Base64.DEFAULT), epoch))
            .build()
        val settings = AdvertiseSettings.Builder()
            .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_POWER)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_MEDIUM)
            .setConnectable(false)
            .build()
        val cb = object : AdvertiseCallback() {
            override fun onStartFailure(errorCode: Int) { Log.w(TAG, "advertise failed: $errorCode") }
        }
        runCatching { advertiser.startAdvertising(settings, data, cb) }.onFailure { Log.w(TAG, "advertise error", it) }
        callback = cb
        val untilNextEpoch = EPOCH_MS - System.currentTimeMillis() % EPOCH_MS + 1_000
        mainHandler.postDelayed(rotate, untilNextEpoch)
    }

    @SuppressLint("MissingPermission")
    fun stop(context: Context) {
        mainHandler.removeCallbacks(rotate)
        val cb = callback ?: return
        runCatching { context.getSystemService(BluetoothManager::class.java)?.adapter?.bluetoothLeAdvertiser?.stopAdvertising(cb) }
        callback = null
    }
}
