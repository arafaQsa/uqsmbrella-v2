import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/gemini_live_service.dart';
import '../widgets/uqsmbrella_orb.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final GeminiLiveService _service = GeminiLiveService();
  final TextEditingController _textController = TextEditingController();
  String _apiKey = '';
  bool _showChatInput = false;

  @override
  void initState() {
    super.initState();
    _loadApiKey();
    _service.addListener(() {
      if (mounted) setState(() {});
    });
  }

  Future<void> _loadApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _apiKey = prefs.getString('gemini_api_key') ?? '';
    });
  }

  Future<void> _saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gemini_api_key', key.trim());
    setState(() {
      _apiKey = key.trim();
    });
  }

  void _showApiKeyDialog() {
    final controller = TextEditingController(text: _apiKey);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF140D22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'إعداد مفتاح Gemini API',
          textAlign: TextAlign.right,
          style: TextStyle(color: Colors.white, fontSize: 18),
        ),
        content: TextField(
          controller: controller,
          obscureText: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'AIzaSy...',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF19F54B)),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF19F54B),
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              _saveApiKey(controller.text);
              Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _handleOrbTap() {
    if (_apiKey.isEmpty) {
      _showApiKeyDialog();
      return;
    }
    if (_service.state == UqsmbrellaState.disconnected ||
        _service.state == UqsmbrellaState.error) {
      _service.connect(_apiKey);
    } else {
      _service.stopStreaming();
    }
  }

  String _getMoodLabel() {
    switch (_service.state) {
      case UqsmbrellaState.disconnected:
        return 'Now: Calm';
      case UqsmbrellaState.connecting:
        return 'Now: Connecting';
      case UqsmbrellaState.calm:
        return 'Now: Calm';
      case UqsmbrellaState.listening:
        return 'Now: Attentive';
      case UqsmbrellaState.speaking:
        return 'Now: Thoughtful';
      case UqsmbrellaState.error:
        return 'Now: Offline';
    }
  }

  @override
  void dispose() {
    _service.dispose();
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF281247),
              Color(0xFF140924),
              Color(0xFF0A0612),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.key_rounded, color: Colors.white60),
                      onPressed: _showApiKeyDialog,
                      tooltip: 'API Key',
                    ),
                    IconButton(
                      icon: Icon(
                        _showChatInput
                            ? Icons.keyboard_hide_rounded
                            : Icons.chat_bubble_outline_rounded,
                        color: Colors.white60,
                      ),
                      onPressed: () {
                        setState(() => _showChatInput = !_showChatInput);
                      },
                      tooltip: 'Text Input',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'تحدّث مع uqsmbrella بلغتك',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cairo(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFF050507),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: const Color(0xFF4B287A).withValues(alpha: 0.45),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF3E1B6B).withValues(alpha: 0.35),
                          blurRadius: 30,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: 20,
                          left: 20,
                          child: Row(
                            children: [
                              Container(
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF19F54B),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF19F54B)
                                          .withValues(alpha: 0.8),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'uqsmbrella',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _getMoodLabel(),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.45),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Center(
                          child: UqsmbrellaOrb(
                            state: _service.state,
                            audioLevel: _service.audioLevel,
                            onTap: _handleOrbTap,
                          ),
                        ),
                        Positioned(
                          bottom: 72,
                          right: 26,
                          child: GestureDetector(
                            onTap: _service.state != UqsmbrellaState.disconnected
                                ? _service.toggleMute
                                : null,
                            child: Icon(
                              _service.isMuted
                                  ? Icons.hearing_disabled_rounded
                                  : Icons.hearing_rounded,
                              color: _service.isMuted
                                  ? Colors.redAccent
                                  : Colors.white.withValues(alpha: 0.45),
                              size: 24,
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 34,
                          left: 24,
                          right: 24,
                          child: Column(
                            children: [
                              if (_service.transcript.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    _service.transcript,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.cairo(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              Text(
                                _service.statusMessage,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  fontSize: 15,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_showChatInput) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _textController,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: 'اكتب رسالة لـ uqsmbrella...',
                            hintStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.4)),
                            filled: true,
                            fillColor: const Color(0xFF140D22),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 12,
                            ),
                          ),
                          onSubmitted: (val) {
                            _service.sendTextMessage(val);
                            _textController.clear();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      CircleAvatar(
                        backgroundColor: const Color(0xFF19F54B),
                        child: IconButton(
                          icon: const Icon(Icons.send_rounded,
                              color: Colors.black),
                          onPressed: () {
                            _service.sendTextMessage(_textController.text);
                            _textController.clear();
                          },
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
