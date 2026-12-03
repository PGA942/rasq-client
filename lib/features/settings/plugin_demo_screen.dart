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
import 'sns_plugin_demo.dart';

const pluginDemoLocation = '/developer/plugin-demo';
const snsPluginDemoLocation = '/developer/sns-plugin-demo';

String snsPluginDemoLocationFor(String pluginId) => Uri(
  path: snsPluginDemoLocation,
  queryParameters: {'plugin': pluginId},
).toString();

typedef _DemoPage = Widget Function(Key key, VoidCallback onShown);
const _sceneDuration = Duration(milliseconds: 1500);

class PluginDemoScreen extends ConsumerStatefulWidget {
  const PluginDemoScreen({super.key, this.sns = false, this.snsPluginId});

  final bool sns;
  final String? snsPluginId;

  @override
  ConsumerState<PluginDemoScreen> createState() => _PluginDemoScreenState();
}

class _PluginDemoScreenState extends ConsumerState<PluginDemoScreen> {
  List<_DemoPage> _pages = const [];
  Timer? _timer;
  int _index = 0;
  late bool _autoplay = widget.snsPluginId != null;

  void _start(List<_DemoPage> pages) {
    setState(() {
      _pages = pages;
      _index = 0;
    });
    _schedulePage();
  }

  void _schedulePage() {
    if (!widget.sns) {
      _schedule(const Duration(seconds: 6));
      return;
    }
    final index = _index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _index == index && ref.read(developerModeProvider)) {
        _schedule(_sceneDuration);
      }
    });
  }

  void _schedule(Duration delay) {
    _timer?.cancel();
    _timer = Timer(delay, () {
      if (!mounted || !ref.read(developerModeProvider)) return;
      setState(() => _index++);
      if (_index < _pages.length) _schedulePage();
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
    final snsPages = enabled && widget.sns
        ? ref.watch(snsPluginDemoPreviewsProvider(widget.snsPluginId))
        : null;
    if (enabled && _index < _pages.length) {
      final index = _index;
      return _pages[index](ValueKey(index), () {
        if (_index == index) _schedule(_sceneDuration);
      });
    }
    final title = widget.sns
        ? l.settingsPagesAboutDeveloperSnsDemoTitle
        : l.settingsPagesAboutDeveloperDemoTitle;
    final subtitle = widget.sns
        ? l.settingsPagesAboutDeveloperSnsDemoSubtitle
        : l.settingsPagesAboutDeveloperDemoSubtitle;
    final pages = <_DemoPage>[
      if (enabled && !widget.sns)
        for (final plugin in ref.watch(installedPagePluginsProvider))
          if (plugin.manifest.page?.allows(PluginPageDecl.surfacePage) ?? true)
            (key, onShown) => CustomPageScreen(
              key: key,
              args: CustomPageArgs(pluginId: plugin.storePluginId ?? plugin.id),
              onPreviewSettled: onShown,
            ),
      for (final preview in snsPages?.value ?? const <SnsPluginDemoPreview>[])
        (key, _) => KeyedSubtree(key: key, child: preview),
    ];
    if (_autoplay && pages.isNotEmpty && snsPages?.isLoading != true) {
      _autoplay = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(developerModeProvider)) _start(pages);
      });
    }
    return Scaffold(
      appBar: RasqPageHeader(title: title),
      body: snsPages?.isLoading == true
          ? const RasqLoading()
          : RasqEmptyView(
              title: enabled
                  ? (snsPages?.hasError == true
                        ? l.settingsHomePageLoadError
                        : pages.isEmpty
                        ? (widget.sns
                              ? l.customPluginDemoNoSns
                              : l.customPluginsEmpty)
                        : subtitle)
                  : l.settingsHomePageMissing,
              action: pages.isEmpty
                  ? null
                  : FilledButton(
                      onPressed: () => _start(pages),
                      child: Text(l.customPluginDemoStart),
                    ),
            ),
    );
  }
}
