// إعدادات Firebase لنسخة الويب من Blind Thunder
// هذه الإعدادات الخاصة بتطبيق الويب (Web Client Config) عامة لتعريف المشروع،
// والحماية الحقيقية تتم عبر قواعد firestore.rules وتحديد النطاقات المسموحة في Firebase Console.
// تأكد في Firebase Console (https://console.firebase.google.com/project/blindthunder) من:
// 1. تفعيل Google داخل Authentication -> Sign-in method.
// 2. إضافة defedw2313.github.io في Authentication -> Settings -> Authorized domains.
// 3. نشر قواعد ملف firestore.rules داخل Firestore Database -> Rules.

window.BLIND_THUNDER_FIREBASE_CONFIG = {
  apiKey: "AIzaSyDTuzhjWJoe4_T1pXMIOUg5uyaaeRbdjsY",
  authDomain: "blindthunder.firebaseapp.com",
  projectId: "blindthunder",
  storageBucket: "blindthunder.firebasestorage.app",
  messagingSenderId: "312228931437",
  appId: "1:312228931437:web:32a3b39c623f056e3b5c64",
  measurementId: "G-CWPFG4ZMS3"
};
