import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/profile/account_preview_fow.dart';
import 'package:rasq_client/features/profile/user_action_config.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show settingsAreaProvider;
import 'package:rasq_client/features/users/user_providers.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import 'support/fake_slot_runtime.dart';

// アイコン長押しのボタンの並びと条件の編集 (D-975)。
void main() {
  const bob = AccountId(kind: SnsKind.mastodon, instance: 'masto.example', handle: 'bob');
  const user = UserSummary(id: 'bob', account: bob, displayName: 'ボブ');
  const misskeyUser = UserSummary(id: 'm', account: AccountId(kind: SnsKind.misskey, instance: 'mk.example', handle: 'm'), displayName: 'M');

  SlotPlugin plugin(String id, List<String> actions) {
    final manifest = <String, Object?>{
      'id': id, 'name': id, 'version': '0.1.0', 'kind': 'action',
      'slots': ['user.action'], 'permissions': ['fow.widget'],
      'actions': [for (final a in actions) {'id': a, 'label': '$id:$a', 'icon': 'edit_note', 'slot': 'user.action'}],
    };
    return SlotPlugin(manifest: SlotManifest.fromJson(manifest), source: 'store:$id@0.1.0', runtime: FakeSlotRuntime(manifest: manifest, handler: (_, _, _) => {}));
  }

  final plugins = [plugin('p.a', ['x', 'y']), plugin('p.b', ['z'])];
  List<UserPluginAction> actionsOf(List<SlotPlugin> ps) => [
        for (final p in ps)
          for (final a in p.manifest.actions) (plugin: p, action: a),
      ];

  test('構成の順に並べ、隠したもの・条件に合わないものは出さない。構成に無いボタンは最後に出す', () {
    final actions = actionsOf(plugins);
    final config = [
      const UserActionNode(plugin: 'p.b', action: 'z'),
      const UserActionNode(plugin: 'p.a', action: 'x', enabled: false),
      const UserActionNode(plugin: 'gone', action: 'q'),
    ];
    List<String> ids(UserSummary u, {bool mine = false}) => [for (final a in arrangeUserActions(actions, config, u, mine: mine)) '${a.plugin.id}/${a.action.id}'];
    expect(ids(user), ['p.b/z', 'p.a/y']);
    expect(userActionNodes(actions, config).map((n) => n.id), ['p.b/z', 'p.a/x', 'p.a/y'], reason: '入っていないものは落とす');

    final cond = [
      const UserActionNode(plugin: 'p.a', action: 'x', sns: {SnsKind.misskey}),
      const UserActionNode(plugin: 'p.a', action: 'y', who: UserActionWho.self),
      const UserActionNode(plugin: 'p.b', action: 'z', who: UserActionWho.others),
    ];
    List<String> ids2(UserSummary u, {required bool mine}) => [for (final a in arrangeUserActions(actions, cond, u, mine: mine)) '${a.plugin.id}/${a.action.id}'];
    expect(ids2(user, mine: false), ['p.b/z']);
    expect(ids2(user, mine: true), ['p.a/y']);
    expect(ids2(misskeyUser, mine: false), ['p.a/x', 'p.b/z']);

    final round = UserActionNode.fromJson(jsonDecode(jsonEncode(cond[0].copyWith(enabled: false).toJson())));
    expect(round!.enabled, isFalse);
    expect(round.sns, {SnsKind.misskey});
  });

  Widget app(Widget child, MemorySessionStorage storage, OverlayManager manager) => ProviderScope(
        overrides: [
          overlayManagerProvider.overrideWithValue(manager),
          sessionStorageProvider.overrideWithValue(storage),
          activeSlotPluginsProvider.overrideWithValue(plugins),
          userProfileProvider.overrideWith((ref, k) async => const UserProfile(summary: user)),
          rasqAccountPageApiProvider.overrideWithValue(null),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OverlayHost(manager: manager, child: Scaffold(body: child)),
        ),
      );

  testWidgets('編集の画面: 切り替えで「隠す」の欄へ、↓ で欄を畳む、ノードを押すと条件の FOW。長押しの FOW にも効く', (tester) async {
    final storage = MemorySessionStorage();
    final manager = OverlayManager();
    await tester.pumpWidget(app(const UserActionConfigScreen(), storage, manager));
    await tester.pumpAndSettle();
    final shown = find.byKey(const ValueKey('userActions.list.shown'));
    final hidden = find.byKey(const ValueKey('userActions.list.hidden'));
    Finder node(String id) => find.byKey(ValueKey('userActions.node.$id'));
    expect(find.descendant(of: shown, matching: node('p.a/x')), findsOneWidget);
    expect(find.descendant(of: shown, matching: node('p.b/z')), findsOneWidget);

    // 隠す。
    await tester.tap(find.descendant(of: node('p.a/x'), matching: find.byType(Switch)));
    await tester.pumpAndSettle();
    expect(find.descendant(of: hidden, matching: node('p.a/x')), findsOneWidget);
    expect(find.descendant(of: shown, matching: node('p.a/x')), findsNothing);

    // ↓ で「隠す」の欄を畳む。
    await tester.tap(find.byKey(const ValueKey('userActions.section.hidden.toggle')));
    await tester.pumpAndSettle();
    expect(node('p.a/x'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('userActions.section.hidden.toggle')));
    await tester.pumpAndSettle();
    expect(node('p.a/x'), findsOneWidget);

    // 条件: Misskey だけ。
    await tester.tap(find.descendant(of: node('p.b/z'), matching: find.text('p.b:z')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('userActions.node.sns.misskey')));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(UserActionConfigScreen)));
    final cfg = c.read(userActionConfigProvider);
    expect(cfg.firstWhere((n) => n.id == 'p.a/x').enabled, isFalse);
    expect(cfg.firstWhere((n) => n.id == 'p.b/z').sns, {SnsKind.misskey});
    manager.closeAll();
    await tester.pumpAndSettle();

    // 保存した構成が長押しの FOW に効く(Mastodon の相手には p.a/y だけ)。
    expect(c.read(settingsAreaProvider(userActionConfigArea)).value?[userActionConfigKey], isA<String>());
    await tester.pumpWidget(app(const AccountPreviewBody(user: user), storage, manager));
    await tester.pumpAndSettle();
    final chips = find.descendant(of: find.byKey(const ValueKey('accountPreview.plugins')), matching: find.byType(ActionChip));
    expect(tester.widgetList<ActionChip>(chips).map((w) => (w.key as ValueKey).value), ['accountPreview.plugin.p.a.y']);
    // 設定のボタンは最上部 (D-977)。
    expect(find.byKey(const ValueKey('accountPreview.settings')), findsOneWidget);
  });
}
