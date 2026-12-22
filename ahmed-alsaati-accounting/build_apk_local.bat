@echo off
chcp 65001 >nul
echo =========================================================
echo   بناء ملف Android APK لتطبيق أحمد الساعاتي
echo   جميع الحقوق محفوظة ل زيد اياد
echo =========================================================
echo.

where flutter >nul 2>nul
if %errorlevel% neq 0 (
  echo [خطأ] لم يتم العثور على Flutter SDK على هذا الجهاز.
  echo.
  echo لبناء APK و IPA مجاناً بدون تثبيت أي أدوات:
  echo اقرأ ملف BUILD_APK_IPA_AR.md واستخدم GitHub Actions المجهّز مسبقاً!
  echo.
  pause
  exit /b 1
)

cd /d "%~dp0flutter_app"
if not exist "android\build.gradle" (
  echo [1/4] توليد ملفات منصة Android...
  copy /Y "android\app\src\main\AndroidManifest.xml" "%TEMP%\AndroidManifest.xml.bak" >nul
  call flutter create . --org com.zaidayad.alsaati --project-name ahmed_alsaati_accounting --platforms=android
  copy /Y "%TEMP%\AndroidManifest.xml.bak" "android\app\src\main\AndroidManifest.xml" >nul
)

echo [2/4] تحميل المكتبات وتوليد أيقونة التطبيق...
call flutter pub get
call dart run flutter_launcher_icons

echo [3/4] بناء ملف APK (Release)...
call flutter build apk --release

if %errorlevel% equ 0 (
  echo.
  echo [4/4] تم البناء بنجاح!
  copy /Y "build\app\outputs\flutter-apk\app-release.apk" "%~dp0AhmedAlSaati.apk" >nul
  echo ملف APK جاهز هنا:
  echo %~dp0AhmedAlSaati.apk
) else (
  echo [خطأ] فشل بناء APK، راجع الرسالة أعلاه.
)
pause
