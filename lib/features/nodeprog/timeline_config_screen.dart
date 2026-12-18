import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession, SnsSession, TimelineKind;
import 'package:rrl_core/rrl_core.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rrl_renderer/rrl_renderer.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../plugins/slot_plugins.dart';
import '../../app/router.dart' show Routes, routerProvider;
import '../../shell/headers.dart';
import '../home/timeline_providers.dart' show customTimelinesProvider;
import '../settings/settings_dsl.dart';
import '../store/store_client.dart' show storeSamplePluginId;
import 'node_tabs.dart';
import 'timeline_create_fow.dart';
import 'timeline_temp_fow.dart' show timelineTempFowId;
import 'tl_config_store.dart';
import '../trend/tendency_fows.dart';
import '../relational/relational_timeline_view.dart' show relationalDisplayProvider, relationalViewArea;
import '../trend/tendency_profile.dart';
import '../collections/rasq_collections.dart' show hasRasqAccountProvider;
import '../collections/rasq_list_picker.dart';
import 'plugin_node_badge.dart' show ownerSummaryOf;
import 'search_palette.dart';
import 'tl_components.dart';
import 'node_graph.dart' show BundleAccount, bundleMembersFor;
import '../../backend/rasq_account.dart' show orgateAccountProvider;
import '../notifications/notification_nodes.dart';
import '../notifications/notification_tab_actions.dart';

/// コンポーネント追加パレット (D-122): ノード検索と同じ FOW。
const tlConfigPaletteFowId = 'fow.tlconfig.palette';

/// パラメーター編集 FOW (D-123): タイル + RRL 描画のパラメーター部。
const tlConfigParamsFowId = 'fow.tlconfig.params';

/// DM の相手(DM 取得タイルの候補, D-127)。
final _tlDmPeersProvider = FutureProvider<List<String>>((ref) async {
  final s = ref.watch(currentSnsSessionProvider);
  if (s == null) return const [];
  try {
    return [for (final r in await s.dmRooms()) r.peer.handle];
  } catch (_) {
    return const [];
  }
});

/// 自作リスト(リスト系ソースの候補)。
/// アカウント表記(`@handle@instance`)→ セッション (D-194)。無ければ現在のセッション。
SnsSession? tlSessionForLabel(Ref ref, String label) {
  final sessions = ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[];
  final s = sessions.where((x) => '${x.account}' == label || x.account.key == label).firstOrNull;
  if (s == null) return ref.watch(currentSnsSessionProvider);
  return ref.watch(sessionForAccountProvider(s.account.key));
}

/// アカウントごとのリスト (D-194)。取れない SNS は空。
final tlListsProvider = FutureProvider.family<List<UserListInfo>, String>((ref, account) async {
  final s = tlSessionForLabel(ref, account);
  if (s == null) return const [];
  try {
    return await s.lists();
  } catch (_) {
    return const [];
  }
});

/// アカウントごとの基本 TL (D-194): SNS プラグインの宣言(`sns.timelines`)から。
final tlTimelinesProvider = Provider.family<List<TimelineKind>, String>((ref, account) {
  final s = tlSessionForLabel(ref, account);
  return s?.timelines ?? const [TimelineKind.home, TimelineKind.social, TimelineKind.local, TimelineKind.global];
});

/// カスタムフィードの検索 (D-194: Bluesky)。
final tlFeedSearchProvider = FutureProvider.family<List<FeedInfo>, ({String account, String query})>((ref, key) async {
  final s = tlSessionForLabel(ref, key.account);
  if (s == null) return const [];
  try {
    return await s.searchFeeds(key.query);
  } catch (_) {
    return const [];
  }
});

/// Bluesky のアカウント表記 (D-194: カスタムフィードはいまのところ Bluesky だけ)。
final tlBlueskyAccountsProvider = Provider<List<String>>((ref) => [
      for (final s in ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[])
        if (s.account.kind == SnsKind.bluesky) '${s.account}',
    ]);

/// タイムラインのカスタマイズ(簡略版, D-121 — ワイヤーフレーム
/// 「タイムラインのカスタマイズ」)。TL は **SNSタイムライン(取得元)** と
/// **アルゴリズム(上から順に適用)** のコンポーネント積みで組み、保存時に
/// 正準形ノードグラフへコンパイルする(実行系は従来のまま)。
/// 自由形のノードキャンバスは TL スコープでは**一旦無効化**(D-121)。
///
/// [temporary] (D-338) = タブの ↓ で開く**一時変更 FOW** の中身として使う: 画面の枠(ヘッダー)を出さず(検索欄と
/// 決定 / キャンセルは FOW の側、D-341)、変更は保存せず [tlTemporaryConfigsProvider] に書く(「この内容で保存」で初めて
/// 保存した構成になる)。[tabs] = 並べるタブ((スコープ, 名前)。省略時は既定の並び)。[scopeSync] = 開いているタブを外
/// (ホームのタブ、FOW の検索欄)と揃える口。
class TimelineConfigScreen extends ConsumerStatefulWidget {
  const TimelineConfigScreen({super.key, required this.scope, this.temporary = false, this.tabs, this.scopeSync, this.nameController});
  final String scope;
  final bool temporary;

  /// 作る FOW (D-384) の中身: タブ行の代わりに名前の欄。構成は [temporary] と同じく [tlTemporaryConfigsProvider] に書く。
  final TextEditingController? nameController;
  bool get creating => nameController != null;
  final List<(String, String)>? tabs;
  final ValueNotifier<String?>? scopeSync;
  @override
  ConsumerState<TimelineConfigScreen> createState() => _TimelineConfigScreenState();
}

class _TimelineConfigScreenState extends ConsumerState<TimelineConfigScreen> {
  late String _scope = widget.scope;
  TlConfig _cfg = const TlConfig();

  /// 「SNSタイムライン」のタイルをその場で動かしている (D-442: 並べ替えのボタン)。
  bool _reordering = false;

  bool _loaded = false;


  /// DM スコープ (D-127): tl.dm = 共通設定(カスタム未設定の全 DM ページに
  /// 適用)、`tl.dm:<peer>` / `tl.chat:<peer>` = そのページだけの設定。
  bool get _isDmScope => _scope == 'tl.dm' || _scope.startsWith('tl.dm:') || _scope.startsWith('tl.chat:');

  /// 通知のタブ (D-590): 通知の画面の表示だけを組む。パレットは通知のノードと、時系列順 / 検索絞り込みだけ。
  /// ノードグラフにはコンパイルしない(push 通知はノードの外)。
  bool get _isNotifScope => isNotifScope(_scope);

  /// tlcfg が無いのに graph がある = ノードエディタで手組みされた TL。
  /// このまま保存すると置き換えるので、バナーで明示する。
  bool _handEdited = false;

  /// グラフの持ち主アカウント(D-108: ノードエディタと同じ分離)。
  String? get _accountKey {
    if (_scope == 'tl.bundle') return null;
    if (_scope.startsWith('tl.node:')) {
      final owner = ref.read(allNodeTabsProvider).where((t) => 'tl.${t.$2.id}' == _scope).firstOrNull;
      if (owner != null) return owner.$1;
    }
    return ref.read(currentAccountProvider)?.key;
  }

  /// 共有のタブ (D-384) はアカウントに依らない置き場。
  String get _area => _scope.startsWith('tl.node:') ? nodeTabAreaFor(ref, _scope, accountKey: _accountKey) : nodeprogAreaFor(_accountKey, _scope);

  List<String> get _accounts => [for (final s in ref.read(sessionsProvider).value?.sessions ?? const <AccountSession>[]) '${s.account}'];

  /// dispose 時に ref が使えないため、パレット FOW を閉じる用に保持。
  late final OverlayManager _manager;

  @override
  void initState() {
    super.initState();
    _manager = ref.read(overlayManagerProvider);
    widget.scopeSync?.addListener(_onScopeSync);
    _load();
  }

  @override
  void dispose() {
    widget.scopeSync?.removeListener(_onScopeSync);
    _manager.close(tlConfigPaletteFowId);
    _manager.close(tlConfigParamsFowId);
    super.dispose();
  }

  /// 外(ホームのタブ)で TL が切り替わったら、こちらも合わせる。
  void _onScopeSync() {
    final next = widget.scopeSync?.value;
    if (next != null && next != _scope && mounted) _switchScope(next);
  }

