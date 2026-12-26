package com.lekhanpro.cyclecare.relax

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Build
import android.util.Log
import java.nio.ByteOrder
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.tanh

/** One sound to play: a file made by tool/sounds and where its loop sits. */
data class LayerSpec(
    val id: String,
    val path: String,
    val gain: Float,
    val frames: Int,
    val pad: Int,
)

/**
 * Mixes up to three looping sounds into one AudioTrack.
 *
 * Each file is decoded once into memory (24 s of 16-bit mono at 32 kHz is
 * 1.5 MB), and its loop, frames pad to pad + frames, is played round and
 * round, so there is no gap and no seek at the join. Every change of level is
 * smoothed sample by sample: a layer fading in or out, a slider, a pause, the
 * sleep timer's fade. Nothing ever steps, so nothing clicks.
 *
 * The sleep timer counts sound actually played, so a pause pauses it.
 */
class RelaxEngine(private val onTimerEnded: () -> Unit) {
    private class Layer(val id: String, val pcm: ShortArray, @Volatile var target: Float) {
        var gain = 0f
        var position = 0
    }

    private val layers = CopyOnWriteArrayList<Layer>()
    private val decoded = ConcurrentHashMap<String, ShortArray>()
    private val decoder = Executors.newSingleThreadExecutor()
    private val lock = Object()

    @Volatile private var running = true
    @Volatile private var paused = false
    @Volatile private var duck = 1f
    @Volatile private var timerFrames = -1L
    @Volatile private var fadeFrames = 0L
    @Volatile private var playedFrames = 0L
    @Volatile private var timerEnded = false

    private var master = 0f
    private var thread: Thread? = null
    private var track: AudioTrack? = null

    val remainingMs: Long?
        get() = if (timerFrames < 0) null else max(0L, (timerFrames - playedFrames) * 1000L / RATE)

    /** Starts playing [specs] from silence, with a new timer. */
    fun start(specs: List<LayerSpec>, timerMs: Long?, fadeMs: Long?) {
        setTimer(timerMs, fadeMs)
        setLayers(specs)
        synchronized(lock) {
            paused = false
            lock.notifyAll()
        }
        if (thread == null) {
            thread = Thread(::run, "RelaxEngine").apply {
                priority = Thread.MAX_PRIORITY
                start()
            }
        }
    }

    fun setTimer(timerMs: Long?, fadeMs: Long?) {
        playedFrames = 0
        timerEnded = false
        fadeFrames = (fadeMs ?: 0L) * RATE / 1000
        timerFrames = if (timerMs == null || timerMs <= 0) -1 else timerMs * RATE / 1000
    }

    /** Fades in new sounds, fades out those left out, and moves the rest to
     *  their new level. Decoding happens off the audio thread. */
    fun setLayers(specs: List<LayerSpec>) {
        val wanted = specs.associateBy { it.id }
        for (layer in layers) layer.target = wanted[layer.id]?.gain ?: 0f
        for (spec in specs) {
            if (layers.any { it.id == spec.id }) continue
            decoder.execute {
                val pcm = decoded.getOrPut(spec.path) { decodeLoop(spec) }
                if (pcm.isNotEmpty() && layers.none { it.id == spec.id }) {
                    layers.add(Layer(spec.id, pcm, spec.gain))
                }
            }
        }
    }

    fun pause() {
        paused = true
    }

    fun resume() {
        synchronized(lock) {
            paused = false
            lock.notifyAll()
        }
    }

    /** Down to [level] while another app speaks briefly, back to 1 after. */
    fun duck(level: Float) {
        duck = level
    }

    fun release() {
        running = false
        synchronized(lock) { lock.notifyAll() }
        thread?.join(500)
        thread = null
        decoder.shutdownNow()
        layers.clear()
        decoded.clear()
    }

