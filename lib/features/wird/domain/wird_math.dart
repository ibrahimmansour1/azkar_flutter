const quranPages = 604;

/// يحرّك موضع الورد بعدد صفحات (سالب = رجوع) مع لفّ المصحف وحساب الختمات.
({int pos, int khatmas}) advanceWird({required int pos, required int khatmas, required int pages}) {
  var p = pos + pages, k = khatmas;
  while (p > quranPages) { p -= quranPages; k++; }
  while (p < 1) { p += quranPages; if (k > 0) k--; }
  return (pos: p, khatmas: k);
}
