import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:plugin_runtime/plugin_runtime.dart' show CustomTimelineSpec, WasmSnsSession;
import 'package:rrl_renderer/rrl_renderer.dart' show rrlIconFor;
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../ads/timeline_ads.dart';
import '../../backend/rasq_account_page_api.dart';
import '../profile/rasq_post_tile.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../shell/headers.dart';
import '../../shell/column_layout.dart';
import '../../shell/rasq_admission.dart' show RasqAdmissionBanner;
import '../../shell/rasq_shell.dart';
import '../../shell/scroll_memory.dart';
import '../../shell/scroll_to_top.dart' show VisibleTabPage, scrollToTopIn;
import '../settings/low_resource_mode.dart';
import '../settings/settings_dsl.dart';
import 'timeline_hide.dart';
import '../nodeprog/node_tabs.dart';
import '../nodeprog/timeline_temp_fow.dart';
import '../nodeprog/tl_config_store.dart';
import '../relational/relational_timeline_view.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import 'custom_tile_row.dart';
import 'create_fow.dart';
import 'home_header.dart';
import 'new_posts_pill.dart';
import 'own_posts.dart';
import 'post_row.dart';
import 'timeline_providers.dart';
import 'timeline_search.dart';
import '../media/viewer_sequence.dart';
import '../nodeprog/tl_components.dart' show TlDisplayMode;
import '../nodeprog/tl_sections_view.dart';
import '../../l10n/l10n.dart';

/// タイムライン一時変更 FOW (D-338) を開いている間の、FOW のタブ(スコープ `tl.<id>`)。ホームのタブと揃える。
final homeTimelineFowScope = ValueNotifier<String?>(null);

