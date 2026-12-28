package org.ebbinghausnotes.ebbinghaus_notes

import android.app.AlertDialog
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.text.InputType
import android.view.View
import android.view.WindowManager
import android.widget.EditText
import android.widget.LinearLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import java.security.SecureRandom
import java.util.concurrent.Executors
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec
import android.util.Base64

internal class AppLock(private val host: MainActivity) {
    private val store = host.getSharedPreferences("application_lock", 0)
    private val enabled get() = store.contains("hash")
    private val worker = Executors.newSingleThreadExecutor()
    private var dialog: AlertDialog? = null
    private var prompt: CancellationSignal? = null
    private var pending: MethodChannel.Result? = null
    private var generation = 0
    private var active = false
    private var locked = false

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "ebbinghaus/lock").setMethodCallHandler { call, reply ->
            when (call.method) {
                "state" -> reply.success(mapOf("enabled" to enabled, "bio" to store.getBoolean("bio", false),
                    "supported" to (Build.VERSION.SDK_INT >= 28)))
                "enable", "change", "disable", "bio" -> {
                    if (!active || locked || pending != null || (call.method == "enable") == enabled) {
                        reply.success(false)
                    } else {
                        pending = reply
                        secure(true)
                        if (!enabled) editor(true) else editor(false) {
                            when (call.method) {
                                "change" -> editor(true)
                                "disable" -> finish(store.edit().clear().commit())
                                "bio" -> if (store.getBoolean("bio", false)) {
                                    finish(store.edit().putBoolean("bio", false).commit())
                                } else biometrics { finish(store.edit().putBoolean("bio", true).commit()) }
                            }
                        }
                    }
                }
                else -> reply.notImplemented()
            }
        }
    }

    private fun secure(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_SECURE
        if (on) host.window.addFlags(flag) else host.window.clearFlags(flag)
    }

    private fun conceal(hide: Boolean) {
        host.findViewById<View>(android.R.id.content).visibility = if (hide) View.INVISIBLE else View.VISIBLE
    }

    fun foreground() {
        active = true
        locked = enabled
        secure(enabled)
        conceal(locked)
        if (locked) editor(false) { unlock() }
    }

    fun background() {
        active = false
        generation++
        locked = enabled
        if (locked) conceal(true)
        prompt?.cancel()
        prompt = null
        dialog?.dismiss()
        dialog = null
        finish(false)
    }

    fun close() {
        background()
        worker.shutdown()
    }

    private fun finish(ok: Boolean) {
        pending?.success(ok)
        pending = null
        secure(enabled)
    }

    private fun unlock() {
        if (!active) return
        locked = false
        dialog?.dismiss()
        dialog = null
        conceal(false)
    }

    private fun input(label: Int) = EditText(host).apply {
        hint = host.getString(label)
        inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
        isSingleLine = true
        isSaveEnabled = false
        if (Build.VERSION.SDK_INT >= 26) importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO
    }

    private fun editor(create: Boolean, verified: () -> Unit = {}) {
        val field = input(if (create) R.string.lock_new else R.string.lock_password)
        val confirm = input(R.string.lock_repeat)
        val content = LinearLayout(host).apply {
            orientation = LinearLayout.VERTICAL
            addView(field)
            if (create) addView(confirm)
        }
        val builder = AlertDialog.Builder(host).setTitle(R.string.lock_title).setView(content)
            .setPositiveButton(android.R.string.ok, null).setCancelable(false)
        if (!locked) builder.setNegativeButton(android.R.string.cancel) { _, _ -> finish(false) }
        if (locked && store.getBoolean("bio", false) && Build.VERSION.SDK_INT >= 28)
            builder.setNeutralButton(R.string.lock_bio, null)
        val box = builder.create()
        dialog = box
        box.window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        box.show()
        box.getButton(AlertDialog.BUTTON_NEUTRAL)?.setOnClickListener { biometrics { unlock() } }
        val epoch = generation
        box.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener {
            if (!create && store.getLong("until", 0L) > System.currentTimeMillis()) {
                field.setError(host.getString(R.string.lock_wait))
                return@setOnClickListener
            }
            val chars = field.text.toString().toCharArray()
            if (create && (chars.size < 8 || !field.text.toString().contentEquals(confirm.text))) {
                chars.fill('\u0000')
                confirm.setError(host.getString(R.string.lock_invalid))
                return@setOnClickListener
            }
            box.getButton(AlertDialog.BUTTON_POSITIVE).isEnabled = false
            worker.execute {
                val salt = if (create) ByteArray(16).also { SecureRandom().nextBytes(it) }
                    else Base64.decode(store.getString("salt", ""), Base64.NO_WRAP)
                val modern = if (create) Build.VERSION.SDK_INT >= 26 else store.getBoolean("modern", false)
                val spec = PBEKeySpec(chars, salt, if (modern) 600000 else 1300000, 256)
                chars.fill('\u0000')
                val hash = try {
                    SecretKeyFactory.getInstance(if (modern) "PBKDF2WithHmacSHA256" else "PBKDF2WithHmacSHA1")
                        .generateSecret(spec).encoded
                } catch (_: Exception) { null } finally { spec.clearPassword() }
                host.runOnUiThread {
                    if (epoch != generation || !box.isShowing) return@runOnUiThread
                    box.getButton(AlertDialog.BUTTON_POSITIVE).isEnabled = true
                    if (hash == null) {
                        field.setError(host.getString(R.string.lock_error))
                    } else if (create) {
                        val ok = store.edit().putString("salt", Base64.encodeToString(salt, Base64.NO_WRAP))
                            .putString("hash", Base64.encodeToString(hash, Base64.NO_WRAP)).putBoolean("modern", modern).commit()
                        box.dismiss()
                        finish(ok)
                    } else if (MessageDigest.isEqual(hash, Base64.decode(store.getString("hash", ""), Base64.NO_WRAP))) {
                        store.edit().remove("failures").remove("until").commit()
                        box.dismiss()
                        verified()
                    } else {
                        val failures = (store.getInt("failures", 0) + 1).coerceAtMost(16)
                        val delay = if (failures < 5) 0L else (30000L shl (failures - 5)).coerceAtMost(3600000L)
                        store.edit().putInt("failures", failures).putLong("until", System.currentTimeMillis() + delay).commit()
                        field.text.clear()
                        field.setError(host.getString(if (delay == 0L) R.string.lock_wrong else R.string.lock_wait))
                    }
                }
            }
        }
    }

    private fun biometrics(success: () -> Unit) {
        if (Build.VERSION.SDK_INT < 28 || prompt != null) return
        val epoch = generation
        val signal = CancellationSignal()
        prompt = signal
        BiometricPrompt.Builder(host).setTitle(host.getString(R.string.lock_bio))
            .setNegativeButton(host.getString(android.R.string.cancel), host.mainExecutor) { _, _ ->
                prompt = null
                if (!locked && epoch == generation) finish(false)
            }.build().authenticate(signal, host.mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                    prompt = null
                    if (epoch == generation && active) success()
                }
                override fun onAuthenticationError(code: Int, message: CharSequence) {
                    prompt = null
                    if (epoch == generation && active) {
                        android.widget.Toast.makeText(host, message, android.widget.Toast.LENGTH_SHORT).show()
                        if (!locked) finish(false)
                    }
                }
            })
    }
}
