package app.onset

import android.app.Activity
import android.content.Context
import android.media.AudioManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

/**
 * Reversible per-window brightness and media stream volume bridge for
 * fullscreen video swipe gestures. Does not write persistent system settings.
 */
class ScreenControlBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL_NAME).apply {
        setMethodCallHandler(this@ScreenControlBridge)
    }

    private val audioManager: AudioManager?
        get() = activity.applicationContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getVolume" -> result.success(currentVolume())
            "setVolume" -> {
                val value = (call.arguments as? Number)?.toDouble()
                if (value == null || !value.isFinite()) {
                    result.error("invalid_args", "Volume must be a finite number", null)
                    return
                }
                setVolume(value)
                result.success(null)
            }
            "getBrightness" -> result.success(currentBrightness())
            "setBrightness" -> {
                val value = (call.arguments as? Number)?.toDouble()
                if (value == null || !value.isFinite()) {
                    result.error("invalid_args", "Brightness must be a finite number", null)
                    return
                }
                setBrightness(value)
                result.success(null)
            }
            "resetBrightness" -> {
                resetBrightness()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun currentVolume(): Double {
        val manager = audioManager ?: return 0.5
        val max = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        if (max <= 0) return 0.0
        val current = manager.getStreamVolume(AudioManager.STREAM_MUSIC)
        return (current.toDouble() / max.toDouble()).coerceIn(0.0, 1.0)
    }

    private fun setVolume(value: Double) {
        val manager = audioManager ?: return
        val max = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        if (max <= 0) return
        val clamped = value.coerceIn(0.0, 1.0)
        val index = (clamped * max).roundToInt().coerceIn(0, max)
        runCatching {
            manager.setStreamVolume(AudioManager.STREAM_MUSIC, index, 0)
        }
    }

    private fun currentBrightness(): Double {
        val windowValue = activity.window?.attributes?.screenBrightness
        if (windowValue != null && windowValue >= 0f) {
            return windowValue.toDouble().coerceIn(0.0, 1.0)
        }
        val systemValue = runCatching {
            Settings.System.getInt(
                activity.contentResolver,
                Settings.System.SCREEN_BRIGHTNESS,
                128,
            )
        }.getOrDefault(128)
        return (systemValue / 255.0).coerceIn(0.0, 1.0)
    }

    private fun setBrightness(value: Double) {
        val target = value.toFloat().coerceIn(0.01f, 1.0f)
        activity.runOnUiThread {
            val window = activity.window ?: return@runOnUiThread
            val attrs = window.attributes
            attrs.screenBrightness = target
            window.attributes = attrs
        }
    }

    private fun resetBrightness() {
        activity.runOnUiThread {
            val window = activity.window ?: return@runOnUiThread
            val attrs = window.attributes
            if (attrs.screenBrightness != WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE) {
                attrs.screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
                window.attributes = attrs
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }

    companion object {
        private const val CHANNEL_NAME = "onset/screen-control"
    }
}
