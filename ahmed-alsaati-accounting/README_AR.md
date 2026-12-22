# تطبيق أحمد الساعاتي لتوزيع الرواتب والمحاسبة

تطبيق محاسبة عصري ومصمم بالكامل باللغة العربية (`RTL`) للعمل على **آيفون (iPhone)** و**أندرويد (Android)** والكمبيوتر، لإدارة:
- **الرصيد الصافي** والـ **داخل (إيراد)** والـ **خارج (صرف)** لعملتين مستقلتين: **الدولار الأمريكي ($ USD)** و**الدينار العراقي (د.ع IQD)**.
- **التاريخ والوقت الدقيق** لكل حركة مالية مع رقم سند تلقائي وتصنيف وملاحظات.
- **مناشيت كتابة رسمية**: **أحمد الساعاتي لتوزيع الرواتب** جاهزة للمعاينة والطباعة أو الحفظ كـ `PDF` أو التصدير إلى `Excel (CSV)`.
- **النسخ الاحتياطي والاستعادة عبر كوكل درايف (Google Drive)** في أي وقت، بالإضافة إلى النسخ المحلي السريع بصيغة `JSON`.
- **الوضع الليلي والنهاري** و**قفل التطبيق برمز سري (PIN)**.
- في قسم **الإعدادات**: عبارة **جميع الحقوق محفوظة ل زيد اياد**.

---

## محتويات المشروع

```text
ahmed-alsaati-accounting/
├── web_pwa/                  # تطبيق ويب متكامل وقابل للتثبيت فوراً على آيفون وأندرويد (PWA)
│   ├── index.html
│   ├── styles.css
│   ├── app.js
│   ├── drive.js              # تكامل Google Drive API v3 الحقيقي للرفع والاستعادة
│   ├── manifest.json
│   ├── sw.js                 # العمل بدون إنترنت (Offline)
│   └── icons/                # أيقونات التطبيق عالية الدقة للآيفون والأندرويد
├── flutter_app/              # مشروع Flutter أصلي لإخراج ملفات APK/AAB و IPA
│   ├── pubspec.yaml
│   ├── lib/
│   │   ├── main.dart
│   │   ├── theme/app_theme.dart
│   │   ├── models/transaction_model.dart
│   │   ├── services/
│   │   │   ├── db_service.dart
│   │   │   ├── google_drive_service.dart
│   │   │   └── letterhead_pdf_service.dart
│   │   ├── screens/
│   │   │   ├── home_screen.dart
│   │   │   ├── ledger_screen.dart
│   │   │   ├── letterhead_screen.dart
│   │   │   └── settings_screen.dart
│   │   └── widgets/add_transaction_sheet.dart
│   ├── android/app/src/main/AndroidManifest.xml
│   ├── ios/Runner/Info.plist
│   └── assets/icons/
├── start_app.bat             # تشغيل فوري للتطبيق على الكمبيوتر بنقرة واحدة
└── generate_icons.py         # سكربت توليد الأيقونات
```

---

## أولاً: تشغيل التطبيق فوراً وتثبيته على آيفون وأندرويد (`web_pwa`)

### على الكمبيوتر:
انقر نقراً مزدوجاً على ملف **`start_app.bat`** (أو شغّل الأمر):
```powershell
python -m http.server 8080 --directory "web_pwa"
```
ثم افتح المتصفح على: `http://localhost:8080`

### التثبيت على الآيفون (iPhone) والأندرويد (Android):
1. ارفع مجلد `web_pwa/` على استضافة HTTPS مجانية مثل **GitHub Pages** أو **Netlify** أو **Cloudflare Pages** (مطلوب HTTPS حتى تعمل ميزة التثبيت وGoogle Drive).
2. **على آيفون (Safari):** افتح الرابط ← اضغط زر **المشاركة (Share)** ← اختر **إضافة إلى الشاشة الرئيسية (Add to Home Screen)**.
3. **على أندرويد (Chrome):** افتح الرابط ← اضغط زر **تثبيت التطبيق (Install App)** الذي يظهر أعلى الشاشة أو من قائمة المتصفح.

---

## ثانياً: تفعيل النسخ الاحتياطي عبر كوكل درايف (Google Drive)

> **ملاحظة مهمة:** ملفات النسخ الاحتياطي بصيغة `JSON` متوافقة **100%** بين نسخة `web_pwa` ونسخة `flutter_app`، وتُحفظ تلقائياً داخل مجلد خاص باسم `AhmedAlSaati_Backups` في حساب Google Drive للمستخدم بصلاحية `drive.file` الآمنة (التطبيق لا يرى أي ملفات أخرى في درايف).

### خطوات إنشاء معرف Google OAuth (لمرة واحدة مجاناً):
1. افتح [Google Cloud Console](https://console.cloud.google.com/) وأنشئ مشروعاً جديداً (مثلاً `AhmedAlSaati`).
2. من **APIs & Services → Library** ابحث عن **Google Drive API** واضغط **Enable**.
3. من **OAuth consent screen** اختر **External** وأضف اسم التطبيق وإيميلك، وأضف الصلاحية `https://www.googleapis.com/auth/drive.file`.
4. من **Credentials → Create Credentials → OAuth client ID**:
   - **لنسخة الويب (`web_pwa`):** اختر **Web application**، وأضف رابط التطبيق ضمن **Authorized JavaScript origins** (مثل `http://localhost:8080` أو رابط الاستضافة `https://...`). انسخ الـ `Client ID` وضعه في خانة **الإعدادات ← معرف عميل Google OAuth Client ID** داخل التطبيق.
   - **لأندرويد (`flutter_app`):** أنشئ Client ID من نوع **Android** وأدخل اسم الحزمة (Package name) وبصمة `SHA-1`.
   - **للآيفون (`flutter_app`):** أنشئ Client ID من نوع **iOS** وأدخل `Bundle ID` ثم ضع `REVERSED_CLIENT_ID` في ملف `ios/Runner/Info.plist`.

---

## ثالثاً: بناء التطبيق الأصلي APK / IPA باستخدام Flutter

إذا أردت إخراج ملف **APK/AAB** للأندرويد أو **IPA** للآيفون:
1. ثبّت **Flutter SDK** و**Android Studio** (لأندرويد) أو **Xcode على Mac** (للآيفون).
2. ادخل إلى مجلد `flutter_app/` وشغّل:
```powershell
flutter create . --org com.zaidayad.alsaati --project-name ahmed_alsaati_accounting
flutter pub get
flutter run
```
3. لاستخراج ملف **APK للأندرويد**:
```powershell
flutter build apk --release
```
4. لاستخراج تطبيق **الآيفون (على جهاز Mac)**:
```bash
flutter build ipa --release
```

---

## حقوق الملكية
**جميع الحقوق محفوظة ل زيد اياد**
