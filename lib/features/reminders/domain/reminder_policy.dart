

/// قواعد التحقق من إزاحات التذكير (قبل/بعد الأذان) مقابل الفاصل مع الصلاة المجاورة.
class ReminderPolicy {
  static const int minOffset = 1;
  static const int maxOffset = 180;

  /// أقصى إزاحة مسموحة بالدقائق لفاصل [gap] (نترك دقيقة أمان).
  static int maxFor(Duration gap) {
    final m = gap.inMinutes - 1;
    return m < minOffset ? minOffset : (m > maxOffset ? maxOffset : m);
  }

  /// رسالة خطأ للواجهة، أو null لو صالحة.
  static String? validate(int minutes, Duration gap) {
    if (minutes < minOffset) return 'أقل قيمة $minOffset دقيقة';
    if (minutes > maxOffset) return 'أقصى قيمة $maxOffset دقيقة';
    if (minutes >= gap.inMinutes) return 'الفاصل مع الصلاة المجاورة ${gap.inMinutes} دقيقة فقط';
    return null;
  }

  /// القيمة الفعلية بعد التقليص عند الجدولة.
  static int effective(int minutes, Duration gap) => minutes > maxFor(gap) ? maxFor(gap) : minutes;
}
