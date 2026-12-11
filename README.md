# uqsmbrella — رفيق صوتي بالذكاء الاصطناعي (Gemini Live)

تطبيق Flutter (أندرويد) للمحادثة الصوتية الفورية مع Gemini عبر WebSocket مباشر.

## التشغيل عبر GitHub Actions (الأسهل)

1. ارفع محتويات هذا المجلد إلى مستودع GitHub (فرع `main`).
2. تبويب **Actions ← Build uqsmbrella APK** (يعمل تلقائياً عند الدفع، أو يدوياً عبر *Run workflow*).
3. بعد النجاح نزّل الـ Artifact **`uqsmbrella-release-apk`** (يحوي `app-release.apk`).
4. ثبّت الـ APK، افتح التطبيق، اضغط أيقونة المفتاح (أعلى اليسار) والصق مفتاح Gemini API
   من <https://aistudio.google.com/apikey>، ثم اضغط الكرة الخضراء وتحدّث.

## البناء محلياً

```bash
python3 tool/sync_android_template.py   # مرة واحدة: يطابق ملفات Gradle مع إصدار Flutter عندك
flutter pub get
flutter build apk --release
```

## ملاحظات مهمة

- **النموذج:** `gemini-2.0-flash-exp` المذكور في الطلب الأصلي أُوقف من Google، لذلك الافتراضي هو
  `models/gemini-3.1-flash-live-preview`. يمكنك تغييره دون إعادة بناء: نافذة المفتاح ← حقل *Model*
  (أسماء النماذج تتغير؛ راجع <https://ai.google.dev/gemini-api/docs/models>).
- **المفتاح** يُحفظ محلياً (`shared_preferences`) ويُرسل في رابط الـ WebSocket مباشرة إلى Google.
  هذا مناسب للاستخدام الشخصي؛ لا توزّع الـ APK لآخرين بمفتاحك.
- **ملفات Gradle** تُولَّد في CI من قالب Flutter المثبّت (انظر `tool/sync_android_template.py`) ثم تُطبَّق عليها:
  `compileSdk=35`، `minSdk=24`، `targetSdk=35`، مرآة Maven، عامل واحد، وفرض `compileSdk` على مكتبات
  الإضافات عبر `plugins.withId("com.android.library")`. إن اشتكت مكتبة من حاجتها إلى `compileSdk 36`
  فالـ workflow يعيد المحاولة تلقائياً بـ 36 (متغير البيئة `UQ_COMPILE_SDK`).
- **التوقيع:** الـ APK موقّع بمفتاح debug ليُثبَّت مباشرة. للنشر في المتجر أنشئ مفتاح إصدار.
- **خط Cairo** يُحمَّل من الإنترنت عند أول تشغيل (`google_fonts`)، وبدونه يظهر خط النظام.
- الجلسة تُنهى تلقائياً عند خروج التطبيق للخلفية (أندرويد يوقف الميكروفون هناك).
- المقاطعة (Barge-in): عندما يتكلم المستخدم أثناء رد المساعد يرسل الخادم `interrupted`
  فيُفرَّغ مشغّل الصوت فوراً. لأفضل نتيجة استخدم سماعة أو خفّض الصوت لتفادي الصدى.

## الهيكل

```
lib/
  main.dart                      نقطة الدخول والثيم
  config.dart                    النموذج، الصوت، تعليمات النظام
  screens/home_screen.dart       الواجهة (البطاقة، الحالة، النص، الكتم)
  widgets/organic_orb.dart       الكرة العضوية (CustomPainter)
  widgets/api_key_dialog.dart    نافذة مفتاح API
  controllers/voice_controller.dart   إدارة الجلسة + مستوى الصوت + الحالات
  services/live_client.dart      WebSocket لـ Gemini Live
  services/mic_capture.dart      الميكروفون PCM 16k
  services/pcm_player.dart       جسر MethodChannel لمشغّل AudioTrack
android/app/src/main/kotlin/com/arafa/uqsmbrella/
  PcmPlayer.kt, MainActivity.kt  تشغيل PCM 24k بدون تقطيع + تفريغ فوري
tool/sync_android_template.py    مزامنة ملفات Gradle مع قالب Flutter
.github/workflows/build_apk.yml  البناء ورفع الـ APK
```
