import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/profile/rasq_account_page_screen.dart' show RasqAccountPageScreen;
import 'package:rasq_client/features/post/share_out.dart' show externalSharerProvider;
import 'package:rasq_client/features/web/web_column.dart';
import 'package:rasq_client/features/web/web_extension.dart';
import 'package:rasq_client/features/web/web_login_store.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// Web カラムのヘッダーの操作欄 (D-801) と、WebView から来る `rasq://` の扱い (D-800)。
class _FakeControls implements WebPageControls {
  final calls = <String>[];
  bool back = false;
  bool forward = false;
  @override
  Future<void> goBack() async => calls.add('back');
  @override
  Future<void> goForward() async => calls.add('forward');
  @override
  Future<void> reload() async => calls.add('reload');
  @override
  Future<void> load(Uri url) async => calls.add('load $url');
  @override
  Future<bool> canGoBack() async => back;
  @override
  Future<bool> canGoForward() async => forward;
}

void main() {
  test('アドレス欄: URL はそのまま(http は https に)、ほかは検索、空は開かない', () {
    expect('${webColumnAddressToUrl('example.com/a')}', 'https://example.com/a');
    expect('${webColumnAddressToUrl('http://example.com/')}', 'https://example.com/');
    expect(webColumnAddressToUrl('  ')?.toString(), isNull);
    final search = webColumnAddressToUrl('rasq について')!;
    expect((search.host, search.queryParameters['q']), ('duckduckgo.com', 'rasq について'));
    for (final odd in ['javascript:alert(1)', 'rasq://account/alice', 'file:///etc/passwd']) {
      expect(webColumnAddressToUrl(odd)!.host, 'duckduckgo.com', reason: '$odd は URL として開かず、検索の言葉にする');
    }
  });

  test('WebView から開いてよい rasq:// は RASQ アカウントと共有リンクだけ', () {
    expect(webViewAppLinkLocation(Uri.parse('rasq://account/alice')), Routes.rasqAccount('alice'));
    expect(webViewAppLinkLocation(Uri.parse('rasq://open#u/misskey/misskey.io/alice')), '${Routes.openLink}#u/misskey/misskey.io/alice');
    expect(webViewAppLinkLocation(Uri.parse('rasq://account/bad%20handle')), isNull, reason: '形の合わない値はホームへ寄せる = 開かない');
    for (final u in ['rasq://oauth?state=x&receipt=y', 'rasq://rai?text=hi', 'rasq://share#x', 'rasq://custom-invite/ABCD1234', 'https://astell.rasq.jp/@alice']) {
      expect(webViewAppLinkLocation(Uri.parse(u)), isNull, reason: u);
    }
  });

  testWidgets('操作欄: ← → は履歴があるときだけ、🔄・アドレス欄・共有の FOW', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final clipboard = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') clipboard.add((call.arguments as Map)['text'] as String);
      return null;
    });
    final shared = <String>[];
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        webColumnWebViewSupportedProvider.overrideWithValue(false),
        externalSharerProvider.overrideWithValue(({required String text, png, origin}) async => shared.add(text)),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    final events = <String>[];
    final controls = _FakeControls();
    final s = WebColumnSession(pluginId: 't.web', pluginName: 'ためし', surface: 'web-1', hosts: {'x.com'}, initialUrl: Uri.parse('https://x.com/intent/post'), store: WebLoginStore.app, onEvent: events.add)
      ..controlsForTest = controls;
    unawaited(c.read(routerProvider).push(Routes.webColumn, extra: s));
    await tester.pumpAndSettle();

    IconButton button(String key) => tester.widget<IconButton>(find.byKey(ValueKey('webColumn.toolbar.$key')));
    expect(find.text('x.com'), findsOneWidget, reason: '触っていない間はホスト');
    expect(button('back').onPressed, isNull, reason: '履歴が無ければ押せない');
    expect(button('forward').onPressed, isNull);

    // 読み終わり → 履歴を聞き直す。
    controls.back = true;
    s.pageFinished(Uri.parse('https://x.com/home'));
    await tester.pumpAndSettle();
    expect(button('back').onPressed, isNotNull);
    await tester.tap(find.byKey(const ValueKey('webColumn.toolbar.back')));
    await tester.tap(find.byKey(const ValueKey('webColumn.toolbar.reload')));
    await tester.pumpAndSettle();
    expect(controls.calls, ['back', 'reload']);

    // SPA の移動(URL だけ変わる)はアドレス欄に出るが、プラグインへの知らせは読み終わりのときだけ。
    controls.forward = true;
    s.urlChanged(Uri.parse('https://x.com/explore'));
    await tester.pumpAndSettle();
    expect(button('forward').onPressed, isNotNull);
    expect(events, ['loaded']);

    // アドレス欄: 押すと URL 全体、入れて Go → 検索 / URL を開く。
    await tester.tap(find.byKey(const ValueKey('webColumn.toolbar.address')));
    await tester.pumpAndSettle();
    expect(find.text('https://x.com/explore'), findsOneWidget);
    final address = tester.widget<TextField>(find.byKey(const ValueKey('webColumn.toolbar.address'))).controller!;
    expect(address.selection, const TextSelection(baseOffset: 0, extentOffset: 'https://x.com/explore'.length), reason: '押して入ったときは URL 全体を選ぶ(そのまま打てば置き換わる)');
    await tester.enterText(find.byKey(const ValueKey('webColumn.toolbar.address')), 'example.com');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(controls.calls.last, 'load https://example.com');
    expect(find.text('example.com'), findsOneWidget, reason: '閉じるとホストに戻る');

    // 宣言の外のページ: 帯が変わり、プラグインには left だけ(URL は渡さない)。
    s.pageFinished(Uri.parse('https://example.com/'));
    await tester.pumpAndSettle();
    expect(events, ['loaded', 'left']);

    // 共有: 投稿の共有と同じ FOW の作り(上段のボタン + その他 + フッターのリンク)。
    await tester.tap(find.byKey(const ValueKey('webColumn.toolbar.share')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('web.share.link')), findsOneWidget);
    expect(find.text('https://example.com/'), findsWidgets);
    expect(find.byKey(const ValueKey('web.share.dm')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('web.share.copyLink')));
    await tester.pumpAndSettle();
    expect(clipboard, ['https://example.com/']);
    await tester.tap(find.byKey(const ValueKey('web.share.external')));
    await tester.pumpAndSettle();
    expect(shared, ['https://example.com/']);
    expect(events, ['loaded', 'left'], reason: '共有はプラグインに知らせない');
    await tester.pump(const Duration(seconds: 5)); // スナックバー
    await tester.pumpAndSettle();
    c.read(routerProvider).pop(); // FOW を閉じる
    await tester.pumpAndSettle();
    if (find.byType(WebColumnScreen).evaluate().isNotEmpty) c.read(routerProvider).pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(events.last, 'closed');
  });

  testWidgets('ページの中の rasq:// は、アプリの確かめの画面で「開く」を押したときだけ', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));

    expect(await confirmWebPageAppLink(c, Uri.parse('rasq://oauth?state=x')), isFalse, reason: '開かない形は聞きもしない');
    expect(find.text('RASQ で開きますか?'), findsNothing);

    var answer = confirmWebPageAppLink(c, Uri.parse('rasq://account/alice'));
    await tester.pumpAndSettle();
    expect(find.text('RASQ で開きますか?'), findsOneWidget);
    await tester.tap(find.text('やめる'));
    await tester.pumpAndSettle();
    expect(await answer, isFalse);
    expect(find.byType(RasqAccountPageScreen), findsNothing);

    answer = confirmWebPageAppLink(c, Uri.parse('rasq://account/alice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('開く'));
    await tester.pumpAndSettle();
    expect(await answer, isTrue);
    expect(find.byType(RasqAccountPageScreen), findsOneWidget);
  });
}
