#!/usr/bin/env bash
# تجهيز المشروع: يولّد هيكل Android ثم يضيف الكود الأصلي. شغّله مرة واحدة من داخل هذا المجلد.
set -e
cd "$(dirname "$0")"
command -v flutter >/dev/null || { echo "Flutter غير مثبّت"; exit 1; }

flutter create --org com.azkar --project-name azkar --platforms android .

KDIR=android/app/src/main/kotlin/com/azkar/azkar
mkdir -p "$KDIR"
cp native/kotlin/*.kt "$KDIR"/
cp native/AndroidManifest.xml android/app/src/main/AndroidManifest.xml
# موارد أندرويد: أصوات التنبيه (raw) + تخطيطات الويدجتس + الرسومات والنصوص
cp -r native/res/. android/app/src/main/res/

# الحد الأدنى Android 8 (API 26)
sed -i 's/minSdk = flutter.minSdkVersion/minSdk = 26/; s/minSdkVersion flutter.minSdkVersion/minSdkVersion 26/' android/app/build.gradle* || true

dart run tools/patch_gradle.dart || echo "(!) فعّل core library desugaring يدويًا — انظر README"
mkdir -p assets/athans
flutter pub get
echo
echo "تمام. للتجربة:  flutter run"
echo "لإخراج APK:     flutter build apk --release"
