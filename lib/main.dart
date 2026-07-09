import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'src/app.dart';
import 'src/data/triage_store.dart';
import 'src/models/triage_record.dart';
import 'src/state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  Hive.registerAdapter(TriageRecordAdapter());
  final store = await HiveTriageStore.open();

  runApp(
    ProviderScope(
      // The one place the app decides which persistence layer to use.
      overrides: [triageStoreProvider.overrideWithValue(store)],
      child: const TriageApp(),
    ),
  );
}
