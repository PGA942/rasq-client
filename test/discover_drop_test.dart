import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/features/onboarding/export_archive.dart';
import 'package:rasq_client/features/onboarding/export_discover_screen.dart';
import 'package:rasq_client/features/onboarding/qr_discover_screen.dart';
import 'package:rasq_client/features/onboarding/sns_discover_screen.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_providers.dart';
import 'package:rasq_client/session/session_storage.dart';

// D-752: 「好きな画像やコンテンツから探す」「友達の QR から探す」「外部 SNS のエクスポートデータから探す」と、
// 「SNS サービスを探す」のボタンへのドラッグ & ドロップ。テストでは desktop_drop の口で落とす。
final _central = Uri.parse('https://central.test');
final _png = Uint8List.fromList(img.encodePng(img.Image(width: 4, height: 4)));

Future<void> _channel(WidgetTester tester, String method, [Object? args]) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage('desktop_drop', const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)), (_) {});
  await tester.pump();
}

Future<void> _sendDrop(WidgetTester tester, Offset at, List<(String, String, Uint8List)> items) async {
  await _channel(tester, 'entered', [at.dx, at.dy]);
  await _channel(tester, 'updated', [at.dx, at.dy]);
  await _channel(tester, 'performOperation_web', [
    for (final (name, type, data) in items) {'uri': name, 'name': name, 'type': type, 'size': data.length, 'data': data, 'relativePath': null, 'lastModified': 0},
  ]);
}

Future<void> _drop(WidgetTester tester, Offset at, List<(String, String, Uint8List)> items) async {
  await _sendDrop(tester, at, items);
  await tester.pumpAndSettle();
}

List<Override> _qrOverrides(String? qrText) {
  final client = MockClient((req) async {
    final handle = req.url.pathSegments.last;
    if (req.url.path.contains('/accounts/') && handle == 'hana') {
      return http.Response.bytes(utf8.encode(jsonEncode({'id': 'id-hana', 'handle': 'hana', 'displayName': 'はな', 'bio': 'ねこが好き'})), 200, headers: {'content-type': 'application/json'});
    }
    return http.Response.bytes(utf8.encode(jsonEncode({'error': {'code': '404', 'message': 'no'}})), 404, headers: {'content-type': 'application/json'});
  });
  return [
    sessionStorageProvider.overrideWithValue(MemorySessionStorage({})),
    centralBaseUrlProvider.overrideWithValue(_central),
    orgateBaseUrlProvider.overrideWithValue(_central),
    centralClientProvider.overrideWithValue(OrgateClient(baseUrl: _central, httpClient: client)),
    orgateClientProvider.overrideWithValue(OrgateClient(baseUrl: _central, httpClient: client)),
    qrDecoderProvider.overrideWithValue((bytes) async => qrText),
  ];
}

void main() {
  test('落とした文字: URL なら URL、それ以外は文字として探す', () {
    expect(discoverCaptureOfText(' https://example.com/a ').url, Uri.parse('https://example.com/a'));
    expect(discoverCaptureOfText('ねこ https://example.com').text, 'ねこ https://example.com');
    expect(discoverCaptureOfText('ねこ').text, 'ねこ');
  });

  testWidgets('友達の QR から探す: QR の画像を落とすと読んで、その人を出す', (tester) async {
    tester.view.physicalSize = const Size(420, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(overrides: _qrOverrides('https://central.test/@hana'), child: const MaterialApp(home: DiscoverQrScreen())));
    await tester.pumpAndSettle();
    await _drop(tester, tester.getCenter(find.byKey(const ValueKey('discover.qr.list'))), [('qr.png', 'image/png', _png)]);
    expect(find.byKey(const ValueKey('discover.account.hana')), findsOneWidget);
  });

  testWidgets('外部 SNS のエクスポートデータから探す: 落としたファイルを、選んだときと同じく読む', (tester) async {
    tester.view.physicalSize = const Size(420, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late Completer<(String, Uint8List)> read;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        exportArchiveReaderProvider.overrideWithValue((files) async {
          final file = files.single;
          read.complete((file.name, await file.readAsBytes()));
          return parseExportBytes(const []);
        }),
      ],
      child: const MaterialApp(home: DiscoverExportScreen()),
    ));
    await tester.pumpAndSettle();
    final zip = Uint8List.fromList([0x50, 0x4b, 3, 4]);
    final at = tester.getCenter(find.byType(Scaffold));
    // Both the temporary-file write and the reader run outside FakeAsync.
    final result = await tester.runAsync(() async {
      read = Completer<(String, Uint8List)>();
      await _sendDrop(tester, at, [('twitter-2026.zip', 'application/zip', zip)]);
      return read.future.timeout(const Duration(seconds: 30));
    });
    await tester.pumpAndSettle();
    expect(result?.$1, 'twitter-2026.zip');
    expect(result?.$2, zip);
  });

  testWidgets('「SNS サービスを探す」の QR のボタンに落とすと、そのページを開いて読む', (tester) async {
    tester.view.physicalSize = const Size(420, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const SnsDiscoverScreen()),
      GoRoute(path: '/sns-discover/qr', builder: (_, s) => DiscoverQrScreen(drop: s.extra is DiscoverDrop ? s.extra as DiscoverDrop : null)),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: _qrOverrides('https://central.test/@hana'),
      child: MaterialApp.router(routerConfig: router, locale: const Locale('ja'), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales),
    ));
    await tester.pumpAndSettle();
    await _drop(tester, tester.getCenter(find.byKey(const ValueKey('discover.qr'))), [('qr.png', 'image/png', _png)]);
    expect(find.byType(DiscoverQrScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('discover.account.hana')), findsOneWidget);
  });
}