/// ホームTL. Tabs = おすすめ(social) / フォロー中(home) + plugin timelines
/// (ローカル/グローバル…) + 関連(リレーショナルTL, 保留 D-011).
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.timelineId});

  /// 極低リソース版の /home?tl=… で選ばれているタイムライン。
  final String? timelineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 総合表示 (D-088): アカウントバンドル選択中はヘッダーが RASQ アカウント、
    // TL は全アカウント合流の「総合」+ 関連(関連は元からバンドル供給)。
    final bundle = ref.watch(bundleViewProvider);
    final me = bundle ? ref.watch(rasqAccountProvider) : ref.watch(currentUserProvider);
    final session = ref.watch(currentSnsSessionProvider);
    // カスタム TL (M5e / D-080): TL プラグインの宣言をタブに足す。
    final customs = rasqUltraLowResource ? const <CustomTimelineSpec>[] : ref.watch(customTimelinesProvider).value ?? const <CustomTimelineSpec>[];
    // ノードTLタブ (D-101): ノードエディタの「+」で作ったタブ。総合表示では
    // **全アカウント分を集合表示** (D-108、… メニューの設定でオフにできる)。
    final nodeTabs = rasqUltraLowResource ? const <NodeTab>[] : ref.watch(nodeTabsProvider);
    // チャイルドセーフ (D-307): 見守りの時間は、全アカウントのグローバル TL を 1 本に合流した TL だけ
    // (フォロー中 / AsTell もここへ畳む)。AsTell を止めていればヘッダーの AsTell も出さない。
    final gate = ref.watch(childGateProvider);
    final window = gate.inTimeWindow;
    // タブの並び (D-339): 「タイムラインをカスタマイズ」のタブ行で並べ替えた順。
    final order = ref.watch(tlTabOrderProvider);
    // 一時的にしまった TL (2026-11-26) はタブに出さない。
    final hidden = ref.watch(hiddenTimelinesProvider);
    final visibleKinds = window
        ? [childSafeWindowKind]
        : withoutHidden(applyTlTabOrder(
            bundle
                ? [
                    TimelineKind.bundle,
                    if (!rasqUltraLowResource) TimelineKind.relational,
                    if (!rasqUltraLowResource && ref.watch(bundleNodeTabsVisibleProvider))
                      for (final (_, t) in ref.watch(allNodeTabsProvider)) TimelineKind(t.id, t.label),
                  ]
                : _tabKinds(session, customs, nodeTabs),
            (k) => 'tl.${k.id}',
            order), (k) => k.id, hidden);
    final kinds = rasqUltraLowResource && visibleKinds.isEmpty
        ? [bundle ? TimelineKind.bundle : session?.timelines.firstOrNull ?? TimelineKind.home]
        : visibleKinds;
    // `↓{タイムライン名}` (D-338): 選んでいるタブをもう一度押すと、タイムライン一時変更 FOW。関連(ルールベースの別の画面)と
    // 見守りの時間の TL は構成を持たないので出さない。一時変更中 / 探している TL はタブの名前の右肩に点。
    final temporary = ref.watch(tlTemporaryConfigsProvider);
    final searching = ref.watch(timelineSearchProvider);
    final tabs = [
      for (final k in kinds)
        RasqTabItem(
          _label(k),
          id: k.id,
          chevron: _hasTempFow(k),
          dot: temporary.containsKey('tl.${k.id}') || searching.containsKey(k.id),
        ),
    ];
    final layout = ref.watch(settingsAreaProvider(columnLayoutArea)).value;
    final deck = !rasqUltraLowResource && !window && layout?['timelineDeck'] == true && kinds.length > 1;
    final width = validColumnPx(layout?['timelineWidth']);
    Widget timeline(TimelineKind k) => k == TimelineKind.relational
        ? const RelationalTimelineView(key: ValueKey('tl.view.relational'))
        : _TimelineView(key: ValueKey('tl.view.${k.id}'), kind: k);
    final initial = kinds.indexOf(bundle ? TimelineKind.bundle : TimelineKind.home).clamp(0, kinds.length - 1);
    final requested = rasqUltraLowResource ? kinds.indexWhere((kind) => kind.id == timelineId) : -1;
    final selected = requested < 0 ? initial : requested;
    // ヘッダー (D-377): 右上の ↑ でしまう(バーとタブ行を無くし、アイコン・新着だけを浮かべる。D-410: アイコンで戻す)。
    final collapsed = ref.watch(homeHeaderCollapsedProvider);
    final astellInHeader = !(settingValue(ref, 'astell.tiles', 'headerStrip', true) == false || window || !gate.featureAllowed('astell.join'));
    void openSidebar() => RasqShell.openSidebar(context, ref);

    return DefaultTabController(
      // タブの数が変わる(見守りの時間の出入り)と作り直す。
      key: ValueKey((window, rasqUltraLowResource ? kinds[selected].id : null)),
      length: tabs.length,
      initialIndex: selected,
      animationDuration: rasqUltraLowResource ? Duration.zero : null,
      // 開いているタブを並べ替え / 一時変更 FOW と揃える。
      child: _TabFollower(ids: [for (final k in kinds) k.id], child: Scaffold(
        // フォロー中のホストの AsTell (D-163) と Swing (D-377) のバンドルをヘッダーに並べる。しまっていればバーは無し。
        appBar: collapsed
            ? null
            : RasqHomeHeader(
                me: me,
                onAvatarTap: openSidebar,
                // Tell タイル (D-238、設定 `astell.tiles`): 出す / 出さないと並べる数。
                vcWidget: rasqUltraLowResource ? null : HomeHeaderStrip(astell: astellInHeader, max: ((settingValue(ref, 'astell.tiles', 'headerMax', 4) as num).round()).clamp(1, 8)),
                trailingIcon: Icons.keyboard_arrow_up,
                trailingTooltip: context.l10n.homeHeaderCollapse,
                trailingKey: const ValueKey('home.header.collapse'),
                onTrailingTap: () => setHomeHeaderCollapsed(ref, true),
              ),
        body: Stack(children: [
          Column(children: [
          // タブの行 (D-951、ユーザー指定 2026-12-17「TL タブの線の重複を無くす(下側を消す)」): 線はタブの区切り線(TabBar の
          // divider)だけ。前は行の下にも枠線があり、歯車(48)のぶん 1px 下にもう 1 本見えていた。歯車はタブの高さに収める。
          if (!collapsed) SizedBox(
            key: const ValueKey('home.timeline.tabRow'),
            height: RasqSizes.minTap + 2,
            child: Row(children: [
              Expanded(
                child: RasqTabs(
                  key: const ValueKey('home.timeline.tabs'),
                  items: tabs,
                  onTap: rasqUltraLowResource
                      ? (i) {
                          if (i != selected) {
                            context.go(Uri(path: Routes.home, queryParameters: {'tl': kinds[i].id}).toString());
                          }
                        }
                      : null,
                  // RAi の案内が指す名前 (D-384): 選んでいるタブの ∨ = タイムラインを一時変更。
                  chevronTooltip: context.l10n.homeTimelineTemp,
                  onSelectedTabTap: (i, _) => showTimelineTempFow(
                    ref,
                    tabs: [for (final k in kinds) if (_hasTempFow(k)) ('tl.${k.id}', _label(k))],
                    scope: 'tl.${kinds[i].id}',
                    scopeSync: homeTimelineFowScope,
                  ),
                ),
              ),
              // RAi は TL のタブ行では隠す (D-103 でユーザーが指定 —
              // ノードエディタのパレット側にだけ置く)。
              // タイムライン設定 (D-090/D-121): 簡略版のカスタマイズ画面へ
              // (SNSタイムライン + アルゴリズムのコンポーネント積み。
              // 自由形ノードキャンバスは一旦無効化)。
              if (!window && kinds.isNotEmpty) Builder(builder: (ctx) {
                return DecoratedBox(
                  // 歯車の下にもタブと同じ区切り線(タブの線とつながる 1 本)。
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Theme.of(ctx).colorScheme.outlineVariant))),
                  child: RasqIconButton(
                  key: const ValueKey('home.timeline.settings'),
                  icon: Icons.settings,
                  size: 20,
                  tooltip: context.l10n.homeTimelineSettings,
                  onPressed: () {
                    final i = rasqUltraLowResource ? selected : DefaultTabController.of(ctx).index.clamp(0, kinds.length - 1);
                    final kind = kinds[i];
                    if (rasqUltraLowResource) {
                      ctx.push(Routes.tinyTlConfig(kind.id), extra: kind);
                    } else {
                      ctx.push(Routes.tlConfig('tl.${kind.id}'));
                    }
                  },
                ));
              }),
            ]),
          ),
          // 入場の審査を通っていない (D-548): 自分の SNS はこのまま使える案内。閉じられる(TL の読み書きの邪魔をしない)。
          const RasqAdmissionBanner(dismissible: true),
          Expanded(
            child: deck
                ? _TimelineDeck(kinds: kinds, width: (width ?? 360).toDouble(), buildTimeline: timeline)
                : Align(child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: width?.toDouble() ?? double.infinity),
                    child: rasqUltraLowResource
                        ? timeline(kinds[selected])
                        : TabBarView(children: [
                            for (final (i, k) in kinds.indexed)
                              VisibleTabPage(key: ValueKey('tl.page.${k.id}'), index: i, child: timeline(k)),
                          ]),
                  )),
          ),
          ]),
          // しまったヘッダー: TL の上に浮かべる。
          if (collapsed)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: RasqFloatingHomeHeader(
                key: const ValueKey('home.header.floating'),
                me: me,
                // D-410: しまっている間は、アイコンを押すとヘッダーを戻す(↓ は無くした)。
                arrivals: rasqUltraLowResource ? null : HomeHeaderArrivals(astell: astellInHeader),
                onExpand: () => setHomeHeaderCollapsed(ref, false),
              ),
            ),
        ]),
        // ＋ (D-381): タップ = 投稿、上へスワイプ = Swing、下へスワイプ = AsTell(設定で変えられる)。
        // 画面ごとに違う Hero のタグ (D-374): 既定のタグは、タブの画面が同じルームに並ぶと重なる。
        // 投稿したら見えている TL を読み直す (D-507): ＋ に限らずコンポーザーが [ownPostsProvider] で知らせ、各 TL が自分で読み直す
        // (前はここで「フォロー中」の TL だけを読み直していた)。
        floatingActionButton: const RadialCreateFab(scope: 'home', heroTag: 'fab.home'),
      )),
    );
  }

  static bool _hasTempFow(TimelineKind k) => !rasqUltraLowResource && k != TimelineKind.relational && k != childSafeWindowKind;

  static List<TimelineKind> _tabKinds(SnsSession? session, List<CustomTimelineSpec> customs, List<NodeTab> nodeTabs) {
    final supported = session?.timelines ?? const [TimelineKind.home];
    final out = <TimelineKind>[];
    if (supported.contains(TimelineKind.social)) out.add(TimelineKind.social);
    if (supported.contains(TimelineKind.home)) out.add(TimelineKind.home);
    if (!rasqUltraLowResource) out.add(TimelineKind.relational);
    for (final k in supported) {
      if (!out.contains(k)) out.add(k);
    }
    // カスタム TL (M5e / D-080): TL プラグイン宣言のタブ。
    for (final c in customs) {
      if (c.id.startsWith('slot:')) continue; // スロットの TL プラグインはタブではなくアルゴリズム部品 (D-169)
      out.add(TimelineKind('custom:${c.id}', c.label));
    }
    // ノードTLタブ (D-101): 中身はノードグラフの実行結果。
    for (final t in nodeTabs) {
      out.add(TimelineKind(t.id, t.label));
    }
    return out.take(RasqTabs.maxExtensible).toList();
  }

  static String _label(TimelineKind k) => k == TimelineKind.social ? appL10n.homeTabRecommended : k.label;
}

