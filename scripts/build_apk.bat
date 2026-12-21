@echo off
setlocal
where flutter >nul 2>nul
if errorlevel 1 (
  echo Flutter bulunamadi. Flutter SDK ve Android Studio kurun.
  exit /b 1
)
if not exist android (
  flutter create --platforms=android --org org.yesilizankara --project-name yesil_iz_ankara .
  if errorlevel 1 exit /b 1
  if exist test\widget_test.dart del test\widget_test.dart
)
python scripts\patch_android.py
if errorlevel 1 exit /b 1
flutter pub get
if errorlevel 1 exit /b 1
flutter build apk --release
if errorlevel 1 exit /b 1
echo APK hazir: build\app\outputs\flutter-apk\app-release.apk
endlocal
