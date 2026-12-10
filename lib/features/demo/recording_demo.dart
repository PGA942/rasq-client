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
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_screen.dart';
import 'package:rasq_client/features/onboarding/feature_tour.dart';
import 'package:rasq_client/features/vc/astell_providers.dart';
import 'package:rasq_client/l10n/l10n.dart';
import 'package:rasq_client/l10n/ui_locale.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'demo_actions.dart';
import 'demo_backend.dart';
import 'demo_data.dart';
import 'demo_script.dart';

const demoProgressChipKey = ValueKey('demo.recording.progress');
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
  bool _showProgress = true;
  bool _expanded = false;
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
      '/post/p2' when post != null =>
        '/post/${Uri.encodeComponent(widget.backend?.secondPost?.id ?? post.id)}',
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
            _progress.value = (index: index, label: cue.label);
            _actions?.perform(cue);
          }),
        );
      }
      _next = Timer(scene.duration, () => _show(index + 1));
    } else {
      _stopAndUpdateProgress(keepProgress: widget.onReturnToSettings != null);
    }
  }

  void _navigate(String location) {
    _location = location;
    _router!.go(
      location,
      extra: location == Routes.plusEdit
          ? const PlusEditArgs(
              name: 'PlusEdit demo',
              project: PlusEditProject(canvas: Size(1280, 720)),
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
      _stopAndUpdateProgress(keepProgress: widget.onReturnToSettings != null);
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
    _stopAndUpdateProgress();
    widget.onReturnToSettings?.call();
  }

  void _stop() {
    _stopped = true;
    _next?.cancel();
    _clearScene();
  }

  void _stopAndUpdateProgress({bool keepProgress = false}) {
    _stop();
    if (!keepProgress && mounted) setState(() => _showProgress = false);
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
  Widget build(BuildContext context) => RasqApp(
    foreground: !_showProgress
        ? null
        : Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              minimum: const EdgeInsets.only(top: 6),
              child: Center(
                child: ValueListenableBuilder(
                  valueListenable: _progress,
                  builder: (context, progress, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        label: context.l10n.customPluginDemoProgress,
                        expanded: _expanded,
                        child: Material(
                          elevation: 4,
                          shape: const CircleBorder(),
                          color: Theme.of(context).colorScheme.surface,
                          child: InkWell(
                            key: demoProgressChipKey,
                            customBorder: const CircleBorder(),
                            onTap: () => setState(() => _expanded = !_expanded),
                            child: SizedBox.square(
                              dimension: 40,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  SizedBox.square(
                                    dimension: 34,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      value:
                                          (progress.index + 1) / demoSceneCount,
                                    ),
                                  ),
                                  Icon(
                                    _expanded
                                        ? Icons.expand_less
                                        : Icons.play_arrow,
                                    size: 19,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_expanded)
                        Card(
                          margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 320),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'デモ ${progress.index + 1}/$demoSceneCount',
                                  ),
                                  Text(
                                    progress.label,
                                    textAlign: TextAlign.center,
                                  ),
                                  if (widget.onReturnToSettings != null)
                                    TextButton(
                                      onPressed: _returnToSettings,
                                      child: Text(
                                        context
                                            .l10n
                                            .customPluginDemoReturnSettings,
                                      ),
                                    )
                                  else
                                    const SizedBox(height: 8),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
  );
}
