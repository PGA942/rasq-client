import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/server_info_api.dart';
import 'package:rasq_client/features/servers/server_info_tile.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

/// サーバーのタイルの「サーバーを開く」= 登録 / ログイン / ブラウザのメニュー (2026-11-26)。
void main() {
  Future<void> pump(WidgetTester tester, RasqServerInfo info) async {
    final manager = OverlayManager();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        overlayManagerProvider.overrideWithValue(manager),
        serverInfoProvider.overrideWith((ref, host) async => info),
      ],
      child: MaterialApp(
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OverlayHost(manager: manager, child: Scaffold(body: SingleChildScrollView(child: ServerInfoTile(host: info.host, withRai: false)))),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Misskey 系のサーバー: 登録・ログイン・ブラウザ', (tester) async {
    await pump(tester, const RasqServerInfo(host: 'misskey.example', software: 'misskey', name: 'みすきー', registrationOpen: true));
    await tester.tap(find.byKey(const ValueKey('server.tile.open.misskey.example')));
    await tester.pumpAndSettle();
    expect(find.text('このサーバーに登録'), findsOneWidget);
    expect(find.text('このサーバーでログイン'), findsOneWidget);
    expect(find.text('ブラウザで開く'), findsOneWidget);
  });

  testWidgets('登録を受け付けていない / 対応していないサーバーは、出せるものだけ', (tester) async {
    await pump(tester, const RasqServerInfo(host: 'closed.example', software: 'mastodon', registrationOpen: false));
    await tester.tap(find.byKey(const ValueKey('server.tile.open.closed.example')));
    await tester.pumpAndSettle();
    expect(find.text('このサーバーに登録'), findsNothing);
    expect(find.text('このサーバーでログイン'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
  });
}
