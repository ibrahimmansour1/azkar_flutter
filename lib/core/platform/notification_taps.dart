import 'package:flutter/foundation.dart';

/// يُضبط عند الضغط على إشعار (لفتح الشاشة المناسبة).
final ValueNotifier<int> prayerTapTick = ValueNotifier(0);

/// حمولة آخر إشعار ضُغط ('prayer' أو 'wird' ...).
String prayerTapPayload = 'prayer';
