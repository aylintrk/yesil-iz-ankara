#!/usr/bin/env bash
set -euo pipefail

if ! command -v flutter >/dev/null 2>&1; then
  echo "Flutter bulunamadı. Önce Flutter SDK ve Android SDK kurun." >&2
  exit 1
fi

if [ ! -d android ]; then
  flutter create --platforms=android --org org.yesilizankara --project-name yesil_iz_ankara .
  rm -f test/widget_test.dart
fi

python3 scripts/patch_android.py
flutter pub get
flutter build apk --release

echo "APK hazır: build/app/outputs/flutter-apk/app-release.apk"
