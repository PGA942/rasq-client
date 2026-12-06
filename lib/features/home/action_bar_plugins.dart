import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../nodeprog/search_palette.dart';
import '../plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../store/rasqpkg.dart' show parseStoreSlotSource;
import '../store/store_install.dart' show confirmAndInstallPlugin;
import '../store/store_models.dart';
import '../store/store_providers.dart';
import '../vc/astell_bar.dart' show astellBarConfigKey, isAstellPluginAction;
import 'plugin_actions.dart';
import 'post_row.dart';

/// アクションバーの編集からのプラグインの追加 / 削除 (D-846〜D-850)。
///
/// - **追加** (D-846): バーの (+) の検索 FOW に、入っているボタン(バーから外した SNS のボタン / プラグインボタン)と並べて
///   **ストアのプラグイン**も出す。ストアの行を選ぶと、ストアのページと同じ確認シート([confirmAndInstallPlugin]: 権限・接続先・
///   使う場所・配布物の検証、有料なら購入)を通して入れ、そのプラグインがこのバーに出すボタンを置く。
/// - **検索 FOW の見た目** (D-847): ノード検索 / コンポーネント追加パレット (D-122) と同じ部品([SearchPaletteBar] /
///   [SearchPaletteBody] / [RasqPluginTile])。カテゴリ (D-849) は「SNS のボタン(など、バーの土台)」「入っているプラグイン」「ストア」。
/// - **削除** (D-848): タイル / バンドルのメンバーの (…) で「バーから外す」(このバーのこのアカウントで無効、ほかは残る)と
///   「アンインストール」(ストアから入れたプラグインだけ。端末から消す = ほかのバー・アカウント・機能からも消える)を選ぶ。
const actionBarPluginSearchFowId = 'actionbar.plugins';
const actionBarPluginSearchKey = Key('actionbar.plugins.search');

/// 検索 FOW の戻りのうち、ストアのプラグインを選んだもの(`store:<プラグイン id>`)。ボタンの id とは重ならない。
const actionSearchStorePrefix = 'store:';

/// 構成キー → そのバーに置けるボタンを出しそうなストアの種類 (D-849)。種類だけでは決まらないので、入れたあとに
/// 実際のボタンで確かめる([installStorePluginForBar])。
Set<StorePluginType> storeTypesForConfigKey(String configKey) => {
      if (configKey == astellBarConfigKey)
        StorePluginType.astell
      else if (isEditorConfigKey(configKey))
        StorePluginType.composer
      else ...[
        StorePluginType.post,
        if (configKey.startsWith('viewer:') || configKey == rasqViewerConfigKey) StorePluginType.viewer,
      ],
      StorePluginType.custom,
    };

/// ボタンを出しているプラグインのストアの id(ストアから入れたものだけ。同梱 / サイドロードは null)。
String? storePluginIdOf(PluginAction p) => parseStoreSlotSource(p.plugin.source)?.pluginId;

/// 1 行(入っているボタン / ストアのプラグイン)。
class _Row {
  const _Row({required this.id, required this.title, required this.subtitle, required this.category, this.description, this.detail, this.icon, this.iconUrl});
  final String id;
  final String title;
  final String subtitle;
  final String category;
  final String? description;
  final String? detail;
  final IconData? icon;
  final Uri? iconUrl;
}

