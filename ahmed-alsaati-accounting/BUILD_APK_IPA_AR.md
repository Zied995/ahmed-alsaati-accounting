# دليل استخراج ملفات `APK` (أندرويد) و`IPA` (آيفون)

## لماذا لم يتم إخراج `.apk` و`.ipa` مباشرةً على هذا الجهاز؟
1. جهازك الحالي يعمل بنظام **Windows** ولا يحتوي على أدوات **Flutter SDK / Android SDK / Java / Git**.
2. شركة **Apple** تشترط وجود جهاز **macOS + Xcode** لبناء ملف **`.ipa`** للآيفون — لذلك لا يمكن لأي نظام Windows إخراج ملف `.ipa` محلياً.

---

## الحل الأسهل والمجاني: البناء السحابي التلقائي عبر GitHub Actions (مجهّز بالكامل!)

تم إعداد ملف البناء التلقائي داخل المشروع:
`.github/workflows/build_mobile.yml`

يقوم تلقائياً بـ:
- بناء **`AhmedAlSaati.apk`** (نسخة أندرويد Release مع الأيقونة الرسمية).
- بناء **`AhmedAlSaati.ipa`** (نسخة آيفون على سيرفر **macOS / Xcode** مع الأيقونة الرسمية).

### الخطوات (تستغرق حوالي 5 دقائق فقط):
1. أنشئ حساباً مجانياً على [GitHub](https://github.com) وأنشئ مستودعاً جديداً (Repository) — يفضَّل **Public** أو **Private**.
2. ارفع **كامل محتويات** مجلد المشروع:
   `C:\Users\Zied Aead\.gemini\antigravity\scratch\ahmed-alsaati-accounting`
   بما فيها مجلد **`.github/workflows/build_mobile.yml`** ومجلد **`flutter_app/`**.
   *(يمكنك الرفع مباشرةً من المتصفح عبر GitHub أو عبر تطبيق GitHub Desktop دون أوامر معقدة).*
3. افتح تبويب **Actions** في المستودع على GitHub ← اختر **`Build Android APK & iOS IPA`** ← اضغط **`Run workflow`**.
4. انتظر 4–7 دقائق حتى تظهر علامة **✓ خضراء** بجانب المهمتين:
   - **`AhmedAlSaati-Android-APK`** ← حمّل ملف **`AhmedAlSaati.apk`**
   - **`AhmedAlSaati-iOS-IPA`** ← حمّل ملف **`AhmedAlSaati.ipa`**

---

## كيفية التثبيت على الهواتف بعد التحميل

### على أندرويد (`AhmedAlSaati.apk`):
- انقل الملف إلى الهاتف واضغط عليه للتثبيت (فعّل خيار «التثبيت من مصادر غير معروفة» عند الطلب).

### على آيفون (`AhmedAlSaati.ipa`):
- الملف الناتج من GitHub Actions يكون **غير موقّع (Unsigned)** لأن التوقيع الرسمي يتطلب شهادة Apple Developer:
  - **للتثبيت المباشر مجاناً بدون حساب مطوّر:** استخدم برنامج **Sideloadly** أو **AltStore** على الكمبيوتر مع حساب Apple ID الخاص بك لتوقيع الملف وتثبيته على الآيفون.
  - **للنشر على App Store أو TestFlight:** وقّع المشروع بحساب **Apple Developer** (\$99/سنة) عبر Xcode.

---

## بناء `APK` محلياً على Windows (اختياري)
إذا ثبّتَّ **Flutter SDK** و**Android Studio** لاحقاً على جهازك، يكفي النقر المزدوج على:
`build_apk_local.bat`
وسيُنتج لك الملف مباشرةً باسم: **`AhmedAlSaati.apk`**.

---

## حقوق الملكية
**جميع الحقوق محفوظة ل زيد اياد**
