package com.otisexecutionsystems.chaseingreen

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import com.google.crypto.tink.subtle.Ed25519Sign
import java.security.KeyStore
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal fun robinhoodPublicKey(seed: ByteArray): String {
    require(seed.size == 32)
    val pair = Ed25519Sign.KeyPair.newKeyPairFromSeed(seed)
    return Base64.getEncoder().encodeToString(pair.publicKey)
}

// One encrypted, resumable draft per opaque onboarding owner. Never persist API keys.
internal class RobinhoodDraft(context: Context, private val owner: String) {
    init { require(validPlayBinding(owner)) }
    private val files = context.getSharedPreferences("robinhood_pending", Context.MODE_PRIVATE)
    private val alias = "chase.robinhood.draft.v1"

    private fun key(create: Boolean): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        check(create)
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(KeyGenParameterSpec.Builder(alias,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256).build())
        return generator.generateKey()
    }

    private fun read(): ByteArray? {
        val bytes = Base64.getDecoder().decode(files.getString(owner, null) ?: return null)
        require(bytes.size == 12 + 32 + 16)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(false), GCMParameterSpec(128, bytes, 0, 12))
        cipher.updateAAD(owner.toByteArray())
        return cipher.doFinal(bytes, 12, bytes.size - 12)
    }

    fun publicKey(create: Boolean): String? = synchronized(lock) {
        val existing = read()
        if (existing == null && !create) return@synchronized null
        val seed = existing ?: Ed25519Sign.KeyPair.newKeyPair().privateKey
        try {
            if (existing == null) {
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(Cipher.ENCRYPT_MODE, key(true))
                check(cipher.iv.size == 12)
                cipher.updateAAD(owner.toByteArray())
                val encrypted = Base64.getEncoder().encodeToString(cipher.iv + cipher.doFinal(seed))
                check(files.edit().putString(owner, encrypted).commit())
            }
            robinhoodPublicKey(seed)
        } finally { seed.fill(0) }
    }

    fun submissionKey(expected: String): String = synchronized(lock) {
        val seed = checkNotNull(read())
        try {
            check(robinhoodPublicKey(seed) == expected)
            Base64.getEncoder().encodeToString(seed)
        } finally { seed.fill(0) }
    }

    fun discard(expected: String) = synchronized(lock) {
        check(publicKey(false) == expected)
        check(files.edit().remove(owner).commit())
    }

    private companion object { val lock = Any() }
}