/// プラグインボタン / アクションを検索する FOW (D-176 → D-210 → D-847)。
/// 登録済みプラグインの `post.action` 宣言と SNS のアクションから選ぶ。[store] = true ならストアのプラグインも出す (D-846)。
/// 戻りは選んだ id(ストアなら `store:<プラグイン id>`、[installStorePluginForBar] で入れて置く)、キャンセルは null。
Future<String?> showActionSearchFow(WidgetRef ref, {String? title, Set<String> exclude = const {}, bool pluginsOnly = false, String? ownerId, String configKey = '', List<ActionDescriptor>? snsCandidates, bool store = false}) async {
  final manager = ref.read(overlayManagerProvider);
  final fowTitle = title ?? appL10n.homeBarSearchPlugins;
  // 全画面バーの構成 (D-214) なら全画面表示プラグイン(QR コード検出など)のトグルも候補。
  final plugins = ref.read(pluginActionsForProvider(configKey));
  // SNS のボタン: 指定があればそれ(バーから外したもの、D-215)。無ければ現在のアカウントの全部(pluginsOnly なら無し)。
  final sns = snsCandidates ?? (pluginsOnly ? const <ActionDescriptor>[] : (isBuiltinConfigKey(configKey) ? builtinActionsFor(configKey) : (ref.read(sessionForAccountProvider(accountKeyOfConfigKey(configKey)))?.actions ?? const <ActionDescriptor>[])));
  return manager.showFow<String>(
    id: actionBarPluginSearchFowId,
    ownerId: ownerId,
    spec: FowSpec(title: fowTitle, cancelText: appL10n.homeCancel, initialHeightFactor: 0.8, maxWidth: 640),
    semanticsLabel: fowTitle,
    builder: (ctx, _) => _ActionSearchPanel(configKey: configKey, sns: sns, plugins: plugins, exclude: exclude, store: store),
  );
}

class _ActionSearchPanel extends ConsumerStatefulWidget {
  const _ActionSearchPanel({required this.configKey, required this.sns, required this.plugins, required this.exclude, required this.store});
  final String configKey;
  final List<ActionDescriptor> sns;
  final List<PluginAction> plugins;
  final Set<String> exclude;
  final bool store;

  @override
  ConsumerState<_ActionSearchPanel> createState() => _ActionSearchPanelState();
}

class _ActionSearchPanelState extends ConsumerState<_ActionSearchPanel> {
  final _search = TextEditingController();
  final _focus = FocusNode(debugLabel: 'actionBarPluginSearch');
  bool _filterOpen = false;

  /// 選んだカテゴリ。'' = すべて。
  String _category = '';