class _TimelineDeck extends StatefulWidget {
  const _TimelineDeck({required this.kinds, required this.width, required this.buildTimeline});
  final List<TimelineKind> kinds;
  final double width;
  final Widget Function(TimelineKind) buildTimeline;

  @override
  State<_TimelineDeck> createState() => _TimelineDeckState();
}

class _TimelineDeckState extends State<_TimelineDeck> {
  final _scroll = ScrollController();
  TabController? _tabs;
  double _extent = 360;
  bool _syncing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tabs = DefaultTabController.of(context);
    if (_tabs == tabs) return;
    _tabs?.removeListener(_followTab);
    _tabs = tabs..addListener(_followTab);
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _followTab(); });
  }

  void _followTab() {
    if (_syncing || !_scroll.hasClients) return;
    final target = (_tabs!.index * _extent).clamp(0.0, _scroll.position.maxScrollExtent);
    _scroll.animateTo(target, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _tabs?.removeListener(_followTab);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
    _extent = widget.width.clamp(1.0, c.maxWidth);
    return NotificationListener<ScrollEndNotification>(
      onNotification: (n) {
        if (n.depth == 0 && n.metrics.axis == Axis.horizontal && !_tabs!.indexIsChanging) {
          final first = (n.metrics.pixels / _extent).round().clamp(0, widget.kinds.length - 1);
          final selectedEdge = _tabs!.index * _extent;
          if (selectedEdge < n.metrics.pixels - 1 || selectedEdge >= n.metrics.pixels + n.metrics.viewportDimension) {
            _syncing = true;
            _tabs!.index = first;
            _syncing = false;
          }
        }
        return false;
      },
      child: ListView.builder(
        key: const ValueKey('home.timeline.deck'),
        controller: _scroll, scrollDirection: Axis.horizontal, itemExtent: _extent,
        itemCount: widget.kinds.length,
        findChildIndexCallback: (key) {
          final index = widget.kinds.indexWhere((k) => ValueKey(k.id) == key);
          return index < 0 ? null : index;
        },
        itemBuilder: (context, i) {
          final kind = widget.kinds[i];
          return DecoratedBox(key: ValueKey(kind.id),
            decoration: BoxDecoration(border: BorderDirectional(end: BorderSide(color: Theme.of(context).dividerColor))),
            child: Column(children: [
              Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(HomeScreen._label(kind))),
              Expanded(child: widget.buildTimeline(kind)),
            ]),
          );
        },
      ),
    );
  });
}

