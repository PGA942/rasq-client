import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../app/navigation.dart' show visibleLocationOf;
import '../app/providers.dart';
import '../app/router.dart';
import '../features/settings/settings_dsl.dart' show settingValue;
import 'column_layout.dart';
import '../features/theme/theme_display.dart' show columnThemesProvider;
import '../features/onboarding/screen_share_chooser.dart' show ScreenShareChooserHost;
import 'nav.dart';
import 'page_panes.dart' show pagePanesFowSlots;
import 'third_column.dart';

bool _inSettings(String path) => path == Routes.settings || path.startsWith('${Routes.settings}/');

/// stick FOW の根本を持ち上げる量 = フッターメニューの実高さ (D-047/D-049)。
/// 実高さ = NavigationBar のテーマ高さ + 上枠線 1.2(rasq_shell)。
/// 幅が広くレールを表示する場合や、フッターのないアプリ直下ページでは持ち上げない。
/// 高さ段階の実測(コンポーザーの「全部ピッタリ」計算)も同じ値を使う。
double fowDockInsetOf(BuildContext ctx, GoRouter router) {
  if (usesTabletShell(MediaQuery.sizeOf(ctx).width)) return 0;
  final config = router.routerDelegate.currentConfiguration;
  final loc = config.uri.path;
  final inSettings = _inSettings(visibleLocationOf(config));
  if (inSettings && !ProviderScope.containerOf(ctx, listen: false).read(settingsNavigationVisibleProvider)) return 0;
  final inTab = RasqNavTab.values.any((tab) => loc.startsWith(tab.path));
  if (!inTab && !inSettings) return 0;
  return RasqSizes.navHeight + rasqNavFooterBorder + MediaQuery.paddingOf(ctx).bottom;
}

/// アプリヘッダーの実高さ (D-065): FOW を「ヘッダーに下付き」で付けるときの
/// 上端 = ステータスバー + ページヘッダー高さ。
double fowTopInsetOf(BuildContext ctx) => MediaQuery.paddingOf(ctx).top + RasqSizes.headerHeight;

/// FOW の列スロット (D-062): タブレット幅では第2 / 第3カラムの幾何。840px 未満は空(単一スロット = 中央)。
/// RAi の入力タイルのカラム移動 (D-233) も同じスロットを使う。幅はシェルと同じ [splitColumns] (D-320)。
List<FowColumnSlot> fowColumnSlotsOf(BuildContext ctx, {required bool thirdColumnOccupied, required ColumnLayout layout}) {
  final total = MediaQuery.sizeOf(ctx).width;
  if (!usesTabletShell(total)) return const <FowColumnSlot>[];
  final content = total - rasqNavRailWidth;
  final split = splitColumns(content, layout);
  final col2W = thirdColumnOccupied ? split.small : split.large;
  return [
    FowColumnSlot(x: rasqNavRailWidth, width: col2W),
    FowColumnSlot(x: rasqNavRailWidth + col2W, width: content - col2W),
  ];
}

/// Wraps the whole app navigator (tab shell *and* root-level pages such as
/// login / settings / catalog) so every overlay request — from any screen or
/// plugin — is rendered by the single [OverlayHost].
///
/// Escape closes the topmost dismissible overlay (desktop/web); the back
/// gesture is handled by [OverlayHost]'s PopScope.
class AppOverlayRoot extends ConsumerWidget {
  const AppOverlayRoot({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(overlayManagerProvider);
    manager.legacyDropdownMenus = settingValue(ref, 'appearance.display', 'legacyDropdownMenus', false) == true;
    // 着せ替え (D-335): FOW の地の色と背景のレイヤー(FOW 自身の明るさで判定)。
    // 着せ替えが無いときも同じ形で包む (D-374): 着せ替えを入れた / 外したときに OverlayHost とアプリの中身(ナビゲーター)が
    // 作り直されないように。作り直すと、画面の FAB の Hero のタグが重なって落ち、FOW の背景も変わらなかった。
    final skin = RasqSkinScope.of(context);
    final fowSkin = (
      color: (BuildContext ctx) => skin?.surface(RasqSkinSurfaceId.fow, Theme.of(ctx).brightness)?.color,
      decorate: (BuildContext ctx, Widget panel) => RasqSkinned(surface: RasqSkinSurfaceId.fow, stable: true, child: panel),
      // 面の文字色 (D-337): ハンドル / 見出しも含めて。
      theme: (BuildContext ctx, ThemeData base) => skin?.surface(RasqSkinSurfaceId.fow, base.brightness)?.onColor == null ? base : RasqSkin.withOnColor(base, skin!.surface(RasqSkinSurfaceId.fow, base.brightness)!.onColor!),
    );
    Widget host = OverlayHost(
      manager: manager,
      fowDockInset: (ctx) => fowDockInsetOf(ctx, ref.read(routerProvider)),
      fowTopInset: fowTopInsetOf,
      // FOW の上辺はステータスバー + 32px より下 (D-178): ハンドルがコントロールセンター等に吸われない。
      fowTopClearance: (ctx) => MediaQuery.paddingOf(ctx).top + 32,
      // 壁付けピン (D-063) は小型カラムの幅で壁側カラムに張り付く(幅は設定「カラムの幅」 D-320)。
      fowPinnedWidth: _pinnedWidth(context, ref.watch(columnLayoutProvider)),
      // FOW の列スロット (D-062): タブレット幅では第2/第3カラムの幾何を
      // 供給し、FOW はカラム中心に揃いカラム幅に収まる。
      fowColumns: (ctx) {
        // 2 カラムの全画面ページ (D-925: ブックマーク / リスト / カレンダー / ストア) は、そのページのカラム。
        final panes = pagePanesFowSlots();
        if (panes != null) return panes;
        final config = ref.read(routerProvider).routerDelegate.currentConfiguration;
        final path = visibleLocationOf(config);
        final inSettings = _inSettings(path);
        if (inSettings && !ref.read(settingsNavigationVisibleProvider)) return [];
        return fowColumnSlotsOf(
          ctx,
          thirdColumnOccupied: inSettings || ref.read(thirdColumnProvider) != null,
          layout: ref.read(columnLayoutProvider),
        );
      },
      child: child,
    );
    // カラムのページが着ているテーマ(スレッドの Atmos など)を、そのカラムから出した FOW にも (ColumnThemes)。
    final columnThemes = ref.watch(columnThemesProvider);
    ThemeData? columnTheme(BuildContext ctx, int column) =>
        columnThemes.values.where((e) => e.column == column).lastOrNull?.data;
    host = FowPanelSkin(color: fowSkin.color, decorate: fowSkin.decorate, theme: fowSkin.theme, columnTheme: columnThemes.isEmpty ? null : columnTheme, child: host);
    // 何も開いていないときに画面の共有を始めたら、使い道を選ぶ窓 (2026-11-23)。
    if (!rasqUltraLowResource) host = ScreenShareChooserHost(child: host);
    return OverlayScope(
      manager: manager,
      child: CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => manager.handleBack()},
        child: Focus(
          autofocus: true,
          skipTraversal: true,
          child: host,
        ),
      ),
    );
  }
}

/// 壁付けピンの幅 = 小型カラムの幅 (D-320)。840px 未満はこれまでの検索ホーム幅。
double _pinnedWidth(BuildContext context, ColumnLayout layout) {
  final total = MediaQuery.sizeOf(context).width;
  if (!usesTabletShell(total)) return kSearchHomeColumnWidth;
  return splitColumns(total - rasqNavRailWidth, layout).small;
}
