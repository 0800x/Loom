package app.loom.messenger

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyStore
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.Mac
import javax.crypto.SecretKey
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

/** Optional secondary vault wrapper. Never handles an account identity key. */
internal object LoomPin {
    private const val ALIAS = "loom.app_lock.pin.v1"

    private fun pepper(create: Boolean): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(ALIAS, null) as? SecretKey
        if (existing != null) return existing
        check(create)
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_HMAC_SHA256, "AndroidKeyStore").run {
            init(KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN)
                .setDigests(KeyProperties.DIGEST_SHA256).setKeySize(256).build())
            generateKey()
        }
    }

    // Called on worker thread. Encoding: salt (16), nonce (12), wrapped key (48).
    fun transform(pin: ByteArray, data: ByteArray, create: Boolean): ByteArray {
        require(data.size == if (create) 32 else 76)
        val salt = if (create) ByteArray(16).also { SecureRandom().nextBytes(it) }
            else data.copyOfRange(0, 16)
        val digits = CharArray(pin.size) { ('0'.code + pin[it].toInt()).toChar() }
        val spec = PBEKeySpec(digits, salt, 600000, 256)
        digits.fill('\u0000')
        val stretched = try {
            SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
        } finally { spec.clearPassword() }
        val bytes = try {
            Mac.getInstance("HmacSHA256").run { init(pepper(create)); doFinal(stretched) }
        } finally { stretched.fill(0) }
        try {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            val key = SecretKeySpec(bytes, "AES")
            if (create) cipher.init(Cipher.ENCRYPT_MODE, key)
            else cipher.init(Cipher.DECRYPT_MODE, key, GCMParameterSpec(128, data, 16, 12))
            cipher.updateAAD(ALIAS.toByteArray())
            return if (create) salt + cipher.iv + cipher.doFinal(data)
                else cipher.doFinal(data, 28, 48)
        } finally { bytes.fill(0) }
    }
}
