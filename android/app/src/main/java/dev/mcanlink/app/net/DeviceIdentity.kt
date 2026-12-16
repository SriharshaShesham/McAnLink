package dev.mcanlink.app.net

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.net.Socket
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.MessageDigest
import java.security.Principal
import java.security.PrivateKey
import java.security.PublicKey
import java.security.cert.X509Certificate
import java.security.spec.ECGenParameterSpec
import javax.net.ssl.SSLEngine
import javax.net.ssl.X509ExtendedKeyManager

/**
 * This phone's long-term identity: a P-256 key pair in the Android Keystore.
 *
 * The Keystore also creates a self-signed certificate for the key, which the
 * phone presents as its TLS server certificate. `deviceId` is derived from
 * the public key, so a Mac that pinned the id can check the certificate it is
 * shown, and never has to trust a self-asserted id (KDE Connect CVE-2025-66270).
 */
class DeviceIdentity private constructor(val publicKey: PublicKey) {

    /** X.509 SubjectPublicKeyInfo DER. */
    val publicKeyBytes: ByteArray get() = publicKey.encoded

    val deviceId: String by lazy { idFor(publicKeyBytes) }

    fun keyManager(): X509ExtendedKeyManager = KeystoreKeyManager(ALIAS)

    companion object {
        const val ALIAS = "mcanlink-identity-v2"

        fun idFor(spki: ByteArray): String {
            val digest = MessageDigest.getInstance("SHA-256").digest(spki)
            return Base64.encodeToString(digest, Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP).take(22)
        }

        @Synchronized
        fun get(context: Context): DeviceIdentity {
            val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
            store.getCertificate(ALIAS)?.publicKey?.let { return DeviceIdentity(it) }

            val generator = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore")
            generator.initialize(
                KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY)
                    .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                    // TLS 1.3 signs with SHA-256; NONE and the others keep TLS 1.2 peers working.
                    .setDigests(
                        KeyProperties.DIGEST_NONE, KeyProperties.DIGEST_SHA256,
                        KeyProperties.DIGEST_SHA384, KeyProperties.DIGEST_SHA512
                    )
                    .build()
            )
            return DeviceIdentity(generator.generateKeyPair().public)
        }
    }
}

/** Serves the Keystore key and its self-signed certificate to the TLS stack. */
private class KeystoreKeyManager(private val alias: String) : X509ExtendedKeyManager() {
    private val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    override fun chooseServerAlias(keyType: String?, issuers: Array<out Principal>?, socket: Socket?) = alias
    override fun chooseEngineServerAlias(keyType: String?, issuers: Array<out Principal>?, engine: SSLEngine?) = alias
    override fun getServerAliases(keyType: String?, issuers: Array<out Principal>?) = arrayOf(alias)
    override fun getCertificateChain(alias: String?): Array<X509Certificate> =
        arrayOf(store.getCertificate(this.alias) as X509Certificate)
    override fun getPrivateKey(alias: String?): PrivateKey = store.getKey(this.alias, null) as PrivateKey

    override fun chooseClientAlias(keyType: Array<out String>?, issuers: Array<out Principal>?, socket: Socket?): String? = null
    override fun getClientAliases(keyType: String?, issuers: Array<out Principal>?): Array<String>? = null
}