/// 開いているタブを揃える: 並べ替え (D-339) のあとも同じ TL を開いたまま、一時変更 FOW (D-338) のタブとホームのタブを
/// 行き来させる([homeTimelineFowScope])。タブが増減したとき(アカウントの読み込み、総合表示の出入り)は今までどおり
/// 位置のまま(DefaultTabController に任せる)。
class _TabFollower extends StatefulWidget {
  const _TabFollower({required this.ids, required this.child});
  final List<String> ids;
  final Widget child;
  @override
  State<_TabFollower> createState() => _TabFollowerState();
}

class _TabFollowerState extends State<_TabFollower> {
  TabController? _ctrl;
  String? _selected;

  @override
  void initState() {
    super.initState();
    homeTimelineFowScope.addListener(_onFowScope);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final c = DefaultTabController.of(context);
    if (c == _ctrl) return;
    _ctrl?.removeListener(_onTab);
    _ctrl = c..addListener(_onTab);
    _selected = c.index < widget.ids.length ? widget.ids[c.index] : null;
    currentHomeTimelineId.value = _selected;
  }

  @override
  void didUpdateWidget(_TabFollower old) {
    super.didUpdateWidget(old);
    if (listEquals(old.ids, widget.ids)) return;
    // 並べ替えだけ(同じタブの組)なら、開いていた TL の新しい位置へ。増減は位置のまま。
    if (old.ids.length == widget.ids.length && old.ids.toSet().containsAll(widget.ids)) {
      _follow();
    } else {
      final ctrl = _ctrl!;
      _selected = ctrl.index < widget.ids.length ? widget.ids[ctrl.index] : null;
    }
  }

  @override
  void dispose() {
    homeTimelineFowScope.removeListener(_onFowScope);
    _ctrl?.removeListener(_onTab);
    super.dispose();
  }

