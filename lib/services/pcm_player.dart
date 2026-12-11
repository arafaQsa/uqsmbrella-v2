import 'dart:typed_data';

import 'package:flutter/services.dart';

/// مشغّل PCM أصلي (AudioTrack في Kotlin) عبر MethodChannel.
/// يدعم التدفق المستمر بدون تقطيع، وتفريغ الصوت فوراً عند المقاطعة (barge-in).
class PcmPlayer {
  static const MethodChannel _channel = MethodChannel('uqsmbrella/pcm_player');

  Future<void> init(int sampleRate) =>
      _channel.invokeMethod<void>('init', {'sampleRate': sampleRate});

  /// يضيف مقطعاً إلى طابور التشغيل (لا ينتظر انتهاء تشغيله).
  Future<void> write(Uint8List pcm) => _channel.invokeMethod<void>('write', pcm);

  /// يمسح كل ما لم يُشغَّل بعد.
  Future<void> flush() => _channel.invokeMethod<void>('flush');

  Future<void> release() => _channel.invokeMethod<void>('release');
}
