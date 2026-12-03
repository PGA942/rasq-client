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
import 'package:rasq_client/features/media/exedit/exedit_model.dart';
import 'package:rasq_client/features/media/exedit/exedit_screen.dart';
import 'package:rasq_client/features/onboarding/feature_tour.dart';
import 'package:rasq_client/features/vc/astell_providers.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'demo_actions.dart';
import 'demo_backend.dart';
import 'demo_data.dart';
import 'demo_script.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final data = DemoData.fromEnvironment(DateTime.now());
  if (!const bool.fromEnvironment('RASQ_DEMO_DUMMY_API')) {
    runApp(DemoApp(data: data));
    return;
  }
  try {
    final backend = await DemoBackend.connect();
    runApp(DemoApp(data: data, backend: backend));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('ダミーSNSに接続できません。録画用APIサーバーと接続先を確認してください。')),
        ),
      ),
    );
  }
}

const demoProgressFowId = 'demo.recording.progress';
final demoSceneCount = recordingScenes.length - 1;

class DemoApp extends StatelessWidget {
  const DemoApp({
    super.key,
    required this.data,
    this.backend,
    this.autoplay = const bool.fromEnvironment('RASQ_DEMO_AUTOPLAY'),
  });

  final DemoData data;
  final DemoBackend? backend;
  final bool autoplay;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      sessionStorageProvider.overrideWith(
        (_) => data.storage(demoAccount: backend?.account),
      ),
      pluginRegistryProvider.overrideWith(
        (_) =>
            PluginRegistry()..register(backend?.plugin ?? DemoSnsPlugin(data)),
      ),
      orgateBaseUrlProvider.overrideWithValue(null),
      centralBaseUrlProvider.overrideWithValue(null),
      astellHomeProvider.overrideWith((_) async => data.astell),
      featureTourInstallMarkerProvider.overrideWithValue(
        const DemoInstallMarker(),
      ),
    ],
    child: autoplay ? _DemoTour(data: data, backend: backend) : const RasqApp(),
  );
}

class _DemoTour extends ConsumerStatefulWidget {
  const _DemoTour({required this.data, this.backend});
  final DemoData data;
  final DemoBackend? backend;

  @override
  ConsumerState<_DemoTour> createState() => _DemoTourState();
}

class _DemoTourState extends ConsumerState<_DemoTour> {
  Timer? _next;
  final _cueTimers = <Timer>[];
  DemoActions? _actions;
  GoRouter? _router;
  String? _location;
  bool _stopped = false;
  OverlayManager? _overlays;
  final _progress = ValueNotifier(0);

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
    _actions = DemoActions(
      ref,
      widget.data,
      post: widget.backend?.post,
      expectRoute: (location) => _location = location,
    );
    _overlays = ref.read(overlayManagerProvider);
    unawaited(
      _overlays!.showFow<void>(
        id: demoProgressFowId,
        barrierBehavior: OverlayBarrierBehavior.none,
        spec: FowSpec(
          confirmMode: FowConfirmMode.stick,
          initialHeightFactor: 0.075,
          minHeightFactor: 0.075,
          maxHeightFactor: 0.075,
          heightStops: const [0.075, 0.075],
          resizable: false,
          showHandle: false,
          bodyMove: false,
          dockAboveFooter: true,
        ),
        builder: (_, _) => ValueListenableBuilder<int>(
          valueListenable: _progress,
          builder: (context, scene, _) => IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Text('デモ ${scene + 1}/$demoSceneCount'),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: (scene + 1) / demoSceneCount,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    _router!.routerDelegate.addListener(_onRouteChanged);
    _show(0);
  }

  void _show(int index) {
    if (!mounted || _stopped) return;
    _clearScene();
    final scene = recordingScenes[index];
    if (index < demoSceneCount) _progress.value = index;
    final post = widget.backend?.post;
    final location = switch (scene.location) {
      '/post/p1' when post != null => '/post/${Uri.encodeComponent(post.id)}',
      '/user/demo-author' when post != null =>
        '/user/${Uri.encodeComponent(post.author.id)}',
      _ => scene.location,
    };
    _navigate(location);
    if (_stopped) return;
    if (index < demoSceneCount) {
      for (final cue in scene.cues) {
        _cueTimers.add(Timer(cue.at, () => _actions?.perform(cue.operation)));
      }
      _next = Timer(scene.duration, () => _show(index + 1));
    } else {
      _stop();
    }
  }

  void _navigate(String location) {
    _location = location;
    _router!.go(
      location,
      extra: location == Routes.exEdit
          ? const ExEditArgs(
              name: 'ExEdit demo',
              project: ExEditProject(canvas: Size(1280, 720)),
            )
          : null,
    );
  }

  void _clearScene() {
    for (final timer in _cueTimers) {
      timer.cancel();
    }
    _cueTimers.clear();
    _actions?.clear();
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
    _clearScene();
    _overlays?.close(demoProgressFowId, reason: OverlayCloseReason.discard);
    _router?.routerDelegate.removeListener(_onRouteChanged);
    _router = null;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _stop();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const RasqApp();
}
