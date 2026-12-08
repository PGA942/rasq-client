import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../app/router.dart' show Routes;
import '../../shell/column_layout.dart';
import '../../shell/headers.dart';
import '../../shell/pane_swipe_back.dart';
import '../../shell/nav.dart';
import '../../shell/rasq_account_fow.dart' show openRasqAccountFow;
import '../../shell/rasq_shell.dart' show RasqNavFooter, RasqNavRail;
import '../../shell/third_column.dart' show PaneScope;
import '../rai/rai_overlay.dart' show showRai;
import '../rai/rai_providers.dart';
import '../rai/rai_reference.dart' show RaiHit, RaiOperation;
import '../rai/rai_reference_providers.dart';
import 'settings_dsl.dart' show settingsAccountOverrideProvider, settingsRowVisible;
import 'settings_search.dart';
import 'settings_section_screen.dart';
import 'settings_sections.dart';
import '../../l10n/l10n.dart';
import '../../app/feature_flags.dart';

/// 設定(ホーム) — 全ての設定 (ワイヤーフレーム P7). 第一階層は `settings/:section`.
///
/// 上の検索欄 (D-385): トレンドの検索と同じ角丸の欄([RasqExpandableSearchBox])。入れると一覧の代わりに当たった設定
/// ([searchSettings]、ページの中の項目まで)と、RAi の操作リファレンスの当たり(押すと RAi が手順を案内)を出す。
/// 欄を押すと下に伸び、節のチップで絞れる。
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.activeLocation});

  final String? activeLocation;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

