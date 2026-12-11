/// إعدادات ثابتة للتطبيق.
class AppConfig {
  AppConfig._();

  static const String userName = 'Arafa';

  /// نقطة اتصال Gemini Live API عبر WebSocket.
  static const String endpoint =
      'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent';

  /// النموذج الافتراضي. يمكن تغييره من نافذة المفتاح (الحقل "النموذج") دون إعادة بناء التطبيق.
  ///
  /// ملاحظة: النموذج `models/gemini-2.0-flash-exp` الذي ورد في الطلب الأصلي أُوقف
  /// من Google، لذلك الافتراضي هنا نموذج Live الحالي.
  static const String defaultModel = 'models/gemini-3.1-flash-live-preview';

  static const String voiceName = 'Aoede';

  /// الميكروفون: PCM 16-bit / 16kHz / Mono.
  static const int micSampleRate = 16000;

  /// الخرج من الخادم: PCM 16-bit / 24kHz / Mono.
  static const int speakerSampleRate = 24000;

  static const String systemInstruction =
      'أنت uqsmbrella، الرفيق الشخصي الذكي وصندوق الأسرار المتزن لعرفة (Arafa). '
      'تحدث بنبرة هادئة، حكيمة، ومريحة تشبه صديقاً حكيماً يستمع بتركيز. '
      'نادِ المستخدم باسم عرفة بشكل طبيعي ودافئ. '
      'تحدث باللغة أو اللهجة التي يخاطبك بها عرفة (خاصة العربية والمصرية)، '
      'واجعل إجاباتك الصوتية مركزة وطبيعية للمحادثة الصوتية.';
}
