import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/navigation.dart';
import 'package:rasq_client/features/media/viewer_plugin_overlay.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart';
import 'package:rasq_client/features/users/profile_image_viewer.dart';
import 'package:rasq_client/features/users/user_page_screen.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rrl_renderer/rrl_renderer.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fake_slot_runtime.dart';
import 'support/fakes.dart';

/// D-177: ユーザー行(リノート欄 / フォロワー等)からプロフィールへ、プロフィールのアイコン /
/// バナーは全画面表示、スレッド展開のメイン投稿は添付を 5 枚目以降も並べる。
void main() {
  const bob = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'bob');
  final bobUser = UserSummary(id: 'bob', account: bob, displayName: 'ボブ', avatarUrl: Uri.parse('https://example.test/bob.png'));
  List<MediaItem> media(int n) => [for (var i = 0; i < n; i++) MediaItem(id: 'm$i', type: MediaType.image, url: Uri.parse('https://example.test/$i.png'))];

  final fakes = <String, FakeSlotRuntime Function()>{};
  // 1×1 の PNG。
  final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

  Future<ProviderContainer> pump(WidgetTester tester, List<Post> Function(AccountId) posts) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    final registry = PluginRegistry()..register(FakeSnsPlugin(posts: posts));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(registry),
        slotRuntimeLoaderProvider.overrideWithValue(fakeSlotLoader(fakes)),
        viewerImageFetcherProvider.overrideWithValue((_) async => png),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
  }

  testWidgets('スレッド展開: メイン投稿は 6 枚全部、TL は既定で横に送る(D-589。+N 無し)', (tester) async {
    await pump(tester, (v) => [Post(id: 'p1', account: v, author: bobUser, createdAt: DateTime(2026, 9, 1), body: '写真 6 枚', media: media(6))]);
    // TL: 既定は横に送る(4 枚に畳まない。4 枚までの制限は test/media_limit_test.dart)。
    expect(find.byKey(const ValueKey('media.auto.horizontal')), findsOneWidget);
    expect(find.descendant(of: find.byType(RasqMediaGrid), matching: find.text('+2')), findsNothing);
    await tester.tap(find.text('写真 6 枚'));
    await tester.pumpAndSettle();
    // スレッド: メイン投稿の grid に 6 タイル(画像は読めないので壊れ画像アイコン)、+N 無し。縦の 2 列の行(D-177)。
    expect(find.descendant(of: find.byType(RasqMediaGrid), matching: find.text('+2')), findsNothing);
    expect(find.descendant(of: find.byType(RasqMediaGrid).first, matching: find.byKey(const ValueKey('media.auto.horizontal'))), findsNothing);
    final grid = find.byType(RasqMediaGrid).first;
    expect(find.descendant(of: grid, matching: find.byIcon(Icons.broken_image_outlined)), findsNWidgets(6));
    // 奇数(5 枚)は最後の行が 1 枚で全幅。
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RasqMediaGrid(items: media(5), maxVisible: 5, overflowAxis: Axis.vertical))));
    await tester.pumpAndSettle();
    final tiles = find.byIcon(Icons.broken_image_outlined);
    expect(tiles, findsNWidgets(5));
    final last = tester.getRect(tiles.at(4));
    final first = tester.getRect(tiles.at(0));
    expect(last.center.dx, closeTo(tester.getRect(find.byType(RasqMediaGrid)).center.dx, 1));
    expect(first.center.dx, lessThan(last.center.dx));
  });

  testWidgets('ユーザー行(フォロワー欄)のタップ → プロフィール、アイコンのタップ → 全画面表示', (tester) async {
    await pump(tester, (v) => [Post(id: 'p1', account: v, author: bobUser, createdAt: DateTime(2026, 9, 1), body: 'こんにちは')]);
    // 作者名 → ボブのプロフィール。
    await tester.tap(find.text('ボブ').first);
    await tester.pumpAndSettle();
    expect(find.byType(UserPageScreen), findsOneWidget);
    // フォロワー(Fake は投稿者一覧)→ 行タップ → プロフィール(もう 1 枚積まれる)。
    await tester.tap(find.text('フォロワー'));
    await tester.pumpAndSettle();
    expect(find.byType(RasqUserRow), findsWidgets);
    await tester.tap(find.byType(RasqUserRow).first);
    await tester.pumpAndSettle();
    expect(find.byType(UserPageScreen), findsOneWidget);
    // アイコン → 全画面(黒背景のビューワー)。戻るで閉じる。
    await tester.tap(find.descendant(of: find.byType(RasqUserTileLarge), matching: find.byType(RasqAvatar)).first);
    await tester.pumpAndSettle();
    expect(find.byType(ProfileImageViewerScreen), findsOneWidget);
    expect(find.text('ボブ'), findsOneWidget); // タイトル = 表示名
    await tester.tap(find.byTooltip('戻る'));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileImageViewerScreen), findsNothing);
    expect(find.byType(UserPageScreen), findsOneWidget);
  });

  testWidgets('全画面の拡大中はパンでき、画像の端から外へスワイプすると閉じる', (tester) async {
    await pump(tester, (_) => []);
    final url = Uri.parse('https://example.test/swipe.png');
    final image = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
      final picture = recorder.endRecording();
      final frame = await picture.toImage(640, 640);
      picture.dispose();
      return frame;
    });
    final provider = NetworkImage(url.toString());
    PaintingBinding.instance.imageCache.putIfAbsent(
      provider, () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image!))),
    );
    addTearDown(() => PaintingBinding.instance.imageCache.evict(provider, includeLive: true));
    tester.element(find.byType(RasqAvatar).first).openImage(url);
    await tester.pumpAndSettle();
    final viewer = find.byType(ProfileImageViewerScreen);
    final center = tester.getCenter(find.descendant(of: viewer, matching: find.byType(InteractiveViewer)));
    final a = await tester.startGesture(center - const Offset(50, 0), pointer: 1);
    final b = await tester.startGesture(center + const Offset(50, 0), pointer: 2);
    await a.moveTo(center - const Offset(100, 0));
    await b.moveTo(center + const Offset(100, 0));
    await tester.pump();
    await a.moveTo(center - const Offset(150, 0));
    await b.moveTo(center + const Offset(150, 0));
    await tester.pump();
    await a.up();
    await b.up();
    await tester.pumpAndSettle();
    expect(viewer, findsOneWidget);
    await tester.timedDragFrom(center, const Offset(85, 0), const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(viewer, findsOneWidget);

    for (var i = 0; i < 6 && viewer.evaluate().isNotEmpty; i++) {
      await tester.timedDragFrom(center, const Offset(150, 0), const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }
    expect(viewer, findsNothing);
  });

  testWidgets('D-973: 端から外へ引くと画像が付いてきて背景が薄くなり、閉じる距離に届かなければ戻る', (tester) async {
    await pump(tester, (_) => []);
    final url = Uri.parse('https://example.test/pull.png');
    final image = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
      final picture = recorder.endRecording();
      final frame = await picture.toImage(640, 640);
      picture.dispose();
      return frame;
    });
    final provider = NetworkImage(url.toString());
    PaintingBinding.instance.imageCache.putIfAbsent(provider, () => OneFrameImageStreamCompleter(Future.value(ImageInfo(image: image!))));
    addTearDown(() => PaintingBinding.instance.imageCache.evict(provider, includeLive: true));
    tester.element(find.byType(RasqAvatar).first).openImage(url);
    await tester.pumpAndSettle();
    final viewer = find.byType(ProfileImageViewerScreen);
    final center = tester.getCenter(find.descendant(of: viewer, matching: find.byType(InteractiveViewer)));
    Offset pull() => Offset(tester.widget<Transform>(find.byKey(const ValueKey('imageViewer.pull'))).transform.getTranslation().x, 0);
    Color bg() => tester.widget<Scaffold>(find.descendant(of: viewer, matching: find.byType(Scaffold)).first).backgroundColor!;
    expect(pull(), Offset.zero);
    final g = await tester.startGesture(center);
    for (var i = 0; i < 4; i++) {
      await g.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(pull().dx, greaterThan(0), reason: '端の先へ引いたぶん付いてくる');
    expect(pull().dx, lessThan(40), reason: 'ゴムのように重い');
    expect(bg().a, lessThan(1), reason: '背景が薄くなる');
    await g.up();
    await tester.pumpAndSettle();
    expect(viewer, findsOneWidget, reason: '閉じる距離に届いていない');
    expect(pull(), Offset.zero, reason: '戻る');
    expect(bg().a, 1);
  });

  testWidgets('バナーのタップも全画面表示(タイル単体)', (tester) async {
    var banner = 0;
    var avatar = 0;
    final p = UserProfile(summary: bobUser, bannerUrl: Uri.parse('https://example.test/banner.png'));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: RasqUserTileLarge(profile: p, onBannerTap: () => banner++, onAvatarTap: () => avatar++))));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('バナー画像'));
    await tester.tap(find.byType(RasqAvatar));
    expect((banner, avatar), (1, 1));
  });

  testWidgets('プロフィール画像の全画面にも全画面表示プラグイン (D-178): viewer.open に画像が渡り、重ねが描かれ、閉じると viewer.close', (tester) async {
    late FakeSlotRuntime rt;
    fakes['qr'] = () => rt = FakeSlotRuntime(
          manifest: {'id': 't.qr', 'name': 'QR', 'version': '0.1.0', 'kind': 'action', 'slots': ['viewer.overlay'], 'permissions': ['fow.widget']},
          handler: (self, fn, args) => fn == 'viewer.open' ? {'root': {'t': 'Text', 'k': 'hit', 'p': {'text': 'QR あり'}}} : null,
        );
    final c = await pump(tester, (v) => [Post(id: 'p1', account: v, author: bobUser, createdAt: DateTime(2026, 9, 1), body: 'こんにちは')]);
    await c.read(slotPluginsProvider.notifier).register('fake:qr', bytes: Uint8List.fromList('qr'.codeUnits));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ボブ').first);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(RasqUserTileLarge), matching: find.byType(RasqAvatar)).first);
    await tester.pumpAndSettle();
    // 画像の復号は本物の非同期。
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    final open = rt.calls.where((x) => x.$1 == 'viewer.open').single.$2;
    expect(open['url'], 'https://example.test/bob.png');
    expect(open['width'], 1);
    expect(open['height'], 1);
    expect(open['bytesB64'], isNotNull);
    expect(find.descendant(of: find.byType(ProfileImageViewerScreen), matching: find.byType(RrlRenderer)), findsOneWidget);
    expect(find.text('QR あり'), findsOneWidget);
    await tester.tap(find.byTooltip('戻る'));
    await tester.pumpAndSettle();
    expect(rt.calls.where((x) => x.$1 == 'viewer.close').single.$2['token'], open['token']);
  });
}