  /// 開いていた TL の新しい位置へ(描いている最中には動かせないので、描き終えてから)。
  void _follow() {
    final ctrl = _ctrl!;
    final i = _selected == null ? -1 : widget.ids.indexOf(_selected!);
    if (i < 0 || i == ctrl.index) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _ctrl == ctrl && i < ctrl.length) ctrl.index = i;
    });
  }

  void _onTab() {
    final ctrl = _ctrl!;
    if (ctrl.indexIsChanging || ctrl.index >= widget.ids.length) return;
    _selected = widget.ids[ctrl.index];
    currentHomeTimelineId.value = _selected;
    if (homeTimelineFowScope.value != null) homeTimelineFowScope.value = 'tl.$_selected';
  }

  void _onFowScope() {
    final scope = homeTimelineFowScope.value;
    if (scope == null || !scope.startsWith('tl.')) return;
    final i = widget.ids.indexOf(scope.substring(3));
    if (i >= 0 && i != _ctrl?.index) _ctrl?.animateTo(i);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _TimelineView extends ConsumerStatefulWidget {
  const _TimelineView({super.key, required this.kind});
  final TimelineKind kind;
  @override
  ConsumerState<_TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends ConsumerState<_TimelineView> with AutomaticKeepAliveClientMixin {
  /// 位置を覚える (D-504): 作り直されても(並びが変わる / 総合表示の出入り / 見守りの時間)TL ごとに前の位置から。
  /// 中心の投稿 ([_baseKey]、D-298) も一緒に覚える(中心が同じときだけ、位置がそのまま使える)。
  late final RememberedScrollController _scroll;

  String get _memoryId => scrollMemoryKey(ref, 'tl.${widget.kind.id}');

  /// 探す語の ↑↓ で飛ぶ (D-341)。
  final _jumper = TimelineJumpController();

  /// 「{顔}{顔} 新しい投稿」(D-506)。
  final _pill = NewPostsPillController();

  /// フッターのホームの点 (D-611)。
  late final HomeUnseenTimelines _unseen = ref.read(homeUnseenTimelinesProvider.notifier);

  /// このタブがいま見えているか(隠れたタブ = [VisibleTabPage] が TickerMode を切る)。
  bool _visible = true;

  /// 前に組み立てたときの TL (D-506 の見比べ)。
  TimelineState? _lastTl;

  /// 読み直しを済ませた自分の投稿 (D-507、[OwnPost.seq])。
  late int _ownSeq;

  /// 隠れたタブの中身を生かしておくか。低リソースモード (D-828) では捨てる(TL の投稿は provider に残り、位置は D-504 で
  /// 覚えているので、戻ったら同じところから組み直す。画像は見えた分だけ読み直す)。
  @override
  bool get wantKeepAlive => !ref.read(lowResourceModeProvider);

  @override
  void initState() {
    super.initState();
    // 切り替えたら、組み立てのあとで生かす / 捨てるを付け直す。
    ref.listenManual(lowResourceModeProvider, (_, _) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) updateKeepAlive();
      });
    });
    final memory = ref.read(scrollMemoryProvider);
    _baseKey = memory[_memoryId]?.anchor;
    _scroll = RememberedScrollController(memory: memory, id: () => _memoryId, anchor: () => _baseKey);
    _ownSeq = ref.read(ownPostsProvider)?.seq ?? 0;
    _scroll.addListener(() {
      if (!rasqUltraLowResource && _scroll.position.extentAfter < 600) ref.read(timelineProvider(widget.kind).notifier).loadMore();
      // いちばん上まで送ったら、「新しい投稿」は消す (D-506)。
      if (_pill.showing && _atTop) _pill.hide();
    });
    _pill.addListener(() {
      if (!mounted) return;
      setState(() {});
      // フッターのホームの点 (D-611)。
      _unseen.set(widget.kind.id, _pill.showing);
    });
  }

  @override
  void dispose() {
    // TL が消えたら、フッターの点からも外す(組み立ての最中に変えないよう、あとで)。
    if (_pill.showing) {
      final unseen = _unseen, id = widget.kind.id;
      Future.microtask(() => unseen.set(id, false));
    }
    _scroll.dispose();
    _jumper.dispose();
    _pill.dispose();
    super.dispose();
  }

  /// いちばん上(中心より上に足した新しい投稿も含めて)が見えているか。
  bool get _atTop => !_scroll.hasClients || _scroll.positions.length != 1 || _scroll.position.pixels <= _scroll.position.minScrollExtent + 1;

  /// TL が更新された (D-506): 手元の投稿より上に新しい投稿が届き、それがいま見えていなければ「新しい投稿」を出す。
  /// 全部が置き換わった(手元の投稿が 1 つも残っていない)ときは、先頭へ戻すので出さない。隠れたタブでは出さない。
  void _onTimeline(TimelineState? before, TimelineState? after) {
    if (before == null || after == null || before.posts.isEmpty || after.posts.isEmpty || !_visible) return;
    if (!ref.read(timelineNewPostsPillProvider)) return;
    final had = {for (final p in before.posts) p.key};
    final firstOld = after.posts.indexWhere((p) => had.contains(p.key));
    if (firstOld <= 0) return;
    final fresh = after.posts.sublist(0, firstOld);
    // 並べ終えてから、見えているかを確かめる。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_atTop) _pill.show(fresh);
    });
  }

  /// 自分が投稿した (D-507): この TL を読み直し(上に足す)、いちばん上の近くを見ていたら、足した投稿が見えるところまで送る。
  /// 下のほうを読んでいたら位置は動かさない(「新しい投稿」の札 D-506 で知らせる)。
  Future<void> _refreshForOwnPost() async {
    final nearTop = !_scroll.hasClients || _scroll.positions.length != 1 || _scroll.position.pixels - _scroll.position.minScrollExtent < _scroll.position.viewportDimension / 2;
    await ref.read(timelineProvider(widget.kind).notifier).prependNewer();
    if (!mounted || !nearTop) return;
    // 足した投稿を並べ終えてから(「新しい投稿」の札はそのフレームのあとで出るので、それより後で消す)。
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    _pill.hide();
    scrollToTopIn(context);
  }

  /// 「新しい投稿」を押した: いちばん上へ送って見せる。
  void _revealNewer() {
    _pill.hide();
    if (_scroll.hasClients && _scroll.positions.length == 1) scrollToTopIn(context);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final visible = TickerMode.valuesOf(context).enabled;
    // 隠れていたタブが見えた (D-508): しばらく取っていなければ上に足す(隠れている間は読み直さない)。
    if (!rasqUltraLowResource && visible && !_visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(timelineProvider(widget.kind).notifier).refreshIfStale();
      });
    }
    _visible = visible;
    final state = ref.watch(timelineProvider(widget.kind));
    // 更新を見比べる (D-506)。ref.listen だと隠れている間も監視が止まらない(D-508: 止まるのは watch だけ)ので、組み立てのたびに前と比べる。
    final tlNow = state.value;
    if (!identical(tlNow, _lastTl)) {
      _onTimeline(_lastTl, tlNow);
      _lastTl = tlNow;
    }
    // しまったヘッダーには D-449 の新着を浮かべるので、「新しい投稿」は出さない。
    final pillShown = _pill.showing && !ref.watch(homeHeaderCollapsedProvider) && ref.watch(timelineNewPostsPillProvider);
    // 自分が投稿した (D-507): 見えていれば読み直す。隠れている間は見ない(Riverpod の監視も止まる)ので、次に見えたときに読み直す。
    final own = ref.watch(ownPostsProvider)?.seq ?? 0;
    if (_visible && own != _ownSeq) {
      _ownSeq = own;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshForOwnPost();
      });
    }
    final session = ref.watch(currentSnsSessionProvider);
    final notifier = ref.read(timelineProvider(widget.kind).notifier);
    final actions = session?.actions ?? const <ActionDescriptor>[];
    // 上下の「投稿を読み込む」(D-298)。電話のアプリは既定で出さない(引っ張って更新 / スクロールで続きを読む。D-316)。
    final edgeTiles = rasqUltraLowResource || ref.watch(timelineEdgeTilesProvider);
    // タイムライン本体から探す (D-341): TL は絞らず、一時変更 FOW の ↑↓ で合う投稿へ飛ぶ。
    ref.listen(timelineSearchNavProvider, (prev, next) {
      if (next == null || next.timelineId != widget.kind.id || next.seq == prev?.seq) return;
      final posts = ref.read(timelineProvider(widget.kind)).value?.posts;
      if (posts != null) handleTimelineSearchNav(ref, next, jumper: _jumper, scroll: _scroll, posts: posts);
    });

    // 画面の並び (D-442): 構成の「SNSタイムライン」の順に、セクション / ブロックと本体の TL(表示モード D-439)。
    final scope = 'tl.${widget.kind.id}';
    final view = rasqUltraLowResource ? null : ref.watch(tlViewConfigProvider(scope));
    final layout = tlPageLayout(view);
    final sections = TlBlocks(key: ValueKey('tl.blocks.before.$scope'), nodes: layout.before);
    final after = TlBlocks(key: ValueKey('tl.blocks.after.$scope'), nodes: layout.after);
    // 引き下げは、包んだ枠も読み直す。
    Future<void> refresh() async {
      ref.read(tlSectionsRefreshProvider.notifier).bump();
      await notifier.refresh();
    }

    final body = state.when(
      loading: () => const RasqLoading(),
      error: (e, _) => _ErrorList(error: e, onRetry: notifier.refresh),
      data: (tl) {
        // TL ノードが 1 つも無い並び (D-442): セクション / ブロックだけ。
        if (!layout.main) {
          return RefreshIndicator(
            onRefresh: refresh,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 80), children: [sections]),
          );
        }
        if (tl.posts.isEmpty) {
          return RefreshIndicator(
            onRefresh: refresh,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [sections, const SizedBox(height: 120), RasqEmptyView(title: context.l10n.homeEmpty, hint: context.l10n.homePullToRefresh), after]),
          );
        }
        if (view != null && view.display != TlDisplayMode.timeline) {
          return RefreshIndicator(
            onRefresh: refresh,
            child: RasqSlideBar(controller: _scroll, child: ListView(controller: _scroll, physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 80), children: [
              sections,
              TlPostsDisplay(key: ValueKey('tl.display.${view.display.name}'), posts: tl.posts, mode: view.display, scrollable: false, kind: widget.kind),
              after,
            ])),
          );
        }
        // 並びは 2 つの sliver (D-298): **中心 (center) より上に、あとから足された新しい投稿**、中心から下に、もとの投稿。
        // 上に足しても中心は動かないので、見ている位置はそのまま(上へスクロールすると、新しいぶんが出てくる)。
        // もとの先頭の投稿が一覧から消えた(置き換わった)ら、中心を作り直して先頭へ戻す。
        var split = _baseKey == null ? -1 : tl.posts.indexWhere((p) => p.key == _baseKey);
        if (split < 0) {
          split = 0;
          final reset = _baseKey != null;
          _baseKey = tl.posts.first.key;
          if (reset) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (_scroll.hasClients) _scroll.jumpTo(0);
            });
          }
        }
        final newer = tl.posts.sublist(0, split);
        final base = tl.posts.sublist(split);
        // 投稿の間の広告 (D-433、AdMob): もとの投稿の並びに [timelineAdEvery] 件ごと。危ない投稿(CW / センシティブ)の隣には置かない
        // ([adGaps] / [postAdSafe]、Swing と同じ決まり)。設定「リソースと広告」で消せる。子のアカウントと、出せない端末では出ない。
        // D-438: 置き場所と中身(Misskey のサーバーの広告と交互)は TL 系で共通 ([timelineAdGaps] / [TimelineAdSlot])。
        final adGapsSet = rasqUltraLowResource ? const <int>{} : timelineAdGaps(ref, base);
        final adOrdinal = {for (final (n, g) in (adGapsSet.toList()..sort()).indexed) g: n};
        Widget row(Post p) => TimelineSearchRow(
              key: ValueKey('tl.row.${p.key}'),
              controller: _jumper,
              postKey: p.key,
              child: Column(mainAxisSize: MainAxisSize.min, children: [_item(context, tl, p, notifier, session, actions), const Divider()]),
            );
        return RefreshIndicator(
          onRefresh: refresh,
          child: RasqSlideBar(controller: _scroll, child: CustomScrollView(
            controller: _scroll,
            scrollCacheExtent: rasqUltraLowResource ? const ScrollCacheExtent.pixels(0) : null,
            center: _centerKey,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // 中心より上は、中心から遠ざかる向きに並ぶ: 0 = 中心のすぐ上(いちばん古い「新しい投稿」)… 最後 = いちばん上の更新タイル。
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, j) => j == newer.length
                      ? TimelineEdgeTile(key: const ValueKey('tl.edge.top'), scroll: _scroll, label: context.l10n.homeLoadNewer, busyLabel: context.l10n.homeLoadingNewer, onLoad: () => _reloadAll(notifier), onAutoLoad: notifier.prependNewer)
                      : row(newer[newer.length - 1 - j]),
                  childCount: newer.length + (edgeTiles ? 1 : 0),
                ),
              ),
              // 包んだ TL の枠 (D-439): 中心(開いたときの先頭)に置き、もとの投稿はその下。中心より上の新しい投稿は枠の上に出る。
              SliverToBoxAdapter(key: _centerKey, child: sections),
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    if (i == base.length) {
                      // いちばん下の更新タイル: 見えたら続きを読む(スクロールでも読むが、届かなかった / 失敗したときの手がかり)。
                      if (tl.error != null) return Padding(padding: const EdgeInsets.all(16), child: Center(child: TextButton(onPressed: notifier.loadMore, child: Text(context.l10n.homeLoadMoreFailed))));
                      // 本体の TL の後ろに置いたセクション / ブロック (D-442) は、最後まで読んだところに。
                      if (!tl.hasMore) return Column(mainAxisSize: MainAxisSize.min, children: [after, const SizedBox(height: 80)]);
                      // タイルを出さないとき: 続きはスクロールで読む。読んでいるあいだだけ、くるくるを出す。
                      if (!edgeTiles) {
                        return SizedBox(
                          key: const ValueKey('tl.edge.bottom.plain'),
                          height: 80,
                          child: tl.loadingMore ? const Align(alignment: Alignment.topCenter, child: Padding(padding: EdgeInsets.all(16), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))) : null,
                        );
                      }
                      return Padding(padding: const EdgeInsets.only(bottom: 80), child: TimelineEdgeTile(key: const ValueKey('tl.edge.bottom'), scroll: _scroll, label: context.l10n.homeLoadMore, busyLabel: context.l10n.homeLoadingMore, busy: tl.loadingMore, onLoad: notifier.loadMore));
                    }
                    if (adGapsSet.contains(i)) {
                      return Column(mainAxisSize: MainAxisSize.min, children: [TimelineAdSlot(key: ValueKey('tl.ad.$i'), ordinal: adOrdinal[i]!), row(base[i])]);
                    }
                    return row(base[i]);
                  },
                  childCount: base.length + 1,
                ),
              ),
            ],
          )),
        );
      },
    );
    // ヘッダー(タブの行)のすぐ下に浮かべる。出し入れで一覧を作り直さないよう、いつも Stack の 1 つ目に置く。
    return Stack(children: [
      // この TL から開いた全画面は、TL の並びでスワイプを続ける (D-565)。
      Positioned.fill(child: ViewerSequenceScope(sequence: ViewerSequence.ofTimeline(context, widget.kind), child: body)),
      if (pillShown)
        Positioned(
        top: RasqSpacing.sm,
        left: 0,
        right: 0,
        child: Center(child: NewPostsPill(key: const ValueKey('tl.newPosts.pill'), authors: _pill.authors, onTap: _revealNewer)),
      ),
    ]);
  }

  final _centerKey = GlobalKey();
  String? _baseKey;

  /// 「新しい投稿を読み込む」(D-379): 全体を取り直して先頭へ(自動更新は上に足すだけ)。
  Future<void> _reloadAll(TimelineNotifier notifier) async {
    await notifier.refresh();
    if (!mounted) return;
    setState(() => _baseKey = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  Widget _item(BuildContext context, TimelineState tl, Post p, TimelineNotifier notifier, SnsSession? session, List<ActionDescriptor> actions) {
    // RASQ の投稿 (D-283。TL のソース「RASQ の投稿」): SNS のアクションは効かないので、RASQ のタイルで描く。
    if (isRasqPost(p)) {
      final original = ref.watch(rasqFeedPostsProvider.select((m) => m[p.id]));
      if (original == null) return const SizedBox.shrink();
      return RasqPostTileView(key: ValueKey('tl.rasq.${p.id}'), post: original, onChanged: notifier.refresh, onOpen: () => context.pushPost(p));
    }
    // 投稿カスタマイザ (D-082): 置き換えタイルがあれば RRL で描く
    // (V5 検証済み。スレッドナビと可視性 lifecycle はホスト側)。
    final tile = tl.customTiles[p.id];
    if (tile != null && widget.kind.id.startsWith('custom:') && session is WasmSnsSession) {
      return CustomTileRow(timelineId: widget.kind.id.substring('custom:'.length), post: p, node: tile, plugin: session.timelinePlugin);
    }
    // 上付きバナー行 (D-085): TL プラグインのバッジ(RT 行と同スタイル)。
    final badge = tl.badges[p.id];
    return PostRow(
      // 投稿ごとのキー (D-282): TL に投稿が足されても、行の State(↓ の切り替え / 開いているピッカーの相手)が隣の投稿へずれない。
      key: ValueKey('tl.post.${p.key}'),
      post: p,
      actions: actions,
      onAction: (a, {args = const {}}) => notifier.perform(p, a, args: args),
      // アカウント選択 (D-110): ↓ で切り替えたコピーで実行(所属
      // アカウントへのルーティングは perform 側)。
      actionsFor: (shown) => (a, {args = const {}}) => notifier.perform(shown, a, args: args),
      onTap: () => context.pushPost(p),
      bannerIcon: badge == null ? null : rrlIconFor(badge.icon, Icons.label_outline),
      bannerText: badge?.text,
    );
  }
}

class _ErrorList extends StatelessWidget {
  const _ErrorList({required this.error, required this.onRetry});
  final Object error;
  final Future<void> Function() onRetry;
  @override
  Widget build(BuildContext context) {
    final code = error is SnsApiException ? (error as SnsApiException).code : ErrorCode.internalServerError.copyWith(message: '$error');
    return RefreshIndicator(
      onRefresh: onRetry,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [const SizedBox(height: 80), RasqErrorView(code: code, onRetry: onRetry, retryLabel: context.l10n.homeReload)]),
    );
  }
}