    private fun buildTrack(): AudioTrack {
        val minimum = AudioTrack.getMinBufferSize(
            RATE, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT,
        )
        return AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(RATE)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build(),
            )
            // A fifth of a second: small enough for a slider to answer at
            // once, large enough not to starve with the screen off.
            .setBufferSizeInBytes(max(minimum, RATE / 5 * 2))
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()
    }

    private fun run() {
        val out = ShortArray(BLOCK)
        val layerStep = 1f - exp(-1.0 / (0.08 * RATE)).toFloat()
        val masterStep = 1f - exp(-1.0 / (0.25 * RATE)).toFloat()
        val audio = try {
            buildTrack()
        } catch (e: Exception) {
            Log.w(TAG, "No audio track", e)
            return
        }
        track = audio
        audio.play()
        try {
            while (running) {
                val masterTarget = if (paused) 0f else duck * fadeGain()
                for (i in 0 until BLOCK) {
                    master += (masterTarget - master) * masterStep
                    var sum = 0f
                    for (layer in layers) {
                        layer.gain += (layer.target - layer.gain) * layerStep
                        sum += layer.pcm[layer.position] * layer.gain
                        layer.position++
                        if (layer.position == layer.pcm.size) layer.position = 0
                    }
                    out[i] = (softLimit(sum / 32768f * master) * 32767f).toInt().toShort()
                }
                audio.write(out, 0, BLOCK)
                // Layers that have faded out are dropped.
                layers.removeAll { it.target == 0f && it.gain < 1e-4f }
                if (!paused) {
                    playedFrames += BLOCK
                    if (timerFrames >= 0 && playedFrames >= timerFrames && !timerEnded) {
                        timerEnded = true
                        onTimerEnded()
                    }
                }
                if (paused && master < 1e-4f) {
                    audio.pause()
                    synchronized(lock) {
                        while (paused && running) lock.wait()
                    }
                    if (running) audio.play()
                }
            }
        } catch (e: InterruptedException) {
            // Released.
        } finally {
            try {
                audio.pause()
                audio.flush()
            } catch (_: IllegalStateException) {
            }
            audio.release()
            track = null
        }
    }

    /** The sleep timer's fade, the same curve as sleepFadeGain in Dart. */
    private fun fadeGain(): Float {
        if (timerFrames < 0) return 1f
        val remaining = timerFrames - playedFrames
        return fadeGain(remaining, fadeFrames)
    }

    companion object {
        private const val TAG = "RelaxEngine"
        const val RATE = 32000
        private const val BLOCK = 512

        fun fadeGain(remaining: Long, fade: Long): Float {
            if (remaining <= 0) return 0f
            if (fade <= 0 || remaining >= fade) return 1f
            val x = remaining.toFloat() / fade
            return x * x
        }

        /** Gentle above 0.8, never past 1, so three loud layers never clip. */
        private fun softLimit(x: Float): Float {
            val level = abs(x)
            if (level <= 0.8f) return x
            val bent = 0.8f + 0.2f * tanh((level - 0.8f) / 0.2f)
            return if (x < 0) -bent else bent
        }

        /**
         * Decodes the file and returns just the loop. The file holds pad
         * frames of the loop before and after it; any frames in a row of the
         * padded signal are a seamless loop, so a decoder that is a few frames
         * early or late still joins cleanly.
         */
        fun decodeLoop(spec: LayerSpec): ShortArray {
            val all = decode(spec.path, spec.frames + 2 * spec.pad + 4096)
            if (all.isEmpty()) return all
            if (all.size >= spec.pad + spec.frames) {
                return all.copyOfRange(spec.pad, spec.pad + spec.frames)
            }
            // Shorter than made: keep what there is and cross the end into
            // the start over 10 ms, so the join is still soft.
            val loop = all.copyOfRange(min(spec.pad, all.size / 4), all.size)
            val cross = min(RATE / 100, loop.size / 2)
            for (i in 0 until cross) {
                val t = i.toFloat() / cross
                val end = loop.size - cross + i
                loop[i] = (loop[i] * t + loop[end] * (1 - t)).toInt().toShort()
            }
            return loop.copyOfRange(0, loop.size - cross)
        }

        private fun decode(path: String, capacity: Int): ShortArray {
            val extractor = MediaExtractor()
            var codec: MediaCodec? = null
            val out = ShortArray(capacity)
            var count = 0
            try {
                extractor.setDataSource(path)
                val format = extractor.getTrackFormat(0)
                extractor.selectTrack(0)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: return ShortArray(0)
                var channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                var float = false
                codec = MediaCodec.createDecoderByType(mime)
                codec.configure(format, null, null, 0)
                codec.start()
                val info = MediaCodec.BufferInfo()
                var inputDone = false
                while (true) {
                    if (!inputDone) {
                        val index = codec.dequeueInputBuffer(10_000)
                        if (index >= 0) {
                            val buffer = codec.getInputBuffer(index)!!
                            val size = extractor.readSampleData(buffer, 0)
                            if (size < 0) {
                                codec.queueInputBuffer(index, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                inputDone = true
                            } else {
                                codec.queueInputBuffer(index, 0, size, extractor.sampleTime, 0)
                                extractor.advance()
                            }
                        }
                    }
                    val index = codec.dequeueOutputBuffer(info, 10_000)
                    if (index == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        val changed = codec.outputFormat
                        channels = changed.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        float = Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
                            changed.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                            changed.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_FLOAT
                    } else if (index >= 0) {
                        val buffer = codec.getOutputBuffer(index)!!
                        buffer.position(info.offset)
                        buffer.limit(info.offset + info.size)
                        buffer.order(ByteOrder.LITTLE_ENDIAN)
                        if (float) {
                            val samples = buffer.asFloatBuffer()
                            while (samples.remaining() >= channels && count < capacity) {
                                out[count++] = (samples.get() * 32767f).toInt().coerceIn(-32768, 32767).toShort()
                                for (c in 1 until channels) samples.get()
                            }
                        } else {
                            val samples = buffer.asShortBuffer()
                            while (samples.remaining() >= channels && count < capacity) {
                                out[count++] = samples.get()
                                for (c in 1 until channels) samples.get()
                            }
                        }
                        codec.releaseOutputBuffer(index, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Could not decode $path", e)
                return ShortArray(0)
            } finally {
                try {
                    codec?.stop()
                } catch (_: IllegalStateException) {
                }
                codec?.release()
                extractor.release()
            }
            return out.copyOf(count)
        }
    }
}
