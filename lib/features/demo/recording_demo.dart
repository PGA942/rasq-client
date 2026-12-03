import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/navigation.dart' show visibleLocationOf;
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/recording_mode.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/features/media/exedit/exedit_model.dart';
import 'package:rasq_client/features/media/exedit/exedit_screen.dart';
import 'package:rasq_client/features/onboarding/feature_tour.dart';
import 'package:rasq_client/features/vc/astell_providers.dart';
import 'package:rasq_client/l10n/l10n.dart';
import 'package:rasq_client/l10n/ui_locale.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'demo_actions.dart';
import 'demo_backend.dart';
import 'demo_data.dart';
import 'demo_script.dart';

const demoProgressFowId = 'demo.recording.progress';
final demoSceneCount = recordingScenes.length - 1;

class DemoApp extends StatefulWidget {
  const DemoApp({
    super.key,
    required this.data,
    this.backend,
    this.locale,
    this.onReturnToSettings,
    this.autoplay = const bool.fromEnvironment('RASQ_DEMO_AUTOPLAY'),
  });

  final DemoData data;
  final DemoBackend? backend;
  final Locale? locale;
  final bool autoplay;
  final VoidCallback? onReturnToSettings;

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  // A recording never inherits the live account store or open overlay stack.
  late final _container = ProviderContainer(
    overrides: [
      recordingModeProvider.overrideWithValue(true),
      if (widget.locale case final locale?)
        uiLocaleProvider.overrideWithValue(locale),
      sessionStorageProvider.overrideWith(
        (_) => widget.data.storage(demoAccount: widget.backend?.account),
      ),
      pluginRegistryProvider.overrideWith(
        (_) =>
            PluginRegistry()
              ..register(widget.backend?.plugin ?? DemoSnsPlugin(widget.data)),
      ),
      orgateBaseUrlProvider.overrideWithValue(null),
      centralBaseUrlProvider.overrideWithValue(null),
      astellHomeProvider.overrideWith((_) async => widget.data.astell),
      featureTourInstallMarkerProvider.overrideWithValue(
        const DemoInstallMarker(),
      ),
    ],
  );

  @override
  void dispose() {
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UncontrolledProviderScope(
    container: _container,
    child: widget.autoplay
        ? _DemoTour(
            data: widget.data,
            backend: widget.backend,
            onReturnToSettings: widget.onReturnToSettings,
          )
        : const RasqApp(),
  );
}

class _DemoTour extends ConsumerStatefulWidget {
  const _DemoTour({required this.data, this.backend, this.onReturnToSettings});
  final DemoData data;
  final DemoBackend? backend;
  final VoidCallback? onReturnToSettings;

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
  final _progress = ValueNotifier((
    index: 0,
    label: recordingScenes.first.label,
  ));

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
    final view = View.of(context);
    final height = view.physicalSize.height / view.devicePixelRatio;
    final factor = (56 / height).clamp(0.075, 0.25);
    unawaited(
      _overlays!.showFow<void>(
        id: demoProgressFowId,
        barrierBehavior: OverlayBarrierBehavior.none,
        spec: FowSpec(
          confirmMode: FowConfirmMode.stick,
          initialHeightFactor: factor,
          minHeightFactor: factor,
          maxHeightFactor: factor,
          heightStops: [factor, factor],
          resizable: false,
          showHandle: false,
          bodyMove: false,
          // Keep the return control clear of the scene's bottom-docked FOWs.
          attachTop: widget.onReturnToSettings != null,
          dockAboveFooter: widget.onReturnToSettings == null,
        ),
        builder: (_, _) => ValueListenableBuilder(
          valueListenable: _progress,
          builder: (context, progress, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: constraints.maxWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('デモ ${progress.index + 1}/$demoSceneCount'),
                            Text(
                              progress.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            LinearProgressIndicator(
                              value: (progress.index + 1) / demoSceneCount,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.onReturnToSettings != null)
                  TextButton(
                    onPressed: _returnToSettings,
                    child: Text(context.l10n.customPluginDemoReturnSettings),
                  ),
              ],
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
    _progress.value = (
      index: index < demoSceneCount ? index : demoSceneCount - 1,
      label: scene.label,
    );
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
        _cueTimers.add(
          Timer(cue.at, () {
            _progress.value = (index: index, label: cue.operation.label);
            _actions?.perform(cue.operation);
          }),
        );
      }
      _next = Timer(scene.duration, () => _show(index + 1));
    } else {
      _stop(keepProgress: widget.onReturnToSettings != null);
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
      _stop(keepProgress: widget.onReturnToSettings != null);
    }
  }

  bool _onKey(KeyEvent event) {
    if (_stopped ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    _returnToSettings();
    return true;
  }

  void _returnToSettings() {
    _stop();
    widget.onReturnToSettings?.call();
  }

  void _stop({bool keepProgress = false}) {
    _stopped = true;
    _next?.cancel();
    _clearScene();
    if (!keepProgress) {
      _overlays?.close(demoProgressFowId, reason: OverlayCloseReason.discard);
    }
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
