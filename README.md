# Blind Thunder

محاكي طيران حربي وطائرات مُسيّرة مصمّم بالكامل لإمكانية الوصول (**VoiceOver-First**) والصوت المكاني ثلاثي الأبعاد (**3D HRTF Audio**)، بحيث تعمل قمرة القيادة والرادار كبطاقات وعناصر واجهة تقليدية قابلة للتنقل بالسحب والنقر المزدوج (بدون استخدام `allowsDirectInteraction`).

## 🌐 النسخة التفاعلية على الويب
مجلد `docs/index.html` يحتوي نسخة تفاعلية جاهزة للعمل مباشرة عبر **GitHub Pages** على أي هاتف أو حاسوب بسماعات ستيريو.

## 📱 النشر التلقائي على App Store / TestFlight (بدون الحاجة لكتابة كود)
هذا المستودع مجهّز بمسار **GitHub Actions** (`.github/workflows/ios-release.yml`) يبني تطبيق iOS على سيرفر `macos-15` ويرفعه تلقائياً إلى **TestFlight**.

لتفعيله، افتح **Settings → Secrets and variables → Actions** في هذا المستودع وأضف القيم التالية من حسابك في Apple Developer / App Store Connect:
1. `APPLE_TEAM_ID` — رقم الفريق من Apple Developer.
2. `APP_BUNDLE_ID` — معرف التطبيق (مثال: `com.defedw2313.blindthunder`).
3. `ASC_KEY_ID` — معرّف مفتاح App Store Connect API Key.
4. `ASC_ISSUER_ID` — Issuer ID من App Store Connect.
5. `ASC_KEY_CONTENT_BASE64` — محتوى ملف `.p8` مشفّر بـ Base64.
6. `MATCH_GIT_URL` — رابط مستودع خاص لتخزين شهادات التوقيع عبر Fastlane Match.
7. `MATCH_PASSWORD` — كلمة مرور فك تشفير مستودع الشهادات.

> **تنبيه أمني:** لا ترفع أبداً ملفات `.p8` أو `.p12` أو `.mobileprovision` إلى المستودع.