  Future<void> _load() async {
    setState(() {
      _loaded = false;
      _handEdited = false;
    });
    // 一時変更中 (D-338) ならその構成から。
    if (widget.temporary) {
      if (ref.read(tlTemporaryConfigsProvider)[_scope] case final temp?) {
        setState(() {
          _cfg = temp;
          _loaded = true;
        });
        return;
      }
    }
    try {
      final area = await ref.read(settingsAreaProvider(_area).future);
      final raw = area['tlcfg'];
      if (!mounted) return;
      if (raw is String) {
        final saved = TlConfig.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
        setState(() {
          // トレンドページ (D-443): 前の版のトレンドタイルの構成は、「トレンド」「Today」のセクションに組み直して見せる。
          _cfg = _scope == trendTilesScope ? trendPageConfig(saved) : saved;
          _loaded = true;
        });
        return;
      }
      final hasGraph = (await readNodeGraphRaw((a) => ref.read(settingsAreaProvider(a).future), _accountKey, _scope)) != null;
      if (!mounted) return;
      setState(() {
        _cfg = _isNotifScope ? defaultNotifConfig(_scope) : defaultTlConfig(_scope, bundleAccounts: _accounts);
        _handEdited = hasGraph && !_isNotifScope;
        _loaded = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _cfg = _isNotifScope ? defaultNotifConfig(_scope) : defaultTlConfig(_scope, bundleAccounts: _accounts);
          _loaded = true;
        });
      }
    }
  }

  /// 保存 = コンパイルしてノードグラフとして書く(実行系・クロック・
  /// 重複畳み込みは従来経路のまま)。
  Future<void> _save() async {
    // 一時変更 (D-338): 保存せず、TL にだけ効かせる。
    if (widget.temporary) {
      ref.read(tlTemporaryConfigsProvider.notifier).set(_scope, _cfg);
      return;
    }
    await _persist();
  }

  Future<void> _persist() async {
    final store = ref.read(settingsAreaProvider(_area).notifier);
    await store.set('tlcfg', jsonEncode(_cfg.toJson()));
    // 通知のタブ (D-590) は画面の表示だけ: ノードグラフにはしない。
    if (!_isNotifScope) await store.set('graph', jsonEncode(compileTlConfig(_cfg, scope: _scope, bundleAccounts: ref.read(tlBundleAccountsProvider)).toJson()));
    if (_scope == 'tl.bundle') await store.set('auto', null); // 編集 = 自動構成の管理から外す (D-114)
    if (mounted) setState(() => _handEdited = false);
  }

  void _update(TlConfig next) {
    setState(() => _cfg = next);
    _save();
  }

  void _switchScope(String next) {
    if (next == _scope) return;
    setState(() => _scope = next);
    widget.scopeSync?.value = next;
    _load();
  }

  /// 一時変更を保存する (D-338): 保存した構成を置き換え、一時変更は外す。
  Future<void> _saveTemporary() async {
    await _persist();
    ref.read(tlTemporaryConfigsProvider.notifier).clear(_scope);
  }

  /// 一時変更を外して、保存した構成に戻す (D-338)。
  Future<void> _revertTemporary() async {
    ref.read(tlTemporaryConfigsProvider.notifier).clear(_scope);
    await _load();
  }

  // ---- タブ行(ノードエディタ D-101 と同じ作法)-----------------------------

  List<(String, String, bool)> _tabs() {
    final l = context.l10n;
    // DM (D-127): 共通(tl.dm)と各ページ(tl.dm:<peer>)は単独タブ。
    if (_isDmScope) return [(_scope, _scope == 'tl.dm' ? l.nodeprogTimelineTabDmCommon : l.nodeprogTimelineTabThisDm, false)];
    // 通知のタブ (D-590): 通知の画面と同じ並び(RASQ のタブはログイン中だけ)。足したタブは名前を変えられる / 消せる。
    if (_isNotifScope) {
      final rasq = ref.watch(orgateAccountProvider).value != null;
      // 運営のタブ (D-915) はお知らせだけで、構成を持たないので出さない。
      return [for (final t in ref.watch(notifTabsProvider)) if ((t.id != 'rasq' || rasq || t.scope == _scope) && t.id != notifAdminTab) (t.scope, t.title(l), !t.builtin)];
    }
    // トレンドのエディタ (D-107/D-124 → D-431 → D-443): トレンドページ(検索ホーム = トレンドのタイル + Today のセクション)/
    // トレンド TL(ノート)/ フォロー中 / ユーザー。前の「トレンドタイル」と「Today」のタブはトレンドページにまとめた
    // (Today の構成 `trend.today` は保存したものがそのまま Today の TL に効く)。
    if (_scope.startsWith('trend')) {
      return [
        (trendTilesScope, l.nodeprogTimelineTabTrendPage, false),
        ('trend', l.nodeprogTimelineTabTrendTl, false),
        ('trend.following', l.nodeprogEditorTabFollowing, false),
        ('trend.users', l.nodeprogEditorTabTrendUsers, false),
        if (_scope == trendTodayScope) (trendTodayScope, 'Today', false),
      ];
    }
    final order = ref.watch(tlTabOrderProvider);
    final nodeTabs = ref.watch(nodeTabsProvider);
    if (widget.tabs case final given?) {
      final own = {for (final t in nodeTabs) 'tl.${t.id}'};
      return applyTlTabOrder([for (final (sc, label) in given) (sc, label, own.contains(sc))], (t) => t.$1, order);
    }
    final tabs = <(String, String, bool)>[
      ('tl.bundle', l.nodeprogEditorTabBundle, false),
      ('tl.social', l.nodeprogEditorTabSocial, false),
      ('tl.home', l.nodeprogEditorTabFollowing, false),
      ('tl.relational', l.nodeprogEditorTabRelational, false),
      ('tl.local', l.nodeprogEditorTabLocal, false),
      ('tl.global', l.nodeprogEditorTabGlobal, false),
      for (final t in nodeTabs) ('tl.${t.id}', t.label, true),
    ];
    if (!tabs.any((t) => t.$1 == _scope)) {
      final base = _scope.startsWith('tl.') ? _scope.substring(3) : _scope;
      tabs.insert(0, (_scope, base.startsWith('list:') ? l.nodeprogTimelineTabThisList : base, false));
    }
    return applyTlTabOrder(tabs, (t) => t.$1, order);
  }

  /// タブを並べ替えられるか (D-339): TL のタブが 2 つ以上のとき(DM / トレンドのエディタは固定)。
  bool _canReorderTabs(List<(String, String, bool)> tabs) => !_isDmScope && !_scope.startsWith('trend') && tabs.length > 1 && !widget.temporary;

  /// タブの並びを保存する (D-339)。ホームのタブもこの順になる。
  Future<void> _reorderTabs(List<(String, String, bool)> tabs, int from, int to) async {
    final list = [...tabs];
    final moved = list.removeAt(from);
    list.insert(to.clamp(0, list.length), moved);
    // 通知のタブ (D-590): 通知のタブの並び(ここに出していない RASQ のタブは元の位置のまま)。
    if (_isNotifScope) {
      final all = ref.read(notifTabsProvider);
      final order = applyTlTabOrder(all, (t) => t.scope, [for (final t in list) t.$1]);
      await saveNotifTabs(ProviderScope.containerOf(context, listen: false), order);
      return;
    }
    // 既に保存した並びにあって、ここに無いスコープ(他の画面のタブ)は後ろに残す。
    final shown = {for (final t in list) t.$1};
    await saveTlTabOrder(ref, [for (final t in list) t.$1, for (final sc in ref.read(tlTabOrderProvider)) if (!shown.contains(sc)) sc]);
  }

  /// タブの並べ替えシート (D-339): アルゴリズムの並べ替えと同じ見た目(ドラッグで並べ替え、即時反映)。
  void _openTabReorder() {
    ref.read(overlayManagerProvider).showBottomSheet<void>(
          id: 'tlconfig.tabs.reorder',
          title: context.l10n.nodeprogTimelineReorderTabs,
          builder: (_) => Consumer(builder: (ctx, ref, _) {
            final tabs = _tabs();
            final scheme = Theme.of(ctx).colorScheme;
            return ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              onReorderItem: (from, to) => _reorderTabs(tabs, from, to),
              children: [
                for (final t in tabs)
                  RasqListTile(
                    key: ValueKey('tlconfig.tabs.row.${t.$1}'),
                    title: t.$2,
                    leading: Icon(t.$3 ? Icons.account_tree_outlined : Icons.view_stream_outlined, size: 22),
                    chevron: false,
                    trailing: Icon(Icons.drag_handle, size: 20, color: scheme.onSurfaceVariant),
                  ),
              ],
            );
          }),
        );
  }

  PreferredSizeWidget _tabBar() {
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    final tabs = _tabs();
    return PreferredSize(
      preferredSize: const Size.fromHeight(40),
      child: Container(
        height: 40,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
        child: Row(children: [
          // タブは長押しでつかんで左右へ動かせる (D-339)。並びはホームのタブにも効く。
          Expanded(
            child: ReorderableListView.builder(
              key: const ValueKey('tlconfig.tabs'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm),
              buildDefaultDragHandles: false,
              itemCount: tabs.length,
              onReorderItem: (from, to) => _reorderTabs(tabs, from, to),
              proxyDecorator: (child, _, _) => Material(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(RasqSizes.radiusSm), elevation: 2, child: child),
              itemBuilder: (context, i) {
                final t = tabs[i];
                final tab = InkWell(
                  key: ValueKey('tlconfig.tab.${t.$1}'),
                  onTap: () {
                    if (t.$1 != _scope) {
                      _switchScope(t.$1);
                    } else if (t.$3 && !widget.temporary) {
                      _renameTab(t.$1);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: _scope == t.$1 ? BoxDecoration(border: Border(bottom: BorderSide(color: tokens.link, width: 2))) : null,
                    child: Text(t.$2, style: RasqTypography.bodySmall.copyWith(fontWeight: _scope == t.$1 ? FontWeight.w700 : null, color: _scope == t.$1 ? tokens.link : scheme.onSurfaceVariant)),
                  ),
                );
                return _canReorderTabs(tabs) ? ReorderableDelayedDragStartListener(key: ValueKey('tlconfig.tabdrag.${t.$1}'), index: i, child: tab) : KeyedSubtree(key: ValueKey('tlconfig.tabdrag.${t.$1}'), child: tab);
              },
            ),
          ),
          if (_canReorderTabs(tabs)) RasqIconButton(icon: Icons.swap_horiz, size: 20, tooltip: context.l10n.nodeprogTimelineReorderTabs, onPressed: _openTabReorder),
          if (_scope.startsWith('tl.') && !_isDmScope) RasqIconButton(icon: Icons.add, size: 20, tooltip: context.l10n.nodeprogEditorAddTabTooltip, onPressed: _addTab),
          if (_isNotifScope && !widget.temporary)
            Builder(
              builder: (bctx) => RasqIconButton(
                key: const ValueKey('tlconfig.notif.addTab'),
                icon: Icons.add,
                size: 20,
                tooltip: context.l10n.notificationsAddTab,
                onPressed: () async {
                  final box = bctx.findRenderObject() as RenderBox;
                  final scope = await addNotificationTab(ref, context, box.localToGlobal(Offset.zero) & box.size);
                  if (scope != null && mounted) _switchScope(scope);
                },
              ),
            ),
        ]),
      ),
    );
  }

  Future<String?> _promptText(String title, {String? initial, String hint = ''}) async {
    final controller = TextEditingController(text: initial ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: RasqTypography.title),
        content: TextField(controller: controller, autofocus: true, style: RasqTypography.bodySmall, decoration: InputDecoration(hintText: hint, isDense: true)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.l10n.nodeprogEditorCancelButton)),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(ctx.l10n.nodeprogEditorConfirmButton)),
        ],
      ),
    );
    return ok == true ? controller.text.trim() : null;
  }

  /// タブを足す (D-384): 作る FOW(一時変更と同じ作り)で名前と中身を決め、「決定」で作る。
  Future<void> _addTab() async {
    // 一時変更 FOW の中から: 先に閉じる(FOW を重ねない)。
    if (widget.temporary) ref.read(overlayManagerProvider).close(timelineTempFowId);
    final scope = await showTimelineCreateFow(ref);
    if (scope != null && mounted && !widget.temporary) _switchScope(scope);
  }

  Future<void> _renameTab(String scope) async {
    if (isNotifScope(scope)) {
      final tabs = ref.read(notifTabsProvider);
      final cur = tabs.where((t) => t.scope == scope && !t.builtin).firstOrNull;
      if (cur == null) return;
      final name = await _promptText(context.l10n.nodeprogEditorRenameTab, initial: cur.title(context.l10n));
      if (name == null || name.isEmpty || !mounted) return;
      await saveNotifTabs(ProviderScope.containerOf(context, listen: false), [for (final t in tabs) t.scope == scope ? t.copyWith(label: name) : t]);
      if (mounted) setState(() {});
      return;
    }
    final id = scope.substring(3);
    final tabs = ref.read(nodeTabsProvider);
    final cur = tabs.where((t) => t.id == id).firstOrNull;
    if (cur == null) return;
    final name = await _promptText(context.l10n.nodeprogEditorRenameTab, initial: cur.label);
    if (name == null || name.isEmpty || !mounted) return;
    await saveNodeTabs(ref, [for (final t in tabs) t.id == id ? NodeTab(id: id, label: name) : t]);
    setState(() {});
  }

  Future<void> _deleteTab(String scope) async {
    if (isNotifScope(scope)) {
      final tabs = ref.read(notifTabsProvider);
      if (!tabs.any((t) => t.scope == scope && !t.builtin)) return; // 最初からあるタブは消せない
      final c = ProviderScope.containerOf(context, listen: false);
      await saveNotifTabs(c, [for (final t in tabs) if (t.scope != scope) t]);
      await clearNotifConfig(c, _accountKey, scope);
      if (mounted) _switchScope(notifScopeOf('all'));
      return;
    }
    final id = scope.substring(3);
    final tabs = ref.read(nodeTabsProvider);
    if (!tabs.any((t) => t.id == id)) return; // 他アカウントのタブは消せない (D-108)
    await saveNodeTabs(ref, [for (final t in tabs) if (t.id != id) t]);
    final store = ref.read(settingsAreaProvider(_area).notifier);
    await store.set('graph', null);
    await store.set('tlcfg', null);
    if (mounted) _switchScope('tl.home');
  }

  Future<void> _moreMenu(BuildContext buttonContext) async {
    final manager = ref.read(overlayManagerProvider);
    final box = buttonContext.findRenderObject() as RenderBox;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final ownTab = _isNotifScope
        ? ref.read(notifTabsProvider).any((t) => t.scope == _scope && !t.builtin)
        : _scope.startsWith('tl.node:') && ref.read(nodeTabsProvider).any((t) => 'tl.${t.id}' == _scope);
    final bundleTabs = ref.read(bundleNodeTabsVisibleProvider);
    final l = context.l10n;
    final pick = await manager.showDropdown<String>(id: 'tlconfig.more', anchor: anchor, dense: true, items: [
      RasqDropdownItem(l.nodeprogEditorRenameTab, 'rename', enabled: ownTab),
      RasqDropdownItem(l.nodeprogEditorDeleteTab, 'deleteTab', enabled: ownTab, destructive: true),
      // 共有 (D-384): ユーザーが作ったタブだけ(SNS の既定の TL と関連 TL は対象外)。
      if (!_isNotifScope) RasqDropdownItem(l.nodeprogTimelineShareTab, 'share', enabled: ownTab, checked: ownTab && ref.read(nodeTabsProvider).any((t) => 'tl.${t.id}' == _scope && t.shared)),
      RasqDropdownItem(l.nodeprogTimelineResetConfig, 'reset'),
      // グラフカスタマイズ (D-124): ノードの調節はグラフ形式の編集に。
      // グラフで手を入れた TL はプラグインの自動構成の対象外(簡易側は
      // 置き換え警告バナー)。
      // 通知のタブ (D-590) はノードグラフにしない(グラフで組めるのは TL だけ。push 通知は組めない)。
      if (!_isNotifScope) RasqDropdownItem(l.nodeprogTimelineEditAsGraph, 'nodes'),
      if (!_isNotifScope) RasqDropdownItem(l.nodeprogEditorBundleTabsToggle, 'bundleTabs', checked: bundleTabs),
    ]);
    if (!mounted) return;
    switch (pick) {
      case 'rename':
        await _renameTab(_scope);
      case 'deleteTab':
        await _deleteTab(_scope);
      case 'share':
        final tab = ref.read(nodeTabsProvider).where((t) => 'tl.${t.id}' == _scope).firstOrNull;
        if (tab != null) await setNodeTabShared(ref, tab.id, !tab.shared);
        if (mounted) await _load();
      case 'nodes':
        await ref.read(routerProvider).push(Routes.nodes(_scope));
        if (mounted) await _load(); // グラフ編集から戻ったら手組み状態を反映
      case 'reset':
        final store = ref.read(settingsAreaProvider(_area).notifier);
        await store.set('graph', null);
        await store.set('tlcfg', null);
        await store.set('composercfg', null);
        if (mounted) await _load();
      case 'bundleTabs':
        await ref.read(settingsAreaProvider('nodeprog.prefs').notifier).set('bundleTabs', !bundleTabs);
    }
  }

  // ---- コンポーネント操作 ----------------------------------------------------

  Future<String?> _pickFrom(BuildContext anchorContext, String id, List<String> options, String current) async {
    final manager = ref.read(overlayManagerProvider);
    final box = anchorContext.findRenderObject() as RenderBox;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    return manager.showDropdown<String>(id: id, anchor: anchor, dense: true, items: [for (final o in options) RasqDropdownItem(o, o, checked: o == current)]);
  }

  /// コンポーネント追加 (D-122): ノード検索と同じ FOW パレットを開く。
  /// タイルはプラグインタイルデザインで、アルゴリズム側は入出力ではなく
  /// **ネイティブ対応の SNS プラグイン**を表示する。選択で追加して閉じる。
  void _openPalette({required bool algorithms, int? intoSection}) {
    final manager = ref.read(overlayManagerProvider);
    if (manager.contains(tlConfigPaletteFowId)) manager.close(tlConfigPaletteFowId);
    // インタースティシャル (D-124): FOW 外(スクリム)タップでキャンセル。
    // 高さはとりあえず最大段まで — サイズ配列(コンテンツ/プラグインからの
    // 段の受け渡し)は RRL 設定ページの配布と一緒に繋ぐ。
    final spec = FowSpec(
      type: FowPanelType.interstitial,
      initialHeightFactor: 0.85,
      minHeightFactor: 0.2,
      maxHeightFactor: 0.85,
      dockAboveFooter: true,
      heightStops: const [0.85],
      freeAboveStops: true,
    );
    // ページ遷移で自動クローズ(ノードパレットと同じ作法, D-048)。
    final router = ref.read(routerProvider);
    void onNavigate() => manager.close(tlConfigPaletteFowId);
    router.routerDelegate.addListener(onNavigate);
    manager
        .showFow<void>(
          id: tlConfigPaletteFowId,
          semanticsLabel: context.l10n.nodeprogEditorPaletteSearchHint,
          spec: spec,
          builder: (ctx, handle) => _ComponentPalettePanel(
            spec: spec,
            algorithms: algorithms,
            dmOnly: _isDmScope,
            notifOnly: _isNotifScope,
            scope: _scope,
            // セクションの中にはセクションを入れない (D-442)。
            allowSection: intoSection == null,
            // トレンドタイル (D-431): 重い(ML モデル / GPU)アルゴリズムは灰色にして理由を出す。
            unavailable: _scope == trendTilesScope ? trendTilesUnavailableReason : null,
            // 傾向が一番最後に固定で掛かるスコープ (D-431) では、指向性/刺激性は足さない(傾向 FOW で変える)。
            hideTendency: tendencyPinnedScopes.contains(_scope) || _isNotifScope,
            onAddAlgorithm: (a) {
              manager.close(tlConfigPaletteFowId);
              _update(_cfg.copyWith(algorithms: [..._cfg.algorithms, a]));
            },
            onPickGenres: tendencyPinnedScopes.contains(_scope) || _isNotifScope ? null : () {
              manager.close(tlConfigPaletteFowId);
              if (!_cfg.algorithms.any((a) => a.isTendency)) _update(_cfg.copyWith(algorithms: [..._cfg.algorithms, const TlAlgorithmComponent(type: 'tendency')]));
              _tendencyAction('pick');
            },
            onAddSource: (s) {
              manager.close(tlConfigPaletteFowId);
              final sec = intoSection;
              if (sec != null && sec < _cfg.sources.length && _canPlace(s, (section: sec, index: _cfg.sources[sec].children.length))) {
                _update(_cfg.copyWith(sources: _insertNode(_cfg.sources, (section: sec, index: _cfg.sources[sec].children.length), s)));
              } else {
                _update(_cfg.copyWith(sources: [..._cfg.sources, s]));
              }
            },
            // 長押し (D-442 → D-444): つかんだらパレットを閉じて並べ替えのモードに(そのまま並びへ落とす)。
            onDragStart: _isDmScope
                ? null
                : () {
                    manager.close(tlConfigPaletteFowId);
                    setState(() => _reordering = true);
                  },
          ),
        )
        .whenComplete(() => router.routerDelegate.removeListener(onNavigate));
  }

  /// プラグインのアルゴリズムの副題 (D-355): この構成の持ち主のアカウントで動く版。
  String _pluginVersionLabel(TlAlgorithmComponent a) {
    if (!a.type.startsWith('plugin:slot:')) return context.l10n.nodeprogEditorPluginSortAuthor;
    final pluginId = a.type.substring('plugin:slot:'.length).split(':').first;
    final p = ref.read(slotPluginsProvider.notifier).active(accountKey: _accountKey).where((x) => x.id == pluginId).firstOrNull;
    final v = p?.storeVersion;
    return v == null ? context.l10n.nodeprogEditorPluginSortAuthor : context.l10n.nodeprogTimelinePluginWithVersion(v);
  }

  /// コンポーネントの見た目情報(タイル/詳細/並べ替え行で共用)。
  (IconData, String, String, String) _algoInfo(TlAlgorithmComponent a) => (
        a.isPlugin ? Icons.extension_outlined : (a.isSuggest ? Icons.auto_awesome_outlined : a.isTendency ? Icons.tune : Icons.schedule),
        a.title,
        a.isPlugin ? _pluginVersionLabel(a) : 'RASQ',
        switch (a.type) {
          'chrono' => context.l10n.nodeprogTimelineAlgoChronoDescription,
          'tendency' => rasqDetail(context, context.l10n.nodeprogTimelineAlgoTendencyDescription, context.l10n.nodeprogTimelineAlgoTendencyDetail),
          'suggest' => context.l10n.nodeprogTimelineAlgoSuggestDescription(
              a.from,
              suggestFromKind(a.from) == 'myposts'
                  ? context.l10n.nodeprogTimelineSuggestFromMyPosts
                  : suggestFromKind(a.from) == 'myreplies'
                      ? context.l10n.nodeprogTimelineSuggestFromMyReplies
                      : context.l10n.nodeprogTimelineSuggestFromReacted,
              a.what),
          _ => rasqDetail(context, context.l10n.nodeprogEditorPluginSortDescription, context.l10n.nodeprogEditorPluginSortDetail),
        },

      );

  (IconData, String, String, String) _sourceInfo(TlSourceComponent s) {
    final l = context.l10n;
    final kinds = ref.read(tlTimelinesProvider(s.account));
    final tlLabel = kinds.where((k) => k.id == s.tl).firstOrNull?.label ?? switch (s.tl) { 'social' => l.nodeprogEditorTabSocial, 'local' => l.nodeprogEditorTabLocal, 'global' => l.nodeprogEditorTabGlobal, 'home' => l.nodeprogTimelineSourceHomeLabel, _ => s.tl };
    // 通知のノード (D-590)。
    if (s.isNotif) return (Icons.notifications_none, l.notificationsNodeTitle, notifAccountLabel(l, s.account), notifNodeDescription(l, s));
    if (s.isRasqNotices) return (Icons.hub_outlined, l.notificationsNodeRasqTitle, l.nodeprogTimelineAllAccounts, l.notificationsNodeRasqDescription);
    if (s.isAstellReminders) return (Icons.notifications_active_outlined, l.notificationsRemindersHeader, l.nodeprogTimelineAllAccounts, l.notificationsNodeRemindersDescription);
    if (s.isRasq) return (Icons.hub_outlined, l.nodeprogTimelineSourceRasqTitle, l.nodeprogTimelineAllAccounts, l.nodeprogTimelineSourceRasqDescription);
    if (s.isRasqSearch) return (Icons.travel_explore, l.nodeprogTimelineSourceRasqSearchTitle, l.nodeprogTimelineAllAccounts, s.rasqSearchWord.isEmpty ? l.nodeprogTimelineSourceRasqSearchPageQuery : l.nodeprogTimelineSourceRasqSearchWord(s.rasqSearchWord));
    if (s.isRasqList) return (Icons.people_alt_outlined, l.nodeprogTimelineSourceRasqListTitle, l.nodeprogTimelineAllAccounts, l.nodeprogTimelineSourceRasqListDescription(s.label.isNotEmpty ? s.label : (s.rasqListId.isEmpty ? l.nodeprogTimelineNotSelected : s.rasqListId)));
    // タイムラインバンドル (D-840): バンドルの全アカウントのその TL。アカウントの増減で取得を並べ直す。
    if (s.isBundle) return (Icons.account_tree_outlined, l.guestBundleNodeTitle, l.nodeprogTimelineAllAccounts, l.guestBundleNodeSummary(_bundleTlLabel(l, s.bundleTl), bundleMembersFor(s.bundleTl, ref.read(tlBundleAccountsProvider)).length));
    // セクション / ブロック (D-442)。
    if (s.isSection) return (Icons.crop_square, s.label.isEmpty ? l.nodeprogTimelineSectionTitle : s.label, l.nodeprogTimelineSectionTitle, l.nodeprogTimelineSectionDescription(maxSectionChildren));
    if (s.isAstell) return (Icons.settings_input_antenna, l.nodeprogTimelineSourceAstellTitle, l.nodeprogTimelineAllAccounts, l.nodeprogTimelineSourceAstellDescription(s.limit));
    if (s.isSwing) return (Icons.motion_photos_on_outlined, 'Swing', l.nodeprogTimelineAllAccounts, l.nodeprogTimelineSourceSwingDescription(s.limit));
    if (s.isTrendFollowing) return (Icons.people_outline, l.nodeprogTimelineSourceTrendFollowingTitle, l.nodeprogTimelineAllAccounts, l.nodeprogTimelineSourceTrendFollowingDescription);
    // トレンドプラグインのノード (D-470): 形式(トレンドを取得 / Today / カスタム)は … / 詳細で切り替える。
    if (s.isTrendPlugin) {
      final plugins = ref.read(slotPluginsForProvider(SlotIds.trendSuggest));
      final name = s.trendPluginId.isEmpty ? l.nodeprogTimelineTrendPluginAll : plugins.where((p) => p.id == s.trendPluginId).firstOrNull?.manifest.name ?? l.nodeprogTimelineTrendPluginMissing(s.trendPluginId);
      return (s.form.icon, s.form.label, l.nodeprogTimelineTrendPluginAuthor, l.nodeprogTimelineTrendPluginDescription(name, trendNodeFormDescription(s.form)));
    }
    // SNS アカウントごとの取得元 (D-440)。トレンドは「トレンドを取得」ノードで、種別を切り替える (D-442)。
    final who = s.account.isEmpty ? l.nodeprogTimelineCurrentAccount : s.account;
    if (s.isTrendTags) {
      // アカウントの表記が空 = 全部のアカウントのトレンド(トレンドページの既定、D-443)。
      if (s.account.isEmpty) return (Icons.trending_up, l.nodeprogTimelineSourceTrendTitle, l.nodeprogTimelineAllAccounts, l.nodeprogTimelineSourceTrendTagsAllDescription);
      return (Icons.trending_up, l.nodeprogTimelineSourceTrendTitle, who, l.nodeprogTimelineSourceTrendTagsDescription);
    }
    if (s.isSearch) return (Icons.manage_search, l.nodeprogTimelineSourceSearchTitle, who, s.searchWord.isEmpty ? l.nodeprogTimelineSourceSearchPageQuery : l.nodeprogTimelineSourceSearchWord(s.searchWord));
    if (s.tl == 'featured') return (Icons.wb_sunny_outlined, l.nodeprogTimelineSourceTodayTitle, who, l.nodeprogTimelineSourceTodayDescription);
    return (
      s.isSelf
          ? Icons.sync_alt
          : s.isDm
              ? Icons.mail_outline
              : s.isFeed
                  ? Icons.rss_feed
                  : (s.isTrend ? Icons.travel_explore : (s.isList ? Icons.list_alt_outlined : Icons.download_outlined)),
      s.isSelf ? l.nodeprogTimelineSourceSelfTitle(tlSelfLabel(_scope)) : (s.isDm ? l.nodeprogTimelineSourceDmTitle : (s.isTrend ? l.nodeprogTimelineSourceTrendTitle : (s.isFeed ? l.nodeprogTimelineSourceFeedTitle : (s.isList ? l.nodeprogTimelineSourceListTitle : l.nodeprogTimelineSourceTimelineTitle)))),
      s.isSelf ? l.nodeprogTimelineAllAccounts : (s.account.isEmpty ? l.nodeprogTimelineCurrentAccount : s.account),
      l.nodeprogTimelineSourceTlDescription(s.isSelf
          ? tlSelfLabel(_scope)
          : s.isDm
              ? l.nodeprogTimelineSourceDmPeer(s.dmPeer)
              : s.isTrend
                  ? l.nodeprogTimelineSourceTrendTlKind
                  : s.isFeed
                      ? l.nodeprogTimelineSourceFeedName(s.label.isNotEmpty ? s.label : (s.feedUri.isEmpty ? l.nodeprogTimelineNotSelected : s.feedUri))
                      : s.isList
                          ? l.nodeprogTimelineSourceListName(s.listName.isEmpty ? l.nodeprogTimelineNotSelected : s.listName)
                          : tlLabel),
    );
  }

  /// … メニュー (D-123): 詳細/一時的な無効化(解除)/ストアページ/削除。
  /// 並べ替えはアクションバー編集と同じシート([_openReorder])に移した。
  Future<void> _componentMenu(BuildContext anchorContext, {required bool algorithm, required int i}) async {
    final manager = ref.read(overlayManagerProvider);
    final box = anchorContext.findRenderObject() as RenderBox;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final enabled = algorithm ? _cfg.algorithms[i].enabled : _cfg.sources[i].enabled;
    final isPlugin = algorithm && _cfg.algorithms[i].isPlugin;
    final l = context.l10n;
    final pick = await manager.showDropdown<String>(id: 'tlconfig.component', anchor: anchor, dense: true, items: [
      RasqDropdownItem(l.nodeprogTimelineMenuInfo, 'info'),
      RasqDropdownItem(l.nodeprogTimelineMenuEditParams, 'params'),
      RasqDropdownItem(enabled ? l.nodeprogTimelineMenuDisable : l.nodeprogTimelineMenuEnable, 'toggle'),
      // v1: TL プラグインは同梱 wasm サンプルの掲載ページへ (D-120 と同じ対応)。
      RasqDropdownItem(l.nodeprogTimelineMenuStore, 'store', enabled: isPlugin),
      // トレンドを取得 (D-442): 種別(トレンドタイル / トレンド TL)を切り替える。ブロック(AsTell / Swing / タイル)は件数。
      if (!algorithm && _scope != trendTilesScope && (_cfg.sources[i].isTrend || _cfg.sources[i].isTrendTags)) RasqDropdownItem(_cfg.sources[i].isTrend ? l.nodeprogTimelineMenuKindToTiles : l.nodeprogTimelineMenuKindToTl, 'kind'),
      if (!algorithm && _cfg.sources[i].isBlock && !_cfg.sources[i].isSection) RasqDropdownItem(l.nodeprogTimelineMenuLimit(_cfg.sources[i].limit), 'limit'),
      // トレンドプラグインのノード (D-470): 形式。Today の形式は投稿を出すので表示モードも。
      if (!algorithm && _cfg.sources[i].isTrendPlugin) RasqDropdownItem(l.nodeprogTimelineMenuForm(_cfg.sources[i].form.label), 'form'),
      if (!algorithm && _cfg.sources[i].isTrendPlugin && _cfg.sources[i].form == TrendNodeForm.today) RasqDropdownItem(l.nodeprogTimelineMenuDisplay(_cfg.sources[i].display.label), 'display'),
      RasqDropdownItem(l.nodeprogEditorMenuDelete, 'delete', destructive: true),
    ]);
    if (pick == null || !mounted || !anchorContext.mounted) return;
    switch (pick) {
      case 'kind':
        _replaceNode((section: null, index: i), _switchTrendKind(_cfg.sources[i]));
      case 'form':
        final f = await _dropdown(anchorContext, 'tlconfig.form', [for (final f in TrendNodeForm.values) (f.name, f.label)], current: _cfg.sources[i].form.name);
        if (f != null && mounted) _replaceNode((section: null, index: i), _cfg.sources[i].copyWith(form: TrendNodeForm.byName(f)));
      case 'display':
        final m = await _dropdown(anchorContext, 'tlconfig.display.node', [for (final m in TlDisplayMode.values) (m.name, m.label)], current: _cfg.sources[i].display.name);
        if (m != null && mounted) _replaceNode((section: null, index: i), _cfg.sources[i].copyWith(display: TlDisplayMode.byName(m)));
      case 'limit':
        final n = await _dropdown(anchorContext, 'tlconfig.limit', [for (final n in TlSourceComponent.limits) ('$n', context.l10n.nodeprogTimelineLimitItems(n))], current: '${_cfg.sources[i].limit}');
        if (n != null && mounted) _replaceNode((section: null, index: i), _cfg.sources[i].copyWith(limit: int.parse(n)));
      case 'info':
        _showComponentInfo(algorithm: algorithm, i: i);
      case 'params':
        _openParamsFow(algorithm: algorithm, index: i);
      case 'toggle':
        if (algorithm) {
          _update(_cfg.copyWith(algorithms: [for (var k = 0; k < _cfg.algorithms.length; k++) k == i ? _cfg.algorithms[k].copyWith(enabled: !enabled) : _cfg.algorithms[k]]));
        } else {
          _update(_cfg.copyWith(sources: [for (var k = 0; k < _cfg.sources.length; k++) k == i ? _cfg.sources[k].copyWith(enabled: !enabled) : _cfg.sources[k]]));
        }
      case 'store':
        ref.read(routerProvider).push(Routes.storePlugin(storeSamplePluginId));
      case 'delete':
        if (algorithm) {
          _update(_cfg.copyWith(algorithms: [for (var k = 0; k < _cfg.algorithms.length; k++) if (k != i) _cfg.algorithms[k]]));
        } else if (_cfg.sources.length > 1) {
          _update(_cfg.copyWith(sources: [for (var k = 0; k < _cfg.sources.length; k++) if (k != i) _cfg.sources[k]]));
        }
    }
  }

  void _showComponentInfo({required bool algorithm, required int i, int? section}) {
    final manager = ref.read(overlayManagerProvider);
    final (icon, title, subtitle, description) = algorithm ? _algoInfo(_cfg.algorithms[i]) : _sourceInfo(section == null ? _cfg.sources[i] : _cfg.sources[section].children[i]);
    final sns = [for (final p in ref.read(pluginRegistryProvider).plugins) p.manifest.name];
    manager.showBottomSheet<void>(
      id: 'tlconfig.info',
      title: title,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.page),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              RasqSkinIcon(icon, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Text(ctx.l10n.nodeprogTimelineInfoProvider(subtitle), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
            ]),
            const SizedBox(height: RasqSpacing.sm),
            Text(description, style: RasqTypography.bodySmall),
            const SizedBox(height: RasqSpacing.sm),
            Text(ctx.l10n.nodeprogTimelineInfoSupported(sns.isEmpty ? '—' : sns.join(ctx.l10n.nodeprogCatalogListSeparator)), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
          ]),
        );
      },
    );
  }

  /// パラメーター編集 FOW (D-123/D-124): 「>」/… の「パラメーターを編集」
  /// から。タイルヘッダー + **RRL で描いたパラメーター部**(設定 DSL と同じ
  /// 部品)。ヘッダーは絵文字ピッカーの作法 — **キャンセル = 巻き戻し /
  /// 決定 = 確定**。FOW 外(スクリム)タップはキャンセル扱い。
  ///
  /// [section] (D-444): セクションの中のノード。FOW にはそのセクションの中の並びを渡し、変更をセクションへ戻す。
  void _openParamsFow({required bool algorithm, required int index, int? section}) {
    final manager = ref.read(overlayManagerProvider);
    if (manager.contains(tlConfigParamsFowId)) manager.close(tlConfigParamsFowId);
    // 高さはとりあえず最大段まで(サイズ配列の受け渡しは RRL 設定ページの
    // 配布と一緒に)。
    final spec = FowSpec(
      type: FowPanelType.interstitial,
      initialHeightFactor: 0.85,
      minHeightFactor: 0.2,
      maxHeightFactor: 0.85,
      dockAboveFooter: true,
      heightStops: const [0.85],
      freeAboveStops: true,
    );
    final router = ref.read(routerProvider);
    void onNavigate() => manager.close(tlConfigParamsFowId);
    router.routerDelegate.addListener(onNavigate);
    final before = _cfg; // キャンセル/FOW 外タップの巻き戻し先
    manager
        .showFow<bool>(
          id: tlConfigParamsFowId,
          semanticsLabel: context.l10n.nodeprogEditorParamsTitle,
          spec: spec,
          builder: (ctx, handle) => _ComponentParamsPanel(
            algorithm: algorithm,
            index: index,
            scope: _scope,
            cfgOf: section == null ? () => _cfg : () => _cfg.copyWith(sources: _cfg.sources[section].children),
            infoOf: (alg, i) => alg ? _algoInfo(_cfg.algorithms[i]) : _sourceInfo(section == null ? _cfg.sources[i] : _cfg.sources[section].children[i]),
            accounts: _accounts,
            onUpdate: section == null
                ? _update
                : (c) => _update(_cfg.copyWith(sources: [
                      for (var k = 0; k < _cfg.sources.length; k++) k == section ? _cfg.sources[k].copyWith(children: c.sources) : _cfg.sources[k],
                    ])),
            onConfirm: () => manager.close(tlConfigParamsFowId, result: true),
            onCancel: () => manager.close(tlConfigParamsFowId),
            onTendencyAction: _tendencyAction,
          ),
        )
        .then((ok) {
          if (ok != true && mounted) _update(before); // 決定以外は巻き戻す
        })
        .whenComplete(() => router.routerDelegate.removeListener(onNavigate));
  }

  /// 指向性/刺激性の部品のオプション (D-153/D-157): プロファイル編集の FOW を開く。
  Future<void> _tendencyAction(String which) async {
    switch (which) {
      case 'tendency':
        await openTendencyFow(context, ref);
      case 'genres':
        await openGenreFow(context, ref);
      case 'pick':
        final base = await ref.read(tendencyProfileProvider.future);
        if (!mounted) return;
        final picked = await openGenrePickFow(context, ref, base: base);
        if (picked != null) await saveTendencyProfileFrom(ref, picked);
    }
  }

  /// 並べ替え (D-123): アクションバー編集 (D-025 系) と同じ UI —
  /// ドラッグで並び替え、目のトグルで一時的な無効化。即時反映。
  void _openReorder({required bool algorithms}) {
    final manager = ref.read(overlayManagerProvider);
    manager.showBottomSheet<void>(
      id: 'tlconfig.reorder',
      title: algorithms ? context.l10n.nodeprogTimelineReorderAlgorithms : context.l10n.nodeprogTimelineReorderSources,
      builder: (_) => _ReorderSheetBody(
        algorithms: algorithms,
        cfgOf: () => _cfg,
        infoOf: (alg, i) => alg ? _algoInfo(_cfg.algorithms[i]) : _sourceInfo(_cfg.sources[i]),
        onUpdate: _update,
      ),
    );
  }

  // ---- build -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    ref.watch(sessionsProvider); // アカウント選択肢
    if (widget.temporary) return _temporaryBody();
    return Scaffold(
      appBar: RasqPageHeader(
        title: context.l10n.nodeprogEditorTitleTimeline,
        // この構成の持ち主のアカウント (D-355): プラグインのアルゴリズムはこのアカウントの版で動く。
        leadingAvatar: (() {
          final key = _accountKey;
          final s = key == null ? null : ref.read(sessionsProvider).value?.sessions.where((x) => x.account.key == key).firstOrNull;
          return s == null ? null : ownerSummaryOf(s);
        })(),
        actions: [Builder(builder: (ctx) => RasqIconButton(icon: Icons.more_horiz, tooltip: ctx.l10n.nodeprogEditorMoreTooltip, onPressed: () => _moreMenu(ctx)))],
        bottom: _tabBar(),
      ),
      body: !_loaded
          ? const RasqLoading()
          : ListView(padding: const EdgeInsets.only(bottom: RasqSpacing.page), children: [
              // 説明バナー(ワイヤーフレーム: アルゴリズムは上から順に適用)。
              if (_isNotifScope)
                _banner(context.l10n.notificationsConfigBanner, detail: context.l10n.notificationsConfigBannerDetail)
              else
              _banner(
                _scope == 'tl.dm'
                    ? context.l10n.nodeprogTimelineBannerDmCommon
                    : _isDmScope
                        ? context.l10n.nodeprogTimelineBannerDmPage
                        : context.l10n.nodeprogTimelineBanner,
                detail: _scope == 'tl.dm'
                    ? context.l10n.nodeprogTimelineBannerDmCommonDetail
                    : _isDmScope
                        ? context.l10n.nodeprogTimelineBannerDmPageDetail
                        : context.l10n.nodeprogTimelineBannerDetail,
              ),
              ..._components(),
            ]),
    );
  }

  Widget _banner(String text, {String? detail, List<Widget> actions = const []}) => RasqNotice(
        text: text,
        detail: detail,
        margin: const EdgeInsets.all(RasqSpacing.sm),
        action: actions.isEmpty ? null : Wrap(spacing: RasqSpacing.xs, children: actions),
      );

  /// 一時変更 FOW の中身 (D-338/D-341): タブ行 → 一時変更の案内 → 同じ部品の積み(検索欄と決定 / キャンセルは FOW の側)。
  Widget _temporaryBody() {
    final changed = ref.watch(tlTemporaryConfigsProvider.select((m) => m.containsKey(_scope)));
    // プラグインが並べる TL(custom:)は構成を持たない: 探すだけ。
    final searchOnly = _scope.startsWith('tl.custom:');
    return Material(
      type: MaterialType.transparency,
      child: Column(children: [
        if (!widget.creating) _tabBar(),
        Expanded(
          child: !_loaded
              ? const RasqLoading()
              : ListView(padding: const EdgeInsets.only(bottom: RasqSpacing.page), children: [
                  if (widget.creating)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.xs),
                      child: TextField(
                        key: const ValueKey('tl.create.name'),
                        controller: widget.nameController,
                        autofocus: true,
                        decoration: InputDecoration(labelText: context.l10n.nodeprogTimelineCreateNameLabel, hintText: context.l10n.nodeprogTimelineCreateNameHint, border: const OutlineInputBorder(), isDense: true),
                      ),
                    )
                  else if (searchOnly)
                    _banner(context.l10n.nodeprogTimelineTempSearchOnly)
                  else if (changed)
                    _banner(
                      context.l10n.nodeprogTimelineTempChanged,
                      actions: [
                        TextButton(key: const ValueKey('tl.temp.revert'), onPressed: _revertTemporary, child: Text(context.l10n.nodeprogTimelineTempRevert)),
                        TextButton(key: const ValueKey('tl.temp.save'), onPressed: _saveTemporary, child: Text(context.l10n.nodeprogTimelineTempSave)),
                      ],
                    )
                  else
                    _banner(context.l10n.nodeprogTimelineTempNotice, detail: context.l10n.nodeprogTimelineTempNoticeDetail),
                  if (widget.creating) RasqCaption(context.l10n.nodeprogTimelineCreateCaption, padding: EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.xs)),
                  if (!searchOnly) ..._components(),
                ]),
        ),
      ]),
    );
  }

  /// アルゴリズム / SNS タイムライン / 自動更新の部品の積み(画面と一時変更 FOW で共用)。
  List<Widget> _components() {
    return [
      if (_handEdited)
        RasqNotice.warning(
          text: context.l10n.nodeprogTimelineHandEdited,
          detail: context.l10n.nodeprogTimelineHandEditedDetail,
          margin: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm, vertical: RasqSpacing.xs),
        ),
      RasqSectionHeader(
        title: context.l10n.nodeprogTimelineAlgorithmsHeader,
        topMargin: 0,
        trailing: RasqIconButton(icon: Icons.swap_vert, size: 18, tooltip: context.l10n.nodeprogTimelineReorderAlgorithms, onPressed: () => _openReorder(algorithms: true)),
      ),
      for (var i = 0; i < _cfg.algorithms.length; i++) _componentTile(algorithm: true, i: i),
      // 傾向 FOW の指向性/刺激性 (D-431): いつも一番最後(並べ替え / 削除はできない)。
      if (tendencyPinnedScopes.contains(_scope)) _PinnedTendencyTile(onOpen: () => _tendencyAction('tendency')),
      _addTile(context.l10n.nodeprogTimelineAddAlgorithm, () => _openPalette(algorithms: true)),

      // トレンドページ (D-443) もほかと同じ並び(セクション「トレンド」「Today」)。前はトレンドタイルの取得元だけの欄だった。
      ..._sourceComponents(),
      if (_supportsLayout) ..._layoutComponents(),
    ];
  }

  // ---- 表示モードとセクション(包むノード)D-439 ---------------------------------

  /// 表示モード / セクションを持てるスコープ: ホームの TL のタブ(DM は除く)とトレンド TL。関連 TL (D-983) は表示モードだけ
  /// (会話のまとまりが既定。保存は TL の構成ではなく [relationalViewArea])。
  bool get _supportsLayout => (_scope.startsWith('tl.') && !_isDmScope) || _scope == 'trend';

  Future<String?> _dropdown(BuildContext anchorContext, String id, List<(String, String)> items, {String? current}) {
    final box = anchorContext.findRenderObject() as RenderBox;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    return ref.read(overlayManagerProvider).showDropdown<String>(id: id, anchor: anchor, dense: true, items: [for (final (v, l) in items) RasqDropdownItem(l, v, checked: v == current)]);
  }

  // ---- 並びのノード(セクション / 並べ替え / 置く場所)D-442 ------------------------

  TlSourceComponent _nodeAt(_NodePath p) => p.section == null ? _cfg.sources[p.index] : _cfg.sources[p.section!].children[p.index];

  /// [node] を [to] に置けるか: セクションの中はセクション以外を 3 つまで。
  bool _canPlace(TlSourceComponent node, _NodePath to) {
    if (to.section == null) return true;
    if (node.isSection) return false;
    return _cfg.sources[to.section!].children.length < maxSectionChildren;
  }

  bool _canMove(_NodePath from, _NodePath to) {
    final node = _nodeAt(from);
    if (to.section == null) return true;
    if (node.isSection) return false;
    return from.section == to.section || _cfg.sources[to.section!].children.length < maxSectionChildren;
  }

  static List<TlSourceComponent> _insertNode(List<TlSourceComponent> top, _NodePath to, TlSourceComponent node) {
    final list = [...top];
    if (to.section == null) {
      list.insert(to.index.clamp(0, list.length), node);
      return list;
    }
    final sec = list[to.section!];
    list[to.section!] = sec.copyWith(children: [...sec.children]..insert(to.index.clamp(0, sec.children.length), node));
    return list;
  }

  void _replaceNode(_NodePath at, TlSourceComponent node) {
    final list = [..._cfg.sources];
    if (at.section == null) {
      list[at.index] = node;
    } else {
      final sec = list[at.section!];
      list[at.section!] = sec.copyWith(children: [for (var k = 0; k < sec.children.length; k++) k == at.index ? node : sec.children[k]]);
    }
    _update(_cfg.copyWith(sources: list));
  }

  void _removeNode(_NodePath at) {
    final list = [..._cfg.sources];
    if (at.section == null) {
      list.removeAt(at.index);
    } else {
      final sec = list[at.section!];
      list[at.section!] = sec.copyWith(children: [...sec.children]..removeAt(at.index));
    }
    _update(_cfg.copyWith(sources: list));
  }

  void _move(_NodePath from, _NodePath to) {
    final node = _nodeAt(from);
    final list = [..._cfg.sources];
    if (from.section == null) {
      list.removeAt(from.index);
    } else {
      final sec = list[from.section!];
      list[from.section!] = sec.copyWith(children: [...sec.children]..removeAt(from.index));
    }
    var target = to;
    if (from.section == null && to.section == null && from.index < to.index) target = (section: null, index: to.index - 1);
    if (from.section != null && from.section == to.section && from.index < to.index) target = (section: to.section, index: to.index - 1);
    // 並びから取り出すと、後ろのセクションの番号が 1 つずれる。
    if (from.section == null && to.section != null && from.index < to.section!) target = (section: to.section! - 1, index: target.index);
    _update(_cfg.copyWith(sources: _insertNode(list, target, node)));
  }

  /// トレンドを取得 (D-442) の種別を切り替える(トレンドタイル ⇄ トレンド TL)。
  static TlSourceComponent _switchTrendKind(TlSourceComponent s) => s.copyWith(tl: s.isTrend ? trendTagsKind : 'trend');

  List<Widget> _nodeList() {
    final slots = _reordering;
    return [
      for (var i = 0; i < _cfg.sources.length; i++) ...[
        if (slots) _slot((section: null, index: i)),
        if (_cfg.sources[i].isSection)
          _maybeDraggable((section: null, index: i), _sectionTile(i))
        else if (_cfg.sources[i].isBundle)
          _maybeDraggable((section: null, index: i), _bundleTile(i))
        else
          _maybeDraggable((section: null, index: i), _componentTile(algorithm: false, i: i)),
      ],
      if (slots) _slot((section: null, index: _cfg.sources.length)),
    ];
  }

  /// 並べ替え中 (D-442 → D-443): 長押しでつかむ。つかんだタイルは**そのままの見た目**で指について動き、元の場所は詰める
  /// (薄い写しは残さない)。
  Widget _maybeDraggable(_NodePath p, Widget child) {
    if (!_reordering) return child;
    return LayoutBuilder(builder: (context, c) {
      return LongPressDraggable<_NodePath>(
        key: ValueKey('tlconfig.drag.${p.section ?? 'top'}.${p.index}'),
        data: p,
        feedback: Material(
          key: const ValueKey('tlconfig.drag.feedback'),
          elevation: 4,
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(width: c.maxWidth, child: IgnorePointer(child: child)),
        ),
        childWhenDragging: const SizedBox.shrink(),
        child: child,
      );
    });
  }

  /// 落とす場所 (D-442 → D-444): 並びのノードを動かす / パレットからつかんだノードを置く、ドラッグの受け口。
  Widget _slot(_NodePath p) {
    final tokens = RasqTokens.of(context);
    return DragTarget<Object>(
      key: ValueKey('tlconfig.slot.${p.section ?? 'top'}.${p.index}'),
      onWillAcceptWithDetails: (d) => switch (d.data) {
        final _NodePath from => _canMove(from, p),
        final TlSourceComponent node => _canPlace(node, p),
        _ => false,
      },
      onAcceptWithDetails: (d) {
        switch (d.data) {
          case final _NodePath from:
            _move(from, p);
          case final TlSourceComponent node:
            _update(_cfg.copyWith(sources: _insertNode(_cfg.sources, p, node)));
        }
      },
      builder: (ctx, cand, _) => AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        height: cand.isEmpty ? 10 : 36,
        margin: EdgeInsets.fromLTRB(p.section == null ? RasqSpacing.md : RasqSpacing.sm, 2, RasqSpacing.md, 2),
        decoration: cand.isEmpty ? null : BoxDecoration(color: tokens.link.withValues(alpha: 0.12), border: Border.all(color: tokens.link), borderRadius: BorderRadius.circular(RasqSizes.radiusSm)),
      ),
    );
  }

  /// タイムラインバンドル (D-840 → D-981): セクションと同じ形。見出しの行の下に、入るアカウントとそれぞれの TL を 1 つの角丸の枠に
  /// 並べる。TL 種別に近い TL の無いアカウント(ローカルの無い SNS など)は薄く出し、入らないわけを添える。
  Widget _bundleTile(int i) {
    final src = _cfg.sources[i];
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final tl = src.bundleTl;
    final accounts = ref.watch(tlBundleAccountsProvider);
    final members = {for (final (a, id) in bundleMembersFor(tl, accounts)) a: id};
    String labelOf(BundleAccount a, String id) =>
        a.timelines?.where((t) => t.$1 == id).firstOrNull?.$2 ?? _bundleTlLabel(l, id);
    return Column(key: ValueKey('tlconfig.bundle.$i'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _componentTile(algorithm: false, i: i),
      Container(
        key: ValueKey('tlconfig.bundle.$i.box'),
        margin: const EdgeInsets.fromLTRB(RasqSpacing.xl, 0, RasqSpacing.md, RasqSpacing.xs),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(RasqSizes.radiusMd)),
        child: Opacity(
          opacity: src.enabled ? 1 : 0.5,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (accounts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(RasqSpacing.md),
                child: Text(l.nodeprogTimelineBundleNoAccounts, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
              ),
            for (var k = 0; k < accounts.length; k++) ...[
              if (k > 0) const Divider(height: 1),
              Opacity(
                key: ValueKey('tlconfig.bundle.$i.account.$k${members.containsKey(accounts[k].account) ? '' : '.excluded'}'),
                opacity: members.containsKey(accounts[k].account) ? 1 : 0.45,
                child: ListTile(
                  dense: true,
                  leading: Icon(members.containsKey(accounts[k].account) ? Icons.check_circle_outline : Icons.remove_circle_outline, size: 18),
                  title: Text(accounts[k].account, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    members[accounts[k].account] == null
                        ? l.nodeprogTimelineBundleExcluded(_bundleTlLabel(l, tl))
                        : labelOf(accounts[k], members[accounts[k].account]!),
                    style: RasqTypography.caption,
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    ]);
  }

  /// セクション (D-442 → D-444): 見出しの行はほかのノードと同じ形(説明は無し)。その下に、中のノードと「ノードを追加」を
  /// 字下げした 1 つの角丸の枠に入れて出す。
  Widget _sectionTile(int i) {
    final sec = _cfg.sources[i];
    final scheme = Theme.of(context).colorScheme;
    final slots = _reordering;
    final kids = sec.children;
    return Column(key: ValueKey('tlconfig.section.$i'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: RasqPluginTile(
            leading: Icon(Icons.crop_square, size: 22, color: sec.enabled ? null : scheme.onSurfaceVariant.withValues(alpha: 0.5)),
            title: sec.label.isEmpty ? context.l10n.nodeprogTimelineSectionTitle : sec.label,
            subtitle: context.l10n.nodeprogTimelineSectionSubtitle(kids.length, maxSectionChildren) + (sec.enabled ? '' : context.l10n.nodeprogTimelineDisabledSuffix),
            chevron: false,
          ),
        ),
        Builder(builder: (ctx) => RasqIconButton(key: ValueKey('tlconfig.section.$i.more'), icon: Icons.more_horiz, size: 18, tooltip: context.l10n.nodeprogTimelineSectionMenuTooltip, onPressed: () => _sectionMenu(ctx, i))),
        const SizedBox(width: RasqSpacing.sm),
      ]),
      Container(
        key: ValueKey('tlconfig.section.$i.box'),
        margin: const EdgeInsets.fromLTRB(RasqSpacing.xl, 0, RasqSpacing.md, RasqSpacing.xs),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(RasqSizes.radiusMd)),
        child: Opacity(
          opacity: sec.enabled ? 1 : 0.5,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var k = 0; k < kids.length; k++) ...[
              if (slots) _slot((section: i, index: k)) else if (k > 0) const Divider(height: 1),
              _maybeDraggable((section: i, index: k), _childTile(i, k)),
            ],
            if (slots && kids.length < maxSectionChildren) _slot((section: i, index: kids.length)),
            if (!slots && kids.length < maxSectionChildren) ...[
              if (kids.isNotEmpty) const Divider(height: 1),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: ValueKey('tlconfig.section.$i.add'),
                  onPressed: () => _openPalette(algorithms: false, intoSection: i),
                  icon: const Icon(Icons.add, size: 16),
                  label: Text(context.l10n.nodeprogTimelineAddNode, style: RasqTypography.caption),
                ),
              ),
            ],
          ]),
        ),
      ),
    ]);
  }

  /// セクションの中のノード(少し小さく)。タップで詳細(パラメーター)の FOW。
  Widget _childTile(int i, int k) {
    final c = _cfg.sources[i].children[k];
    final scheme = Theme.of(context).colorScheme;
    final (icon, title, subtitle, description) = _sourceInfo(c);
    final showsPosts = !c.isNotif && !c.isNotifBlock && (!c.isBlock || c.isTrendFollowing || (c.isTrendPlugin && c.form == TrendNodeForm.today));
    final meta = [subtitle, if (showsPosts) c.display.label, context.l10n.nodeprogTimelineLimitItems(c.limit), if (!c.enabled) context.l10n.nodeprogTimelineDisabled].join(context.l10n.nodeprogTimelineMetaSeparator);
    return Row(key: ValueKey('tlconfig.section.$i.child.$k'), children: [
      Expanded(
        child: Opacity(
          opacity: c.enabled ? 1 : 0.5,
          child: RasqPluginTile(
            leading: RasqSkinIcon(icon, size: 18, color: scheme.onSurfaceVariant),
            title: title,
            subtitle: meta,
            description: description,
            chevron: true,
            onTap: () => _openParamsFow(algorithm: false, index: k, section: i),
          ),
        ),
      ),
      Builder(builder: (ctx) => RasqIconButton(key: ValueKey('tlconfig.section.$i.child.$k.more'), icon: Icons.more_horiz, size: 18, tooltip: context.l10n.nodeprogTimelineNodeMenuTooltip, onPressed: () => _childMenu(ctx, i, k))),
      const SizedBox(width: RasqSpacing.xs),
    ]);
  }

  Future<void> _sectionMenu(BuildContext anchorContext, int i) async {
    final sec = _cfg.sources[i];
    final l = context.l10n;
    final pick = await _dropdown(anchorContext, 'tlconfig.section.menu', [
      ('rename', l.nodeprogTimelineSectionRename),
      if (sec.children.length < maxSectionChildren) ('add', l.nodeprogTimelineAddNode),
      ('toggle', sec.enabled ? l.nodeprogTimelineMenuDisable : l.nodeprogTimelineMenuEnable),
      ('delete', l.nodeprogEditorMenuDelete),
    ]);
    if (pick == null || !mounted) return;
    switch (pick) {
      case 'rename':
        final title = await _promptText(context.l10n.nodeprogTimelineSectionRenameTitle, initial: sec.label);
        if (title != null && title.isNotEmpty && mounted) _replaceNode((section: null, index: i), sec.copyWith(label: title));
      case 'add':
        _openPalette(algorithms: false, intoSection: i);
      case 'toggle':
        _replaceNode((section: null, index: i), sec.copyWith(enabled: !sec.enabled));
      case 'delete':
        if (_cfg.sources.length > 1) _removeNode((section: null, index: i));
    }
  }

  /// セクションの中のノードの … (D-444): 並びのノードと同じ項目に、件数(と投稿を出すものは表示モード)、セクションから出す。
  Future<void> _childMenu(BuildContext anchorContext, int i, int k) async {
    final c = _cfg.sources[i].children[k];
    final manager = ref.read(overlayManagerProvider);
    final box = anchorContext.findRenderObject() as RenderBox;
    final l = context.l10n;
    final pick = await manager.showDropdown<String>(id: 'tlconfig.child.menu', anchor: box.localToGlobal(Offset.zero) & box.size, dense: true, items: [
      RasqDropdownItem(l.nodeprogTimelineMenuInfo, 'info'),
      RasqDropdownItem(l.nodeprogTimelineMenuEditParams, 'params'),
      RasqDropdownItem(c.enabled ? l.nodeprogTimelineMenuDisable : l.nodeprogTimelineMenuEnable, 'toggle'),
      RasqDropdownItem(l.nodeprogTimelineMenuStore, 'store', enabled: false),
      if (_scope != trendTilesScope && (c.isTrend || c.isTrendTags)) RasqDropdownItem(c.isTrend ? l.nodeprogTimelineMenuKindToTiles : l.nodeprogTimelineMenuKindToTl, 'kind'),
      RasqDropdownItem(l.nodeprogTimelineMenuLimit(c.limit), 'limit'),
      if (c.isTrendPlugin) RasqDropdownItem(l.nodeprogTimelineMenuForm(c.form.label), 'form'),
      if (!c.isNotif && !c.isNotifBlock && (!c.isBlock || c.isTrendFollowing || (c.isTrendPlugin && c.form == TrendNodeForm.today))) RasqDropdownItem(l.nodeprogTimelineMenuDisplay(c.display.label), 'display'),
      RasqDropdownItem(l.nodeprogTimelineMenuTakeOut, 'out'),
      RasqDropdownItem(l.nodeprogEditorMenuDelete, 'delete', destructive: true),
    ]);

    if (pick == null || !mounted || !anchorContext.mounted) return;
    final at = (section: i, index: k);
    switch (pick) {
      case 'info':
        _showComponentInfo(algorithm: false, i: k, section: i);
      case 'params':
        _openParamsFow(algorithm: false, index: k, section: i);
      case 'display':
        final m = await _dropdown(anchorContext, 'tlconfig.child.display', [for (final m in TlDisplayMode.values) (m.name, m.label)], current: c.display.name);
        if (m != null && mounted) _replaceNode(at, c.copyWith(display: TlDisplayMode.byName(m)));
      case 'limit':
        final n = await _dropdown(anchorContext, 'tlconfig.child.limit', [for (final n in TlSourceComponent.limits) ('$n', context.l10n.nodeprogTimelineLimitItems(n))], current: '${c.limit}');
        if (n != null && mounted) _replaceNode(at, c.copyWith(limit: int.parse(n)));
      case 'kind':
        _replaceNode(at, _switchTrendKind(c));
      case 'form':
        final f = await _dropdown(anchorContext, 'tlconfig.child.form', [for (final f in TrendNodeForm.values) (f.name, f.label)], current: c.form.name);
        if (f != null && mounted) _replaceNode(at, c.copyWith(form: TrendNodeForm.byName(f)));
      case 'toggle':
        _replaceNode(at, c.copyWith(enabled: !c.enabled));
      case 'out':
        _move(at, (section: null, index: i + 1));
      case 'delete':
        _removeNode(at);
    }
  }


  List<Widget> _layoutComponents() {
    final relational = _scope == 'tl.relational';
    final current = relational ? ref.watch(relationalDisplayProvider) : _cfg.display;
    return [
      RasqSectionHeader(title: context.l10n.nodeprogTimelineDisplayHeader),
      Builder(builder: (ctx) {
        return RasqListTile(
          key: const ValueKey('tlconfig.display'),
          title: ctx.l10n.nodeprogTimelineDisplayTitle(current.label),
          subtitle: ctx.l10n.nodeprogTimelineDisplaySubtitle,
          leading: Icon(current.icon),
          onTap: () async {
            final m = await _dropdown(ctx, 'tlconfig.display.pick', [for (final m in TlDisplayMode.values) (m.name, m.label)], current: current.name);
            if (m == null || !mounted) return;
            // タブを切り替えた直後でも、押したときのスコープで決める。
            if (_scope == 'tl.relational') {
              await ref.read(settingsAreaProvider(relationalViewArea).notifier).set('display', m);
            } else {
              _update(_cfg.copyWith(display: TlDisplayMode.byName(m)));
            }
          },
        );
      }),
    ];
  }

  /// SNS タイムライン(取得元)と自動更新の部品(トレンドタイル以外)。
  List<Widget> _sourceComponents() {
    return [
      RasqSectionHeader(
        title: _isNotifScope ? context.l10n.notificationsConfigSourcesHeader : context.l10n.nodeprogTimelineSourcesHeader,
        // 並べ替え (D-442): シートではなく、タイルそのものを動かす。もう一度押すと終える。
        trailing: RasqIconButton(
          key: const ValueKey('tlconfig.sources.reorder'),
          icon: _reordering ? Icons.check : Icons.swap_vert,
          size: 18,
          tooltip: _reordering ? context.l10n.nodeprogTimelineReorderDone : context.l10n.nodeprogTimelineReorderSources,
          onPressed: () => setState(() => _reordering = !_reordering),
        ),
      ),
      if (_scope == trendTilesScope)
        RasqCaption(
          context.l10n.nodeprogTimelineTrendPageCaption,
          detail: context.l10n.nodeprogTimelineTrendPageCaptionDetail,
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.xs),
        )
      else
        RasqCaption(
          context.l10n.nodeprogTimelineSourcesCaption,
          detail: context.l10n.nodeprogTimelineSourcesCaptionDetail,
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.xs),
        ),
      if (_reordering)
        RasqCaption(context.l10n.nodeprogTimelineReorderHint, key: const ValueKey('tlconfig.reorder.hint'), padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.xs)),
      ..._nodeList(),
      _addTile(_isNotifScope ? context.l10n.nodeprogTimelineAddNode : context.l10n.nodeprogTimelineAddSource, () => _openPalette(algorithms: false)),
      // トレンドページ (D-443) は自動更新しない(開く / 引き下げで読む)。
      if (_scope != trendTilesScope) RasqSectionHeader(title: context.l10n.nodeprogTimelineClockHeader),
      if (_scope != trendTilesScope) Builder(builder: (ctx) {
        final none = ctx.l10n.nodeprogCatalogIoNone;
        return RasqListTile(
          title: ctx.l10n.nodeprogTimelineClockInterval(_cfg.clock.isEmpty ? none : _cfg.clock),
          leading: const Icon(Icons.schedule),
          onTap: () async {
            // 間隔の値('15秒' など)はそのまま保存してクロックが読む値(訳さない)。
            final pick = await _pickFrom(ctx, 'tlconfig.clock', [none, '15秒', '1分', '5分'], _cfg.clock.isEmpty ? none : _cfg.clock); // l10n-ignore
            if (pick != null) _update(_cfg.copyWith(clock: pick == none ? '' : pick));
          },
        );
      }),
    ];
  }

  Widget _addTile(String label, VoidCallback onTap) {
    final tokens = RasqTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md),
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(Icons.add, size: 18, color: tokens.link),
        label: Text(label, style: RasqTypography.bodySmall.copyWith(color: tokens.link)),
      ),
    );
  }

  /// コンポーネントタイル (D-123): タップ(>)= パラメーター編集 FOW、
  /// … = 詳細/無効化/ストア/削除。無効化中はグレー表示。
  Widget _componentTile({required bool algorithm, required int i}) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = algorithm ? _cfg.algorithms[i].enabled : _cfg.sources[i].enabled;
    final (icon, title, subtitle, description) = algorithm ? _algoInfo(_cfg.algorithms[i]) : _sourceInfo(_cfg.sources[i]);
    return Row(children: [
      Expanded(
        child: RasqPluginTile(
          leading: RasqSkinIcon(icon, size: 22, color: enabled ? null : scheme.onSurfaceVariant.withValues(alpha: 0.5)),
          title: title,
          subtitle: enabled ? subtitle : subtitle + context.l10n.nodeprogTimelineDisabledSuffix,
          description: description,
          chevron: true,
          onTap: () => _openParamsFow(algorithm: algorithm, index: i),
        ),
      ),
      Builder(
          builder: (ctx) => RasqIconButton(
              key: ValueKey('tlconfig.${algorithm ? 'algo' : 'source'}.$i.more'),
              icon: Icons.more_horiz,
              size: 18,
              tooltip: algorithm ? context.l10n.nodeprogTimelineAlgorithmMenuTooltip : context.l10n.nodeprogTimelineSourceMenuTooltip,
              onPressed: () => _componentMenu(ctx, algorithm: algorithm, i: i))),
      const SizedBox(width: RasqSpacing.sm),
    ]);
  }
}

