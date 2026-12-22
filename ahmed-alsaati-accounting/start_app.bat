@echo off
chcp 65001 >nul
echo ===================================================
echo   تطبيق أحمد الساعاتي لتوزيع الرواتب والمحاسبة
echo   جميع الحقوق محفوظة ل زيد اياد
echo ===================================================
echo.
echo جاري تشغيل الخادم المحلي على: http://localhost:8080
echo اضغط Ctrl+C لإيقاف الخادم
echo.
start "" "http://localhost:8080"
python -m http.server 8080 --directory "%~dp0web_pwa"
