import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart' show routerProvider;
import 'package:rasq_client/features/home/create_fow.dart';
import 'package:rasq_client/features/plugins/sideload_trust.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart' show settingsAreaProvider;
import 'package:rasq_client/features/store/plugin_scope.dart';
import 'package:rasq_client/features/store/store_models.dart';
import 'package:rasq_client/features/store/store_widgets.dart' show safetyPermissionLine;
import 'package:rasq_client/features/web/web_column.dart';
import 'package:rasq_client/features/web/web_login_store.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fake_slot_runtime.dart';
import 'support/fakes.dart';

class _FakeStores implements WebLoginStoreBackend {
  final prepared = <String>[];
  final removed = <String>[];
  @override
  Future<bool> supported() async => true;
  @override
  Future<bool> prepare(WebLoginStore store) async {
    prepared.add(store.id);
    return true;
  }

  @override
  Future<void> remove(WebLoginStore store) async => removed.add(store.id);
}

/// ＋ の FAB のプラグインのボタン (D-633) → Web カラム (D-634) → ログインの置き場 (D-635)、安全性のブロックの Web の行 (D-636)。
void main() {
  const pluginId = 't.xpost';
  final manifest = <String, Object?>{
    'id': pluginId, 'name': 'X に投稿', 'version': '0.1.0', 'kind': 'action',
    'slots': ['fab.action'], 'permissions': ['fow.widget', 'web.open'], 'web': {'hosts': ['x.com']},
    'actions': [
      {'id': 'xPost', 'label': 'X に投稿', 'icon': 'edit_note', 'slot': 'fab.action', 'placement': 'manual', 'scopes': ['home', 'trend']},
    ],
  };

  test('マニフェスト: web.hosts と FAB のボタン、Web の口は権限 + ドメイン + スロットのときだけ、制限モードでは閉', () {
    final m = SlotManifest.fromJson(manifest);
    expect(m.webHosts, {'x.com'});
    final a = m.actions.single;
    expect((a.isFabAction, a.isManual, a.fabAllowedIn('home'), a.fabAllowedIn('astell')), (true, true, true, false));
    expect(m.appFns, containsAll([RasqHostFns.webOpen, RasqHostFns.webNavigate, RasqHostFns.webClose, RasqHostFns.composerOpen]));
    expect(SlotManifest.fromJson({...manifest, 'web': null}).appFns, isNot(contains(RasqHostFns.webOpen)), reason: 'ドメインの宣言が無い');
    expect(SlotManifest.fromJson({...manifest, 'permissions': ['fow.widget']}).appFns, isNot(contains(RasqHostFns.webOpen)));
    expect(SlotManifest.fromJson({...manifest, 'web': {'hosts': ['*']}}).webHosts, isEmpty, reason: '* は Web カラムでは効かない');
    expect(SideloadCapabilities.restricted.appFns(m.appFns), isNot(contains(RasqHostFns.webOpen)));
    expect(SideloadCapabilities.restricted.webHosts(m.webHosts), isEmpty);
    expect(SideloadCapabilities.restricted.appFns({RasqHostFns.ocrRead}), {RasqHostFns.ocrRead}, reason: 'OCR は端末の中だけなので制限モードでも');
  });

  test('広がる更新: Web のドメインが増えたら確かめ直す / 権限の強さの説明', () {
    final before = PluginScope.of([manifest]);
    final after = PluginScope.of([
      {...manifest, 'web': {'hosts': ['x.com', 'evil.test']}},
    ]);
    expect(after.wideningOver(before).single, contains('evil.test'));
    expect(PluginScope.of([manifest]).wideningOver(before), isEmpty);
    expect(PluginScope.fromJson(after.toJson()).sameAs(after), isTrue);
    expect(PermissionKind.of('web.open'), PermissionKind.web);
    expect(PermissionKind.of('ocr'), PermissionKind.gpuMl);
    expect(webPermissionStrength('web.read')!.strong, isTrue);
    expect(webPermissionStrength('web.open')!.strong, isFalse);
    expect(webPermissionStrength('network'), isNull);
    expect(safetyPermissionLine(const PermissionEntry('web.open', 'X の投稿フォーム')), contains('X の投稿フォーム'));
  });

  testWidgets('＋ の並べ替えの列にプラグインのボタン → 押すと fab.action → Web カラム → 閉じたら web.event', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final calls = <(String, Map<String, Object?>)>[];
    late FakeSlotRuntime rt;
    final fakes = <String, FakeSlotRuntime Function()>{
      'store:$pluginId': () => rt = FakeSlotRuntime(manifest: manifest, handler: (self, fn, args) {
            calls.add((fn, args));
            if (fn == 'fab.action') {
              // 本物ではランタイムの環境が surface を決めて足す(packages/plugin_runtime の host_environment)。
              self.hostFn('web.open', {'token': args['token'], 'url': 'https://x.com/intent/post?text=%23RASQ', 'surface': 'web-1'});
              return {};
            }
            return {};
          }),
    };
    final stores = _FakeStores();
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        slotRuntimeLoaderProvider.overrideWithValue(fakeSlotLoader(fakes)),
        webLoginStoreBackendProvider.overrideWithValue(stores),
        webColumnWebViewSupportedProvider.overrideWithValue(false),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    final p = await c.read(slotPluginsProvider.notifier).register('store:$pluginId', bytes: Uint8List.fromList('x'.codeUnits));
    expect(p, isNotNull, reason: c.read(slotPluginsNoticeProvider));
    final id = fabPluginActionId(pluginId, 'xPost');
    expect(c.read(slotPluginsProvider.notifier).fabActions('home').single.action.id, 'xPost');
    expect(c.read(slotPluginsProvider.notifier).fabActions('astell'), isEmpty, reason: 'scopes の外');

    // 並べ替えの列に出る(入れただけでは扇に出ない = 置くのは利用者だけ)。
    final fab = find.byKey(const ValueKey('fab.home.gesture'));
    await tester.longPress(fab);
    await tester.pumpAndSettle();
    expect(find.text('X に投稿'), findsNothing, reason: '置くまで扇に出ない');
    await tester.tap(find.byKey(const ValueKey('fab.home.settings')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(ValueKey('fab.editor.palette.$id')), 200, scrollable: find.descendant(of: find.byKey(const ValueKey('fab.editor.palette')), matching: find.byType(Scrollable)));
    expect(find.byKey(ValueKey('fab.editor.palette.$id')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fab.editor.close')));
    await tester.pumpAndSettle();

    // 置いたら扇に出て、押すと fab.action → Web カラム。
    await c.read(settingsAreaProvider(fabSettingsArea).notifier).set('homeSlots', [id]);
    await tester.pumpAndSettle();
    await tester.longPress(fab);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('fab.home.action.0')));
    await tester.pumpAndSettle();
    final fabCall = calls.firstWhere((x) => x.$1 == 'fab.action');
    expect((fabCall.$2['actionId'], fabCall.$2['scope']), ('xPost', 'home'));
    expect(find.byType(WebColumnScreen), findsOneWidget);
    expect(find.text('x.com'), findsOneWidget, reason: 'ヘッダーは今のドメイン');
    final session = c.read(slotPluginsProvider.notifier).webSessionOf(pluginId)!;
    expect(session.store.scope, WebLoginScope.account, reason: '既定は RASQ アカウントごと(この試験は RASQ アカウント無し = SNS のアカウント)');
    final issued = issuedWebLoginStores(c.read(settingsAreaProvider(webLoginSettingsArea)).value ?? const {});
    expect(issued.single.store.id, session.store.id);

    // 宣言の外の URL は開かない / 知らない surface の navigate は無視。
    rt.hostFn('web.navigate', {'surface': 'other', 'url': 'https://x.com/'});
    session.pageFinished(Uri.parse('https://x.com/intent/post'));
    await tester.pumpAndSettle();
    expect(calls.where((x) => x.$1 == 'web.event').map((x) => x.$2['type']), ['loaded']);
    expect(find.byKey(const ValueKey('webColumn.band')), findsOneWidget);

    // 利用者が閉じた → closed。
    c.read(routerProvider).pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(calls.where((x) => x.$1 == 'web.event').map((x) => x.$2['type']), ['loaded', 'closed']);
    expect(find.byType(WebColumnScreen), findsNothing);

    // プラグインを消すと、そのプラグインだけの置き場も消える(この試験はアカウントの置き場なので残る)。
    await c.read(slotPluginsProvider.notifier).unregister(pluginId);
    await tester.pumpAndSettle();
    expect(stores.removed, isEmpty);
  });

  testWidgets('セーフモードではプラグインごとの置き場、web.close で閉じても知らせない', (tester) async {
    final stores = _FakeStores();
    late FakeSlotRuntime rt;
    final events = <String>[];
    final fakes = <String, FakeSlotRuntime Function()>{
      'store:$pluginId': () => rt = FakeSlotRuntime(manifest: manifest, handler: (self, fn, args) {
            if (fn == 'web.event') events.add('${args['type']}');
            if (fn == 'fab.action') self.hostFn('web.open', {'token': args['token'], 'url': 'https://x.com/', 'surface': 'web-1'});
            return {};
          }),
    };
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
        })),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        slotRuntimeLoaderProvider.overrideWithValue(fakeSlotLoader(fakes)),
        webLoginStoreBackendProvider.overrideWithValue(stores),
        webColumnWebViewSupportedProvider.overrideWithValue(false),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    await c.read(settingsAreaProvider(webLoginSettingsArea).notifier).set('safeMode', true);
    final p = (await c.read(slotPluginsProvider.notifier).register('store:$pluginId', bytes: Uint8List.fromList('x'.codeUnits)))!;
    await c.read(slotPluginsProvider.notifier).fabAction(p, actionId: 'xPost', scope: 'home');
    await tester.pumpAndSettle();
    final s = c.read(slotPluginsProvider.notifier).webSessionOf(pluginId)!;
    expect(s.store.scope, WebLoginScope.plugin);
    rt.hostFn('web.close', {'surface': 'web-1'});
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(WebColumnScreen), findsNothing);
    expect(events, isEmpty, reason: 'プラグインが自分で閉じた');
    // プラグインを消すと、プラグインごとの置き場も消える。
    await c.read(slotPluginsProvider.notifier).unregister(pluginId);
    await tester.pumpAndSettle();
    expect(stores.removed, [s.store.id]);
  });
}
