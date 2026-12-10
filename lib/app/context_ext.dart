import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:azkar/features/athar/presentation/athar_view_model.dart';
import 'package:azkar/features/dhikr/presentation/items_view_model.dart';
import 'package:azkar/features/habits/presentation/habits_view_model.dart';
import 'package:azkar/features/settings/presentation/settings_view_model.dart';
import 'package:azkar/features/wird/presentation/dua_wird_view_model.dart';
import 'package:azkar/features/wird/presentation/quran_wird_view_model.dart';

/// وصول مختصر لـ ViewModels (قراءة بدون اشتراك). للاشتراك في إعادة البناء استعمل `context.watch<T>()` داخل build.
extension AppVms on BuildContext {
  SettingsViewModel get settings => read<SettingsViewModel>();
  ItemsViewModel get items => read<ItemsViewModel>();
  HabitsViewModel get habits => read<HabitsViewModel>();
  QuranWirdViewModel get quran => read<QuranWirdViewModel>();
  DuaWirdViewModel get duaWird => read<DuaWirdViewModel>();
  AtharViewModel get athar => read<AtharViewModel>();
}
