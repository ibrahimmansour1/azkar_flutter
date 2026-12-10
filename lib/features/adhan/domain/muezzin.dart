

class Muezzin {
  final String id, name, location, path; // path = مسار الصوت على الخادم
  const Muezzin(this.id, this.name, this.location, this.path);
  Uri get uri => Uri.https('alfurqan.online', path.startsWith('/') ? path : '/api/v1/athan/$id');
}

String fmtSize(int? b) {
  if (b == null || b <= 0) return 'الحجم غير معروف';
  if (b < 1024 * 1024) return '${(b / 1024).round()} ك.ب';
  return '${(b / 1048576).toStringAsFixed(1)} م.ب';
}
