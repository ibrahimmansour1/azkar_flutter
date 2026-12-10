

/// نوافذ الصمت بعد الأذان (تُحسب مع الجدولة). تُستعمل لمنع صوت الأذان/إشعارات التطبيق فيها.
class SilentWindows {
  static List<(DateTime, DateTime)> windows = [];
  static bool isMuted([DateTime? now]) {
    final t = now ?? DateTime.now();
    return windows.any((w) => !t.isBefore(w.$1) && t.isBefore(w.$2));
  }
}
