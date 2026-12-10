# تسليم المشروع لبناء APK

## المتطلبات
- Flutter 3.38.1 أو أحدث (Dart 3.8+)، وAndroid SDK (compileSdk 35+)، وJDK 17.
- Android فقط. الحد الأدنى API 26.

## الخطوات
1. مجلدا `android/` و`ios/` موجودان ومضبوطان (Kotlin والـ manifest والموارد في `android/app/src/main/`، desugaring وminSdk 26). لا حاجة لـ `setup.sh`.
2. `flutter pub get`
3. `flutter analyze`: يجب أن يخلو من الأخطاء. التحذيرات (info/warning) غير مانعة.
4. تجربة على جهاز: `flutter run`
5. إخراج APK: `flutter build apk --release`، والناتج في `build/app/outputs/flutter-apk/app-release.apk`.

## ملاحظات مهمة
- الحالة: `flutter analyze` بلا أخطاء، `flutter test` (71 اختبارًا) ناجح، `integration_test` (18 مسارًا) ناجح على محاكي iPhone 17 Pro، وبناء `flutter build apk --debug` ناجح. لم يُجرَّب على محاكي/جهاز Android: شاشة الفتح والفقاعة والويدجتس والمنبّهات الدقيقة تحتاج اختبارًا على جهاز حقيقي.
- iOS: الصلاحيات (موقع، Face ID، إشعارات) مضبوطة في Info.plist؛ الميزات الأصلية الخاصة بـ Android تُخفى من الإعدادات.
- نقطتا انتباه في الإصدارات: استدعاءا `cancel(id:)` و`pendingNotificationRequests()` في flutter_local_notifications 22.x، وفئة `AuthenticationOptions` في local_auth (مثبّتة على 2.x؛ إصدار 3 يغيّرها).
- `MainActivity` يجب أن يرث `FlutterFragmentActivity` (موجود في `native/kotlin/MainActivity.kt`) لأن local_auth يحتاج ذلك.
- التوقيع: للنشر على المتجر أنشئ keystore وأضف `key.properties` وفق توثيق Flutter. بدونه يُوقَّع الـ APK بمفتاح debug.
- أذونات حساسة مستخدمة (إشعارات، منبّهات دقيقة، عرض فوق التطبيقات، قراءة الإشعارات، عدم الإزعاج، بيومترية، موقع). راجعها في `native/AndroidManifest.xml` قبل أي رفع للمتجر.
- قاعدة بيانات «كاسر العادات» `habits.db` وملف الـ PIN مستثنيان من النسخ الاحتياطي التلقائي (`native/res/xml/habit_*`).
