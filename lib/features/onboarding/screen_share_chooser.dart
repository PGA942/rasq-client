import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../l10n/l10n.dart';
import 'screen_glimpse.dart';

/// 画面の共有(配信)の知らせを聞いている画面の数(いまは「サーバーを探す」の画面)。0 なら、受け手がいない。
final glimpseListeners = ValueNotifier<int>(0);

/// 何も開いていないときに画面の共有を始めたら、使い道を選ぶ窓を出す (ユーザー指定 2026-11-23「『サーバーを探す』などの
/// デフォルト機能か『ASTell を作ってそのまま共有』『録画する』を選ぶポップアップ」)。
/// いま選べるのは「サーバーを探す」(読み取りの画面を開く。共有を止めたら、その画面が結果を受け取る)と「やめる」。
/// ASTell への共有と録画は、拡張機能の側の仕組みがまだ無いので「準備中」と書くだけ。
class ScreenShareChooserHost extends ConsumerStatefulWidget {
  const ScreenShareChooserHost({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ScreenShareChooserHost> createState() => _ScreenShareChooserHostState();
}

class _ScreenShareChooserHostState extends ConsumerState<ScreenShareChooserHost> {
  StreamSubscription<GlimpseEvent>? _sub;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    final g = ref.read(screenGlimpseProvider);
    if (g.native) _sub = g.events.listen(_onEvent);
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  Future<void> _onEvent(GlimpseEvent e) async {
    if (e.type != 'armed' || glimpseListeners.value > 0 || _asking || !mounted) return;
    _asking = true;
    try {
      final l = appL10n;
      final pick = await ref.read(overlayManagerProvider).showChoiceAlert<String>(
        id: 'screenShare.chooser',
        title: l.onboardingDiscoverShareChooserTitle,
        message: l.onboardingDiscoverShareChooserMessage,
        cancelText: null,
        choices: [
          RasqAlertChoice(l.onboardingDiscoverShareChooserFind, 'find', primary: true, key: const ValueKey('screenShare.chooser.find')),
          RasqAlertChoice(l.onboardingDiscoverShareChooserStop, 'stop', key: const ValueKey('screenShare.chooser.stop')),
        ],
      );
      if (!mounted) return;
      switch (pick) {
        case 'find':
          unawaited(ref.read(routerProvider).push(Routes.snsDiscoverContent));
        default:
          await ref.read(screenGlimpseProvider).cancel();
      }
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