/// 傾向 FOW の指向性/刺激性 (D-431): トレンド系のアルゴリズムの**一番最後**に固定で掛かる項目。緑の枠と ℹ️ で、ほかの部品と
/// 見分ける。並べ替え / 削除はできず、押すと傾向 FOW(プロファイルの編集)。プロファイルが何も効かない設定なら出さない。
class _PinnedTendencyTile extends ConsumerWidget {
  const _PinnedTendencyTile({required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(tendencyProfileProvider).value;
    if (profile == null || !profile.active) return const SizedBox.shrink();
    final l = context.l10n;
    final parts = [
      if (profile.genres.isNotEmpty) l.nodeprogTimelineTendencyGenres(profile.genres.length),
      if (profile.disliked.isNotEmpty) l.nodeprogTimelineTendencyDisliked(profile.disliked.length),
      if (profile.examples.allow.isNotEmpty || profile.examples.deny.isNotEmpty) l.nodeprogTimelineTendencyExamples(profile.examples.allow.length + profile.examples.deny.length),
      if (profile.stimulus.values.any((v) => v < 1.0)) l.nodeprogTimelineTendencyStimulus(profile.stimulus.values.where((v) => v < 1.0).length),
    ];
    return Container(
      key: const ValueKey('tlconfig.tendency.pinned'),
      margin: const EdgeInsets.fromLTRB(RasqSpacing.sm, 2, RasqSpacing.sm, 2),
      decoration: BoxDecoration(border: Border.all(color: RasqColors.inVc, width: 1.5), borderRadius: BorderRadius.circular(RasqSizes.radiusMd)),
      child: Row(children: [
        Expanded(
          child: RasqPluginTile(
            icon: Icons.tune,
            title: l.nodeprogTimelineTendencyPinnedTitle,
            subtitle: l.nodeprogTimelineTendencyPinnedSubtitle,
            description: parts.isEmpty ? l.nodeprogTimelineTendencyPinnedEmpty : parts.join(l.nodeprogTimelineMetaSeparator),
            chevron: true,
            onTap: onOpen,
          ),
        ),
        Tooltip(
          key: const ValueKey('tlconfig.tendency.info'),
          message: l.nodeprogTimelineTendencyPinnedInfo,
          triggerMode: TooltipTriggerMode.tap,
          child: const Padding(
padding: EdgeInsets.all(RasqSpacing.sm), child: Icon(Icons.info_outline, size: 20, color: RasqColors.inVc)),
        ),
      ]),
    );
  }
}

/// コンポーネント追加パレット (D-122): ノード検索と同じ FOW + 検索欄。
/// タイルは**プラグインタイルデザイン**(ワイヤーフレームと同じ内部配置 —
/// アイコン/名前/提供元/説明/詳細行)で、ホバー中もこの表示のまま。
/// 詳細行は入出力ではなく**ネイティブ対応の SNS プラグイン**。
class _ComponentPalettePanel extends ConsumerStatefulWidget {
  const _ComponentPalettePanel({required this.spec, required this.algorithms, required this.onAddAlgorithm, required this.onAddSource, this.dmOnly = false, this.notifOnly = false, this.onPickGenres, this.unavailable, this.hideTendency = false, this.scope = '', this.allowSection = true, this.onDragStart});

