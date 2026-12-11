import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config.dart';
import '../services/settings_store.dart';

/// يعرض نافذة إدخال مفتاح Gemini API (واسم النموذج اختيارياً).
/// يعيد true إذا حُفظت التغييرات.
Future<bool> showApiKeyDialog(BuildContext context, SettingsStore store) async {
  final key = await store.loadApiKey();
  final model = await store.loadModel();
  if (!context.mounted) return false;
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _ApiKeyDialog(
      store: store,
      initialKey: key,
      initialModel: model,
    ),
  );
  return saved ?? false;
}

class _ApiKeyDialog extends StatefulWidget {
  const _ApiKeyDialog({
    required this.store,
    required this.initialKey,
    required this.initialModel,
  });

  final SettingsStore store;
  final String initialKey;
  final String initialModel;

  @override
  State<_ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<_ApiKeyDialog> {
  late final TextEditingController _key =
      TextEditingController(text: widget.initialKey);
  late final TextEditingController _model = TextEditingController(
    text: widget.initialModel == AppConfig.defaultModel ? '' : widget.initialModel,
  );
  bool _obscure = true;

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label, {String? hint, Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0x14FFFFFF),
      labelStyle: GoogleFonts.cairo(color: Colors.white60),
      hintStyle: GoogleFonts.cairo(color: Colors.white30, fontSize: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF19F54B), width: 1.2),
      ),
    );
  }

  Future<void> _save() async {
    await widget.store.saveApiKey(_key.text);
    await widget.store.saveModel(_model.text);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF14091F),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFF4B287A)),
      ),
      title: Text(
        'مفتاح Gemini API',
        textDirection: TextDirection.rtl,
        style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'يُحفظ المفتاح على هذا الجهاز فقط ويُستخدم للاتصال المباشر بخوادم Google.',
              textDirection: TextDirection.rtl,
              style: GoogleFonts.cairo(fontSize: 12.5, color: Colors.white60),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _key,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(color: Colors.white),
              decoration: _decoration(
                'API Key',
                hint: 'AIza...',
                suffix: IconButton(
                  icon: Icon(
                    _obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                    color: Colors.white54,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _model,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: _decoration(
                'Model (اختياري)',
                hint: AppConfig.defaultModel,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('إلغاء', style: GoogleFonts.cairo(color: Colors.white60)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF19F54B),
            foregroundColor: Colors.black,
          ),
          onPressed: _save,
          child: Text('حفظ', style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
        ),
      ],
    );
  }
}
