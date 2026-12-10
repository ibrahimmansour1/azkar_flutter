// يضيف desugaring لمكتبة Java (مطلوب من flutter_local_notifications) إلى android/app/build.gradle(.kts).
// التشغيل: dart run tools/patch_gradle.dart
import 'dart:io';

void main() {
  final kts = File('android/app/build.gradle.kts');
  final groovy = File('android/app/build.gradle');
  final isKts = kts.existsSync();
  final f = isKts ? kts : groovy;
  if (!f.existsSync()) {
    stderr.writeln('لم أجد android/app/build.gradle — شغّل flutter create أولًا');
    exit(1);
  }
  var s = f.readAsStringSync();
  if (s.contains('desugar_jdk_libs')) {
    stdout.writeln('desugaring مضاف مسبقًا');
    return;
  }
  stdout.writeln('تذكير: flutter_local_notifications يحتاج Flutter 3.38.1+ و compileSdk 35+ و AGP 8.11.1+ (قوالب Flutter الحديثة تفي بذلك).');
  final flag = isKts ? 'isCoreLibraryDesugaringEnabled = true' : 'coreLibraryDesugaringEnabled true';
  final dep = isKts
      ? 'dependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
      : 'dependencies {\n    coreLibraryDesugaring \'com.android.tools:desugar_jdk_libs:2.1.4\'\n}\n';
  final co = RegExp(r'compileOptions\s*\{');
  if (co.hasMatch(s)) {
    s = s.replaceFirstMapped(co, (m) => '${m[0]}\n        $flag');
  } else {
    s = s.replaceFirst(RegExp(r'android\s*\{'), 'android {\n    compileOptions {\n        $flag\n    }');
  }
  // multiDex مطلوب من flutter_local_notifications
  if (!s.contains('multiDexEnabled')) {
    final dc = RegExp(r'defaultConfig\s*\{');
    if (dc.hasMatch(s)) {
      final md = isKts ? 'multiDexEnabled = true' : 'multiDexEnabled true';
      s = s.replaceFirstMapped(dc, (m) => '${m[0]}\n        $md');
    }
  }
  s = '$s\n$dep';
  f.writeAsStringSync(s);
  stdout.writeln('تم تفعيل desugaring في ${f.path}');
}
