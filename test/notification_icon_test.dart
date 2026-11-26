import 'package:flutter/material.dart' hide Page;
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_client/features/notifications/notifications_screen.dart';

// D-695: 通知の頭のアイコンを、プラグインが決めた絵文字・画像、リアクション 1 つならその絵文字に。
void main() {
  const account = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'tester');
  NotificationItem item({String? icon, NotificationKind kind = NotificationKind.system}) =>
      NotificationItem(id: 'n1', account: account, kind: kind, createdAt: DateTime(2026, 11, 26), icon: icon);

  Future<void> pump(WidgetTester t, Widget w) => t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: w))));

  testWidgets('アイコンが無ければ種類ごとのアイコン', (t) async {
    await pump(t, NotificationLeadIcon(item: item(), fallback: Icons.campaign_outlined, color: Colors.red));
    expect(find.byIcon(Icons.campaign_outlined), findsOneWidget);
  });

  testWidgets('プラグインの絵文字のアイコン', (t) async {
    await pump(t, NotificationLeadIcon(item: item(icon: '🎉'), fallback: Icons.campaign_outlined, color: Colors.red));
    expect(find.byIcon(Icons.campaign_outlined), findsNothing);
    expect(find.text('🎉'), findsOneWidget);
  });

  testWidgets('リアクション 1 つの通知はその絵文字、プラグインのアイコンが優先', (t) async {
    await pump(t, NotificationLeadIcon(item: item(kind: NotificationKind.reaction), fallback: Icons.add_reaction, color: Colors.red, reaction: '👍'));
    expect(find.byIcon(Icons.add_reaction), findsNothing);
    expect(find.text('👍'), findsOneWidget);
    await pump(t, NotificationLeadIcon(item: item(kind: NotificationKind.reaction, icon: '⭐'), fallback: Icons.add_reaction, color: Colors.red, reaction: '👍'));
    expect(find.text('⭐'), findsOneWidget);
    expect(find.text('👍'), findsNothing);
  });

  testWidgets('カスタム絵文字と画像の URL は画像で', (t) async {
    await pump(t, NotificationLeadIcon(item: item(icon: ':blob:'), fallback: Icons.campaign_outlined, color: Colors.red, emojis: {'blob': Uri.parse('https://example.test/blob.png')}));
    expect(find.byType(Image), findsOneWidget);
    await pump(t, NotificationLeadIcon(item: item(icon: 'https://example.test/app.png'), fallback: Icons.campaign_outlined, color: Colors.red));
    expect(find.byType(Image), findsOneWidget);
  });

  test('ワイヤの icon / emojis と、通知の絵文字を重ねる', () {
    final n = SnsWire.notificationFrom({'id': 'x', 'kind': 'system', 'icon': ':ok:', 'emojis': {'ok': 'https://example.test/ok.png'}}, account: account);
    expect(n.icon, ':ok:');
    expect(n.emojis['ok'], Uri.parse('https://example.test/ok.png'));
    expect(notificationEmojis({'a': null}, n).keys, containsAll(['a', 'ok']));
    expect(SnsWire.notificationFrom({'id': 'y', 'kind': 'system', 'icon': ''}, account: account).icon, isNull);
  });
}
