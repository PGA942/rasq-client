import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_client/backend/rasq_account_page_api.dart';
import 'package:rasq_client/features/post/repost_policy.dart';
import 'package:rasq_client/features/profile/rasq_account_page_screen.dart' show rasqProfileRepostVerdict;
import 'package:rasq_client/features/swing/osp/swing_osp_band.dart';
import 'package:rasq_client/features/swing/osp/swing_osp_io.dart';
import 'package:rasq_client/features/swing/osp/swing_osp_player.dart';
import 'package:rasq_client/features/swing/osp/swing_osp_runtime.dart';
import 'package:rasq_client/features/swing/osp/swing_osp_scene.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_models/rasq_models.dart';

/// Swing OSP の再生 (D-894): 動きの規則・投稿からの集め方・動画用の 8px の帯・再生の画面。あわせて RASQ アカウントの共有の判定。
void main() {
  const p = OspPoint.new;
  const acc = AccountId(kind: SnsKind.misskey, instance: 'misskey.test', handle: 'me');

  // 舞台は正方形(縦横の単位が同じ)。
  OspRuntime runtime(SwingOspScene scene, {List<OspAction>? out}) => OspRuntime(scene, aspect: 1, onExternal: out?.add)..start();

  test('軌道に沿ったスワイプ: 前だけ・終点・接線の向き', () {
    final rt = runtime(SwingOspScene(
      objects: const [OspObject(source: OspSource(OspSourceKind.attachment, 1), position: OspPoint(0, 2048), swipe: OspSwipe.forward, path: 1, followTangent: true, size: 64)],
      paths: [OspPath(start: p(0, 2048), segments: [OspSegment.line(p(4095, 2048))])],
      scripts: [OspScript(trigger: OspTrigger.pathEnd, a: 0, actions: [OspAction(OspOp.openLink, [0])])],
    ), out: []);
    final o = rt.objects.single;
    expect(o.position.dx, closeTo(0, 1e-6));
    rt.dragStart(0);
    rt.dragUpdate(0, const Offset(0.3, 0.2));
    expect(o.position.dx, closeTo(0.3, 0.01), reason: '縦の動きは接線に写らない');
    expect(o.position.dy, closeTo(0.5, 0.001));
    rt.dragUpdate(0, const Offset(-0.2, 0));
    expect(o.position.dx, closeTo(0.3, 0.01), reason: '前だけ');
    rt.dragUpdate(0, const Offset(2, 0));
    expect(o.t, 1);
    expect(rt.log, ['pathEnd(0,0)#0']);
    rt.dragUpdate(0, const Offset(0.1, 0));
    expect(rt.log, hasLength(1), reason: '終点に着いた瞬間だけ');
  });

  test('ぶつかる → 出す・制御点(1 回だけ)・呼び出しは時間で動く', () {
    final out = <OspAction>[];
    final rt = runtime(SwingOspScene(
      objects: const [
        OspObject(source: OspSource(OspSourceKind.attachment, 1), position: OspPoint(400, 400), swipe: OspSwipe.free, size: 96),
        OspObject(source: OspSource(OspSourceKind.attachment, 2), position: OspPoint(3600, 400), size: 96),
        OspObject(source: OspSource(OspSourceKind.poll, 0), position: OspPoint(2048, 3600), visible: false, size: 96),
      ],
      controls: const [OspControl(position: OspPoint(400, 3600), radius: 20)],
      scripts: [
        OspScript(trigger: OspTrigger.collide, a: 0, b: 1, actions: [OspAction(OspOp.show, [2])]),
        OspScript(trigger: OspTrigger.touchControl, a: 0, b: 0, once: true, actions: [OspAction.summon(1, p(2048, 2048)), OspAction(OspOp.vote, [0])]),
        OspScript(trigger: OspTrigger.tap, a: 2, actions: [OspAction(OspOp.hide, [2])]),
      ],
    ), out: out);
    expect(rt.objects[2].visible, isFalse);
    rt.dragStart(0);
    rt.dragUpdate(0, const Offset(0.78, 0));
    expect(rt.objects[2].visible, isTrue, reason: 'ぶつかって出た');
    rt.tap(2);
    expect(rt.objects[2].visible, isFalse);
    // 下の制御点へ → 1 を真ん中へ呼び出し、投票は外へ。
    rt.dragUpdate(0, const Offset(-0.78, 0.78));
    rt.dragEnd(0);
    expect(out.map((a) => a.op), [OspOp.vote]);
    for (var k = 0; k < 60 && rt.tick(1 / 30); k++) {}
    expect(rt.objects[1].position.dx, closeTo(0.5, 0.01));
    rt.dragStart(0);
    rt.dragUpdate(0, const Offset(0.3, 0));
    rt.dragUpdate(0, const Offset(-0.3, 0));
    expect(out, hasLength(1), reason: '1 回だけのスクリプトは繰り返さない');
  });

  test('自由に動かしたものは離すと軌道へ戻る・軌道を消すと動かない', () {
    final rt = runtime(SwingOspScene(
      objects: const [
        OspObject(source: OspSource(OspSourceKind.attachment, 1), position: OspPoint(0, 0), swipe: OspSwipe.free, path: 1),
        OspObject(source: OspSource(OspSourceKind.attachment, 2), position: OspPoint(0, 4095), swipe: OspSwipe.both, path: 1),
      ],
      paths: [OspPath(start: p(0, 2048), segments: [OspSegment.line(p(4095, 2048))])],
      scripts: [OspScript(trigger: OspTrigger.release, a: 0, actions: [OspAction(OspOp.pathOff, [1])])],
    ));
    expect(rt.objects[1].position.dy, closeTo(0.5, 0.001), reason: '初めから軌道に乗せる');
    rt.dragStart(0);
    rt.dragUpdate(0, const Offset(0.6, 0.1));
    rt.dragEnd(0);
    for (var k = 0; k < 60 && rt.tick(1 / 30); k++) {}
    expect(rt.objects[0].position.dy, closeTo(0.5, 0.01));
    expect(rt.pathActive.single, isFalse);
    final before = rt.objects[1].position;
    rt.dragStart(1);
    rt.dragUpdate(1, const Offset(0.3, 0));
    expect(rt.objects[1].position, before, reason: '軌道が消えたら軌道のものは動かない');
  });

  test('ベジェの軌道の長さと接線', () {
    final g = OspPathGeometry(OspPath(start: p(0, 0), segments: const [OspSegment.cubic(OspPoint(0, 4095), OspPoint(4095, 4095), OspPoint(4095, 0))]), 1);
    expect(g.pointAt(0), const Offset(0, 0));
    expect(g.pointAt(1).dx, closeTo(1, 1e-6));
    expect(g.tangentAt(0).dy, greaterThan(0.99), reason: '始点では下向き');
    expect(g.pointAt(0.5).dy, closeTo(0.75, 0.01));
    expect(g.nearestT(const Offset(0.5, 0.8)), closeTo(0.5, 0.02));
  });

  Post post({String body = '', List<MediaItem> media = const [], String? linkUrl}) => Post(
        id: 'p1',
        account: acc,
        author: UserSummary(id: 'u1', account: acc, displayName: '作者'),
        createdAt: DateTime(2026, 12, 11),
        body: body,
        media: media,
        linkUrl: linkUrl == null ? null : Uri.parse(linkUrl),
      );

  test('見つけ方と、本文のリンクの順', () {
    final m = MediaItem(id: 'm', type: MediaType.image, url: Uri.parse('https://example.test/a.jpg'), width: 1024);
    expect(mayCarrySwingOsp(post(media: [m])), isTrue);
    expect(mayCarrySwingOsp(post(media: [MediaItem(id: 'm', type: MediaType.image, url: Uri.parse('https://example.test/a.jpg'), width: 2000)])), isFalse);
    expect(mayCarrySwingOsp(post(body: '📡Swing OSP で作った', media: [MediaItem(id: 'm', type: MediaType.video, url: Uri.parse('https://example.test/a.mp4'))])), isTrue);
    expect(mayCarrySwingOsp(post(body: 'Swing OSP')), isFalse, reason: '添付が無ければ舞台が無い');
    final links = ospPostLinks(post(body: 'まず https://a.example/x 次に @someone と #tag 、 https://b.example/y と https://a.example/x', linkUrl: 'https://c.example/z'));
    expect(links.map((u) => u.host), ['a.example', 'b.example', 'c.example']);
  });

  test('動画用の 8px の帯: 半分以下に縮めて JPEG にしても読める', () {
    final scene = SwingOspScene(objects: [for (var i = 0; i < 10; i++) OspObject(source: OspSource(OspSourceKind.attachment, i % 4), position: p(i * 400, 4000 - i * 400))]);
    final rnd = math.Random(4);
    final stage = img.Image(width: ospBandWidth, height: 576, numChannels: 4);
    for (final px in stage) {
      px
        ..r = rnd.nextInt(256)
        ..g = rnd.nextInt(256)
        ..b = 100
        ..a = 255;
    }
    final (rgba, h) = ospAppendBand(stage.getBytes(order: img.ChannelOrder.rgba), 576, scene.encode(), cell: OspCell.video);
    var im = img.Image.fromBytes(width: ospBandWidth, height: h, bytes: rgba.buffer, numChannels: 4);
    im = img.copyResize(im, width: 480, interpolation: img.Interpolation.average);
    final back = img.decodeJpg(img.encodeJpg(im, quality: 70, chroma: img.JpegChroma.yuv420))!.convert(numChannels: 4);
    final band = ospReadBand(back.getBytes(order: img.ChannelOrder.rgba), back.width, back.height);
    expect(band?.cell, OspCell.video);
    expect(band?.scene, scene);
    expect(band!.stageAspect, closeTo(1024 / 576, 0.02));
  });

  test('RASQ アカウントの共有: SNS に聞かず、手元のプロフィールと固定投稿で決める', () {
    const plain = RasqPublicProfile(id: 'a', handle: 'xepos', displayName: 'Xepos', bio: 'よろしく');
    expect(rasqProfileRepostVerdict(plain, const []), RepostVerdict.allowed);
    expect(rasqProfileRepostVerdict(plain, const ['無断転載禁止です']), RepostVerdict.prohibited);
    expect(rasqProfileRepostVerdict(const RasqPublicProfile(id: 'a', handle: 'x', displayName: 'X', bio: '画像の無断使用・転載禁止'), const []), RepostVerdict.prohibited);
  });

  testWidgets('再生の画面: 読んだ帯の置くものを出し、タップでスクリプトが動く', (tester) async {
    final scene = SwingOspScene(
      objects: const [
        OspObject(source: OspSource(OspSourceKind.attachment, 1), position: OspPoint(1024, 2048), size: 128),
        OspObject(source: OspSource(OspSourceKind.thread, 0), position: OspPoint(3072, 2048), size: 128, visible: false),
      ],
      scripts: [OspScript(trigger: OspTrigger.tap, a: 0, actions: [OspAction(OspOp.show, [1])])],
    );
    final band = SwingOspBand(scene: scene, stageHeight: 768, rows: 6, imageWidth: 1024, imageHeight: 792);
    final media = [
      MediaItem(id: 'm0', type: MediaType.image, url: Uri.parse('https://example.test/stage.jpg'), width: 1024),
      MediaItem(id: 'm1', type: MediaType.image, url: Uri.parse('https://example.test/one.jpg')),
    ];
    await tester.pumpWidget(ProviderScope(
      overrides: [swingOspThreadProvider.overrideWith((ref, p) async => const <Post>[])],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ja'),
        home: SwingOspPlayerScreen(post: post(media: media), band: band),
      ),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('swingOsp.object.0')), findsOneWidget);
    expect(find.byKey(const ValueKey('swingOsp.object.1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('swingOsp.object.0')));
    await tester.pump();
    expect(find.byKey(const ValueKey('swingOsp.object.1')), findsOneWidget);
    expect(find.byKey(const ValueKey('swingOsp.thumb.thread.0')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