  /// セクションを出すか(セクションの中へ足すときは出さない、D-442)。
  final bool allowSection;

  /// 長押し (D-444): つかんだら呼ぶ(パレットを閉じて並べ替えのモードに。そのまま並びへ落とす)。null なら長押しは無し。
  final VoidCallback? onDragStart;

  /// 編集しているスコープ (D-440: トレンドタイル / トレンド TL / Today は、SNS アカウントごとの取得元を出す)。
  final String scope;

  /// アルゴリズムの種類 → 使えない理由(使えるなら null)。理由があれば灰色で押せない (D-431: トレンドタイルの重いもの)。
  final String? Function(String type)? unavailable;

  /// 指向性/刺激性を出さない (D-431: 傾向が一番最後に固定で掛かるスコープ)。
  final bool hideTendency;

  /// アクションからジャンルを選択 (D-157)。null なら出さない。
  final VoidCallback? onPickGenres;

  final FowSpec spec;

  /// true = アルゴリズム側、false = タイムライン(取得元)側。
  final bool algorithms;

  /// DM スコープ (D-127): 取得元は DM 取得用のタイルだけ表示する。
  final bool dmOnly;

  /// 通知のタブ (D-590): 取得元は通知のノード、アルゴリズムは時系列順 / 検索絞り込みだけ。
  final bool notifOnly;
  final ValueChanged<TlAlgorithmComponent> onAddAlgorithm;
  final ValueChanged<TlSourceComponent> onAddSource;