  /// ストアへ問い合わせる語(打つたびに問い合わせないよう、少し待ってから変える)。
  String _storeQuery = '';
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onQuery);
    _focus.addListener(() => setState(() {}));
  }

  void _onQuery() {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _storeQuery = _search.text.trim());
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final configKey = widget.configKey;
    final snsCategory = isEditorConfigKey(configKey)
        ? l.homeBarBuiltinEditor
        : isRasqConfigKey(configKey)
            ? l.homeBarRasqActions
            : configKey == astellBarConfigKey
                ? l.homeBarAstellButtons
                : l.homeBarSnsActions;
    final rows = <_Row>[
      for (final a in widget.sns)
        if (!widget.exclude.contains(a.id))
          _Row(id: a.id, title: a.label, subtitle: l.homeBarSearchSubtitle(snsCategory, a.genreTag), category: snsCategory, icon: PostRow.iconFor(a.icon, Icons.circle_outlined)),
      for (final p in widget.plugins)
        if (!widget.exclude.contains(p.id))
          _Row(
            id: p.id,
            title: p.decl.label,
            // 手動配置 (契約 v0.14 placement): 宣言だけでは置かれないので、ここで足す。
            subtitle: l.homeBarSearchSubtitle(p.plugin.manifest.name, isViewerToggleActionId(p.id) ? l.homeBarViewerTogglePlugin : isAstellPluginAction(p) ? l.homeBarAstellPlugin : l.homeBarPluginTags(p.decl.tags.join(' / '))) + (p.isManual ? l.homeBarManualPlacement : ''),
            category: l.homeBarCategoryInstalled,
            description: p.plugin.manifest.description.isEmpty ? null : p.plugin.manifest.description,
            icon: PostRow.iconFor(p.decl.icon, Icons.extension_outlined),
          ),
    ];
    // ストア (D-846): このバー向けの種類で、まだ入れていないもの。
    var storeLoading = false;
    String? storeError;
    if (widget.store) {
      final installed = {for (final p in ref.watch(installedPluginsProvider)) p.id};
      final types = storeTypesForConfigKey(configKey);
      final found = ref.watch(storeFilteredSearchProvider((q: _storeQuery, filters: '')));
      storeLoading = found.isLoading;
      storeError = found.hasError ? l.homeBarStoreUnavailable : null;
      for (final c in found.value ?? const <StorePluginCard>[]) {
        if (installed.contains(c.id) || bundledSnsPluginIds.contains(c.id) || !types.contains(c.pluginType)) continue;
        rows.add(_Row(
          id: '$actionSearchStorePrefix${c.id}',
          title: c.name,
          subtitle: l.homeBarSearchSubtitle(c.developerName.isEmpty ? l.homeBarDetailUnknownDeveloper : c.developerName, c.pluginType.label),
          category: l.homeBarCategoryStore,
          description: c.summary.isEmpty ? null : c.summary,
          detail: c.price > 0 ? l.homeBarStoreInstallPaid(c.rating.toStringAsFixed(1), c.price.toStringAsFixed(0)) : l.homeBarStoreInstall(c.rating.toStringAsFixed(1)),
          icon: Icons.storefront_outlined,
          iconUrl: c.iconUrl,
        ));
      }
    }
    final q = _search.text.trim().toLowerCase();
    final categories = ['', ...{for (final r in rows) r.category}];
    final category = categories.contains(_category) ? _category : '';
    final hits = [
      for (final r in rows)
        if ((category.isEmpty || r.category == category) &&
            // ストアの行はストアが語で絞った結果(説明の中で当たったもの)なので、ここでは絞らない。
            (q.isEmpty || r.id.startsWith(actionSearchStorePrefix) || r.title.toLowerCase().contains(q) || r.subtitle.toLowerCase().contains(q) || (r.description ?? '').toLowerCase().contains(q)))
          r,
    ];
    final bar = Padding(
      padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, 6, RasqSpacing.sm, 6),
      child: SearchPaletteBar(
        searchKey: actionBarPluginSearchKey,
        controller: _search,
        focusNode: _focus,
        expanded: _filterOpen || _focus.hasFocus,
        onToggle: () => setState(() => _filterOpen = !_filterOpen),
        fowId: actionBarPluginSearchFowId,
        idPrefix: 'actionbar.search',
        hintText: l.homeBarSearchHint,
        genres: categories,
        genre: category,
        onGenre: (g) {
          if (mounted) setState(() => _category = g);
        },
      ),
    );
    final manager = ref.read(overlayManagerProvider);
    final scheme = Theme.of(context).colorScheme;
    final emptyDetail = isEditorConfigKey(configKey)
        ? l.homeBarSearchEmptyEditorDetail
        : configKey == astellBarConfigKey
            ? l.homeBarSearchEmptyAstellDetail
            : configKey.startsWith('viewer:')
                ? l.homeBarSearchEmptyViewerDetail
                : l.homeBarSearchEmptyPostDetail;
    return SearchPaletteBody(
      bar: bar,
      header: storeLoading
          ? const LinearProgressIndicator(key: ValueKey('actionbar.store.loading'), minHeight: 2)
          : storeError != null
              ? Padding(padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: 4), child: Text(storeError, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)))
              : null,
      itemCount: hits.length,
      emptyTitle: rows.isEmpty ? (configKey == astellBarConfigKey ? l.homeBarSearchEmptyAstell : l.homeBarSearchEmpty) : l.homeBarSearchNoHits,
      emptyHint: rows.isEmpty && RasqDeveloperMode.of(context) ? emptyDetail : null,
      itemBuilder: (context, i) {
        final r = hits[i];
        final isStore = r.id.startsWith(actionSearchStorePrefix);
        final url = r.iconUrl;
        return RasqPluginTile(
          key: ValueKey(isStore ? 'actionbar.store.${r.id.substring(actionSearchStorePrefix.length)}' : 'actionbar.plugin.${r.id}'),
          icon: r.icon,
          leading: url == null ? null : Image.network(webHtmlElementStrategy: rasqWebImageStrategy, '$url', fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(r.icon ?? Icons.extension_outlined, size: 22)),
          title: r.title,
          subtitle: r.subtitle,
          description: r.description,
          detail: r.detail,
          chevron: false,
          onTap: () => manager.close(actionBarPluginSearchFowId, result: r.id),
        );
      },
    );
  }
}

