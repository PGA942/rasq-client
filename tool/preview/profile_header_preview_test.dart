// 描画確認ハーネス (D-902): ユーザーページ(SNS)と RASQ アカウントページのヘッダー・フォローの行・タブの右端の設定・
// 「新しい投稿を読み込む」と、引っ張っているところを PNG に。
//   RASQ_PREVIEW_FONT=/path/to/CJK.ttf flutter test tool/preview/profile_header_preview_test.dart --update-goldens
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../test/support/fakes.dart';

void main() {
  final fontPath = Platform.environment['RASQ_PREVIEW_FONT'];
  if (fontPath == null || !File(fontPath).existsSync()) {
    test(
      'preview harness needs RASQ_PREVIEW_FONT',
      () {},
      skip: 'RASQ_PREVIEW_FONT を日本語の入ったフォント(.ttf)へ向けると PNG を出す',
    );
    return;
  }
  setUpAll(() async {
    final bytes = File(fontPath).readAsBytesSync();
    for (final family in [
      'Roboto',
      'NotoSansJP',
      '.SF UI Text',
      '.SF UI Display',
    ]) {
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
    }
    final icons = File(
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    );
    if (icons.existsSync())
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.view(icons.readAsBytesSync().buffer)),
          ))
          .load();
  });

  void size(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('SNS のユーザーページ', (tester) async {
    size(tester);
    const alice = UserSummary(
      id: 'u-alice',
      account: AccountId(
        kind: SnsKind.misskey,
        instance: 'other.test',
        handle: 'alice',
      ),
      displayName: 'アリス',
      bio: '宇宙とカレーが好き',
    );
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({
        'sessions': [fakeSession().toJson()],
        'current': fakeSession().account.key,
      }),
    });
    final posts = [
      for (var i = 0; i < 8; i++)
        Post(
          id: 'a$i',
          account: fakeSession().account,
          author: alice,
          createdAt: DateTime(2026, 12, 10 - i),
          body: '日記 $i: 散歩して本を読んだ',
        ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage),
          pluginRegistryProvider.overrideWithValue(
            PluginRegistry()..register(FakeSnsPlugin(posts: (_) => posts)),
          ),
        ],
        child: const RasqApp(),
      ),
    );
    await tester.pumpAndSettle();
    ProviderScope.containerOf(tester.element(find.byType(RasqApp)))
        .read(routerProvider)
        .push('/user/${alice.id}', extra: alice);
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(RasqApp),
      matchesGoldenFile('profile_header_sns.png'),
    );
    // 引っ張っているところ(離す前)。
    final g = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('user.posts.posts'))),
    );
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(0, 25));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(
      find.byType(RasqApp),
      matchesGoldenFile('profile_header_sns_pull.png'),
    );
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('RASQ アカウントページ(自分)', (tester) async {
    size(tester);
    http.Response json(Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: {'content-type': 'application/json'},
    );
    final mock = MockClient((req) async {
      final path = req.url.path.replaceFirst('/api/v1', '');
      switch ('${req.method} $path') {
        case 'GET /me':
          return json({'id': 'acc-1', 'handle': 'taro', 'displayName': 'タロ'});
        case 'GET /accounts/taro':
          return json({
            'id': 'acc-1',
            'handle': 'taro',
            'displayName': 'タロ',
            'bio': 'RASQ のアカウントです',
            'followingCount': 12,
            'followerCount': 34,
            'createdAt': '2026-10-01T00:00:00Z',
          });
        case 'GET /accounts/taro/posts':
          return json({'source': 'rasq', 'limit': 3, 'posts': <Object>[]});
        case 'GET /me/following':
          return json(<Object>[]);
      }
      if (path.endsWith('/rasq-collections')) return json(<Object>[]);
      return http.Response(
        '{"error":{"code":"404","message":"not found"}}',
        404,
      );
    });
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({
        'sessions': [fakeSession().toJson()],
        'current': fakeSession().account.key,
      }),
      OrgateAccountNotifier.storageKey: jsonEncode({
        'deviceId': 'device-abc',
        'token': 'device-token',
        'accountId': 'acc-1',
      }),
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionStorageProvider.overrideWithValue(storage),
          pluginRegistryProvider.overrideWithValue(
            PluginRegistry()..register(FakeSnsPlugin(posts: MockData.timeline)),
          ),
          orgateClientProvider.overrideWith(
            (ref) => OrgateClient(
              baseUrl: Uri.parse('https://central.test'),
              httpClient: mock,
              tokenProvider: () => ref.read(orgateTokenHolderProvider).token,
            ),
          ),
          centralBaseUrlProvider.overrideWithValue(
            Uri.parse('https://central.test'),
          ),
          orgateBaseUrlProvider.overrideWithValue(
            Uri.parse('https://central.test'),
          ),
        ],
        child: const RasqApp(),
      ),
    );
    await tester.pumpAndSettle();
    ProviderScope.containerOf(tester.element(find.byType(RasqApp)))
        .read(routerProvider)
        .push(Routes.rasqAccount('taro'));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(RasqApp),
      matchesGoldenFile('profile_header_rasq.png'),
    );
  });
}
