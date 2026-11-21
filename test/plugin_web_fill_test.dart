import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/plugins/sideload_trust.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/store/plugin_scope.dart';
import 'package:rasq_client/features/web/web_column.dart';
import 'package:rasq_client/features/web/web_login_store.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// 入力欄に書き込む (D-642)。
void main() {
  final manifest = {
    'id': 't.fill', 'name': 'かく', 'version': '0.1.0', 'kind': 'action', 'slots': ['fab.action'],
    'permissions': ['web.open', 'web.fill'], 'web': {'hosts': ['x.com', 'example.test'], 'fill': ['example.test']},
    'actions': [{'id': 'go', 'label': 'go', 'icon': 'edit', 'slot': 'fab.action'}],
  };

  test('マニフェストと関所: web.fill は fill のドメインがあるときだけ、制限モードでは閉、強い権限', () {
    final m = SlotManifest.fromJson(manifest);
    expect(m.webFillHosts, {'example.test'});
    expect(m.appFns, contains(RasqHostFns.webFill));
    expect(SlotManifest.fromJson({...manifest, 'web': {'hosts': ['x.com']}}).appFns, isNot(contains(RasqHostFns.webFill)));
    expect(SideloadCapabilities.restricted.appFns(m.appFns), isNot(contains(RasqHostFns.webFill)));
    expect(resolveWebLoginStore(pluginId: 'p', accountKey: 'a', scope: WebLoginScope.app, safeMode: false, supervised: false, strong: true).scope, WebLoginScope.plugin);
    final before = PluginScope.of([manifest]);
    final after = PluginScope.of([
      {...manifest, 'web': {'hosts': ['x.com', 'example.test'], 'fill': ['example.test', 'x.com']}},
    ]);
    expect(after.wideningOver(before).single, contains('x.com'));
  });

  testWidgets('書き込み: fill のドメインのページだけ、入った数と帯の知らせ(4 秒で消える)', (tester) async {
    List<({String selector, String value})>? got;
    final s = WebColumnSession(
      pluginId: 't.fill', pluginName: 'かく', surface: 'web-1', hosts: {'x.com', 'example.test'}, initialUrl: Uri.parse('https://x.com/'), store: WebLoginStore.app,
      runFill: (fields) async {
        got = fields;
        return fields.length;
      },
    );
    expect(await s.fill('かく', {'example.test'}, [(selector: 'textarea', value: '本文')]), isNull, reason: 'x.com は書き込むドメインではない');
    s.pageFinished(Uri.parse('https://example.test/compose'));
    expect(await s.fill('かく', {'example.test'}, [(selector: 'textarea', value: '本文')]), 1);
    expect(got!.single.value, '本文');
    expect(s.fillNotice, (pluginName: 'かく', count: 1));
    await tester.pump(const Duration(seconds: 5));
    expect(s.fillNotice, isNull);
    s.requestClose();
    expect(await s.fill('かく', {'example.test'}, [(selector: 'a', value: 'b')]), isNull);
  });

  test('決まったスクリプトは送信もクリックもしない', () {
    expect(WebColumnSession.fillScript, isNot(contains('submit')));
    expect(WebColumnSession.fillScript, isNot(contains('.click(')));
    expect(WebColumnSession.fillScript, contains('password|hidden|file'));
    expect(WebColumnSession.fillScript, contains('one-time-code'));
  });
}
