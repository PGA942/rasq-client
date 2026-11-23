import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../child_safe/child_safe_providers.dart';
import '../compose/compose_target.dart';
import '../compose/composer_sheet.dart';
import '../plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../vc/astell_fows.dart';
import '../vc/astell_providers.dart';
import 'broadcast_media.dart';
import '../../app/router.dart';
import '../../l10n/l10n.dart';
import 'screen_glimpse.dart';

/// 画面の共有(配信)の知らせを聞いている画面の数(いまは「サーバーを探す」の画面)。0 なら、受け手がいない。
final glimpseListeners = ValueNotifier<int>(0);

/// 何も開いていないときに画面の共有を始めたら、使い道を選ぶ窓を出す (ユーザー指定 2026-11-23「『サーバーを探す』などの
/// デフォルト機能か『ASTell を作ってそのまま共有』『録画する』を選ぶポップアップ」)。
class ScreenShareChooserHost extends ConsumerStatefulWidget {
  const ScreenShareChooserHost({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ScreenShareChooserHost> createState() => _ScreenShareChooserHostState();
}

class _ScreenShareChooserHostState extends ConsumerState<ScreenShareChooserHost> {
  StreamSubscription<GlimpseEvent>? _sub;
  bool _asking = false;
  bool _creating = false;
  String? _active;
  String? _room;
  final _movies = <String>{};
  bool _importing = false;
  late final OverlayManager _manager;

  @override
  void initState() {
    super.initState();
    _manager = ref.read(overlayManagerProvider);
    _manager.addListener(_composerChanged);
    final g = ref.read(screenGlimpseProvider);
    if (g.native) {
      _sub = g.events.listen(_onEvent);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(ref.read(iosBroadcastMediaProvider)?.probe());
      });
    }
  }

  @override
  void dispose() {
    _manager.removeListener(_composerChanged);
    unawaited(_sub?.cancel());
    super.dispose();
  }

  void _notice(String message) {
    ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _onEvent(GlimpseEvent e) async {
    if (!mounted) return;
    final media = ref.read(iosBroadcastMediaProvider);
    final id = e.id;
    if (e.type == 'movie' && media != null && id != null) {
      _movies.add(id);
      await _importMovies(media);
      return;
    }
    if (e.type == 'stopped' || e.type == 'done') {
      if (e.reason == 'recordError') _notice(appL10n.onboardingDiscoverRecordingFailed);
      if (id != null && id != _active) return;
      _active = null;
      final manager = ref.read(overlayManagerProvider);
      if (_asking) manager.close('screenShare.chooser');
      if (_creating) manager.close(astellCreateFowId);
      final session = ref.read(astellSessionProvider);
      if (_room != null && session?.room.id == _room && session!.screenShareOn) {
        await ref.read(astellSessionProvider.notifier).toggleScreenShare();
      }
      _room = null;
      return;
    }
    if (e.type == 'armed' && glimpseListeners.value > 0) {
      if (id != null && media != null) await media.select(id, 'find');
      return;
    }
    if (e.type != 'armed' || _asking || (id != null && id == _active)) return;
    _active = id;
    _asking = true;
    try {
      final gate = ref.read(childGateProvider);
      final l = appL10n;
      final pick = await ref.read(overlayManagerProvider).showChoiceAlert<String>(
        id: 'screenShare.chooser',
        title: l.onboardingDiscoverShareChooserTitle,
        message: l.onboardingDiscoverShareChooserMessage,
        cancelText: null,
        choices: [
          RasqAlertChoice(l.onboardingDiscoverShareChooserFind, 'find', primary: true, key: const ValueKey('screenShare.chooser.find')),
          if (media != null && id != null) ...[
            if (gate.featureAllowed('astell.join'))
              RasqAlertChoice(l.onboardingDiscoverShareChooserAstell, 'astell', key: const ValueKey('screenShare.chooser.astell')),
            if (childComposeFeatureBlock(gate, media: true) == null)
              RasqAlertChoice(l.onboardingDiscoverShareChooserRecord, 'record', key: const ValueKey('screenShare.chooser.record')),
          ],
          RasqAlertChoice(l.onboardingDiscoverShareChooserStop, 'stop', key: const ValueKey('screenShare.chooser.stop')),
        ],
      );
      if (!mounted || _active != id) return;
      switch (pick) {
        case 'find':
          if (id != null && media != null && !await media.select(id, 'find')) return;
          if (!mounted) return;
          unawaited(ref.read(routerProvider).push(Routes.snsDiscoverContent));
        case 'record' when id != null && media != null:
          if (!await media.select(id, 'hold') || !await media.select(id, 'record')) {
            await media.select(id, 'endBroadcast');
            if (mounted) _notice(l.onboardingDiscoverRecordingFailed);
          }
        case 'astell' when id != null && media != null:
          if (!await media.select(id, 'hold') || !mounted || _active != id) return;
          _creating = true;
          try {
            await openAstellCreateFow(context, ref, onJoined: (room) async {
              if (!mounted || _active != id || !ref.read(childGateProvider).featureAllowed('astell.join')) return;
              final session = ref.read(astellSessionProvider.notifier);
              await session.toggleScreenShare(screenSourceId: 'replaykit:$id');
              if (!mounted) return;
              final state = ref.read(astellSessionProvider);
              if (state?.room.id != room.id || !state!.screenShareOn) return;
              if (_active == id) {
                _room = room.id;
              } else {
                await session.toggleScreenShare();
              }
            });
          } finally {
            _creating = false;
            if (_room == null) await media.select(id, 'endBroadcast');
          }
        default:
          if (id != null && media != null) {
            await media.select(id, 'endBroadcast');
          } else {
            await ref.read(screenGlimpseProvider).cancel();
          }
      }
    } catch (_) {
      if (id != null && media != null) await media.select(id, 'endBroadcast');
      if (mounted) _notice(appL10n.onboardingDiscoverShareFailed);
    } finally {
      _asking = false;
    }
  }

  void _composerChanged() {
    if (!mounted || _importing || _movies.isEmpty || _manager.contains(composerFowId)) return;
    final media = ref.read(iosBroadcastMediaProvider);
    if (media != null) scheduleMicrotask(() { if (mounted) unawaited(_importMovies(media)); });
  }

  Future<void> _importMovies(IosBroadcastMedia media) async {
    if (_importing) return;
    _importing = true;
    try {
      while (mounted && _movies.isNotEmpty) {
        if (_manager.contains(composerFowId)) break;
        final id = _movies.first;
        _movies.remove(id);
        try {
          if (childComposeFeatureBlock(ref.read(childGateProvider), media: true) != null) continue;
          final destination = ref.read(currentAccountSessionProvider);
          final bytes = await media.movie(id, destination?.account);
          if (!mounted) return;
          if (bytes == null || bytes.isEmpty) {
            _notice(appL10n.onboardingDiscoverAttachmentFailed);
            continue;
          }
          if (childComposeFeatureBlock(ref.read(childGateProvider), media: true) != null) continue;
          if (_manager.contains(composerFowId)) {
            _movies.add(id);
            break;
          }
          final composer = showComposer(ref, const ComposeNormal(), postAs: destination,
              initialFiles: [ComposerInitialFile(bytes: bytes, name: 'screen-recording.mp4', mimeType: 'video/mp4')]);
          await media.acknowledge(id);
          await composer;
        } catch (_) {
          if (mounted) _notice(appL10n.onboardingDiscoverAttachmentFailed);
        }
      }
    } finally {
      _importing = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
