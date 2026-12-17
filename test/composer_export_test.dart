import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/compose/compose_providers.dart';
import 'package:rasq_client/features/compose/compose_target.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_screen.dart';
import 'package:rasq_client/features/plugins/media_plugin_panel.dart';
import 'package:rasq_client/features/post/share_out.dart';
import 'package:rasq_client/features/vc/astell_post_share.dart' show postWebUrl;
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

// D-740: 下書きの FOW はフッターから。D-741: 投稿の QR は SNS のページ。D-742: 動画の書き出しは裏で(コンポーザーは畳んで後ろを触れる)。
void main() {
  Future<ProviderContainer> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
        })),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: MockData.timeline))),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
  }

  Future<void> openComposer(WidgetTester tester, ProviderContainer c, {List<ComposerInitialFile>? files}) async {
    unawaited(showComposerWith(const ComposeNormal(), manager: c.read(overlayManagerProvider), router: c.read(routerProvider), initialFiles: files));
    await tester.pumpAndSettle();
  }

  testWidgets('下書きの FOW はフッター側(コンポーザーの下)に出る', (tester) async {
    final c = await pumpApp(tester);
    await openComposer(tester, c);
    final composer = tester.getRect(find.byKey(const ValueKey('rasqOverlay.fow.fow.composer')));
    await tester.tap(find.widgetWithText(TextButton, '下書き'));
    await tester.pumpAndSettle();
    expect(c.read(overlayManagerProvider).contains('fow.composer.drafts'), isTrue);
    final drafts = tester.getRect(find.byKey(const ValueKey('rasqOverlay.fow.fow.composer.drafts')));
    expect(drafts.bottom, closeTo(composer.bottom, 1), reason: 'コンポーザーの上に積まず、フッター側(同じ下端)から出る');
  });

  testWidgets('動画の書き出しは裏で: コンポーザーは畳んで後ろを触れ、進み具合のタイル。開くと添付に進み具合、送れない。終わると差し替えて開く', (tester) async {
    final c = await pumpApp(tester);
    await openComposer(tester, c, files: [ComposerInitialFile(bytes: Uint8List.fromList(List.filled(16, 1)), name: 'v.mp4', mimeType: 'video/mp4')]);
    final done = Completer<MediaEditResult>();
    void Function(double?)? report;
    // 添付の加工 → 加工の画面(すぐ閉じて、あとで書き出す結果を返す)。
    await tester.tap(find.byIcon(Icons.auto_fix_high));
    await tester.pump();
    c.read(routerProvider).pop(MediaEditResult.deferred(
      mimeType: 'video/mp4',
      name: 'v.mp4',
      job: (onProgress, _) {
        report = onProgress;
        return done.future;
      },
    ));
    // 進み具合が分からない間のバーは動き続けるので、決まった時間だけ進める。
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('composer.export.stick')), findsOneWidget, reason: '畳んだタイル');
    expect(find.byKey(const ValueKey('composer.cancel')), findsNothing);
    // 見出し(書き出し中… / 開く / キャンセル)と、バナーの広告の場所が全部見える (D-747)。
    expect(find.text('書き出し中…'), findsOneWidget);
    expect(find.byKey(const ValueKey('composer.export.cancel')), findsOneWidget);
    final area = tester.getRect(find.byKey(const ValueKey('composer.export.adArea')));
    final fow = tester.getRect(find.byKey(const ValueKey('rasqOverlay.fow.fow.composer')));
    expect(area.height, 100);
    expect(area.bottom, lessThanOrEqualTo(fow.bottom + 0.5), reason: 'バナーが FOW の中に収まる');
    final scroll = tester.state<ScrollableState>(find.descendant(of: find.byKey(const ValueKey('composer.export.stick')), matching: find.byType(Scrollable)).first);
    expect(scroll.position.maxScrollExtent, 0, reason: '畳んだタイルの中身が全部入る(送らなくても見える)');
    report!(0.5);
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);
    // 開くと、添付に進み具合が重なり、送れない。
    await tester.tap(find.byKey(const ValueKey('composer.export.open')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('composer.attachment.exporting.0')), findsOneWidget);
    // 終わる → 差し替え、知らせ。
    done.complete(MediaEditResult(bytes: Uint8List.fromList([9, 9, 9]), mimeType: 'video/mp4', name: 'v.mp4'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('composer.attachment.exporting.0')), findsNothing);
    expect(find.text('動画の書き出しが終わりました'), findsOneWidget);
    expect(find.byKey(const ValueKey('composer.cancel')), findsOneWidget);
  });

  testWidgets('書き出しに失敗したら元の添付のまま知らせて開く', (tester) async {
    final c = await pumpApp(tester);
    await openComposer(tester, c, files: [ComposerInitialFile(bytes: Uint8List.fromList(List.filled(16, 1)), name: 'v.mp4', mimeType: 'video/mp4')]);
    await tester.tap(find.byIcon(Icons.auto_fix_high));
    await tester.pump();
    c.read(routerProvider).pop(MediaEditResult.deferred(mimeType: 'video/mp4', name: 'v.mp4', job: (_, _) async => throw StateError('boom')));
    await tester.pumpAndSettle();
    expect(find.textContaining('動画を書き出せませんでした'), findsOneWidget);
    expect(find.byKey(const ValueKey('composer.export.stick')), findsNothing);
    expect(find.byKey(const ValueKey('composer.cancel')), findsOneWidget);
  });

  testWidgets('PlusEdit をコンポーザーから開いたとき(defer): 「書き出す」で待たずに閉じ、あとで書き出す結果を返す', (tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final manager = OverlayManager();
    MediaEditResult? got;
    await tester.pumpWidget(ProviderScope(
      overrides: [overlayManagerProvider.overrideWithValue(manager)],
      child: MaterialApp(
        theme: RasqTheme.light(),
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OverlayHost(
          manager: manager,
          child: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async => got = await Navigator.of(ctx).push<MediaEditResult>(MaterialPageRoute(
                builder: (_) => PlusEditScreen(
                  deferExport: true,
                  project: const PlusEditProject(canvas: Size(1280, 720), objects: [
                    PlusEditObject(id: 'v1', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 2), path: '/tmp/v1.mp4', name: 'v1.mp4', sourceLength: Duration(seconds: 2)),
                  ]),
                  preview: (_, _, _) => const SizedBox(),
                ),
              )),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exedit.export')));
    await tester.pumpAndSettle();
    expect(find.byType(PlusEditScreen), findsNothing, reason: '待たずに閉じる');
    expect(got?.isDeferred, isTrue);
    expect(got?.mimeType, 'video/mp4');
  });

  test('投稿の QR は SNS のページ(RASQ の Central ではない)', () {
    final p = MockData.timeline(fakeSession().account).first;
    expect(postShareQrUrl(p), postWebUrl(p));
    expect(postShareQrUrl(p).host, isNot('central.test'));
  });

  testWidgets('D-971: 書き出しの途中でコンポーザーが消えても、書き出しは続き、終わったら下書きの添付を差し替える', (tester) async {
    final c = await pumpApp(tester);
    await openComposer(tester, c, files: [ComposerInitialFile(bytes: Uint8List.fromList(List.filled(16, 1)), name: 'v.mp4', mimeType: 'video/mp4')]);
    await tester.enterText(find.byType(TextField).last, '動画の下書き');
    await tester.pump();
    final done = Completer<MediaEditResult>();
    MediaExportCancel? got;
    await tester.tap(find.byIcon(Icons.auto_fix_high));
    await tester.pump();
    c.read(routerProvider).pop(MediaEditResult.deferred(
      mimeType: 'video/mp4',
      name: 'v.mp4',
      job: (_, cancel) {
        got = cancel;
        return done.future;
      },
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('composer.export.stick')), findsOneWidget);
    // FOW が消える(ページの移動などで)。
    c.read(overlayManagerProvider).close(composerFowId);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey('composer.export.stick')), findsNothing);
    expect(got!.cancelled, isFalse, reason: '書き出しは止めない');
    final drafts = c.read(composeDraftsProvider.notifier);
    final saved = drafts.list.single;
    expect(saved.text, '動画の下書き');
    expect(saved.files.single.bytes, hasLength(16), reason: '閉じた時点では元の添付');
    done.complete(MediaEditResult(bytes: Uint8List.fromList([9, 9, 9]), mimeType: 'video/mp4', name: 'v.mp4'));
    await tester.pumpAndSettle();
    expect(drafts.list.single.id, saved.id);
    expect(drafts.list.single.files.single.bytes, [9, 9, 9], reason: '書き出した結果に差し替えた');
    expect(find.text('書き出しが終わったので、下書きを更新しました'), findsOneWidget);
  });

  testWidgets('「キャンセル」で書き出しを止め、元の添付のまま開き直す (D-747)', (tester) async {
    final c = await pumpApp(tester);
    final original = Uint8List.fromList(List.filled(16, 1));
    await openComposer(tester, c, files: [ComposerInitialFile(bytes: original, name: 'v.mp4', mimeType: 'video/mp4')]);
    final done = Completer<MediaEditResult>();
    MediaExportCancel? got;
    var stopped = false;
    await tester.tap(find.byIcon(Icons.auto_fix_high));
    await tester.pump();
    c.read(routerProvider).pop(MediaEditResult.deferred(
      mimeType: 'video/mp4',
      name: 'v.mp4',
      job: (onProgress, cancel) {
        got = cancel;
        cancel.onCancel(() => stopped = true);
        onProgress(0.3);
        return done.future;
      },
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const ValueKey('composer.export.cancel')));
    await tester.pumpAndSettle();
    expect(stopped, isTrue, reason: '書き出しの側に止めるよう伝える');
    expect(got!.cancelled, isTrue);
    expect(find.byKey(const ValueKey('composer.export.stick')), findsNothing);
    expect(find.byKey(const ValueKey('composer.cancel')), findsOneWidget, reason: '開き直す');
    expect(find.text('書き出しを取り消しました(添付は元のままです)'), findsOneWidget);
    expect(find.byKey(const ValueKey('composer.attachment.exporting.0')), findsNothing);
    // 止めたあとに書き出しが終わっても、添付は差し替えない。
    done.complete(MediaEditResult(bytes: Uint8List.fromList([9]), mimeType: 'video/mp4', name: 'v.mp4'));
    await tester.pumpAndSettle();
    expect(find.text('動画の書き出しが終わりました'), findsNothing);
  });
}