/// TL のいちばん上 / いちばん下の更新タイル (D-298)。**見えたら自分で読み込む**(引っ張れない PC / Web でも更新できる)。押しても読み込む。
/// 同じタイルが出たままのあいだは、繰り返さない(いちど隠れて、また見えたら読む)。出てすぐの連打を避けるため、前回から [minInterval] は空ける。
class TimelineEdgeTile extends StatefulWidget {
  const TimelineEdgeTile({super.key, required this.scroll, required this.label, required this.busyLabel, required this.onLoad, this.onAutoLoad, this.busy = false, this.minInterval = const Duration(seconds: 8), this.autoLoad = true});
  /// 一覧のスクロール(見えたかどうかを、動くたびに確かめる)。
  final Listenable scroll;
  final String label;
  final String busyLabel;
  final Future<void> Function() onLoad;

  /// 見えたときに自分で読むとき(D-379: 上のタイルは、見えただけなら上に足すだけ。押したら全体を取り直す)。null = [onLoad]。
  final Future<void> Function()? onAutoLoad;
  final bool busy;
  final Duration minInterval;

  /// 見えたら自分で読むか。false = 押したときだけ(ユーザーページの「新しい投稿を読み込む」、D-902。開くたびに取り直さない)。
  final bool autoLoad;

