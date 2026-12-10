@echo off
REM تجهيز المشروع على ويندوز. شغّله مرة واحدة من داخل هذا المجلد (في Command Prompt).
where flutter >nul 2>nul || (echo Flutter غير مثبت & exit /b 1)
call flutter create --org com.azkar --project-name azkar --platforms android .
set KDIR=android\app\src\main\kotlin\com\azkar\azkar
if not exist %KDIR% mkdir %KDIR%
copy /Y native\kotlin\*.kt %KDIR%\
copy /Y native\AndroidManifest.xml android\app\src\main\AndroidManifest.xml
xcopy /E /Y /I native\res android\app\src\main\res
powershell -Command "Get-ChildItem android\app\build.gradle* | ForEach-Object { (Get-Content $_) -replace 'minSdk = flutter.minSdkVersion','minSdk = 26' -replace 'minSdkVersion flutter.minSdkVersion','minSdkVersion 26' | Set-Content $_ }"
call dart run tools/patch_gradle.dart
if not exist assets\athans mkdir assets\athans
call flutter pub get
echo.
echo تمام. افتح مجلد android داخل Android Studio، او شغّل: flutter run