  @override
  ConsumerState<_ComponentPalettePanel> createState() => _ComponentPalettePanelState();
}

class _PaletteItem {
  const _PaletteItem({required this.icon, required this.title, required this.subtitle, required this.description, this.detail, required this.supported, required this.add, this.type, this.drag});

  /// 長押しでつかんで並びへ落とすノード (D-442 → D-444)。null なら長押しは無し。
  final TlSourceComponent? drag;

  /// アルゴリズムの種類(使えるかの判定に使う。取得元は null)。
  final String? type;
  final IconData icon;
  final String title;
  final String subtitle;
  final String description;

  /// 開発者モードで [description] の代わりに出す詳しい説明 (D-362)。
  final String? detail;

  /// ネイティブ対応の SNS プラグイン名(詳細行に出す)。
  final List<String> supported;
  final VoidCallback add;
}

class _ComponentPalettePanelState extends ConsumerState<_ComponentPalettePanel> {
  final _search = TextEditingController();
  final _focus = FocusNode();

  /// ジャンルチップ (D-123): 提供元(RASQ/TLプラグイン/SNSプラグイン/
  /// リスト系)で絞り込む。ノードパレットと同じチップ UI。
  String _genre = '';


  /// ∨ で開いたままにする (D-227: フォーカスの変化で組み直していなかったのでチップの列が出ず、
  /// 「並び替え」「ジャンル」のドロップダウンが押せなかった)。
  bool _filterOpen = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  List<_PaletteItem> _items() {
    final l = context.l10n;
    // ネイティブ対応 SNS プラグイン: 組み込みは登録済みプラグイン全部、
    // TL プラグインは宣言元(現在の wasm セッションのプラグイン)。
    final registry = ref.watch(pluginRegistryProvider);
    final allSns = [for (final p in registry.plugins) p.manifest.name];
    final sessionPluginId = ref.watch(currentSnsSessionProvider)?.pluginId;
    final sessionSns = [registry.plugin(sessionPluginId ?? '')?.manifest.name ?? sessionPluginId ?? '—'];
    if (widget.algorithms && widget.notifOnly) {
      return [
        _PaletteItem(
            icon: Icons.manage_search,
            title: l.nodeprogTimelinePaletteQueryFilterTitle,
            subtitle: 'RASQ',
            description: l.notificationsPaletteQueryFilterDescription,
            supported: allSns,
            add: () => widget.onAddAlgorithm(const TlAlgorithmComponent(type: 'queryfilter')), type: 'queryfilter'),
        _PaletteItem(
            icon: Icons.schedule,
            title: l.nodeprogTimelinePaletteChronoTitle,
            subtitle: 'RASQ',
            description: l.notificationsPaletteChronoDescription,
            supported: allSns,
            add: () => widget.onAddAlgorithm(const TlAlgorithmComponent(type: 'chrono')), type: 'chrono'),
      ];
    }
    if (widget.algorithms) {
      final plugins = ref.watch(customTimelinesProvider).value ?? const [];
      return [
        _PaletteItem(
            icon: Icons.auto_awesome_outlined,
            title: l.nodeprogTimelinePaletteSuggestTitle,
            subtitle: 'RASQ',
            description: l.nodeprogTimelinePaletteSuggestDescription,
            detail: l.nodeprogTimelinePaletteSuggestDetail,
            supported: allSns,
            add: () => widget.onAddAlgorithm(const TlAlgorithmComponent(type: 'suggest')), type: 'suggest'),
        _PaletteItem(
            icon: Icons.filter_alt_outlined,
            title: l.nodeprogTimelinePaletteFilterTitle,
            subtitle: 'RASQ',
            description: l.nodeprogTimelinePaletteFilterDescription,
            detail: l.nodeprogTimelinePaletteFilterDetail,
            supported: allSns,
            add: () => widget.onAddAlgorithm(const TlAlgorithmComponent(type: 'filter')), type: 'filter'),
        _PaletteItem(
            icon: Icons.manage_search,
            title: l.nodeprogTimelinePaletteQueryFilterTitle,
            subtitle: 'RASQ',
            description: l.nodeprogTimelinePaletteQueryFilterDescription,
            supported: allSns,
            add: () => widget.onAddAlgorithm(const TlAlgorithmComponent(type: 'queryfilter')), type: 'queryfilter'),
        if (!widget.hideTendency)
        _PaletteItem(
            icon: Icons.tune,
            title: l.nodeprogTimelinePaletteTendencyTitle,
            subtitle: 'RASQ',
            description: l.nodeprogTimelinePaletteTendencyDescription,
            detail: l.nodeprogTimelinePaletteTendencyDetail,
            supported: allSns,
            add: () => widget.onAddAlgorithm(const TlAlgorithmComponent(type: 'tendency')), type: 'tendency'),
        // アクションからジャンルを選択 (D-157): 部品ではなくプロファイルの編集。
        // 指向性/刺激性の部品が無ければ足してから開く。
        if (widget.onPickGenres != null)
          _PaletteItem(
              icon: Icons.thumbs_up_down_outlined,
              title: l.nodeprogTimelinePalettePickGenresTitle,
              subtitle: 'RASQ',
              description: l.nodeprogTimelinePalettePickGenresDescription,
              detail: l.nodeprogTimelinePalettePickGenresDetail,
              supported: allSns,
              add: () => widget.onPickGenres!()),
        _PaletteItem(
            icon: Icons.schedule,
            title: l.nodeprogTimelinePaletteChronoTitle,
            subtitle: 'RASQ',
            description: l.nodeprogTimelinePaletteChronoDescription,
            supported: allSns,
            add: () => widget.onAddAlgorithm(const TlAlgorithmComponent(type: 'chrono')), type: 'chrono'),
        for (final p in plugins)
          _PaletteItem(
              icon: Icons.extension_outlined,
              title: l.nodeprogEditorPluginSortTitle(p.label),
              subtitle: l.nodeprogEditorPluginSortAuthor,
              description: l.nodeprogEditorPluginSortDescription,
              detail: l.nodeprogEditorPluginSortDetail,
              supported: sessionSns,
              add: () => widget.onAddAlgorithm(TlAlgorithmComponent(type: 'plugin:${p.id}', pluginLabel: l.nodeprogEditorPluginSortTitle(p.label))),
              type: 'plugin:${p.id}'),
      ];
    }
    // 通知のタブ (D-590): 通知(いまのアカウント / 全部のアカウント / アカウントごと)、RASQ の通知、開始通知の予定、セクション。
    if (widget.notifOnly) {
      final sessions = ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[];
      _PaletteItem notif(String account) => _PaletteItem(
          icon: Icons.notifications_none,
          title: l.notificationsPaletteNodeTitle(notifAccountLabel(l, account)),
          subtitle: account.isEmpty || account == notifAllAccounts ? 'RASQ' : l.nodeprogTimelinePaletteSnsPluginAuthor,
          description: l.notificationsPaletteNodeDescription,
          supported: allSns,
          add: () => widget.onAddSource(TlSourceComponent(tl: notifNodeKind, account: account)),
          drag: TlSourceComponent(tl: notifNodeKind, account: account));
      return [
        notif(''),
        if (sessions.length > 1) notif(notifAllAccounts),
        for (final x in sessions) notif('${x.account}'),
        _PaletteItem(
            icon: Icons.hub_outlined,
            title: l.notificationsNodeRasqTitle,
            subtitle: 'RASQ',
            description: l.notificationsNodeRasqDescription,
            supported: allSns,
            add: () => widget.onAddSource(const TlSourceComponent(tl: rasqNoticesNodeKind)),
            drag: const TlSourceComponent(tl: rasqNoticesNodeKind)),
        _PaletteItem(
            icon: Icons.notifications_active_outlined,
            title: l.notificationsRemindersHeader,
            subtitle: 'RASQ',
            description: l.notificationsNodeRemindersDescription,
            supported: allSns,
            add: () => widget.onAddSource(const TlSourceComponent(tl: astellRemindersNodeKind)),
            drag: const TlSourceComponent(tl: astellRemindersNodeKind)),
        if (widget.allowSection)
          _PaletteItem(
              icon: Icons.crop_square,
              title: l.nodeprogTimelineSectionTitle,
              subtitle: 'RASQ',
              description: l.nodeprogTimelinePaletteSectionDescription,
              supported: allSns,
              add: () => widget.onAddSource(TlSourceComponent(tl: sectionKind, label: l.nodeprogTimelineSectionTitle)),
              drag: TlSourceComponent(tl: sectionKind, label: l.nodeprogTimelineSectionTitle)),
      ];
    }
    // DM スコープ (D-127): DM 取得用のタイルだけ。
    if (widget.dmOnly) {
      final peers = ref.watch(_tlDmPeersProvider).value ?? const <String>[];
      return [
        _PaletteItem(
            icon: Icons.sync_alt,
            title: l.nodeprogTimelineTabThisDm,
            subtitle: 'RASQ',
            description: l.nodeprogTimelinePaletteThisDmDescription,
            detail: l.nodeprogTimelinePaletteThisDmDetail,
            supported: allSns,
            add: () => widget.onAddSource(const TlSourceComponent(tl: 'self')), drag: const TlSourceComponent(tl: 'self')),
        for (final peer in peers)
          _PaletteItem(
              icon: Icons.mail_outline,
              title: l.nodeprogTimelineSourceDmPeer(peer),
              subtitle: l.nodeprogTimelineSourceDmTitle,
              description: l.nodeprogTimelinePaletteDmPeerDescription(peer),
              supported: sessionSns,
              add: () => widget.onAddSource(TlSourceComponent(tl: 'dm:$peer')), drag: TlSourceComponent(tl: 'dm:$peer')),
      ];
    }
    // SNS アカウントごとの取得元 (D-440)。
    final accounts = [for (final x in ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[]) '${x.account}'];
    // タイムライン側 (D-122 → D-194 → D-442): [タイムライン, リストTL, カスタムフィード(Bluesky), トレンドを取得, セクション / ブロック]
    // (+ このタイムライン = 基礎 TL の自己参照, D-124)。種類 / アカウント / リストは追加後のタイルで選ぶ。
    final current = '${ref.watch(currentAccountProvider) ?? ''}';
    final firstTl = ref.watch(tlTimelinesProvider(current)).firstOrNull?.id ?? 'home';
    final bluesky = ref.watch(tlBlueskyAccountsProvider);
    _PaletteItem source(TlSourceComponent node, {required IconData icon, required String title, required String subtitle, required String description, String? detail, List<String>? supported}) => _PaletteItem(
        icon: icon,
        title: title,
        subtitle: subtitle,
        description: description,
        detail: detail,
        supported: supported ?? allSns,
        add: () => widget.onAddSource(node),
        drag: node);
    // セクション / ブロック (D-442)。
    final blocks = [
      if (widget.allowSection)
        source(TlSourceComponent(tl: sectionKind, label: l.nodeprogTimelineSectionTitle), icon: Icons.crop_square, title: l.nodeprogTimelineSectionTitle, subtitle: 'RASQ', description: l.nodeprogTimelinePaletteSectionDescription),

      source(const TlSourceComponent(tl: astellSectionKind), icon: Icons.settings_input_antenna, title: l.nodeprogTimelineSourceAstellTitle, subtitle: 'RASQ', description: l.nodeprogTimelinePaletteAstellDescription),
      source(const TlSourceComponent(tl: swingSectionKind), icon: Icons.motion_photos_on_outlined, title: 'Swing', subtitle: 'RASQ', description: l.nodeprogTimelinePaletteSwingDescription),
    ];
    // トレンドプラグインのノード (D-470): 入れているトレンドプラグイン(`trend.suggest`)ごとに、形式(トレンドを取得 / Today / カスタム)。
    final trendPlugins = [
      for (final p in ref.watch(slotPluginsForProvider(SlotIds.trendSuggest)))
        for (final f in TrendNodeForm.values)
          source(TlSourceComponent(tl: '$trendPluginKindPrefix${p.id}', form: f, limit: f == TrendNodeForm.chips ? 10 : 5),
              icon: f.icon, title: l.nodeprogTimelinePaletteTrendPluginTitle(f.label, p.manifest.name), subtitle: l.nodeprogTimelineTrendPluginAuthor, description: trendNodeFormDescription(f), detail: l.nodeprogTimelinePaletteTrendPluginDetail(trendNodeFormDescription(f))),
    ];
    // Today (D-440): アカウントごとの featured(Today / 注目)。出せる SNS だけ。
    final todays = [
      for (final a in accounts)
        if (ref.watch(tlTimelinesProvider(a)).any((k) => k.id == 'featured'))
          source(TlSourceComponent(tl: 'featured', account: a), icon: Icons.wb_sunny_outlined, title: l.nodeprogTimelinePaletteTodayTitle(a), subtitle: l.nodeprogTimelinePaletteSnsPluginAuthor, description: l.nodeprogTimelinePaletteTodayDescription),
    ];
    // トレンドページ (D-443): トレンドのタイル(全部のアカウント / アカウントごと)、Today、セクション / ブロック。
    if (widget.scope == trendTilesScope) {
      return [
        source(const TlSourceComponent(tl: trendTagsKind, limit: 10), icon: Icons.trending_up, title: l.nodeprogTimelinePaletteTrendTagsTitle(l.nodeprogTimelineAllAccounts), subtitle: l.nodeprogTimelinePaletteSnsPluginAuthor, description: l.nodeprogTimelinePaletteTrendTagsAllDescription),
        for (final a in accounts)
          source(TlSourceComponent(tl: trendTagsKind, account: a, limit: 10), icon: Icons.trending_up, title: l.nodeprogTimelinePaletteTrendTagsTitle(a), subtitle: l.nodeprogTimelinePaletteSnsPluginAuthor, description: l.nodeprogTimelinePaletteTrendTagsDescription),
        ...todays,
        ...trendPlugins,
        ...blocks,
      ];
    }
    return [
      // トレンド TL (D-440): アカウントごとの、このページの検索ワード / タグの検索結果。
      if (widget.scope == 'trend')
        for (final a in accounts)
          _PaletteItem(
              icon: Icons.manage_search,
              title: l.nodeprogTimelinePaletteSearchResultsTitle(a),
              subtitle: l.nodeprogTimelinePaletteSnsPluginAuthor,
              description: l.nodeprogTimelinePaletteSearchResultsDescription,
              supported: allSns,
              add: () => widget.onAddSource(TlSourceComponent(tl: pageSearchKind, account: a)), drag: TlSourceComponent(tl: pageSearchKind, account: a)),
      // Today (D-440 → D-470): どの TL にも置ける(前は Today の構成だけ)。
      ...todays,
      // 画面の投稿 (D-124 → D-443): 名前は何を取り込むか(このリストの投稿 / このワードの検索結果 …)。
      source(const TlSourceComponent(tl: 'self'), icon: Icons.sync_alt, title: tlSelfLabel(widget.scope), subtitle: 'RASQ', description: l.nodeprogTimelinePaletteSelfDescription(tlSelfLabel(widget.scope))),
      // RASQ の投稿 (D-283): SNS のアカウントではなく、RASQ アカウント(Central)のフィード。
      _PaletteItem(
          icon: Icons.hub_outlined,
          title: l.nodeprogTimelinePaletteRasqPostsTitle,
          subtitle: 'RASQ',
          description: l.nodeprogTimelinePaletteRasqPostsDescription,
          detail: l.nodeprogTimelinePaletteRasqPostsDetail,
          supported: allSns,
          add: () => widget.onAddSource(const TlSourceComponent(tl: rasqPostsKind)), drag: const TlSourceComponent(tl: rasqPostsKind)),
      _PaletteItem(
          icon: Icons.download_outlined,
          title: l.nodeprogTimelinePaletteTimelineTitle,
          subtitle: l.nodeprogTimelinePaletteSnsPluginAuthor,
          description: l.nodeprogTimelinePaletteTimelineDescription,
          detail: l.nodeprogTimelinePaletteTimelineDetail,
          supported: allSns,
          add: () => widget.onAddSource(TlSourceComponent(tl: firstTl, account: current)), drag: TlSourceComponent(tl: firstTl, account: current)),
      _PaletteItem(
          icon: Icons.list_alt_outlined,
          title: l.nodeprogTimelinePaletteListTlTitle,
          subtitle: l.nodeprogTimelinePaletteListsAuthor,
          description: l.nodeprogTimelinePaletteListTlDescription,
          detail: l.nodeprogTimelinePaletteListTlDetail,
          supported: sessionSns,
          add: () => widget.onAddSource(TlSourceComponent(tl: 'list:', account: current)), drag: TlSourceComponent(tl: 'list:', account: current)),
      if (bluesky.isNotEmpty)
        _PaletteItem(
            icon: Icons.rss_feed,
            title: l.nodeprogTimelinePaletteFeedTitle,
            subtitle: l.nodeprogTimelinePaletteListsAuthor,
            description: l.nodeprogTimelinePaletteFeedDescription,
            detail: l.nodeprogTimelinePaletteFeedDetail,
            supported: [for (final p in ref.read(pluginRegistryProvider).plugins) if (p.kind == SnsKind.bluesky) p.manifest.name],
            add: () => widget.onAddSource(TlSourceComponent(tl: 'feed:', account: bluesky.first)), drag: TlSourceComponent(tl: 'feed:', account: bluesky.first)),
      // RASQ リスト (D-346): SNS を跨いだ人のリスト(Central)。リスト内の人の情報を取れるリストだけ選べる。
      if (ref.read(hasRasqAccountProvider))
        _PaletteItem(
            icon: Icons.people_alt_outlined,
            title: l.nodeprogTimelinePaletteRasqListTitle,
            subtitle: l.nodeprogTimelinePaletteListsAuthor,
            description: l.nodeprogTimelinePaletteRasqListDescription,
            detail: l.nodeprogTimelinePaletteRasqListDetail,
            supported: allSns,
            add: () => widget.onAddSource(const TlSourceComponent(tl: rasqListKindPrefix)), drag: const TlSourceComponent(tl: rasqListKindPrefix)),
      // RASQ 検索 (D-449): フォローしていない人も含めた RASQ の公開の投稿。ワードは追加後のタイルで(空 = このページのワード)。
      source(const TlSourceComponent(tl: rasqSearchKindPrefix), icon: Icons.travel_explore, title: l.nodeprogTimelineSourceRasqSearchTitle, subtitle: 'RASQ', description: l.nodeprogTimelinePaletteRasqSearchDescription),
      // トレンドを取得 (D-442): 種別はトレンドタイル(既定)/ トレンド TL(上位タグの検索結果)。… で切り替える。
      _PaletteItem(
          icon: Icons.trending_up,
          title: l.nodeprogTimelineSourceTrendTitle,
          subtitle: 'RASQ',
          description: l.nodeprogTimelinePaletteTrendDescription,
          detail: l.nodeprogTimelinePaletteTrendDetail,
          supported: allSns,
          add: () => widget.onAddSource(TlSourceComponent(tl: trendTagsKind, account: current)), drag: TlSourceComponent(tl: trendTagsKind, account: current)),
      ...trendPlugins,
      ...blocks,
      if (widget.scope == 'trend')
        _PaletteItem(
            icon: Icons.people_outline,
            title: l.nodeprogTimelineSourceTrendFollowingTitle,
            subtitle: 'RASQ',
            description: l.nodeprogTimelinePaletteTrendFollowingDescription,
            supported: allSns,
            add: () => widget.onAddSource(const TlSourceComponent(tl: trendFollowingKind, limit: 3)), drag: const TlSourceComponent(tl: trendFollowingKind, limit: 3)),
      // タイムラインバンドル (D-840): バンドルの全アカウントの TL を 1 つで。アカウントを足す / 外すと、取得を並べ直す。
      if (accounts.isNotEmpty)
        _PaletteItem(
            icon: Icons.account_tree_outlined,
            title: l.guestBundleNodeTitle,
            subtitle: 'RASQ',
            description: l.guestBundleNodeDescription,
            detail: l.guestBundleNodeDetail,
            supported: allSns,
            add: () => widget.onAddSource(const TlSourceComponent(tl: '${bundleTlKindPrefix}home')), drag: const TlSourceComponent(tl: '${bundleTlKindPrefix}home')),
    ];

  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    final l = context.l10n;
    final all = _items();
    final genres = ['', ...{for (final e in all) e.subtitle}];
    final items = [
      for (final e in all)
        if (_genre.isEmpty || e.subtitle == _genre)
          if (query.isEmpty || e.title.contains(query) || e.description.contains(query) || e.subtitle.contains(query)) e,
    ];
    // 検索欄 + タイルの列はノード検索 / プラグイン検索と共通の部品 (D-847)。
    final bar = Padding(
      padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, 6, RasqSpacing.sm, 6),
      child: SearchPaletteBar(
        controller: _search,
        focusNode: _focus,
        expanded: _filterOpen || _focus.hasFocus,
        onToggle: () => setState(() => _filterOpen = !_filterOpen),
        fowId: tlConfigPaletteFowId,
        idPrefix: 'tlconfig.palette',
        genres: genres,
        genre: _genre,
        onGenre: (g) {
          if (mounted) setState(() => _genre = g);
        },
      ),
    );
    // 最小表示(折りたたみ)時はバーだけ(ノードパレットと同じ作法)。
    return SearchPaletteBody(
      bar: bar,
      itemCount: items.length,
      emptyTitle: l.nodeprogTimelinePaletteEmptyTitle,
      emptyHint: l.nodeprogTimelinePaletteEmptyHint,
      itemBuilder: (context, i) {
        final e = items[i];
        // 使えないもの (D-431): 灰色で押せず、対応の行の代わりに理由。
        final reason = e.type == null ? null : widget.unavailable?.call(e.type!);
        final tile = RasqPluginTile(
          key: ValueKey('tlconfig.palette.${e.type ?? e.title}'),
          icon: e.icon,
          title: e.title,
          subtitle: e.subtitle,
          description: rasqDetail(context, e.description, e.detail),
          // 入出力の代わりにネイティブ対応の SNS プラグイン (D-122)。
          detail: reason ?? l.nodeprogTimelineInfoSupported(e.supported.isEmpty ? '—' : e.supported.join(l.nodeprogCatalogListSeparator)),
          chevron: false,
          onTap: reason == null ? e.add : null,
        );
        if (reason != null) return Opacity(opacity: 0.45, child: tile);
        final drag = e.drag;
        final onDragStart = widget.onDragStart;
        if (drag == null || onDragStart == null) return tile;
        // 長押し (D-444): つかむとパレットを閉じて並べ替えのモードに。指を離さず、そのまま並びの好きな場所へ落とす。
        // つかんだタイルはパレットのタイルそのままの見た目。パレットが閉じても動かせるよう、いちばん上のオーバーレイに描く。
        return LayoutBuilder(builder: (context, c) {
          return LongPressDraggable<TlSourceComponent>(
            data: drag,
            rootOverlay: true,
            onDragStarted: onDragStart,
            feedback: Material(
              key: const ValueKey('tlconfig.palette.drag.feedback'),
              elevation: 4,
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(width: c.maxWidth, child: IgnorePointer(child: tile)),
            ),
            child: tile,
          );
        });
      },
    );
  }
}