void _toast(GlobalKey<ScaffoldMessengerState> messenger, String message) => messenger.currentState
  ?..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(message)));

/// 検索 FOW の戻りを、バーに置くボタンの id にする (D-846)。ボタンならそのまま。ストアのプラグインなら
/// [installStorePluginForBar] で入れて、そのプラグインがこのバーに出すボタン。キャンセル / 失敗は空。
Future<List<String>> resolveActionSearchPick(WidgetRef ref, String pick, {required String configKey}) async {
  if (!pick.startsWith(actionSearchStorePrefix)) return [pick];
  return installStorePluginForBar(ref, pick.substring(actionSearchStorePrefix.length), configKey: configKey);
}

/// ストアのプラグインを入れて (D-846)、このバー([configKey])に出すボタンの id を返す。
/// 入れる手順はストアのページと同じ([confirmAndInstallPlugin]: 購入 → 確認シート → 検証 → 登録)。確認シートを閉じたら何もしない。
Future<List<String>> installStorePluginForBar(WidgetRef ref, String storeId, {required String configKey}) async {
  // await のあとに ref の持ち主が消えていても読めるよう、先に取っておく。
  final container = ProviderScope.containerOf(ref.context, listen: false);
  final messenger = ref.read(rootMessengerKeyProvider);
  void toast(String m) => _toast(messenger, m);
  final StorePluginDetail? d;
  try {
    d = await container.read(storePluginProvider(storeId).future);
  } catch (_) {
    toast(appL10n.homeBarStoreUnavailable);
    return const [];
  }
  if (d == null) {
    toast(appL10n.homeBarStoreUnavailable);
    return const [];
  }
  final message = await confirmAndInstallPlugin(ref, d);
  if (message == null) return const []; // 確認シートを閉じた / 購入しなかった
  if (!container.read(installedPluginsProvider).any((p) => p.id == storeId)) {
    toast(message); // 入らなかった理由
    return const [];
  }
  final ids = [for (final p in container.read(pluginActionsForProvider(configKey))) if (storePluginIdOf(p) == storeId) p.id];
  toast(ids.isEmpty ? appL10n.homeBarStoreInstalledNoButton(d.name) : appL10n.homeBarStoreInstalledPlaced(d.name, ids.length));
  return ids;
}

/// アンインストール (D-848): そのプラグインのほかのボタンも消えることを見せて確かめ、ストアのページと同じ処理で端末から消す。
/// 戻りは消したか。ストアから入れたものでなければ何もしない(false)。
Future<bool> confirmUninstallActionPlugin(WidgetRef ref, PluginAction action, {String? ownerId}) async {
  final storeId = storePluginIdOf(action);
  if (storeId == null) return false;
  final manager = ref.read(overlayManagerProvider);
  final messenger = ref.read(rootMessengerKeyProvider);
  final notifier = ref.read(installedPluginsProvider.notifier);
  final record = ref.read(installedPluginsProvider).where((p) => p.id == storeId).firstOrNull;
  final name = record == null || record.name.isEmpty ? action.plugin.manifest.name : record.name;
  // 同じ配布物(root と子)が出しているボタン(このバーに無いものも)。
  final others = {
    for (final p in ref.read(pluginActionsProvider))
      if (storePluginIdOf(p) == storeId && p.id != action.id) p.decl.label,
  };
  final l = appL10n;
  final ok = await manager.showAlert(
    id: 'actionbar.uninstall',
    ownerId: ownerId,
    title: l.homeBarUninstallTitle(name),
    message: [l.homeBarUninstallMessage(name), if (others.isNotEmpty) l.homeBarUninstallOthers(others.join(l.storeListSeparator))].join('\n'),
    confirmText: l.homeBarUninstallConfirm,
    cancelText: l.homeCancel,
    destructive: true,
  );
  if (!ok) return false;
  await notifier.uninstall(storeId);
  _toast(messenger, l.homeBarUninstalled(name));
  return true;
}
