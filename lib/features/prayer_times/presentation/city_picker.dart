import 'package:flutter/material.dart' hide Text;
import 'package:azkar/core/l10n/l10n_text.dart';
import 'package:azkar/features/prayer_times/data/egypt_cities.dart';
import 'package:azkar/features/prayer_times/domain/prayer_models.dart';
import 'package:azkar/core/ui/ui.dart';

/// منتقي المدينة/المحافظة (يعمل بدون إذن ولا GPS). يرجع معرّف المدينة.
Future<EgyptCity?> pickEgyptCity(BuildContext context) {
  return showModalBottomSheet<EgyptCity>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.pal.bg,
    builder: (c) {
      var q = '';
      return StatefulBuilder(builder: (c, set) {
        final l = egyptCities.where((e) => q.isEmpty || e.ar.contains(q) || e.en.toLowerCase().contains(q.toLowerCase())).toList();
        return SizedBox(
          height: MediaQuery.of(c).size.height * .8,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ابحث عن محافظة أو مدينة'), onChanged: (v) => set(() => q = v.trim())),
            ),
            Expanded(
              child: l.isEmpty
                  ? Center(child: muted(context, 'لا نتائج'))
                  : ListView.builder(
                      itemCount: l.length,
                      itemBuilder: (_, i) => ListTile(leading: const Icon(Icons.location_city), title: Text(l[i].ar), subtitle: Text(l[i].en), onTap: () => Navigator.pop(c, l[i])),
                    ),
            ),
          ]),
        );
      });
    },
  );
}
