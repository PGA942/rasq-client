import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart' show WasmSnsPlugin;
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/post/open_link.dart';
import 'package:rasq_client/features/profile/rasq_account_page_screen.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/features/web/tile_link.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

void main() {
  final url = Uri.parse('https://example.test/@alice');
  final account = fakeSession();
  final unavailable = AccountSession(
    account: const AccountId(
      kind: SnsKind.misskey,
      instance: 'example.test',
      handle: 'other',
    ),
    pluginId: account.pluginId,
    token: 'fixture',
    createdAt: account.createdAt,
  );
  final tile = RasqSnsTile(
    kind: 'misskey',
    instance: 'example.test',
    handle: 'alice',
    profileUrl: url,
  );

  Future<ProviderContainer> pump(
    WidgetTester tester,
    SnsPlugin plugin,
    List<Uri> opened, {
    Uri? previewUrl,
    Future<bool> Function(Uri)? inApp,
  }) async {
    // D-917: 長押しのメニューに引用 / コピー / 共有が増えたので、行き先まで見える高さに。
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final manager = OverlayManager();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          overlayManagerProvider.overrideWithValue(manager),
          externalUrlLauncherProvider.overrideWithValue(
            (url) async => opened.add(url),
          ),
          sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
          usableSessionsProvider.overrideWithValue([account, unavailable]),
          pluginRegistryProvider.overrideWithValue(
            PluginRegistry()..register(plugin),
          ),
          inAppBrowserLauncherProvider.overrideWithValue(inApp ?? (_) async => false),
        ],
        child: MaterialApp(
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OverlayHost(
            manager: manager,
            child: Scaffold(
              body: Center(
                child: Builder(
                  builder: (context) {
                    final link = TileLink.account(tile);
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 40,
                          child: RasqSnsTileChip(
                            tile: tile,
                            onTap: () => link.open(context),
                            onLongPress: (anchor) => link.choose(anchor),
                          ),
                        ),
                        NavigableLinkBanner(
                          key: const ValueKey('test.ogp'),
                          link: TileLink.preview(previewUrl ?? url),
                          url: previewUrl ?? url,
                          title: 'OGP',
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(RasqSnsTileChip)),
    );
  }

  testWidgets('長押しでは展開時だけ確認し、開けないアカウントだけ無効にする', (tester) async {
    final plugin = _RecordingPlugin();
    await pump(tester, plugin, []);
    final chip = find.byKey(
      const ValueKey('rasqPage.tile.misskey:example.test:alice'),
    );
    await tester.longPress(chip);
    await tester.pumpAndSettle();
    expect(plugin.lookups, isEmpty);
    expect(
      find.byKey(ValueKey('tileLink.account.${account.account.key}')),
      findsNothing,
    );

    await tester.tap(find.byKey(const ValueKey('tileLink.accounts')));
    await tester.pumpAndSettle();
    expect(plugin.lookups, [account.account.key, unavailable.account.key]);
    ListTile row(AccountSession a) => tester.widget(
      find.byKey(ValueKey('tileLink.account.${a.account.key}')),
    );
    expect(row(account).enabled, isTrue);
    expect(row(unavailable).enabled, isFalse);
  });

  testWidgets('投稿のメタデータだけを確認できない場合はアカウント欄を無効にする', (tester) async {
    final plugin = WasmSnsPlugin(
      manifest: _RecordingPlugin().manifest,
      kind: SnsKind.misskey,
      loadBytes: () async =>
          throw StateError('No WASM is needed for this menu'),
    );
    await pump(
      tester,
      plugin,
      [],
      previewUrl: Uri.parse('https://example.test/notes/post123'),
    );
    await tester.longPress(find.byKey(const ValueKey('test.ogp')));
    await tester.pumpAndSettle();
    final row = tester.widget<ListTile>(
      find.byKey(const ValueKey('tileLink.accounts')),
    );
    expect(row.enabled, isFalse);
  });

  // D-790: 12-03 に短押しを外部のブラウザにしたとき、長押しの選択肢からも消えていた。
  testWidgets('長押しのアプリ内ブラウザはランチャーを使い、開けなければ外部で開く', (tester) async {
    final external = <Uri>[];
    final launched = <Uri>[];
    var supported = true;
    await pump(tester, _RecordingPlugin(), external, inApp: (uri) async {
      launched.add(uri);
      return supported;
    });
    final banner = find.byKey(const ValueKey('test.ogp'));
    for (var i = 0; i < 2; i++) {
      await tester.longPress(banner);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('tileLink.inAppBrowser')));
      await tester.pumpAndSettle();
      supported = false;
    }
    expect(launched, [url, url]);
    expect(external, [url]);
  });

  testWidgets('短押しのWeb優先は読み取り不要で、OGPにも同じ長押し選択がある', (tester) async {
    final opened = <Uri>[];
    final plugin = _RecordingPlugin();
    final container = await pump(tester, plugin, opened);
    await container
        .read(settingsAreaProvider(tileLinkSettingsArea).notifier)
        .set('accountTap', 'web');
    await tester.tap(find.byType(RasqSnsTileChip));
    await tester.pumpAndSettle();
    expect(opened, [url]);
    expect(plugin.lookups, isEmpty);

    await tester.longPress(find.byKey(const ValueKey('test.ogp')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tileLink.accounts')), findsOneWidget);
    expect(find.text('アプリ内ブラウザで開く'), findsOneWidget, reason: 'D-790: 長押しの選択肢には出す');
    expect(plugin.lookups, isEmpty);
    await tester.tap(find.text('Webブラウザで開く'));
    await tester.pumpAndSettle();
    expect(opened, [url, url]);
  });
}

class _RecordingPlugin extends FakeSnsPlugin {
  _RecordingPlugin() : super(posts: (_) => []);
  final lookups = <String>[];

  @override
  SnsSession open(AccountSession session) =>
      _RecordingSession(session, lookups);
}

class _RecordingSession extends FakeSnsSession {
  _RecordingSession(AccountSession session, this.lookups) : super(session, []);
  final List<String> lookups;

  @override
  Future<UserProfile?> userByHandle(String handle, {String? host}) async {
    lookups.add(account.key);
    if (account.handle == 'other') return null;
    return UserProfile(
      summary: UserSummary(
        id: 'alice',
        account: AccountId(
          kind: SnsKind.misskey,
          instance: account.instance,
          handle: 'alice',
        ),
        displayName: 'Alice',
      ),
    );
  }
}
