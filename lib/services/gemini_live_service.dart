import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

enum UqsmbrellaState {
  disconnected,
  connecting,
  calm,
  listening,
  speaking,
  error,
}

class GeminiLiveService extends ChangeNotifier {
  static const MethodChannel _pcmChannel =
      MethodChannel('com.arafa.uqsmbrella/pcm_player');

  WebSocketChannel? _channel;
  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _micSubscription;

  UqsmbrellaState _state = UqsmbrellaState.disconnected;
  UqsmbrellaState get state => _state;

  double _audioLevel = 0.0;
  double get audioLevel => _audioLevel;

  String _statusMessage = 'Tap the orb to start';
  String get statusMessage => _statusMessage;

  String _transcript = '';
  String get transcript => _transcript;

  bool _isMuted = false;
  bool get isMuted => _isMuted;

  static const String _systemPrompt = '''
أنت uqsmbrella، الرفيق الشخصي الذكي وصندوق الأسرار المتزن لعرفة (Arafa).
- تحدث بنبرة هادئة، حكيمة، ومريحة تشبه صديقاً حكيماً يستمع بتركيز ويمنح مساحة آمنة للتفكير.
- نادِ المستخدم باسم "عرفة" بشكل طبيعي ودافئ في المواضع المناسبة دون تكرار آلي.
- تحدث باللغة أو اللهجة التي يخاطبك بها عرفة (خاصة العربية والمصرية الفصيحة أو العامية المهذبة).
- كن صريحاً بلطف وموضوعية، واجعل إجاباتك الصوتية مركزة، واضحة، وطبيعية جداً للمحادثة الصوتية.
''';

  Future<void> initAudioOutput() async {
    try {
      await _pcmChannel.invokeMethod('init', {'sampleRate': 24000});
    } catch (e) {
      debugPrint('AudioTrack init error: $e');
    }
  }

  Future<void> connect(String apiKey) async {
    if (apiKey.trim().isEmpty) {
      _updateState(UqsmbrellaState.error, 'Please enter your Gemini API Key');
      return;
    }

    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      _updateState(UqsmbrellaState.error, 'Microphone permission denied');
      return;
    }

    try {
      _updateState(UqsmbrellaState.connecting, 'Connecting...');
      await initAudioOutput();

      final uri = Uri.parse(
        'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=${apiKey.trim()}',
      );

      _channel = WebSocketChannel.connect(uri);
      await _channel!.ready;

      final setupMsg = {
        'setup': {
          'model': 'models/gemini-2.0-flash-exp',
          'generationConfig': {
            'responseModalities': ['AUDIO'],
            'speechConfig': {
              'voiceConfig': {
                'prebuiltVoiceConfig': {
                  'voiceName': 'Aoede',
                }
              }
            }
          },
          'systemInstruction': {
            'parts': [
              {'text': _systemPrompt}
            ]
          }
        }
      };

      _channel!.sink.add(jsonEncode(setupMsg));

      _channel!.stream.listen(
        _handleServerMessage,
        onError: (err) {
          _updateState(UqsmbrellaState.error, 'Connection error');
          stopStreaming();
        },
        onDone: () {
          if (_state != UqsmbrellaState.disconnected) {
            _updateState(UqsmbrellaState.disconnected, 'Session ended');
            stopStreaming();
          }
        },
      );

      await _startMicStreaming();
      _updateState(UqsmbrellaState.listening, 'Listening...');
    } catch (e) {
      _updateState(UqsmbrellaState.error, 'Failed to connect');
    }
  }

  Future<void> _startMicStreaming() async {
    if (await _recorder.hasPermission()) {
      final stream = await _recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );

      _micSubscription = stream.listen((Uint8List pcmBytes) {
        if (_isMuted || _channel == null) return;

        _calculateAmplitude(pcmBytes);

        final base64Audio = base64Encode(pcmBytes);
        final payload = {
          'realtimeInput': {
            'mediaChunks': [
              {
                'mimeType': 'audio/pcm;rate=16000',
                'data': base64Audio,
              }
            ]
          }
        };
        _channel?.sink.add(jsonEncode(payload));
      });
    }
  }

  void _handleServerMessage(dynamic message) {
    try {
      final String raw = message is String ? message : utf8.decode(message);
      final Map<String, dynamic> data = jsonDecode(raw);

      if (data.containsKey('setupComplete')) {
        _updateState(UqsmbrellaState.listening, 'Listening...');
      }

      if (data.containsKey('serverContent')) {
        final serverContent = data['serverContent'];

        if (serverContent['interrupted'] == true) {
          _pcmChannel.invokeMethod('flush');
          _updateState(UqsmbrellaState.listening, 'Listening...');
          return;
        }

        if (serverContent['turnComplete'] == true) {
          _audioLevel = 0.0;
          _updateState(UqsmbrellaState.listening, 'Listening...');
        }

        final modelTurn = serverContent['modelTurn'];
        if (modelTurn != null && modelTurn['parts'] != null) {
          for (final part in modelTurn['parts']) {
            if (part['inlineData'] != null) {
              final mimeType = part['inlineData']['mimeType'] as String? ?? '';
              if (mimeType.startsWith('audio/pcm')) {
                final b64 = part['inlineData']['data'] as String;
                final pcmBytes = base64Decode(b64);
                _calculateAmplitude(pcmBytes);
                _pcmChannel.invokeMethod('feed', {'bytes': pcmBytes});
                if (_state != UqsmbrellaState.speaking) {
                  _updateState(UqsmbrellaState.speaking, 'Speaking...');
                }
              }
            }
            if (part['text'] != null) {
              _transcript = part['text'];
              notifyListeners();
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Parse error: $e');
    }
  }

  void _calculateAmplitude(Uint8List pcmBytes) {
    if (pcmBytes.length < 2) return;
    final byteData = ByteData.sublistView(pcmBytes);
    double sumSquares = 0;
    final count = pcmBytes.length ~/ 2;
    for (int i = 0; i < count; i++) {
      final sample = byteData.getInt16(i * 2, Endian.little) / 32768.0;
      sumSquares += sample * sample;
    }
    final rms = sqrt(sumSquares / count);
    _audioLevel = (rms * 4.5).clamp(0.0, 1.0);
    notifyListeners();
  }

  void toggleMute() {
    _isMuted = !_isMuted;
    if (_isMuted) {
      _audioLevel = 0.0;
      _updateState(UqsmbrellaState.calm, 'Muted');
    } else {
      _updateState(UqsmbrellaState.listening, 'Listening...');
    }
  }

  Future<void> sendTextMessage(String text) async {
    if (_channel == null || text.trim().isEmpty) return;
    final msg = {
      'clientContent': {
        'turns': [
          {
            'role': 'user',
            'parts': [
              {'text': text.trim()}
            ]
          }
        ],
        'turnComplete': true
      }
    };
    _channel!.sink.add(jsonEncode(msg));
  }

  Future<void> stopStreaming() async {
    await _micSubscription?.cancel();
    _micSubscription = null;
    if (await _recorder.isRecording()) {
      await _recorder.stop();
    }
    await _channel?.sink.close();
    _channel = null;
    await _pcmChannel.invokeMethod('release');
    _audioLevel = 0.0;
    _updateState(UqsmbrellaState.disconnected, 'Tap the orb to start');
  }

  void _updateState(UqsmbrellaState newState, String msg) {
    _state = newState;
    _statusMessage = msg;
    notifyListeners();
  }

  @override
  void dispose() {
    stopStreaming();
    _recorder.dispose();
    super.dispose();
  }
}