/// パラメーター編集 FOW の中身 (D-123): タイルヘッダー + **RRL で描いた
/// パラメーター部**(設定 DSL と同じ L2 部品 — SectionHeader/RadioListTile)。
/// ワイヤーフレーム「ノードを設定」の形。プラグイン側の RRL 設定ページは
/// ストア統合(ノード定義配布)でここに差し込まれる。
class _ComponentParamsPanel extends ConsumerStatefulWidget {
  const _ComponentParamsPanel(
      {required this.algorithm,
      required this.index,
      required this.scope,
      required this.cfgOf,
      required this.infoOf,
      required this.accounts,
      required this.onUpdate,
      required this.onConfirm,
      required this.onCancel,
      this.onTendencyAction});

  /// 指向性/刺激性の部品のオプション (D-157): 'tendency' / 'genres' / 'pick'。
  final ValueChanged<String>? onTendencyAction;

  final bool algorithm;
  final int index;
  final String scope;
  final TlConfig Function() cfgOf;
  final (IconData, String, String, String) Function(bool algorithm, int i) infoOf;
  final List<String> accounts;
  final ValueChanged<TlConfig> onUpdate;

  /// 決定/キャンセル (D-124: 絵文字ピッカーの作法 — キャンセル = 巻き戻し)。
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  ConsumerState<_ComponentParamsPanel> createState() => _ComponentParamsPanelState();
}

