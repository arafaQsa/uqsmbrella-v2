package com.arafa.uqsmbrella

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit

/**
 * مشغّل PCM 16-bit Mono مبني على AudioTrack (وضع STREAM) لتفادي حزم التشغيل القديمة.
 *
 * - الكتابة تتم في خيط خلفي بقطع صغيرة (~20ms) كي لا تُحجب واجهة التطبيق.
 * - flush() يمسح الطابور ويفرّغ مخزن AudioTrack فوراً (دعم المقاطعة / barge-in).
 */
class PcmPlayer(messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, CHANNEL).also {
        it.setMethodCallHandler(this)
    }

    private class Chunk(val data: ByteArray, val gen: Int)

    private val lock = Any()
    private val queue = LinkedBlockingQueue<Chunk>()

    @Volatile private var generation = 0
    @Volatile private var running = false
    private var track: AudioTrack? = null
    private var worker: Thread? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "init" -> {
                    start(call.argument<Int>("sampleRate") ?: 24000)
                    result.success(null)
                }
                "write" -> {
                    val data = call.arguments as? ByteArray
                    if (data != null) enqueue(data)
                    result.success(null)
                }
                "flush" -> {
                    flush()
                    result.success(null)
                }
                "release" -> {
                    release()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("pcm_player", e.message, null)
        }
    }

    private fun start(sampleRate: Int) {
        release()

        val minBuf = AudioTrack.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        // ~200ms من الصوت كحد أدنى لتفادي التقطيع مع بقاء زمن الاستجابة قصيراً.
        val bufferBytes = maxOf(minBuf * 2, sampleRate * 2 / 5)

        val t = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setSampleRate(sampleRate)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setBufferSizeInBytes(bufferBytes)
            .setTransferMode(AudioTrack.MODE_STREAM)
            .build()

        synchronized(lock) {
            track = t
            generation++
            queue.clear()
        }
        t.play()

        running = true
        worker = Thread({ runWorker(t) }, "uqsmbrella-pcm-writer").also {
            it.isDaemon = true
            it.start()
        }
    }

    private fun enqueue(data: ByteArray) {
        if (!running) return
        queue.offer(Chunk(data, generation))
    }

    private fun runWorker(t: AudioTrack) {
        while (running) {
            var chunk: Chunk? = null
            try {
                chunk = queue.poll(100, TimeUnit.MILLISECONDS)
            } catch (e: InterruptedException) {
                break
            }
            if (chunk == null) continue

            try {
                var offset = 0
                while (running && offset < chunk.data.size && chunk.gen == generation) {
                    val n = minOf(WRITE_BYTES, chunk.data.size - offset)
                    val written = t.write(chunk.data, offset, n)
                    if (written <= 0) break
                    offset += written
                }
                // حدثت مقاطعة أثناء الكتابة: نتخلص مما كُتب للتو من الصوت القديم.
                if (running && chunk.gen != generation) purge(t)
            } catch (e: Exception) {
                // المسار أُغلق أثناء الكتابة؛ نتجاهل.
            }
        }
    }

    private fun purge(t: AudioTrack) {
        synchronized(lock) {
            if (track === t) {
                try {
                    t.pause()
                    t.flush()
                    t.play()
                } catch (e: IllegalStateException) {
                }
            }
        }
    }

    private fun flush() {
        synchronized(lock) {
            generation++
            queue.clear()
            track?.let {
                try {
                    it.pause()
                    it.flush()
                    it.play()
                } catch (e: IllegalStateException) {
                }
            }
        }
    }

    private fun release() {
        running = false
        val w = worker
        worker = null
        synchronized(lock) {
            generation++
            queue.clear()
            track?.let {
                try {
                    it.pause()
                    it.flush()
                    it.stop()
                } catch (e: IllegalStateException) {
                }
                it.release()
            }
            track = null
        }
        w?.interrupt()
    }

    fun dispose() {
        release()
        channel.setMethodCallHandler(null)
    }

    companion object {
        private const val CHANNEL = "uqsmbrella/pcm_player"

        // 960 بايت = 480 عينة = 20ms عند 24kHz.
        private const val WRITE_BYTES = 960
    }
}
