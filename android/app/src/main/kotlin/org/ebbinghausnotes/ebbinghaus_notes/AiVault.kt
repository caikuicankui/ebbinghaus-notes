package org.ebbinghausnotes.ebbinghaus_notes

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

object AiVault {
    private const val alias = "ebbinghaus.ai.v1"

    fun register(context: Context, messenger: BinaryMessenger) {
        val prefs = context.getSharedPreferences(alias, Context.MODE_PRIVATE)
        MethodChannel(messenger, "ebbinghaus/ai", nullCodec(), messenger.makeBackgroundTaskQueue())
            .setMethodCallHandler { call, result ->
                try {
                    val saved = prefs.getString("config", null)
                    fun decrypt(): JSONObject {
                        if (saved == null) return JSONObject()
                        val bytes = Base64.decode(saved, Base64.NO_WRAP)
                        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes, 0, 12))
                        return JSONObject(String(cipher.doFinal(bytes, 12, bytes.size - 12), Charsets.UTF_8))
                    }
                    when (call.method) {
                        "read" -> {
                            val data = decrypt()
                            result.success(mapOf("enabled" to data.optBoolean("enabled"),
                                "endpoint" to data.optString("endpoint"), "model" to data.optString("model")))
                        }
                        "token" -> {
                            val data = decrypt()
                            check(data.optBoolean("enabled") && data.getString("endpoint") == call.argument<String>("endpoint")
                                && data.getString("model") == call.argument<String>("model"))
                            result.success(data.getString("token"))
                        }
                        "save" -> {
                            val data = JSONObject(call.arguments as Map<*, *>)
                            if (data.getString("token").isEmpty()) {
                                val old = decrypt()
                                if (old.optString("endpoint") == data.getString("endpoint"))
                                    data.put("token", old.optString("token"))
                            }
                            check(!data.getBoolean("enabled") || data.getString("token").isNotBlank())
                            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                            cipher.init(Cipher.ENCRYPT_MODE, key())
                            check(cipher.iv.size == 12)
                            val encrypted = cipher.iv + cipher.doFinal(data.toString().toByteArray(Charsets.UTF_8))
                            check(prefs.edit().putString("config", Base64.encodeToString(encrypted, Base64.NO_WRAP)).commit())
                            result.success(null)
                        }
                        "clear" -> {
                            check(prefs.edit().clear().commit())
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) { result.error("ai_storage", null, null) }
            }
    }

    private fun nullCodec() = io.flutter.plugin.common.StandardMethodCodec.INSTANCE

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        gen.init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        return gen.generateKey()
    }
}