class _ComponentParamsPanelState extends ConsumerState<_ComponentParamsPanel> {
  late final TextEditingController _query = TextEditingController(
      text: widget.algorithm && widget.index < widget.cfgOf().algorithms.length ? widget.cfgOf().algorithms[widget.index].query : '');

  /// スロットの TL プラグイン (D-169): `tl.params` の RRL 設定ページと既定値。
  Future<({RrlNode root, Map<String, Object?> defaults})?>? _pluginParams;

  ({RrlNode root, Map<String, Object?> defaults})? _loadedPluginParams;

  @override
  void initState() {
    super.initState();
    final cfg = widget.cfgOf();
    if (widget.algorithm && widget.index < cfg.algorithms.length && cfg.algorithms[widget.index].type.startsWith('plugin:slot:')) {
      final id = cfg.algorithms[widget.index].type.substring('plugin:slot:'.length); // <pluginId>:<tlId>
      final parts = id.split(':');
      final plugin = ref.read(activeSlotPluginsProvider).where((p) => p.id == parts.first).firstOrNull;
      if (plugin != null && parts.length >= 2) {
        _pluginParams = ref.read(slotPluginsProvider.notifier).tlParams(plugin, parts.sublist(1).join(':')).then((v) {
          if (mounted) setState(() => _loadedPluginParams = v);
          return v;
        });
      }
    }
  }

