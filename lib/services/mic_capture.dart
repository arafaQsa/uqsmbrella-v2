import 'dart:async';
import 'dart:typed_data';

import 'package:record/record.dart';

import '../config.dart';

/// التقاط صوت الميكروفون كـ PCM 16-bit / 16kHz / Mono على شكل Stream.
class MicCapture {
  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;

  Future<void> start(void Function(Uint8List chunk) onChunk) async {
    final stream = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: AppConfig.micSampleRate,
        numChannels: 1,
        echoCancel: true,
        noiseSuppress: true,
        autoGain: false,
      ),
    );
    _sub = stream.listen(onChunk);
  }

  Future<void> stop() async {
    try {
      await _sub?.cancel();
    } catch (_) {}
    _sub = null;
    try {
      if (await _recorder.isRecording()) {
        await _recorder.stop();
      }
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _recorder.dispose();
    } catch (_) {}
  }
}
