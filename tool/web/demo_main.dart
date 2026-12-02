// Start with tool/run_preview.sh --offline [--autoplay] -d <device>.
// This entrypoint is also usable with flutter build web -t tool/web/demo_main.dart.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/features/onboarding/feature_tour.dart';
import 'package:rasq_client/features/vc/astell_providers.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'demo_data.dart';

typedef DemoScene = ({String location, Duration duration});

const recordingScenes = <DemoScene>[
  (location: Routes.home, duration: Duration(seconds: 5)),
  (location: '/post/p1', duration: Duration(seconds: 5)),
  (location: Routes.vc, duration: Duration(seconds: 6)),
  (location: Routes.bookmarks, duration: Duration(seconds: 4)),
  (location: Routes.devicePlans, duration: Duration(seconds: 8)),
  (location: Routes.snsDiscoverContent, duration: Duration(seconds: 5)),
  (location: Routes.settings, duration: Duration(seconds: 5)),
  (location: Routes.home, duration: Duration.zero),
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(DemoApp(data: DemoData(DateTime.now())));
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
    child: autoplay ? const _DemoTour() : const RasqApp(),
  );
}

class _DemoTour extends ConsumerStatefulWidget {
  const _DemoTour();

  @override
  ConsumerState<_DemoTour> createState() => _DemoTourState();
}

class _DemoTourState extends ConsumerState<_DemoTour> {
  Timer? _next;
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
    _router!.routeInformationProvider.addListener(_onRouteChanged);
    _show(0);
  }

  void _show(int index) {
    if (!mounted || _stopped) return;
    final scene = recordingScenes[index];
    _location = scene.location;
    _router!.go(scene.location);
    if (_stopped) return;
    if (index + 1 < recordingScenes.length) {
      _next = Timer(scene.duration, () => _show(index + 1));
    } else {
      _stop();
    }
  }

  void _onRouteChanged() {
    if (_router?.routeInformationProvider.value.uri.path != _location) _stop();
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
    _router?.routeInformationProvider.removeListener(_onRouteChanged);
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
