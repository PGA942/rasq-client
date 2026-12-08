import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart' show rasqUltraLowResource;
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show devSnsBaseFor;

import '../features/demo/demo_backend.dart';
import '../features/demo/demo_data.dart';
import '../features/demo/recording_demo.dart';
import '../features/demo/recording_launch.dart';
import '../l10n/l10n.dart';
import '../l10n/ui_locale.dart';
import 'app.dart';

class RasqAppHost extends ConsumerStatefulWidget {
  const RasqAppHost({super.key});

  @override
  ConsumerState<RasqAppHost> createState() => _RasqAppHostState();
}

class _RasqAppHostState extends ConsumerState<RasqAppHost> {
  DemoApp? _demo;
  bool _starting = false;

  Future<void> _startDemo(BuildContext context) async {
    if (_starting || _demo != null) return;
    _starting = true;
    try {
      final backend = devSnsBaseFor(demoMisskeyHost) == null
          ? null
          : await DemoBackend.connect().timeout(const Duration(seconds: 10));
      if (!mounted || !context.mounted) return;
      setState(() {
        _demo = DemoApp(
          data: DemoData.fromEnvironment(DateTime.now()),
          backend: backend,
          locale: ref.read(uiLocaleProvider),
          autoplay: true,
          onReturnToSettings: _returnToSettings,
        );
      });
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.customPluginDemoConnectionFailed)),
      );
    } finally {
      _starting = false;
    }
  }

  void _returnToSettings() => setState(() => _demo = null);

  @override
  Widget build(BuildContext context) =>
      rasqUltraLowResource ? const RasqApp() : _demo ?? RecordingLaunch(start: _startDemo, child: const RasqApp());
}
