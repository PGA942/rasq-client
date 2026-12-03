import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../custom/custom_page.dart';
import '../custom/custom_plugins_screen.dart';
import '../plugins/slot_plugins.dart';
import 'developer_mode.dart';

const pluginDemoLocation = '/developer/plugin-demo';

class PluginDemoScreen extends ConsumerStatefulWidget {
  const PluginDemoScreen({super.key});

  @override
  ConsumerState<PluginDemoScreen> createState() => _PluginDemoScreenState();
}

class _PluginDemoScreenState extends ConsumerState<PluginDemoScreen> {
  List<String> _pages = const [];
  Timer? _timer;
  int _index = 0;

  void _start(List<String> pages) {
    setState(() {
      _pages = pages;
      _index = 0;
    });
    _schedule(const Duration(seconds: 6));
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () {
      if (!mounted || !ref.read(developerModeProvider)) return;
      setState(() => _index++);
      if (_index < _pages.length) _schedule(const Duration(seconds: 6));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final enabled = ref.watch(developerModeProvider);
    if (enabled && _index < _pages.length) {
      final index = _index;
      return CustomPageScreen(
        key: ValueKey(index),
        args: CustomPageArgs(pluginId: _pages[index]),
        onPreviewSettled: () {
          if (_index == index) _schedule(const Duration(milliseconds: 1500));
        },
      );
    }
    final pages = enabled
        ? [
            for (final plugin in ref.watch(installedPagePluginsProvider))
              if (plugin.manifest.page?.allows(PluginPageDecl.surfacePage) ??
                  true)
                plugin.storePluginId ?? plugin.id,
          ]
        : const <String>[];
    return Scaffold(
      appBar: RasqPageHeader(title: l.settingsPagesAboutDeveloperDemoTitle),
      body: RasqEmptyView(
        title: enabled
            ? (pages.isEmpty
                  ? l.customPluginsEmpty
                  : l.settingsPagesAboutDeveloperDemoSubtitle)
            : l.settingsHomePageMissing,
        action: pages.isEmpty
            ? null
            : FilledButton(
                onPressed: () => _start(pages),
                child: Text(l.settingsPagesAboutDeveloperDemoStart),
              ),
      ),
    );
  }
}
