import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../home/material_icons.dart' show materialIconByName;
import '../plugins/slot_plugins.dart';
import '../settings/settings_dsl.dart';

/// アイコン長押しのボタンの構成 (D-975、ユーザー指定 2026-12-17「アイコン長押しのプラグインを制御できるように、ノード形式の
/// 編集画面、見た目はトレンドの『SNS タイムライン』、↓ でセクションを開け閉め」)。
///
/// - ノード = 1 つのボタン(プラグインの `user.action` のボタン 1 つ)。並び順・出す / 隠す・出す条件(SNS・自分 / ほかの人)を持つ。
/// - 保存は設定の領域 [userActionConfigArea] の [userActionConfigKey](JSON)。構成に無いボタン(あとから入れたプラグイン)は、
///   出すボタンの最後に付く。
const userActionConfigArea = 'userActions'; // 保存のキーは userActions.v1
const userActionConfigKey = 'nodes';

/// 出す相手の条件。
enum UserActionWho { any, self, others }

class UserActionNode {
  const UserActionNode({required this.plugin, required this.action, this.enabled = true, this.sns = const {}, this.who = UserActionWho.any});
  final String plugin;
  final String action;
  final bool enabled;

  /// 出す SNS(空 = すべて)。
  final Set<SnsKind> sns;
  final UserActionWho who;

  String get id => '$plugin/$action';

  UserActionNode copyWith({bool? enabled, Set<SnsKind>? sns, UserActionWho? who}) =>
      UserActionNode(plugin: plugin, action: action, enabled: enabled ?? this.enabled, sns: sns ?? this.sns, who: who ?? this.who);

  Map<String, Object?> toJson() => {
        'plugin': plugin,
        'action': action,
        if (!enabled) 'enabled': false,
        if (sns.isNotEmpty) 'sns': [for (final k in sns) k.name],
        if (who != UserActionWho.any) 'who': who.name,
      };

  static UserActionNode? fromJson(Object? j) {
    if (j is! Map) return null;
    final plugin = j['plugin'], action = j['action'];
    if (plugin is! String || action is! String) return null;
    return UserActionNode(
      plugin: plugin,
      action: action,
      enabled: j['enabled'] != false,
      sns: {for (final n in (j['sns'] as List? ?? const [])) ?SnsKind.values.asNameMap()['$n']},
      who: UserActionWho.values.asNameMap()['${j['who']}'] ?? UserActionWho.any,
    );
  }

  /// この相手に出すか。[mine] = 相手が自分のアカウントのどれか。
  bool matches(UserSummary user, {required bool mine}) {
    if (!enabled) return false;
    if (sns.isNotEmpty && !sns.contains(user.account.kind)) return false;
    return switch (who) { UserActionWho.any => true, UserActionWho.self => mine, UserActionWho.others => !mine };
  }
}

/// 保存した構成(読めなければ空)。
final userActionConfigProvider = Provider<List<UserActionNode>>((ref) {
  final raw = ref.watch(settingsAreaProvider(userActionConfigArea)).value?[userActionConfigKey];
  if (raw is! String) return const [];
  try {
    return [for (final j in (jsonDecode(raw) as List)) ?UserActionNode.fromJson(j)];
  } catch (_) {
    return const [];
  }
});

typedef UserPluginAction = ({SlotPlugin plugin, SlotActionDecl action});

/// アイコン長押しの FOW に出すプラグインのボタン (D-954): いまのアカウントで動く `user.action` のプラグインの宣言(入っている順)。
final userPluginActionsProvider = Provider<List<UserPluginAction>>((ref) => [
      for (final p in ref.watch(slotPluginsForProvider(SlotIds.userAction)))
        for (final a in p.manifest.actions)
          if (a.isUserAction) (plugin: p, action: a),
    ]);

/// 相手が自分のアカウントのどれかか(条件の「自分 / ほかの人」)。
bool isMyAccount(WidgetRef ref, UserSummary user) => ref.read(usableSessionsProvider).any((s) => s.account == user.account);

/// 入っているボタン [actions] を構成どおりに並べたノード(構成に無いものは最後に、出す)。構成にあっても入っていないものは落とす。
List<UserActionNode> userActionNodes(List<UserPluginAction> actions, List<UserActionNode> config) {
  final have = {for (final a in actions) '${a.plugin.id}/${a.action.id}'};
  final known = <String>{};
  return [
    for (final n in config)
      if (have.contains(n.id) && known.add(n.id)) n,
    for (final a in actions)
      if (known.add('${a.plugin.id}/${a.action.id}')) UserActionNode(plugin: a.plugin.id, action: a.action.id),
  ];
}

