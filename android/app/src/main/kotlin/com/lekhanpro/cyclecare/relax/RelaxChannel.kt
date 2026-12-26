package com.lekhanpro.cyclecare.relax

import android.content.Context
import android.content.Intent
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The channel `cyclecare/relax` between lib/features/relax and RelaxService.
 *
 * Dart sends play, update, pause, resume, stop and asks for the current
 * state; the service answers every change with a "state" call. Commands are
 * handed to the service as intents, so the service owns all playback and
 * keeps going when the Flutter engine is gone.
 */
object RelaxChannel {
    private const val NAME = "cyclecare/relax"

    fun register(messenger: BinaryMessenger, context: Context) {
        val app = context.applicationContext
        val channel = MethodChannel(messenger, NAME)
        RelaxService.listener = { state -> channel.invokeMethod("state", state) }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "available" -> result.success(true)
                "state" -> result.success(RelaxService.lastState)
                "play" -> {
                    val intent = commandIntent(app, RelaxService.ACTION_PLAY, call)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        app.startForegroundService(intent)
                    } else {
                        app.startService(intent)
                    }
                    result.success(null)
                }
                "update" -> send(app, commandIntent(app, RelaxService.ACTION_UPDATE, call), result)
                "pause" -> send(app, RelaxService.intent(app, RelaxService.ACTION_PAUSE), result)
                "resume" -> send(app, RelaxService.intent(app, RelaxService.ACTION_RESUME), result)
                "stop" -> send(app, RelaxService.intent(app, RelaxService.ACTION_STOP), result)
                else -> result.notImplemented()
            }
        }
    }

    private fun send(context: Context, intent: Intent, result: MethodChannel.Result) {
        intent.putExtra("fromApp", true)
        try {
            context.startService(intent)
            result.success(null)
        } catch (e: IllegalStateException) {
            result.error("background", e.message, null)
        }
    }

    private fun commandIntent(context: Context, action: String, call: MethodCall): Intent {
        val intent = RelaxService.intent(context, action).putExtra("fromApp", true)
        @Suppress("UNCHECKED_CAST")
        val layers = call.argument<List<Map<String, Any?>>>("layers") ?: emptyList()
        intent.putExtra("ids", layers.map { it["id"] as String }.toTypedArray())
        intent.putExtra("paths", layers.map { it["path"] as String }.toTypedArray())
        intent.putExtra("gains", layers.map { (it["gain"] as Number).toFloat() }.toFloatArray())
        intent.putExtra("frames", layers.map { (it["frames"] as Number).toInt() }.toIntArray())
        intent.putExtra("pads", layers.map { (it["pad"] as Number).toInt() }.toIntArray())
        intent.putExtra("title", call.argument<String>("title"))
        call.argument<Number>("timerMs")?.let { intent.putExtra("timerMs", it.toLong()) }
        call.argument<Number>("fadeMs")?.let { intent.putExtra("fadeMs", it.toLong()) }
        intent.putExtra("restartTimer", call.argument<Boolean>("restartTimer") ?: false)
        return intent
    }
}
