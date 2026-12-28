package org.ebbinghausnotes.ebbinghaus_notes

import android.content.Context
import android.os.SystemClock
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

object FocusClock {
    fun register(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "ebbinghaus/focus-clock").setMethodCallHandler { call, result ->
            if (call.method == "read") {
                result.success(listOf(Settings.Global.getInt(context.contentResolver, "boot_count", -1), SystemClock.elapsedRealtime()))
            } else {
                result.notImplemented()
            }
        }
    }
}