/// この相手に出すボタン(構成の順、条件に合うものだけ)。
List<UserPluginAction> arrangeUserActions(List<UserPluginAction> actions, List<UserActionNode> config, UserSummary user, {required bool mine}) {
  final byId = {for (final a in actions) '${a.plugin.id}/${a.action.id}': a};
  return [
    for (final n in userActionNodes(actions, config))
      if (n.matches(user, mine: mine)) ?byId[n.id],
  ];
}

Future<void> saveUserActionConfig(WidgetRef ref, List<UserActionNode> nodes) =>
    ref.read(settingsAreaProvider(userActionConfigArea).notifier).set(userActionConfigKey, jsonEncode([for (final n in nodes) n.toJson()]));

/// 編集の画面 (D-975)。
class UserActionConfigScreen extends ConsumerStatefulWidget {
  const UserActionConfigScreen({super.key});

  @override
  ConsumerState<UserActionConfigScreen> createState() => _UserActionConfigScreenState();
}

class _UserActionConfigScreenState extends ConsumerState<UserActionConfigScreen> {
  /// 閉じたセクション(↓ で開け閉め)。
  final _closed = <String>{};

  List<UserPluginAction> get _actions => ref.read(userPluginActionsProvider);

  List<UserActionNode> get _nodes => userActionNodes(_actions, ref.read(userActionConfigProvider));

  UserPluginAction? _of(UserActionNode n) => _actions.where((a) => '${a.plugin.id}/${a.action.id}' == n.id).firstOrNull;

  Future<void> _save(List<UserActionNode> nodes) => saveUserActionConfig(ref, nodes);

  Future<void> _set(UserActionNode n) => _save([for (final x in _nodes) x.id == n.id ? n : x]);

  /// [section] の中で [oldIndex] → [newIndex](ReorderableListView の数え方)。並びは全体で持つので、セクションの中の順だけ替える。
  // onReorderItem の newIndex は抜いたあとの位置。
  Future<void> _reorder(bool enabled, int oldIndex, int newIndex) async {
    final all = _nodes;
    final inSection = [for (final n in all) if (n.enabled == enabled) n];
    final moved = inSection.removeAt(oldIndex);
    inSection.insert(newIndex, moved);
    var i = 0;
    await _save([for (final n in all) n.enabled == enabled ? inSection[i++] : n]);
  }

  String _summary(BuildContext context, UserActionNode n) {
    final l = context.l10n;
    final parts = <String>[
      if (_of(n) case final a?) a.plugin.manifest.name,
      n.sns.isEmpty ? l.userActionConfigAllSns : [for (final k in n.sns) k.label].join(' / '),
      switch (n.who) { UserActionWho.any => l.userActionConfigWhoAny, UserActionWho.self => l.userActionConfigWhoSelf, UserActionWho.others => l.userActionConfigWhoOthers },
    ];
    return parts.join(' · ');
  }

