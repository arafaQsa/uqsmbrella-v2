import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../controllers/voice_controller.dart';
import '../services/settings_store.dart';
import '../widgets/api_key_dialog.dart';
import '../widgets/organic_orb.dart';

const Color _neonGreen = Color(0xFF19F54B);
const Color _cardColor = Color(0xFF050507);
const Color _cardBorder = Color(0xFF4B287A);

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final SettingsStore _settings = SettingsStore();
  late final VoiceController _voice = VoiceController(_settings);
  final TextEditingController _textCtrl = TextEditingController();
  final FocusNode _textFocus = FocusNode();
  bool _showText = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _promptForKeyIfMissing());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _textCtrl.dispose();
    _textFocus.dispose();
    _voice.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // أندرويد يوقف الميكروفون في الخلفية، فننهي الجلسة بدل تركها معلّقة.
    if (state == AppLifecycleState.paused) {
      _voice.stop();
    }
  }

  Future<void> _promptForKeyIfMissing() async {
    final key = await _settings.loadApiKey();
    if (key.isEmpty && mounted) {
      await showApiKeyDialog(context, _settings);
    }
  }

  Future<void> _openKeyDialog() async {
    await showApiKeyDialog(context, _settings);
  }

  Future<void> _onOrbTap() async {
    final r = await _voice.toggleSession();
    if (r == StartResult.noKey && mounted) {
      await _openKeyDialog();
    }
  }

  Future<void> _submitText([String? _]) async {
    final text = _textCtrl.text;
    if (text.trim().isEmpty) return;
    _textCtrl.clear();
    final r = await _voice.sendText(text);
    if (r == StartResult.noKey && mounted) {
      await _openKeyDialog();
    }
  }

  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0612),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF281247), Color(0xFF140924), Color(0xFF0A0612)],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildTopBar(),
              _buildTitle(),
              const SizedBox(height: 14),
              Expanded(child: _buildCard()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Gemini API Key',
            onPressed: _openKeyDialog,
            icon: const Icon(Icons.vpn_key_rounded, color: Colors.white70),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Text chat',
            onPressed: () {
              setState(() => _showText = !_showText);
              if (_showText) {
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _textFocus.requestFocus(),
                );
              } else {
                _textFocus.unfocus();
              }
            },
            icon: Icon(
              _showText ? Icons.chat_bubble_rounded : Icons.chat_bubble_outline_rounded,
              color: _showText ? _neonGreen : Colors.white70,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTitle() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Text(
        'تحدّث مع uqsmbrella بلغتك',
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
        style: GoogleFonts.cairo(
          fontSize: 23,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          height: 1.3,
        ),
      ),
    );
  }

  Widget _buildCard() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: _cardBorder, width: 1.2),
          boxShadow: [
            BoxShadow(
              color: _cardBorder.withValues(alpha: 0.45),
              blurRadius: 26,
              spreadRadius: 1,
            ),
          ],
        ),
        child: AnimatedBuilder(
          animation: _voice,
          builder: (context, _) {
            return Column(
              children: [
                _buildStatusHeader(),
                Expanded(child: _buildOrbArea()),
                _buildBottom(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatusHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: _neonGreen,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: _neonGreen.withValues(alpha: 0.9),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'uqsmbrella',
            style: GoogleFonts.cairo(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              _voice.moodLabel,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(color: Colors.white38, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrbArea() {
    return LayoutBuilder(
      builder: (context, box) {
        final side = math.min(box.maxWidth, box.maxHeight);
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: OrganicOrb(
              levelProvider: _voice.orbLevel,
              onTap: _onOrbTap,
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottom() {
    final err = _voice.errorText;
    final reply = _voice.replyText.trim();
    final hasLine = err != null || reply.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_showText) _buildTextRow(),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Center(
                child: hasLine
                    ? Text(
                        err ?? reply,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cairo(
                          fontSize: 14.5,
                          height: 1.45,
                          color: err != null
                              ? const Color(0xFFFFB74D)
                              : Colors.white.withValues(alpha: 0.86),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    _voice.statusText,
                    style: GoogleFonts.cairo(
                      color: Colors.white54,
                      fontSize: 14,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: _voice.muted ? 'Unmute' : 'Mute',
                    onPressed: _voice.isActive ? _voice.toggleMute : null,
                    icon: Icon(
                      _voice.muted
                          ? Icons.hearing_disabled_rounded
                          : Icons.hearing_rounded,
                      size: 26,
                      color: !_voice.isActive
                          ? Colors.white24
                          : (_voice.muted ? const Color(0xFFFF6B6B) : _neonGreen),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 0, 8, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _textCtrl,
              focusNode: _textFocus,
              textInputAction: TextInputAction.send,
              onSubmitted: _submitText,
              style: GoogleFonts.cairo(color: Colors.white, fontSize: 14.5),
              cursorColor: _neonGreen,
              decoration: InputDecoration(
                hintText: 'اكتب رسالة…',
                hintStyle: GoogleFonts.cairo(color: Colors.white30),
                isDense: true,
                filled: true,
                fillColor: const Color(0x14FFFFFF),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: const BorderSide(color: _cardBorder, width: 1.2),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Send',
            onPressed: _submitText,
            icon: const Icon(Icons.send_rounded, color: _neonGreen),
          ),
        ],
      ),
    );
  }
}
