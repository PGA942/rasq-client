import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_client/app/rasq_links.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/oauth_return.dart';

/// Mastodon の連携の戻り (D-593、ORGATE O-026): 受領証は rasq://oauth のリンク(アプリ)か、Web の戻りページの知らせで届く。
void main() {
  test('待っている state にだけ渡す。1 回だけ。形の合わないものは捨てる', () async {
    final p = PendingOAuthReceipts();
    final got = p.waitFor('s1');
    expect(p.deliverLink(Uri.parse('rasq://oauth?state=s2&receipt=r')), isFalse, reason: '待っていない state');
    expect(p.deliverLink(Uri.parse('rasq://oauth?state=s1')), isFalse, reason: '受領証が無い');
    expect(p.hasReceipt('s1'), isFalse);
    expect(p.deliverLink(Uri.parse('rasq://oauth?state=s1&receipt=r-1')), isTrue);
    expect(await got, 'r-1');
    expect(p.deliverLink(Uri.parse('rasq://oauth?state=s1&receipt=r-2')), isFalse, reason: '2 回目は受けない');
    expect(await p.waitFor('s1'), 'r-1');
    // Web の戻りページ(fragment の形)。
    final web = p.waitFor('w1');
    expect(p.deliverLink(Uri.parse('https://rasq.test/app/oauth-return.html#state=w1&receipt=r-w')), isTrue);
    expect(await web, 'r-w');
    expect(p.deliverEncoded('%%%'), isFalse);
    expect(p.deliverLink(Uri.parse('rasq://oauth?state=%E0%A4&receipt=x')), isFalse, reason: '壊れた % の並び');
    p.forget('s1');
    expect(p.hasReceipt('s1'), isFalse);
  });

  test('アプリが閉じていて、このリンクで起動したとき: ホームへ(受領証は捨てる)', () {
    expect(isOAuthReturnLink(Uri.parse('rasq://oauth?state=a&receipt=b')), isTrue);
    expect(isOAuthReturnLink(Uri.parse('rasq://account/a')), isFalse);
    expect(rasqDeepLinkLocation(Uri.parse('rasq://oauth?state=a&receipt=b')), Routes.home);
  });

  testWidgets('動いているアプリ: リンクはルーターより先に受け、画面は変えない(ログイン画面のまま)', (tester) async {
    installOAuthReturnListener();
    final router = GoRouter(initialLocation: '/login', routes: [
      GoRoute(path: '/', builder: (_, _) => const Text('home')),
      GoRoute(path: '/login', builder: (_, _) => const Text('login')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.text('login'), findsOneWidget);
    final got = pendingOAuthReceipts.waitFor('live-1');

    final message = const JSONMethodCodec().encodeMethodCall(const MethodCall('pushRouteInformation', {'location': 'rasq://oauth?state=live-1&receipt=r-live', 'state': null}));
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/navigation', message, (_) {});
    await tester.pumpAndSettle();
    expect(await got, 'r-live');
    expect(find.text('login'), findsOneWidget, reason: 'ルーターへは渡さない');
    expect(router.routerDelegate.currentConfiguration.uri.path, '/login');

    // ほかのリンクはこれまでどおりルーターへ。
    final other = const JSONMethodCodec().encodeMethodCall(const MethodCall('pushRouteInformation', {'location': '/', 'state': null}));
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/navigation', other, (_) {});
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  // macOS (D-621): rasq の scheme が無いと、ブラウザの着地ページから戻れず受領証が届かない(Mastodon にログインできない)。
  // AppDelegate は届いたリンクを上と同じ flutter/navigation の pushRouteInformation に載せる。
  test('macOS も rasq:// を受け、flutter/navigation へ渡す', () {
    final plist = File('macos/Runner/Info.plist').readAsStringSync();
    expect(RegExp(r'<key>CFBundleURLSchemes</key>\s*<array>\s*<string>rasq</string>').hasMatch(plist), isTrue);
    final delegate = File('macos/Runner/AppDelegate.swift').readAsStringSync();
    expect(delegate, contains('addApplicationLifecycleDelegate(linkForwarder)'));
    expect(delegate, contains('"flutter/navigation"'));
    expect(delegate, contains('"pushRouteInformation"'));
  });
}