  static final Map<Key, DateTime> _last = {};

  @override
  State<TimelineEdgeTile> createState() => _TimelineEdgeTileState();
}

class _TimelineEdgeTileState extends State<TimelineEdgeTile> {
  bool _busy = false;

  bool _wasVisible = false;

  @override
  void initState() {
    super.initState();
    if (rasqUltraLowResource || !widget.autoLoad) return;
    widget.scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void didUpdateWidget(TimelineEdgeTile old) {
    super.didUpdateWidget(old);
    if (!rasqUltraLowResource && widget.autoLoad && old.scroll != widget.scroll) {
      old.scroll.removeListener(_onScroll);
      widget.scroll.addListener(_onScroll);
    }
  }

  @override
  void dispose() {
    widget.scroll.removeListener(_onScroll);
    super.dispose();
  }

  /// スクロールの通知は、配置の前に来る(その時点の位置は古い)。配置が済んだあとで確かめる。
  void _onScroll() => WidgetsBinding.instance.addPostFrameCallback((_) => _check());

  /// 画面に**見えた**ときに読む(一覧は画面の外も先に組み立てるので、組み立てられただけでは読まない)。
  void _check() {
    if (!mounted) return;
    final box = context.findRenderObject();
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox || viewport is! RenderBox || !box.attached || !box.hasSize || !viewport.hasSize) return;
    final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final visible = top < viewport.size.height && top + box.size.height > 0;
    if (visible && !_wasVisible) _load(auto: true);
    _wasVisible = visible;
  }

  Future<void> _load({bool auto = false}) async {
    if (!mounted || _busy || widget.busy) return;
    final key = widget.key;
    final last = key == null ? null : TimelineEdgeTile._last[key];
    if (auto && last != null && DateTime.now().difference(last) < widget.minInterval) return;
    if (key != null) TimelineEdgeTile._last[key] = DateTime.now();
    setState(() => _busy = true);
    try {
      await (auto ? (widget.onAutoLoad ?? widget.onLoad) : widget.onLoad)();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = _busy || widget.busy;
    return InkWell(
      onTap: busy ? null : () => _load(),
      child: Container(
        height: RasqSizes.minTap,
        alignment: Alignment.center,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (busy) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) else Icon(Icons.refresh, size: 16, color: scheme.onSurfaceVariant),
          const SizedBox(width: RasqSpacing.sm),
          Text(busy ? widget.busyLabel : widget.label, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