  final _feedQuery = TextEditingController();
  final _rasqListQuery = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    _feedQuery.dispose();
    _rasqListQuery.dispose();
    super.dispose();
  }

  RrlNode _radio(String key, String label, String value) =>
      RrlNode(t: 'RadioListTile', k: key, p: {'title': label, 'value': value, 'group': '\$.settings.$key'}, on: const {'change': 'settings.set'});

  RrlNode _section(String title) => RrlNode(t: 'SectionHeader', p: {'title': title});

  (Map<String, Object?>, RrlNode) _paramsOf(TlConfig cfg) {
    final l10n = context.l10n;
    if (widget.algorithm) {
      final a = cfg.algorithms[widget.index];
      if (a.hasSuggestParams) {
        return (
          {'what': a.what, 'from': a.from},
          RrlNode(t: 'Column', c: [
            _section(l10n.nodeprogTimelineParamsSuggestWhat),
            for (final o in suggestWhatOptions) _radio('what', o, o),
            _section(l10n.nodeprogTimelineParamsSuggestFrom),
            for (final o in suggestFromOptions) _radio('from', o, o),
          ]),
        );
      }
      // スロットの TL プラグイン (D-169): プラグインの RRL 設定ページを差し込む。
      final pp = _loadedPluginParams;
      if (a.type.startsWith('plugin:slot:')) {
        if (pp != null) return ({...pp.defaults, ...a.params}, pp.root);
        return (
          const {},
          RrlNode(t: 'Column', c: [RrlNode(t: 'Text', p: {'text': _pluginParams == null ? l10n.nodeprogEditorParamsMissing : l10n.nodeprogEditorParamsLoading})]),
        );
      }
      return (
        const {},
        RrlNode(t: 'Column', c: [
          RrlNode(t: 'Text', p: {
            'text': a.isPlugin
                ? l10n.nodeprogTimelineParamsPluginPending
                : a.isQueryFilter
                    ? l10n.nodeprogTimelineParamsQueryFilter
                    : a.isTendency
                        ? l10n.nodeprogTimelineParamsTendency
                        : l10n.nodeprogTimelineParamsChrono,
            if (a.isPlugin) 'detail': l10n.nodeprogTimelineParamsPluginPendingDetail,
            if (a.isTendency) 'detail': l10n.nodeprogTimelineParamsTendencyDetail,
          }),
        ]),
      );
    }
    final s = cfg.sources[widget.index];
    // 通知のノード (D-590): アカウント(いまの / 全部 / アカウントごと)、種類、フォロー中の人だけ。
    if (s.isNotif) {
      final spec = s.notifSpec;
      return (
        {'account': s.account, 'following': spec.followingOnly, for (final g in NotifKindGroup.values) 'kind_${g.name}': spec.groups.contains(g)},
        RrlNode(t: 'Column', c: [
          RrlNode(t: 'Text', p: {'text': l10n.notificationsParamsNode, 'detail': l10n.notificationsParamsNodeDetail}),
          _section(l10n.nodeprogTimelineParamsAccount),
          _radio('account', l10n.nodeprogTimelineCurrentAccount, ''),
          if (widget.accounts.length > 1) _radio('account', l10n.nodeprogTimelineAllAccounts, notifAllAccounts),
          for (final a in widget.accounts) _radio('account', a, a),
          _section(l10n.notificationsParamsKinds),
          RrlNode(t: 'Text', p: {'text': l10n.notificationsParamsKindsHint}),
          for (final g in NotifKindGroup.values) RrlNode(t: 'SwitchListTile', k: 'kind_${g.name}', p: {'title': g.label(l10n), 'value': '\$.settings.kind_${g.name}'}, on: const {'change': 'settings.set'}),
          _section(l10n.notificationsParamsWho),
          RrlNode(t: 'SwitchListTile', k: 'following', p: {'title': l10n.notificationsNodeFollowingOnly, 'value': '\$.settings.following'}, on: const {'change': 'settings.set'}),
        ]),
      );
    }
    if (s.isRasqNotices || s.isAstellReminders) {
      return (
        const {},
        RrlNode(t: 'Column', c: [
          RrlNode(t: 'Text', p: {'text': s.isRasqNotices ? l10n.notificationsNodeRasqDescription : l10n.notificationsNodeRemindersDescription}),
        ]),
      );
    }
    // トレンドプラグインのノード (D-470): 形式を選ぶ。
    if (s.isTrendPlugin) {
      return (
        {'form': s.form.name},
        RrlNode(t: 'Column', c: [
          RrlNode(t: 'Text', p: {
            'text': l10n.nodeprogTimelineParamsTrendPlugin,
            'detail': l10n.nodeprogTimelineParamsTrendPluginDetail,
          }),
          _section(l10n.nodeprogTimelineParamsForm),
          for (final f in TrendNodeForm.values) _radio('form', f.label, f.name),
        ]),
      );
    }
    if (s.isRasq) {
      return (
        const {},
        RrlNode(t: 'Column', c: [
          RrlNode(t: 'Text', p: {
            'text': l10n.nodeprogTimelineParamsRasq,
            'detail': l10n.nodeprogTimelineParamsRasqDetail,
          }),
        ]),
      );
    }
    if (s.isBundle) {
      // タイムラインバンドル (D-840): TL 種別だけ選ぶ(アカウントはバンドルの全部)。
      return (
        {'tl': s.tl},
        RrlNode(t: 'Column', c: [
          RrlNode(t: 'Text', p: {'text': l10n.guestBundleNodeDescription, 'detail': l10n.guestBundleNodeDetail}),
          _section(l10n.nodeprogTimelineParamsTlKind),
          for (final k in const ['home', 'local', 'social', 'global']) _radio('tl', _bundleTlLabel(l10n, k), '$bundleTlKindPrefix$k'),
        ]),
      );
    }
    if (s.isRasqSearch) {
      return (
        const {},
        RrlNode(t: 'Column', c: [
          RrlNode(t: 'Text', p: {
            'text': l10n.nodeprogTimelineParamsRasqSearch,
            'detail': l10n.nodeprogTimelineParamsRasqSearchDetail,
          }),
        ]),
      );
    }
    if (s.isRasqList) {
      return (
        const {},
        RrlNode(t: 'Column', c: [
          RrlNode(t: 'Text', p: {
            'text': l10n.nodeprogTimelineParamsRasqList,
            'detail': l10n.nodeprogTimelineParamsRasqListDetail,
          }),
        ]),
      );
    }
    if (s.isSelf) {
      return (
        const {},
        RrlNode(t: 'Column', c: [
          RrlNode(t: 'Text', p: {'text': l10n.nodeprogTimelinePaletteSelfDescription(tlSelfLabel(widget.scope)), 'detail': l10n.nodeprogTimelineParamsSelfDetail(tlSelfLabel(widget.scope))}),
        ]),
      );
    }
    // アカウント (D-194): 「現在のアカウント」表記は無し。空(従来設定)は現在のアカウントとして扱う。
    final current = '${ref.watch(currentAccountProvider) ?? ''}';
    final account = s.account.isEmpty ? current : s.account;
    final accounts = s.isFeed ? ref.watch(tlBlueskyAccountsProvider) : widget.accounts;
    final kinds = ref.watch(tlTimelinesProvider(account));
    final lists = s.isList ? (ref.watch(tlListsProvider(account)).value ?? const <UserListInfo>[]) : const <UserListInfo>[];
    return (
      {'tl': s.tl, 'account': account},
      RrlNode(t: 'Column', c: [
        _section(l10n.nodeprogTimelineParamsAccount),
        for (final a in accounts) _radio('account', a, a),
        if (!s.isTrend && !s.isList && !s.isDm && !s.isFeed) ...[
          _section(l10n.nodeprogTimelineParamsTlKind),
          for (final k in kinds) _radio('tl', k.label, k.id),
        ],
        if (s.isList) ...[
          _section(l10n.nodeprogTimelineParamsList),
          if (lists.isEmpty) RrlNode(t: 'Text', p: {'text': l10n.nodeprogTimelineParamsNoLists}),
          for (final l in lists) _radio('tl', l.name, 'list:${l.name}'),
        ],
        if (s.isFeed) _section(l10n.nodeprogTimelineParamsFeed),

      ]),
    );
  }

  void _apply(String key, Object? value) {
    final cfg = widget.cfgOf();
    if (widget.algorithm) {
      final a = cfg.algorithms[widget.index];
      final next = [
        for (var k = 0; k < cfg.algorithms.length; k++)
          k == widget.index
              ? (a.isPlugin
                  ? a.copyWith(params: {...a.params, key: value}) // プラグインのパラメーター (D-169)
                  : a.copyWith(what: key == 'what' ? '$value' : null, from: key == 'from' ? '$value' : null))
              : cfg.algorithms[k],
      ];
      widget.onUpdate(cfg.copyWith(algorithms: next));
    } else if (cfg.sources[widget.index].isNotif) {
      // 通知のノード (D-590): 種類 / フォロー中は kind id に書く。
      final cur = cfg.sources[widget.index];
      final spec = cur.notifSpec;
      final group = key.startsWith('kind_') ? NotifKindGroup.byName(key.substring(5)) : null;
      final next = switch (key) {
        'account' => cur.copyWith(account: '$value'),
        'following' => cur.copyWith(tl: spec.copyWith(followingOnly: value == true).tl),
        _ when group != null => cur.copyWith(tl: spec.copyWith(groups: value == true ? {...spec.groups, group} : ({...spec.groups}..remove(group))).tl),
        _ => cur,
      };
      widget.onUpdate(cfg.copyWith(sources: [for (var k = 0; k < cfg.sources.length; k++) k == widget.index ? next : cfg.sources[k]]));
    } else {
      final cur = cfg.sources[widget.index];
      var updated = cur.copyWith(tl: key == 'tl' ? '$value' : null, account: key == 'account' ? '$value' : null, label: key == 'label' ? '$value' : null, form: key == 'form' ? TrendNodeForm.byName(value) : null);
      if (key == 'account') {
        // アカウントを変えたら、その SNS に無い TL 種別 / 他アカウントのリストは選び直し (D-194)。
        if (!cur.isTrend && !cur.isList && !cur.isDm && !cur.isFeed && !cur.isSelf && !cur.isRasqList && !cur.isRasqSearch) {
          final kinds = ref.read(tlTimelinesProvider('$value'));
          if (kinds.isNotEmpty && !kinds.any((k) => k.id == cur.tl)) updated = updated.copyWith(tl: kinds.first.id);
        } else if (cur.isList) {
          updated = updated.copyWith(tl: 'list:');
        } else if (cur.isFeed) {
          updated = updated.copyWith(tl: 'feed:', label: '');
        }
      }
      final next = [for (var k = 0; k < cfg.sources.length; k++) k == widget.index ? updated : cfg.sources[k]];
      widget.onUpdate(cfg.copyWith(sources: next));
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.cfgOf();
    final inRange = widget.algorithm ? widget.index < cfg.algorithms.length : widget.index < cfg.sources.length;
    if (!inRange) return const SizedBox.shrink();
    final (icon, title, subtitle, description) = widget.infoOf(widget.algorithm, widget.index);
    final (values, root) = _paramsOf(cfg);
    final host = RrlHost(
      // 疑似 instanceScope(設定 DSL D-031 と同じ作法): ホスト静的ページ。
      instanceScope: 'rasq.host.tlconfig:-:0:${widget.scope}.${widget.algorithm ? 'algo' : 'src'}.${widget.index}',
      scope: RrlScope({'settings': values}),
      onEvent: (nodeId, kind, {String? fn, Map<String, Object?> payload = const {}}) {
        if (fn == 'settings.set') _apply(nodeId.split(':').last, payload['value']);
      },
    );
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    return Column(children: [
      // 決定/キャンセルヘッダー (D-124: 絵文字ピッカー/コンポーザー D-052 と
      // 同じ配置 — キャンセル(左)/タイトル(太字・中央)/決定(右))。
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 2, RasqSpacing.page, 0),
        child: Row(children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: widget.onCancel,
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32), alignment: Alignment.centerLeft),
                child: Text(context.l10n.nodeprogEditorCancelButton, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
              ),
            ),
          ),
          Text(context.l10n.nodeprogEditorParamsTitle, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: widget.onConfirm,
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32), alignment: Alignment.centerRight),
                child: Text(context.l10n.nodeprogEditorConfirmButton, style: RasqTypography.bodySmall.copyWith(color: tokens.link)),
              ),
            ),
          ),
        ]),
      ),
      RasqPluginTile(icon: icon, title: title, subtitle: subtitle, description: description, chevron: false),
      const Divider(height: 1),
      Expanded(
        child: ListView(padding: const EdgeInsets.only(bottom: RasqSpacing.sm), children: [
          RrlRenderer(node: root, host: host),
          // 検索絞り込み (D-125): ワード指定(RRL の Input 部品が入るまでの
          // ネイティブ欄。空 = このページの検索ワード/タグ)。
          // 指向性/刺激性 (D-157): プロファイル編集のオプション。
          if (widget.algorithm && widget.index < cfg.algorithms.length && cfg.algorithms[widget.index].isTendency && widget.onTendencyAction != null) ...[
            RasqWarningListTile(title: context.l10n.nodeprogTimelineParamsTendencyEdit, onTap: () => widget.onTendencyAction!('tendency')),
            RasqListTile(title: context.l10n.nodeprogTimelineParamsGenresEdit, onTap: () => widget.onTendencyAction!('genres')),
            RasqListTile(title: context.l10n.nodeprogTimelinePalettePickGenresTitle, subtitle: context.l10n.nodeprogTimelineParamsPickGenresSubtitle, onTap: () => widget.onTendencyAction!('pick')),
          ],
          // RASQ 検索のワード (D-449)。空 = このページの検索ワード / タグ。
          if (!widget.algorithm && widget.index < cfg.sources.length && cfg.sources[widget.index].isRasqSearch)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
              child: TextFormField(
                key: const ValueKey('tlcfg.rasqsearch.word'),
                initialValue: cfg.sources[widget.index].rasqSearchWord,
                style: RasqTypography.bodySmall,
                decoration: InputDecoration(labelText: context.l10n.nodeprogTimelineParamsRasqSearchWordLabel, isDense: true, prefixIcon: const Icon(Icons.search, size: 18)),
                onChanged: (v) => _apply('tl', '$rasqSearchKindPrefix${v.trim()}'),
              ),
            ),
          // RASQ リストの検索 (D-346)。空 = 自分のリスト + フォロー中。取れないリストは選べない。
          if (!widget.algorithm && widget.index < cfg.sources.length && cfg.sources[widget.index].isRasqList) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
              child: TextField(
                key: const ValueKey('tlcfg.rasqlist.search'),
                controller: _rasqListQuery,
                style: RasqTypography.bodySmall,
                decoration: InputDecoration(labelText: context.l10n.nodeprogTimelineParamsRasqListSearchLabel, isDense: true, prefixIcon: const Icon(Icons.search, size: 18)),
                onChanged: (_) => setState(() {}),
              ),
            ),
            RasqListCandidates(
              query: _rasqListQuery.text,
              selectedId: cfg.sources[widget.index].rasqListId,
              onPick: (c) async {
                final ok = await ensureRasqListFetchable(ref, c);
                if (ok == null || !mounted) return;
                _apply('tl', '$rasqListKindPrefix${c.id}');
                _apply('label', c.name);
              },
            ),
          ],
          // カスタムフィードの検索 (D-194: Bluesky)。結果をタップで選ぶ。
          if (!widget.algorithm && widget.index < cfg.sources.length && cfg.sources[widget.index].isFeed) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
              child: TextField(
                key: const ValueKey('tlcfg.feed.search'),
                controller: _feedQuery,
                style: RasqTypography.bodySmall,
                decoration: InputDecoration(labelText: context.l10n.nodeprogTimelineParamsFeedSearchLabel, isDense: true, prefixIcon: const Icon(Icons.search, size: 18)),
                onChanged: (_) => setState(() {}),
              ),
            ),
            Builder(builder: (context) {
              final src = cfg.sources[widget.index];
              final acct = src.account.isEmpty ? '${ref.watch(currentAccountProvider) ?? ''}' : src.account;
              final feeds = ref.watch(tlFeedSearchProvider((account: acct, query: _feedQuery.text.trim())));
              return feeds.when(
                loading: () => const Padding(padding: EdgeInsets.all(RasqSpacing.page), child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))),
                error: (_, _) => const SizedBox.shrink(),
                data: (items) => Column(children: [
                  if (items.isEmpty) Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(context.l10n.nodeprogTimelineParamsFeedNotFound, style: RasqTypography.caption)),
                  for (final f in items)
                    RasqListTile(
                      key: ValueKey('tlcfg.feed.${f.uri}'),
                      title: f.name,
                      subtitle: f.description ?? f.uri,
                      leading: Icon(src.feedUri == f.uri ? Icons.radio_button_checked : Icons.radio_button_off, size: 20),
                      chevron: false,
                      onTap: () {
                        _apply('tl', 'feed:${f.uri}');
                        _apply('label', f.name);
                      },
                    ),
                ]),
              );
            }),
          ],
          if (widget.algorithm && widget.index < cfg.algorithms.length && cfg.algorithms[widget.index].isQueryFilter)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
              child: TextField(
                controller: _query,
                style: RasqTypography.bodySmall,
                decoration: InputDecoration(labelText: context.l10n.nodeprogTimelineParamsQueryLabel, isDense: true),
                onChanged: (v) {
                  final c = widget.cfgOf();
                  widget.onUpdate(c.copyWith(algorithms: [
                    for (var k = 0; k < c.algorithms.length; k++) k == widget.index ? c.algorithms[k].copyWith(query: v.trim()) : c.algorithms[k],
                  ]));
                },
              ),
            ),
          // 除外 (D-227): ワードを含む投稿を落とす(ネタバレなどのワードミュート)。
          if (widget.algorithm && widget.index < cfg.algorithms.length && cfg.algorithms[widget.index].isQueryFilter)
            RasqSwitchListTile(
              key: const ValueKey('tlcfg.queryfilter.exclude'),
              title: context.l10n.nodeprogTimelineParamsExcludeTitle,
              subtitle: context.l10n.nodeprogTimelineParamsExcludeSubtitle,
              value: cfg.algorithms[widget.index].exclude,
              onChanged: (v) {
                final c = widget.cfgOf();
                widget.onUpdate(c.copyWith(algorithms: [
                  for (var k = 0; k < c.algorithms.length; k++) k == widget.index ? c.algorithms[k].copyWith(exclude: v) : c.algorithms[k],
                ]));
              },
            ),
        ]),
      ),
    ]);
  }
}

/// 並べ替えシート (D-123): アクションバー編集と同じ UI — ドラッグで
/// 並び替え、目のトグルで一時的な無効化(解除)。即時反映 + 永続化。
class _ReorderSheetBody extends StatefulWidget {
  const _ReorderSheetBody({required this.algorithms, required this.cfgOf, required this.infoOf, required this.onUpdate});

  final bool algorithms;
  final TlConfig Function() cfgOf;
  final (IconData, String, String, String) Function(bool algorithm, int i) infoOf;
  final ValueChanged<TlConfig> onUpdate;

  @override
  State<_ReorderSheetBody> createState() => _ReorderSheetBodyState();
}

class _ReorderSheetBodyState extends State<_ReorderSheetBody> {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cfg = widget.cfgOf();
    final count = widget.algorithms ? cfg.algorithms.length : cfg.sources.length;

    Widget row(int i) {
      final enabled = widget.algorithms ? cfg.algorithms[i].enabled : cfg.sources[i].enabled;
      final (icon, title, subtitle, _) = widget.infoOf(widget.algorithms, i);
      return RasqListTile(
        key: ValueKey('reorder$i'),
        title: title,
        subtitle: subtitle,
        leading: RasqSkinIcon(icon, size: 22, color: enabled ? scheme.onSurface : scheme.onSurfaceVariant),
        chevron: false,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          RasqIconButton(
            icon: enabled ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            size: 20,
            tooltip: enabled ? context.l10n.nodeprogTimelineMenuDisable : context.l10n.nodeprogTimelineMenuEnable,

            onPressed: () {
              if (widget.algorithms) {
                widget.onUpdate(cfg.copyWith(algorithms: [for (var k = 0; k < cfg.algorithms.length; k++) k == i ? cfg.algorithms[k].copyWith(enabled: !enabled) : cfg.algorithms[k]]));
              } else {
                widget.onUpdate(cfg.copyWith(sources: [for (var k = 0; k < cfg.sources.length; k++) k == i ? cfg.sources[k].copyWith(enabled: !enabled) : cfg.sources[k]]));
              }
              setState(() {});
            },
          ),
          Icon(Icons.drag_handle, size: 20, color: scheme.onSurfaceVariant),
        ]),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      ReorderableListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: true,
        onReorderItem: (from, to) {
          if (widget.algorithms) {
            final list = [...cfg.algorithms];
            final moved = list.removeAt(from);
            list.insert(to.clamp(0, list.length), moved);
            widget.onUpdate(cfg.copyWith(algorithms: list));
          } else {
            final list = [...cfg.sources];
            final moved = list.removeAt(from);
            list.insert(to.clamp(0, list.length), moved);
            widget.onUpdate(cfg.copyWith(sources: list));
          }
          setState(() {});
        },
        children: [for (var i = 0; i < count; i++) row(i)],
      ),
    ]);
  }
}

/// 並びの中のノードの場所 (D-442): [section] = セクションの番号(null = 並び)、[index] = その中の番号。
typedef _NodePath = ({int? section, int index});

/// タイムラインバンドル (D-840) の TL 種別の名前。
String _bundleTlLabel(AppLocalizations l, String tl) => switch (tl) {
      'social' => l.nodeprogEditorTabSocial,
      'local' => l.nodeprogEditorTabLocal,
      'global' => l.nodeprogEditorTabGlobal,
      'home' => l.nodeprogTimelineSourceHomeLabel,
      _ => tl,
    };