  /// 条件の FOW (トレンドの SNS タイムラインのノードのパラメーターと同じく、タイルを押して開く)。
  Future<void> _editConditions(UserActionNode n) async {
    final label = _of(n)?.action.label ?? n.action;
    var cur = n;
    await ref.read(overlayManagerProvider).showFow<void>(
      id: 'fow.userActions.node',
      spec: FowSpec(title: label, cancelText: context.l10n.userActionConfigClose, initialHeightFactor: 0.45, dockAboveFooter: true, closeOnOutsideTap: true),
      builder: (ctx, handle) => StatefulBuilder(builder: (ctx, setS) {
        void update(UserActionNode next) {
          setS(() => cur = next);
          _set(next);
        }

        final l = ctx.l10n;
        return ListView(key: const ValueKey('userActions.node.fow'), padding: const EdgeInsets.all(RasqSpacing.page), children: [
          Text(l.userActionConfigSnsLabel, style: RasqTypography.caption),
          const SizedBox(height: RasqSpacing.xs),
          Wrap(spacing: RasqSpacing.xs, runSpacing: RasqSpacing.xs, children: [
            for (final k in SnsKind.values.where((k) => k != SnsKind.other))
              FilterChip(
                key: ValueKey('userActions.node.sns.${k.name}'),
                label: Text(k.label),
                selected: cur.sns.contains(k),
                onSelected: (on) => update(cur.copyWith(sns: on ? {...cur.sns, k} : ({...cur.sns}..remove(k)))),
              ),
          ]),
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(l.userActionConfigSnsHint, style: RasqTypography.caption.copyWith(color: Theme.of(ctx).colorScheme.onSurfaceVariant))),
          const SizedBox(height: RasqSpacing.md),
          Text(l.userActionConfigWhoLabel, style: RasqTypography.caption),
          const SizedBox(height: RasqSpacing.xs),
          SegmentedButton<UserActionWho>(
            key: const ValueKey('userActions.node.who'),
            segments: [
              ButtonSegment(value: UserActionWho.any, label: Text(l.userActionConfigWhoAny)),
              ButtonSegment(value: UserActionWho.self, label: Text(l.userActionConfigWhoSelf)),
              ButtonSegment(value: UserActionWho.others, label: Text(l.userActionConfigWhoOthers)),
            ],
            selected: {cur.who},
            onSelectionChanged: (s) => update(cur.copyWith(who: s.first)),
          ),
        ]);
      }),
    );
  }

  Widget _sectionHeader(BuildContext context, String id, String title, int count) {
    final closed = _closed.contains(id);
    return RasqSectionHeader(
      title: '$title ($count)',
      trailing: RasqIconButton(
        key: ValueKey('userActions.section.$id.toggle'),
        icon: closed ? Icons.expand_more : Icons.expand_less,
        size: 20,
        tooltip: closed ? context.l10n.userActionConfigSectionOpen : context.l10n.userActionConfigSectionClose,
        onPressed: () => setState(() => closed ? _closed.remove(id) : _closed.add(id)),
      ),
    );
  }

  Widget _section(BuildContext context, List<UserActionNode> nodes, {required bool enabled}) {
    final scheme = Theme.of(context).colorScheme;
    if (nodes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm),
        child: Text(enabled ? context.l10n.userActionConfigShownEmpty : context.l10n.userActionConfigHiddenEmpty, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
      );
    }
    return ReorderableListView(
      key: ValueKey('userActions.list.${enabled ? 'shown' : 'hidden'}'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      onReorderItem: (a, b) => _reorder(enabled, a, b),
      children: [
        for (var i = 0; i < nodes.length; i++)
          _NodeTile(
            key: ValueKey('userActions.node.${nodes[i].id}'),
            index: i,
            icon: materialIconByName(_of(nodes[i])?.action.icon) ?? Icons.extension_outlined,
            title: _of(nodes[i])?.action.label ?? nodes[i].action,
            subtitle: _summary(context, nodes[i]),
            enabled: nodes[i].enabled,
            onToggle: (on) => _set(nodes[i].copyWith(enabled: on)),
            onTap: () => _editConditions(nodes[i]),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(userActionConfigProvider);
    final actions = ref.watch(userPluginActionsProvider);
    final l = context.l10n;
    final nodes = _nodes;
    final shown = [for (final n in nodes) if (n.enabled) n];
    final hidden = [for (final n in nodes) if (!n.enabled) n];
    return Scaffold(
      appBar: RasqPageHeader(title: l.userActionConfigTitle),
      body: ListView(key: const ValueKey('userActions.config'), children: [
        RasqCaption(l.userActionConfigCaption, padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0)),
        if (actions.isEmpty)
          Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(l.userActionConfigNoPlugins, style: RasqTypography.bodySmall))
        else ...[
          _sectionHeader(context, 'shown', l.userActionConfigShownHeader, shown.length),
          if (!_closed.contains('shown')) _section(context, shown, enabled: true),
          _sectionHeader(context, 'hidden', l.userActionConfigHiddenHeader, hidden.length),
          if (!_closed.contains('hidden')) _section(context, hidden, enabled: false),
        ],
      ]),
    );
  }
}

/// 1 つのノード(トレンドの SNS タイムラインのノードのタイルと同じ形: 左にアイコン、名前と条件、右に切り替えとつまみ)。
class _NodeTile extends StatelessWidget {
  const _NodeTile({super.key, required this.index, required this.icon, required this.title, required this.subtitle, required this.enabled, required this.onToggle, required this.onTap});
  final int index;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: 4),
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.md, RasqSpacing.sm, RasqSpacing.xs, RasqSpacing.sm),
            child: Row(children: [
              Icon(icon, size: 22, color: enabled ? scheme.primary : scheme.onSurfaceVariant),
              const SizedBox(width: RasqSpacing.md),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: RasqTypography.body.copyWith(fontWeight: FontWeight.w600)),
                  Text(subtitle, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), maxLines: 2, overflow: TextOverflow.ellipsis),
                ]),
              ),
              Switch(value: enabled, onChanged: onToggle),
              ReorderableDragStartListener(index: index, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_indicator))),
            ]),
          ),
        ),
      ),
    );
  }
}