/// 検索の欄の key。
const settingsSearchKey = ValueKey('settings.search');

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _query = TextEditingController();
  final _focus = FocusNode();
  bool _toggled = false;
  final Set<String> _sections = {};

  List<RaiHit<RaiOperation>> _ops = const [];

  void _openRoute(String route) {
    if (widget.activeLocation != route) context.push(route);
  }

  Timer? _opsTimer;
  int _opsSeq = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
    _query.addListener(_onQuery);
  }

  void _changed() => setState(() {});

  void _onQuery() {
    setState(() {});
    // 操作リファレンスは埋め込みを使うので、打ち終わるのを少し待つ。
    if (rasqUltraLowResource) return;
    _opsTimer?.cancel();
    final q = _query.text.trim();
    if (q.isEmpty) {
      _ops = const [];
      return;
    }
    _opsTimer = Timer(const Duration(milliseconds: 250), () async {
      final seq = ++_opsSeq;
      try {
        final index = await ref.read(raiReferenceProvider.future);
        final hits = await index.searchOperations(q, k: 3, threshold: 0.5);
        if (mounted && seq == _opsSeq) setState(() => _ops = hits);
      } catch (_) {
        // 引けなければ設定だけ。
      }
    });
  }

  @override
  void dispose() {
    _opsTimer?.cancel();
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _searching => _query.text.trim().isNotEmpty || _sections.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final account = ref.watch(rasqAccountProvider);
    return Scaffold(
      appBar: RasqPageHeader(title: l.settingsHomeTitle, actions: [
        Tooltip(
          message: l.shellAccountFowTitle,
          child: InkWell(
            key: const ValueKey('settings.accountPicker'),
            borderRadius: BorderRadius.circular(20),
            onTap: () => openRasqAccountFow(ref),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                RasqAvatar(imageUrl: account.avatarUrl, size: 26, fallbackLabel: account.displayName),
                const Icon(Icons.expand_more, size: 18),
              ]),
            ),
          ),
        ),
      ]),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, RasqSpacing.sm, RasqSpacing.sm, RasqSpacing.xs),
            child: RasqExpandableSearchBox(
              key: settingsSearchKey,
              expanded: _toggled || _focus.hasFocus || _sections.isNotEmpty,
              controller: _query,
              focusNode: _focus,
              hintText: l.settingsHomeSearchHint,
              onDropdownTap: () => setState(() => _toggled = !_toggled),
              onReset: _sections.isEmpty ? null : () => setState(_sections.clear),
              genreChips: [
                for (final MapEntry(key: id, value: section) in settingsSectionsOf(l, flags: ref.watch(featureFlagsProvider)).entries)
                  RasqFilterChipItem(label: section.title, selected: _sections.contains(id), onTap: () => setState(() => _sections.contains(id) ? _sections.remove(id) : _sections.add(id))),
              ],
              barTrailing: _query.text.isEmpty ? null : RasqIconButton(key: const ValueKey('settings.search.clear'), icon: Icons.close, size: 18, tooltip: l.settingsHomeSearchClear, onPressed: _query.clear),
            ),
          ),
          Expanded(child: _searching ? _results(context) : _list(context)),
        ],
      ),
    );
  }

  Widget _results(BuildContext context) {
    final l = context.l10n;
    final index = ref.watch(settingsSearchIndexProvider);
    final q = _query.text;
    return index.when(
      loading: () => const RasqLoading(),
      error: (e, _) => RasqEmptyView(title: l.settingsHomeSearchError, hint: '$e'),
      data: (entries) {
        // SNS プラグインが持たない設定ページへの当たりは出さない (D-482)。
        final hits = [
          for (final h in searchSettings(entries, q, sections: _sections))
            if (settingsRowVisible(ref, h.entry.row?.route)) h,
        ];
        if (hits.isEmpty && _ops.isEmpty) return RasqEmptyView(title: l.settingsHomeSearchEmpty, hint: l.settingsHomeSearchEmptyHint(q));
        return ListView(
          key: const ValueKey('settings.search.results'),
          children: [
            for (final h in hits)
              RasqListTile(
                key: ValueKey('settings.search.hit.${h.entry.path.join('/')}/${h.entry.title}'),
                title: h.entry.title,
                subtitle: h.entry.path.isEmpty ? null : h.entry.path.join(' › '),
                onTap: () {
                  final row = h.entry.row;
                  if (row == null) {
                    _openRoute(h.entry.route);
                  } else {
                    openSettingsRow(context, ref, row);
                  }
                },
              ),
            if (!rasqUltraLowResource && _ops.isNotEmpty) ...[
              RasqSectionHeader(title: l.settingsHomeSearchOperations),
              for (final o in _ops)
                RasqListTile(
                  key: ValueKey('settings.search.op.${o.item.id}'),
                  title: o.item.title,
                  leading: const Icon(Icons.assistant_navigation, size: 20),
                  onTap: () {
                    _focus.unfocus();
                    showRai(ref, mode: RaiMode.instruction);
                    unawaited(ref.read(raiProvider.notifier).guide(o.item.id));
                  },
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _list(BuildContext context) {
    final l = context.l10n;
    final me = ref.watch(currentUserProvider);
    final manager = ref.watch(overlayManagerProvider);
    final registry = ref.watch(pluginRegistryProvider);
    final sessions = ref.watch(usableSessionsProvider);
    return ListView(
      children: [
        RasqListTile(title: l.settingsSectionsPluginsTitle, onTap: () => _openRoute('/settings/section/plugins')),
        for (final p in registry.plugins.where((p) => sessions.any((s) => s.pluginId == p.manifest.id)))
          RasqListTile(
            key: ValueKey('settings.plugin.${p.manifest.id}'),
            title: p.manifest.name,
            // RASQ Official → brand mark; other store-verified plugins → verified glyph.
            trailing: p.manifest.official
                ? const RasqBrandIcon(size: 18, semanticsLabel: 'RASQ Official')
                : (p.manifest.verified ? const Icon(Icons.verified, color: Color(0xFF1E88E5), size: 18) : null),
            onTap: () async {
              final current = ref.read(currentAccountSessionProvider);
              final matching = ref.read(usableSessionsProvider).where((s) => s.pluginId == p.manifest.id);
              final target = matching.where((s) => s.account == current?.account).firstOrNull ?? matching.firstOrNull;
              if (target == null) return;
              final owner = ref.read(currentRasqAccountProvider)?.id;
              ref.read(settingsAccountOverrideProvider.notifier).set(null);
              if (current?.account != target.account) {
                await ref.read(sessionsProvider.notifier).setCurrent(target.account);
              }
              if (mounted && ref.read(currentRasqAccountProvider)?.id == owner) {
                _openRoute('/settings/section/sns');
              }
            },
          ),
        RasqListTile(title: l.settingsSectionsAppearanceTitle, onTap: () => _openRoute('/settings/section/appearance')),
        RasqListTile(title: l.settingsSectionsAstellTitle, onTap: () => _openRoute('/settings/section/astell')),
        RasqListTile(title: l.settingsSectionsRelationalTitle, onTap: () => _openRoute('/settings/section/relational')),
        RasqListTile(title: l.settingsSectionsTrendTitle, onTap: () => _openRoute('/settings/section/trend')),
        if (!rasqUltraLowResource) RasqListTile(title: l.settingsSectionsRaiTitle, onTap: () => _openRoute('/settings/section/rai')),
        RasqListTile(title: l.settingsSectionsNotificationsTitle, onTap: () => _openRoute('/settings/section/notifications')),
        RasqListTile(title: l.settingsSectionsAboutTitle, onTap: () => _openRoute('/settings/section/about')),
        RasqListTile(title: l.settingsSectionsSnsMuteBlockTitle, onTap: () => context.pushMuteBlock()),
        // その他の設定 (D-131)。
        RasqSectionHeader(title: l.settingsHomeOtherHeader),
        RasqListTile(title: l.settingsHomeComposer, onTap: () => _openRoute('/settings/composer')),
        RasqListTile(
          title: l.settingsHomeAccountImportant,
          subtitle: l.settingsHomeAccountImportantSubtitle,
          detail: l.settingsHomeAccountImportantDetail,
          trailing: const Icon(Icons.north_east, size: 18),
          chevron: false,
          onTap: () => launchUrl(Uri.https(me.account.instance, '/settings'), mode: LaunchMode.externalApplication),
        ),
        RasqDestructiveListTile(
          title: l.settingsHomeLogout(me.handle),
          onTap: () async {
            final ok = await manager.showAlert(id: 'settings.logout', title: l.settingsHomeLogoutConfirmTitle, message: l.settingsHomeLogoutConfirmMessage, confirmText: l.settingsHomeLogoutConfirm, cancelText: l.settingsHomeCancel, destructive: true);
            final account = ref.read(currentAccountProvider);
            if (ok && account != null) await ref.read(sessionsProvider.notifier).remove(account);
          },
        ),
      ],
    );
  }
}

/// 設定の URL と戻り履歴は通常の Navigator に任せる。横幅が足りるときだけ
/// 同じ Navigator の左に設定一覧を置くので、一覧の検索とスクロールが保たれる。
class SettingsNavigationShell extends ConsumerWidget {
  const SettingsNavigationShell({
    super.key,
    required this.location,
    required this.tabIndex,
    required this.onTabSelected,
    required this.child,
  });

  final Uri location;
  final int tabIndex;
  final ValueChanged<int> onTabSelected;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(settingsNavigationVisibleProvider)) return child;
    final manager = ref.watch(overlayManagerProvider);

    final hasDetail = location.path != Routes.settings;
    final router = GoRouter.of(context);
    bool canBack() => router.canPop();
    void goBack() {
      if (canBack()) router.pop();
    }

    return ScrollConfiguration(
      behavior: const RasqPaneScrollBehavior(),
      child: LayoutBuilder(builder: (context, constraints) {
        final wide = usesTabletShell(constraints.maxWidth);
        final navigation = _SettingsPaneLayout(wide: wide, child: child);
        if (!wide) {
          return Scaffold(
            body: FowStickPadding(manager: manager, child: navigation),
            bottomNavigationBar: RasqNavFooter(selectedIndex: tabIndex, onSelected: onTabSelected),
          );
        }
        final split = splitColumns(constraints.maxWidth - rasqNavRailWidth, ref.watch(columnLayoutProvider));
        return Scaffold(
          body: Row(key: const ValueKey('settings.columns'), children: [
            RasqNavRail(selectedIndex: tabIndex, onSelected: onTabSelected),
            PagePaneWidth(
              key: const ValueKey('settings.listPane'),
              width: split.small,
              child: FowStickPadding(
                manager: manager,
                child: PaneSwipeBack(
                  canBack: () => !hasDetail && canBack(),
                  onBack: goBack,
                  child: SettingsScreen(activeLocation: location.toString()),
                ),
              ),
            ),
            Expanded(
              child: Container(
                key: const ValueKey('settings.detail'),
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
                ),
                child: ClipRect(
                  child: PaneScope(
                    entry: null,
                    child: FowStickPadding(
                      manager: manager,
                      column: 1,
                      child: PaneSwipeBack(
                        canBack: () => hasDetail && canBack(),
                        onBack: goBack,
                        child: navigation,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        );
      }),
    );
  }
}

/// 設定ホームのルート。右カラムが空のときの初期表示と、狭い画面での一覧。
class SettingsLandingScreen extends StatelessWidget {
  const SettingsLandingScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      (_SettingsPaneLayout.maybeOf(context)?.wide ?? false)
          ? const SettingsSectionScreen(sectionId: 'about', showBack: false)
          : const SettingsScreen();
}

class _SettingsPaneLayout extends InheritedWidget {
  const _SettingsPaneLayout({required this.wide, required super.child});

  final bool wide;

  static _SettingsPaneLayout? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SettingsPaneLayout>();

  @override
  bool updateShouldNotify(_SettingsPaneLayout oldWidget) => wide != oldWidget.wide;
}
