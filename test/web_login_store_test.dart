import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/web/web_column.dart';
import 'package:rasq_client/features/web/web_login_store.dart';

/// Web カラムのログインの置き場 (D-635) と Web カラムの知らせ (D-634)。
void main() {
  WebLoginStore r({WebLoginScope scope = WebLoginScope.account, bool safe = false, bool sup = false, bool strong = false}) =>
      resolveWebLoginStore(pluginId: 'p', accountKey: 'rasq:a', scope: scope, safeMode: safe, supervised: sup, strong: strong);

  test('セーフモード・見守り・強い権限はプラグインごと、ほかは設定どおり', () {
    expect(r().id, 'acct:rasq:a');
    expect(r(scope: WebLoginScope.app).isApp, isTrue);
    for (final s in [r(safe: true), r(sup: true), r(strong: true, scope: WebLoginScope.app)]) {
      expect(s.id, 'plugin:rasq:a:p');
    }
  });

  test('上限を超えたら古いものから外す / アカウントを消すと配下も', () {
    final t0 = DateTime(2026, 11, 1);
    var list = <IssuedWebLoginStore>[];
    for (var i = 0; i < 3; i++) {
      list = addIssuedWebLoginStore(list, IssuedWebLoginStore(store: WebLoginStore(id: 'plugin:a:$i', scope: WebLoginScope.plugin, accountKey: 'a'), lastUsed: t0.add(Duration(days: i))), limit: 2).$1;
    }
    expect([for (final s in list) s.store.id], ['plugin:a:2', 'plugin:a:1']);
    expect(webLoginStoresUnder(list, 'a').length, 2);
  });

  testWidgets('Web カラム: 宣言の外へ移ったら left を 1 回、閉じたら closed', (tester) async {
    final events = <String>[];
    final s = WebColumnSession(pluginId: 'p', pluginName: 'P', surface: 'web-1', hosts: {'x.com'}, initialUrl: Uri.parse('https://x.com/'), store: WebLoginStore.app, onEvent: events.add);
    s.pageFinished(Uri.parse('https://x.com/compose/post'));
    s.pageFinished(Uri.parse('https://other.test/'));
    s.pageFinished(Uri.parse('https://other.test/2'));
    expect(events, ['loaded', 'left']);
    expect(webColumnNavigationAllowed('twitter://post'), isFalse);
    s.attach();
    s.detach();
    s.attach(); // カラムを移った
    await tester.pump(const Duration(seconds: 1));
    expect(events.contains('closed'), isFalse);
    s.detach();
    await tester.pump(const Duration(seconds: 1));
    expect(events.last, 'closed');
  });
}
