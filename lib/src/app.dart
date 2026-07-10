import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/providers.dart';
import 'ui/home/home_screen.dart';
import 'ui/theme.dart';

class TriageApp extends ConsumerStatefulWidget {
  const TriageApp({super.key});

  @override
  ConsumerState<TriageApp> createState() => _TriageAppState();
}

class _TriageAppState extends ConsumerState<TriageApp> {
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    final engine = ref.read(syncEngineProvider);
    // Fire-and-forget: start() flushes any queue left over from a previous
    // run and begins listening for connectivity changes.
    engine.start();
    // Timers and platform streams can be throttled while the app is
    // backgrounded, so returning to the foreground re-checks the queue.
    _lifecycleListener = AppLifecycleListener(
      onResume: engine.appResumed,
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Triage Intake',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const HomeScreen(),
    );
  }
}
