package com.arafa.uqsmbrella

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.arafa.uqsmbrella/pcm_player"
    private var audioTrack: AudioTrack? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "init" -> {
                    val sampleRate = call.argument<Int>("sampleRate") ?: 24000
                    initAudioTrack(sampleRate)
                    result.success(true)
                }
                "feed" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    if (bytes != null) {
                        audioTrack?.write(bytes, 0, bytes.size)
                    }
                    result.success(true)
                }
                "flush" -> {
                    audioTrack?.pause()
                    audioTrack?.flush()
                    audioTrack?.play()
                    result.success(true)
                }
                "release" -> {
                    releaseAudioTrack()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun initAudioTrack(sampleRate: Int) {
        releaseAudioTrack()
        val minBuf = AudioTrack.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        audioTrack = AudioTrack(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build(),
            AudioFormat.Builder()
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setSampleRate(sampleRate)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                .build(),
            minBuf * 2,
            AudioTrack.MODE_STREAM,
            AudioManager.AUDIO_SESSION_ID_GENERATE
        )
        audioTrack?.play()
    }

    private fun releaseAudioTrack() {
        try {
            audioTrack?.stop()
            audioTrack?.release()
        } catch (_: Exception) {}
        audioTrack = null
    }

    override fun onDestroy() {
        releaseAudioTrack()
        super.onDestroy()
    }
}
