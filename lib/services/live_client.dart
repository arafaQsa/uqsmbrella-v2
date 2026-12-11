import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:web_socket_channel/web_socket_channel.dart';

import '../config.dart';

class LiveException implements Exception {
  LiveException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// عميل WebSocket لـ Gemini Live API (BidiGenerateContent).
class LiveClient {
  LiveClient({required this.apiKey, required this.model});

  final String apiKey;
  final String model;

  void Function(Uint8List pcm24k)? onAudio;
  void Function(String text)? onText;
  void Function()? onInterrupted;
  void Function()? onTurnComplete;
  void Function(int? code, String? reason)? onClosed;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _sub;
  Completer<void>? _setupDone;
  bool _closed = false;

  bool get isOpen => !_closed && _channel != null;

  Future<void> connect() async {
    final uri = Uri.parse(
      '${AppConfig.endpoint}?key=${Uri.encodeQueryComponent(apiKey)}',
    );
    final channel = WebSocketChannel.connect(uri);
    _channel = channel;

    try {
      await channel.ready.timeout(const Duration(seconds: 12));
    } catch (_) {
      await _shutdown();
      throw LiveException('تعذّر الاتصال بخادم Gemini. تحقق من الإنترنت.');
    }

    final setupDone = Completer<void>();
    _setupDone = setupDone;
    _sub = channel.stream.listen(
      _onData,
      onError: (Object e) => _failSetup('انقطع الاتصال: $e'),
      onDone: _onDone,
      cancelOnError: false,
    );

    _send({
      'setup': {
        'model': model,
        'generationConfig': {
          'responseModalities': ['AUDIO'],
          'speechConfig': {
            'voiceConfig': {
              'prebuiltVoiceConfig': {'voiceName': AppConfig.voiceName},
            },
          },
        },
        'systemInstruction': {
          'parts': [
            {'text': AppConfig.systemInstruction},
          ],
        },
        'outputAudioTranscription': <String, dynamic>{},
      },
    });

    try {
      await setupDone.future.timeout(const Duration(seconds: 12));
    } on TimeoutException {
      await _shutdown();
      throw LiveException('انتهت مهلة بدء الجلسة.');
    } on LiveException {
      await _shutdown();
      rethrow;
    }
  }

  void sendAudio(Uint8List pcm16k) {
    _send({
      'realtimeInput': {
        'audio': {
          'data': base64Encode(pcm16k),
          'mimeType': 'audio/pcm;rate=${AppConfig.micSampleRate}',
        },
      },
    });
  }

  void sendText(String text) {
    _send({
      'realtimeInput': {'text': text},
    });
  }

  Future<void> close() => _shutdown();

  // ---------------------------------------------------------------------------

  void _send(Map<String, dynamic> message) {
    if (!isOpen) return;
    try {
      _channel!.sink.add(jsonEncode(message));
    } catch (_) {
      // القناة أُغلقت أثناء الإرسال؛ سيتولى onDone الأمر.
    }
  }

  void _onData(dynamic data) {
    final String raw;
    if (data is String) {
      raw = data;
    } else if (data is List<int>) {
      // Gemini يرسل JSON داخل إطارات ثنائية (binary frames).
      raw = utf8.decode(data, allowMalformed: true);
    } else {
      return;
    }

    final Map<String, dynamic> msg;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      msg = decoded;
    } catch (_) {
      return;
    }

    if (msg.containsKey('setupComplete') || msg.containsKey('setup_complete')) {
      final c = _setupDone;
      if (c != null && !c.isCompleted) c.complete();
      return;
    }

    final sc = _pick(msg, 'serverContent', 'server_content');
    if (sc is Map) {
      final turn = _pick(sc, 'modelTurn', 'model_turn');
      if (turn is Map && turn['parts'] is List) {
        for (final part in (turn['parts'] as List)) {
          if (part is! Map) continue;
          final inline = _pick(part, 'inlineData', 'inline_data');
          if (inline is Map) {
            final mime = (inline['mimeType'] ?? inline['mime_type'] ?? '').toString();
            final b64 = inline['data'];
            if (b64 is String && mime.startsWith('audio/')) {
              try {
                onAudio?.call(base64Decode(b64));
              } catch (_) {}
            }
          }
        }
      }

      final out = _pick(sc, 'outputTranscription', 'output_transcription');
      if (out is Map && out['text'] is String) {
        onText?.call(out['text'] as String);
      }

      if (sc['interrupted'] == true) onInterrupted?.call();
      if ((_pick(sc, 'turnComplete', 'turn_complete')) == true) {
        onTurnComplete?.call();
      }
    }
  }

  dynamic _pick(Map m, String camel, String snake) => m[camel] ?? m[snake];

  void _failSetup(String message) {
    final c = _setupDone;
    if (c != null && !c.isCompleted) c.completeError(LiveException(message));
  }

  void _onDone() {
    final code = _channel?.closeCode;
    final reason = _channel?.closeReason;
    final wasClosed = _closed;
    _closed = true;

    String msg = 'أُغلق الاتصال';
    if (reason != null && reason.isNotEmpty) {
      msg = reason;
    } else if (code != null) {
      msg = 'أُغلق الاتصال (الرمز $code)';
    }
    _failSetup(msg);

    if (!wasClosed) onClosed?.call(code, reason);
  }

  Future<void> _shutdown() async {
    if (_closed && _channel == null) return;
    _closed = true;
    final sub = _sub;
    final ch = _channel;
    _sub = null;
    _channel = null;
    try {
      await sub?.cancel();
    } catch (_) {}
    try {
      await ch?.sink.close(1000);
    } catch (_) {}
  }
}
