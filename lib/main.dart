import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app/app.dart';
import 'app/bootstrap.dart';
import 'app/providers.dart';

Future<void> main() async {
  final deps = await bootstrap();
  runApp(MultiProvider(providers: buildProviders(deps), child: const AzkarApp()));
}
