// إعدادات Firebase لنسخة الويب من Blind Thunder
// هذه الإعدادات الخاصة بتطبيق الويب (Web Client Config) عامة وليست سرية؛
// الحماية الحقيقية تتم عبر قواعد firestore.rules وتحديد النطاقات المسموحة في Firebase Console.
//
// لتفعيل تسجيل الدخول بحساب Google + حفظ التقدم السحابي + غرف اللعب الأونلاين:
// 1. افتح https://console.firebase.google.com/ وأنشئ مشروعاً مجانياً باسم Blind Thunder.
// 2. فعّل Authentication -> Sign-in method -> Google.
// 3. أضف النطاق defedw2313.github.io في Authentication -> Settings -> Authorized domains.
// 4. فعّل Firestore Database (Production mode) والصق قواعد ملف firestore.rules.
// 5. من Project Settings -> Your apps -> Web، انسخ القيم التالية مكان الكلمات بين علامات التنصيص.

window.BLIND_THUNDER_FIREBASE_CONFIG = {
  apiKey: "REPLACE_WITH_API_KEY",
  authDomain: "REPLACE_WITH_PROJECT_ID.firebaseapp.com",
  projectId: "REPLACE_WITH_PROJECT_ID",
  storageBucket: "REPLACE_WITH_PROJECT_ID.firebasestorage.app",
  messagingSenderId: "REPLACE_WITH_SENDER_ID",
  appId: "REPLACE_WITH_APP_ID"
};
