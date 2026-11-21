import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart' show routerProvider;
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/web/ocr.dart';
import 'package:rasq_client/features/web/web_column.dart';
import 'package:rasq_client/features/web/web_login_store.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fake_slot_runtime.dart';
import 'support/fakes.dart';

class _FakeOcr implements OcrBackend {
  List<String>? langs;
  @override
  Future<OcrResult> read(Uint8List image, {List<String> langs = const []}) async {
    this.langs = langs;
    return OcrResult(engine: 'vision', blocks: [
      {'text': utf8.decode(image), 'confidence': 0.9, 'rect': {'x': 0, 'y': 0, 'width': 10, 'height': 10}},
    ]);
  }
}

class _Stores implements WebLoginStoreBackend {
  @override
  Future<bool> supported() async => true;
  @override
  Future<bool> prepare(WebLoginStore store) async => true;
  @override
  Future<void> remove(WebLoginStore store) async {}
}

/// 画像の文字を読む (D-640) / 画面の文字を毎回許して読む (D-641)。
void main() {
  WebColumnSession session({Future<String> Function()? read}) =>
      WebColumnSession(pluginId: 'p', pluginName: 'P', surface: 'web-1', hosts: {'x.com'}, initialUrl: Uri.parse('https://x.com/'), store: WebLoginStore.app, readText: read);

  test('読む帯: 許せば文字、断れば null、「このページでは聞かない」のあとは聞かずに null、宣言の外も null', () async {
    final s = session(read: () async => '画面の文字');
    final a = s.requestRead('P', '数えます');
    expect(s.pendingRead?.prompt, '数えます');
    await s.answerRead(allow: true);
    expect(await a, '画面の文字');
    expect(s.pendingRead, isNull);
    final b = s.requestRead('P', 'もう一度');
    await s.answerRead(allow: false);
    expect(await b, isNull);
    final c = s.requestRead('P', 'もう一度');
    await s.answerRead(allow: false, never: true);
    expect(await c, isNull);
    expect(await s.requestRead('P', '三度目'), isNull);
    expect(s.pendingRead, isNull, reason: '聞かない');
    final out = session(read: () async => 'x');
    out.pageFinished(Uri.parse('https://other.test/'));
    expect(await out.requestRead('P', '外'), isNull);
  });

  test('前の頼みが残っていたら、それは断ったことにする / 閉じたら null', () async {
    final s = session(read: () async => 't');
    final a = s.requestRead('P', '1');
    final b = s.requestRead('P', '2');
    expect(await a, isNull);
    s.requestClose();
    expect(await b, isNull);
  });

  test('マニフェスト: ocr は画像を受け取る面だけ、web.read は web.open と一緒', () {
    final m = SlotManifest.fromJson({'id': 't.o', 'name': 'O', 'version': '0.1.0', 'kind': 'action', 'slots': ['viewer.overlay'], 'permissions': ['fow.widget', 'ocr']});
    expect(m.appFns, contains(RasqHostFns.ocrRead));
    expect(SlotManifest.fromJson({'id': 't.o', 'name': 'O', 'version': '0.1.0', 'kind': 'action', 'slots': ['post.share'], 'permissions': ['ocr']}).appFns, isNot(contains(RasqHostFns.ocrRead)));
    final w = SlotManifest.fromJson({'id': 't.w', 'name': 'W', 'version': '0.1.0', 'kind': 'action', 'slots': ['fab.action'], 'permissions': ['web.open', 'web.read'], 'web': {'hosts': ['x.com']}});
    expect(w.appFns, contains(RasqHostFns.webRead));
  });

  testWidgets('ocr.read → 端末で読み ocr.result / web.read → 帯で断ると E01', (tester) async {
    final calls = <(String, Map<String, Object?>)>[];
    late FakeSlotRuntime rt;
    final ocr = _FakeOcr();
    final manifest = {
      'id': 't.read', 'name': 'よむ', 'version': '0.1.0', 'kind': 'action', 'slots': ['fab.action', 'page'],
      'permissions': ['fow.widget', 'web.open', 'web.read', 'ocr'], 'web': {'hosts': ['x.com']}, 'page': {'mode': 'solo'},
      'actions': [{'id': 'go', 'label': 'go', 'icon': 'search', 'slot': 'fab.action'}],
    };
    final fakes = <String, FakeSlotRuntime Function()>{
      'store:t.read': () => rt = FakeSlotRuntime(manifest: manifest, handler: (self, fn, args) {
            calls.add((fn, args));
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
        webLoginStoreBackendProvider.overrideWithValue(_Stores()),
        webColumnWebViewSupportedProvider.overrideWithValue(false),
        ocrBackendProvider.overrideWithValue(ocr),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    final p = (await c.read(slotPluginsProvider.notifier).register('store:t.read', bytes: Uint8List.fromList('r'.codeUnits)))!;

    rt.hostFn('ocr.read', {'requestId': 'read-1', 'bytesB64': base64Encode(utf8.encode('こんにちは')), 'mimeType': 'image/png', 'langs': ['ja']});
    await tester.pumpAndSettle();
    final result = calls.lastWhere((x) => x.$1 == 'ocr.result').$2;
    expect(result['requestId'], 'read-1');
    expect(((result['blocks'] as List).single as Map)['text'], 'こんにちは');
    expect(ocr.langs, ['ja']);

    await c.read(slotPluginsProvider.notifier).fabAction(p, actionId: 'go', scope: 'home');
    await tester.pumpAndSettle();
    rt.hostFn('web.read', {'requestId': 'read-2', 'surface': 'web-1', 'prompt': '文字を数えます'});
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('webColumn.readBar')), findsOneWidget);
    expect(find.textContaining('文字を数えます'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('webColumn.read.deny')));
    await tester.pumpAndSettle();
    final ev = calls.lastWhere((x) => x.$1 == 'web.event').$2;
    expect((ev['type'], ev['requestId'], (ev['error'] as Map)['code']), ('read', 'read-2', 'E01'));
    expect(find.byKey(const ValueKey('webColumn.readBar')), findsNothing);
    // 閉じて、閉じた知らせのタイマーまで済ませる。
    c.read(routerProvider).pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });
}
