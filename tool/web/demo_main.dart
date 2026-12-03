// Start with tool/run_preview.sh --offline [--autoplay] -d <device>.
// This entrypoint is also usable with flutter build web -t tool/web/demo_main.dart.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/navigation.dart' show visibleLocationOf;
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/features/compose/compose_target.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart';
import 'package:rasq_client/features/device_plans/device_plan_adjustment.dart';
import 'package:rasq_client/features/onboarding/feature_tour.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart'
    show rootMessengerKeyProvider;
import 'package:rasq_client/features/post/share_fow.dart';
import 'package:rasq_client/features/vc/astell_fows.dart';
import 'package:rasq_client/features/vc/astell_providers.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'demo_data.dart';

typedef DemoScene = ({String location, Duration duration, DemoPanel? panel});

enum DemoPanel {
  composer(composerFowId),
  share(postShareFowId),
  astell(astellPreviewFowId),
  calendar(devicePlanAdjustmentFowId);

  const DemoPanel(this.id);
  final String id;
}

const demoPanelOpenAfter = Duration(milliseconds: 800);
const demoPanelExpandAfter = Duration(milliseconds: 2300);
const demoPanelCloseBefore = Duration(milliseconds: 650);

const recordingScenes = <DemoScene>[
  (
    location: Routes.home,
    duration: Duration(seconds: 5),
    panel: DemoPanel.composer,
  ),
  (
    location: '/post/p1',
    duration: Duration(seconds: 5),
    panel: DemoPanel.share,
  ),
  (
    location: Routes.vc,
    duration: Duration(seconds: 6),
    panel: DemoPanel.astell,
  ),
  (location: Routes.bookmarks, duration: Duration(seconds: 4), panel: null),
  (
    location: Routes.devicePlans,
    duration: Duration(seconds: 8),
    panel: DemoPanel.calendar,
  ),
  (
    location: Routes.snsDiscoverContent,
    duration: Duration(seconds: 5),
    panel: null,
  ),
  (location: Routes.settings, duration: Duration(seconds: 5), panel: null),
  (location: Routes.home, duration: Duration.zero, panel: null),
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(DemoApp(data: DemoData.fromEnvironment(DateTime.now())));
}

class DemoApp extends StatelessWidget {
  const DemoApp({
    super.key,
    required this.data,
    this.autoplay = const bool.fromEnvironment('RASQ_DEMO_AUTOPLAY'),
  });

  final DemoData data;
  final bool autoplay;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      sessionStorageProvider.overrideWith((_) => data.storage()),
      pluginRegistryProvider.overrideWith(
        (_) => PluginRegistry()..register(DemoSnsPlugin(data)),
      ),
      orgateBaseUrlProvider.overrideWithValue(null),
      centralBaseUrlProvider.overrideWithValue(null),
      astellHomeProvider.overrideWith((_) async => data.astell),
      featureTourInstallMarkerProvider.overrideWithValue(
        const DemoInstallMarker(),
      ),
    ],
    child: autoplay ? _DemoTour(data: data) : const RasqApp(),
  );
}

class _DemoTour extends ConsumerStatefulWidget {
  const _DemoTour({required this.data});
  final DemoData data;

  @override
  ConsumerState<_DemoTour> createState() => _DemoTourState();
}

class _DemoTourState extends ConsumerState<_DemoTour> {
  Timer? _next;
  final _panelTimers = <Timer>[];
  OverlayManager? _overlays;
  RasqOverlayEntry? _openedPanel;
  GoRouter? _router;
  String? _location;
  bool _stopped = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_begin()));
  }

  Future<void> _begin() async {
    if (!mounted || _stopped) return;
    final sessions = ref.read(sessionsProvider.future);
    await ref.read(rasqAccountsProvider.future);
    if (!(await sessions).isLoggedIn || !mounted || _stopped) return;
    _router = ref.read(routerProvider);
    _overlays = ref.read(overlayManagerProvider);
    _router!.routerDelegate.addListener(_onRouteChanged);
    _show(0);
  }

  void _show(int index) {
    if (!mounted || _stopped) return;
    _clearPanel();
    final scene = recordingScenes[index];
    _location = scene.location;
    _router!.go(scene.location);
    if (_stopped) return;
    if (index + 1 < recordingScenes.length) {
      if (scene.panel case final panel?) {
        _panelTimers.addAll([
          Timer(demoPanelOpenAfter, () => _openPanel(panel)),
          Timer(demoPanelExpandAfter, _expandPanel),
          Timer(scene.duration - demoPanelCloseBefore, _closePanel),
        ]);
      }
      _next = Timer(scene.duration, () => _show(index + 1));
    } else {
      _stop();
    }
  }

  void _openPanel(DemoPanel panel) {
    final manager = _overlays!;
    final page = ref.read(rootMessengerKeyProvider).currentContext;
    if (page == null ||
        manager.byId(panel.id) != null ||
        manager.topBlocking != null) {
      return;
    }
    final data = widget.data;
    switch (panel) {
      case DemoPanel.composer:
        unawaited(
          showComposer(
            ref,
            const ComposeNormal(),
            initialText: data.posts.first.body,
          ),
        );
      case DemoPanel.share:
        unawaited(showPostShareFow(ref, data.posts.first));
      case DemoPanel.astell:
        unawaited(
          openAstellPreviewFow(page, ref, data.astell.recommended.first),
        );
      case DemoPanel.calendar:
        unawaited(showDevicePlanAdjustment(page, ref, data.plans.first));
    }
    _openedPanel = manager.byId(panel.id);
  }

  void _expandPanel() {
    final entry = _openedPanel;
    if (entry != null && identical(_overlays?.byId(entry.id), entry)) {
      entry.fow?.resizeBy(-0.20);
    }
  }

  void _closePanel() {
    final entry = _openedPanel;
    if (entry != null && identical(_overlays?.byId(entry.id), entry)) {
      _overlays!.close(entry.id, reason: OverlayCloseReason.discard);
    }
    _openedPanel = null;
  }

  void _clearPanel() {
    for (final timer in _panelTimers) {
      timer.cancel();
    }
    _panelTimers.clear();
    _closePanel();
  }

  void _onRouteChanged() {
    final router = _router;
    if (router != null &&
        visibleLocationOf(router.routerDelegate.currentConfiguration) !=
            _location) {
      _stop();
    }
  }

  bool _onKey(KeyEvent event) {
    if (_stopped ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    _stop();
    return true;
  }

  void _stop() {
    _stopped = true;
    _next?.cancel();
    _clearPanel();
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _router = null;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const RasqApp();
}
