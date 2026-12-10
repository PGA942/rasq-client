import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/ads/export_ad.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_effects.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_render.dart' show plusEditBuiltinSpec;
import 'package:rasq_client/features/media/plusedit/plusedit_screen.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_shapes.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

// D-748〜D-750: 図形(インフィル・角丸ドーナツ・多角形・多角星・3D)、色の HSV / RGB、手で打つ値の上限、グループ制御、広告の枠の高さ。
void main() {
  Future<ByteDataView> draw(WidgetTester tester, String id, Map<String, double> params, {int size = 100}) async {
    final spec = plusEditBuiltinSpec(id)!;
    // 半径を渡したら半径で描く(D-766 から既定は横幅 / 高さ)。
    final p = {for (final ps in spec.params) ps.name: ps.value, if (params.containsKey('radius')) 'sizeMode': 1.0, ...params};
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec)..drawRect(Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()), Paint()..color = Colors.black);
    plusEditPaintShape(id, canvas, Size(size.toDouble(), size.toDouble()), p);
    final img = (await tester.runAsync(() => rec.endRecording().toImage(size, size)))!;
    final data = (await tester.runAsync(() => img.toByteData(format: ui.ImageByteFormat.rawRgba)))!;
    return ByteDataView(data, size);
  }

  testWidgets('扇形のインフィル: 0 は描かない、増やすと円弧から中心へ、最大で塗りつぶし', (tester) async {
    const base = {'radius': 0.45, 'angle': 360.0, 'cx': 0.5, 'cy': 0.5};
    final none = await draw(tester, 'fan', {...base, 'infill': 0});
    expect(none.lit(50, 50) || none.lit(50, 8), isFalse, reason: '0 = 描かない');
    // 短い辺 100 → 1080 基準で 108 = 10px の帯。
    final band = await draw(tester, 'fan', {...base, 'infill': 108});
    expect(band.lit(50, 8), isTrue, reason: '円弧のそば(外側から 10px の内)は色');
    expect(band.lit(50, 50), isFalse, reason: '中心は空');
    final full = await draw(tester, 'fan', {...base, 'infill': plusEditInfillMax});
    expect(full.lit(50, 50), isTrue);
  });

  testWidgets('どの図形にも横幅 / 高さ (D-766): 横長に伸ばすと横の端は色、縦の端は空', (tester) async {
    for (final id in plusEditShapeIds) {
      final spec = plusEditBuiltinSpec(id)!;
      expect(spec.param('width'), isNotNull, reason: id);
      expect(spec.param('aspectLock')!.button, isTrue, reason: id);
    }
    final wide = await draw(tester, 'fan', {'angle': 360, 'width': 0.9, 'height': 0.2});
    expect(wide.lit(90, 50), isTrue, reason: '横は 0.45 まで');
    expect(wide.lit(50, 80), isFalse, reason: '縦は 0.1 まで');
    final tall = await draw(tester, 'fan', {'angle': 360, 'sizeMode': 1, 'radius': 0.45, 'aspect': 0.25});
    expect(tall.lit(50, 90), isTrue);
    expect(tall.lit(85, 50), isFalse);
  });

  testWidgets('角丸ドーナツ・多角形・多角星: 外側の輪郭から内へ太る。3D は陰の付いた面', (tester) async {
    final donut = await draw(tester, 'donut', {'radius': 0.45, 'angle': 360, 'innerRadius': 0.5});
    expect(donut.lit(50, 50), isFalse, reason: '穴');
    expect(donut.lit(50, 12), isTrue, reason: '輪');
    final poly = await draw(tester, 'polygon', {'radius': 0.45, 'sides': 4, 'cornerRadius': 0.4});
    expect(poly.lit(50, 50), isTrue);
    final ring = await draw(tester, 'polygon', {'radius': 0.45, 'sides': 6, 'infill': 108});
    expect(ring.lit(50, 50), isFalse, reason: '内は空(輪郭から 10px だけ)');
    final star = await draw(tester, 'star', {'radius': 0.45, 'sides': 5, 'innerRadius': 0.4});
    expect(star.lit(50, 50), isTrue);
    for (final id in ['cylinder3d', 'prism3d', 'cone3d', 'star3d']) {
      final img = await draw(tester, id, {'radius': 0.3});
      expect(img.lit(50, 50), isTrue, reason: id);
    }
    // 光の当たり方で明るさが変わる(光源を反対へ)。
    final lit = await draw(tester, 'prism3d', {'radius': 0.3, 'lx': 0, 'ly': 0, 'lz': 2, 'ax': 0, 'ay': 0});
    final dark = await draw(tester, 'prism3d', {'radius': 0.3, 'lx': 0, 'ly': 0, 'lz': -2, 'ax': 0, 'ay': 0});
    expect(lit.sum(50, 50), greaterThan(dark.sum(50, 50)));
  });

  test('色: HSV / RGB のスライダーの値と、行き来の変換。角の丸めの多角形', () {
    expect(plusEditColorOf({'c1': 0, 'c2': 100, 'c3': 100}), const Color(0xFFFF0000));
    expect(plusEditColorOf({'colorMode': 1, 'c1': 0, 'c2': 255, 'c3': 0}), const Color(0xFF00FF00));
    expect(plusEditHsvToRgb(240, 100, 100), (0.0, 0.0, 255.0));
    expect(plusEditRgbToHsv(0, 0, 255), (240.0, 100.0, 100.0));
    final sq = plusEditRoundedPolygon(const [Offset(0, 0), Offset(10, 0), Offset(10, 10), Offset(0, 10)], 2);
    expect(sq.contains(const Offset(0.2, 0.2)), isFalse, reason: '角は丸めて欠ける');
    expect(sq.contains(const Offset(5, 5)), isTrue);
  });

  test('多角形の大きさ (D-757): 横幅 / 高さ、または縦横比 + 半径(長い方を半径に)', () {
    expect(plusEditShapeRadii(const {}, 100), (35.0, 35.0), reason: '既定は横幅 = 高さ = 0.7(半径 0.35 と同じ)');
    expect(plusEditShapeRadii(const {'width': 1, 'height': 0.5}, 100), (50.0, 25.0));
    expect(plusEditShapeRadii(const {'sizeMode': 1, 'radius': 0.4, 'aspect': 2}, 100), (40.0, 20.0));
    expect(plusEditShapeRadii(const {'sizeMode': 1, 'radius': 0.4, 'aspect': 0.5}, 100), (20.0, 40.0));
    final poly = plusEditShapeSpecs.firstWhere((x) => x.id == 'polygon');
    double v(String n) => n == 'sizeMode' ? 0 : 0;
    expect(poly.param('radius')!.visibleWith(v), isFalse);
    expect(poly.param('width')!.visibleWith(v), isTrue);
    expect(poly.param('aspectLock')!.button, isTrue);
  });

  test('色域オーバーライド: 既定は何も変えない。上書きの色・最大色域・グループの透明度', () {
    final id = plusEditColorOverrideMatrix(const {});
    expect([id[0], id[6], id[12], id[18]], [1.0, 1.0, 1.0, 1.0]);
    final m = plusEditColorOverrideMatrix(const {'or': 255, 'og': 0, 'ob': 255, 'maxB': 128, 'groupTransparency': 0.25});
    expect(m[0], 1.0);
    expect(m[6], 0.0, reason: '上書きの色の G が 0 → 緑は消える');
    expect(m[12], closeTo(128 / 255, 1e-9), reason: '最大色域');
    expect(m[18], 0.75);
    final half = plusEditColorOverrideMatrix(const {'og': 0, 'otransparency': 0.5});
    expect(half[6], closeTo(0.5, 1e-9), reason: '透明度ぶん薄める');
  });

  group('画面', () {
    late OverlayManager manager;
    Future<void> pump(WidgetTester tester, List<PlusEditObject> objects) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      manager = OverlayManager();
      await tester.pumpWidget(ProviderScope(
        overrides: [overlayManagerProvider.overrideWithValue(manager)],
        child: MaterialApp(
          theme: RasqTheme.light(),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: OverlayHost(manager: manager, child: PlusEditScreen(project: PlusEditProject(canvas: const Size(1280, 720), objects: objects), preview: (_, _, _) => const SizedBox())),
        ),
      ));
      await tester.pumpAndSettle();
    }

    Finder panelScroll() => find.descendant(of: find.byKey(const ValueKey('exedit.panel')), matching: find.byType(Scrollable)).first;
    Future<void> reveal(WidgetTester tester, Finder f, {double delta = 200}) async {
      await tester.scrollUntilVisible(f, delta, scrollable: panelScroll());
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
    }

    const shape = PlusEditObject(id: 's', kind: PlusEditKind.shape, layer: 0, start: Duration.zero, length: Duration(seconds: 4), name: '図形', effects: [PlusEditEffect(id: 'f', spec: 'fan', params: {'radius': PlusEditParam(0.3)})]);

    testWidgets('図形の種類を替えると同じ名前のパラメーターを引き継ぐ。色は RGB に切り替えると値も変換。角度は手で打てば範囲を超える', (tester) async {
      await pump(tester, [shape]);
      await tester.tap(find.byKey(const ValueKey('exedit.object.s')));
      await tester.pumpAndSettle();
      expect(find.text('扇形(図形)'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('exedit.shapeType.polygon')));
      await tester.pumpAndSettle();
      expect(find.text('角の数'), findsOneWidget);
      // 多角形の大きさ (D-757): 既定は横幅 / 高さ(半径は出さない)。スイッチで縦横比 + 半径に。
      expect(find.byKey(const ValueKey('exedit.param.f.width.value')), findsOneWidget);
      expect(find.byKey(const ValueKey('exedit.param.f.radius.value')), findsNothing);
      final sizeMode = find.byKey(const ValueKey('exedit.param.f.sizeMode'));
      await reveal(tester, sizeMode);
      await tester.tap(sizeMode);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('exedit.param.f.width.value')), findsNothing);
      expect(find.byKey(const ValueKey('exedit.param.f.aspect.value')), findsOneWidget);
      final radius = find.byKey(const ValueKey('exedit.param.f.radius.value'));
      await reveal(tester, radius);
      expect(find.descendant(of: radius, matching: find.text('216')), findsOneWidget, reason: '半径を引き継ぐ(0.3 × 短い辺 720 = 216 px、D-781)');

      // 色: HSV(200, 75, 95)→ RGB。
      final toggle = find.byKey(const ValueKey('exedit.param.f.colorMode'));
      await reveal(tester, toggle);
      // 「RGB {スイッチ} HSV」(D-757): 選んでいない側は薄い。
      double alphaOf(String side) => tester.widget<Text>(find.byKey(ValueKey('exedit.param.f.colorMode.$side'))).style!.color!.a;
      expect(alphaOf('left'), lessThan(alphaOf('right')), reason: 'HSV(右)を選んでいる');
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('赤 R'), findsOneWidget);
      expect(alphaOf('left'), greaterThan(alphaOf('right')), reason: 'RGB(左)に');
      final (r, g, b) = plusEditHsvToRgb(200, 75, 95);
      final c1 = find.byKey(const ValueKey('exedit.param.f.c1.value'));
      await reveal(tester, c1);
      expect(find.descendant(of: c1, matching: find.text('${r.round()}')), findsOneWidget);
      expect((g, b), isNot((0.0, 0.0)));

      // 向き(度): 手で 5000 → ±3276.7 に収める、0.1 刻み。
      final rot = find.byKey(const ValueKey('exedit.param.f.rotation.value'));
      await reveal(tester, rot, delta: -200);
      await tester.tap(rot);
      await tester.pumpAndSettle();
      expect(find.text('手で打つと ±3276.7 まで', findRichText: true), findsNothing);
      expect(find.textContaining('手で打つと ±3276.7 まで'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('exedit.value.from')), '5000.04');
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK').last);
      await tester.pumpAndSettle();
      expect(find.descendant(of: rot, matching: find.text('3276.7')), findsOneWidget);
    });

    testWidgets('多角形の比率の固定 (D-757): 鍵のボタンを押すと、横幅を変えたら高さも同じ割合で', (tester) async {
      const poly = PlusEditObject(id: 's', kind: PlusEditKind.shape, layer: 0, start: Duration.zero, length: Duration(seconds: 4), name: '図形', effects: [PlusEditEffect(id: 'f', spec: 'polygon', params: {'width': PlusEditParam(0.8), 'height': PlusEditParam(0.4)})]);
      await pump(tester, [poly]);
      await tester.tap(find.byKey(const ValueKey('exedit.object.s')));
      await tester.pumpAndSettle();
      final lock = find.byKey(const ValueKey('exedit.param.f.aspectLock'));
      await reveal(tester, lock);
      await tester.tap(lock);
      await tester.pumpAndSettle();
      final width = find.byKey(const ValueKey('exedit.param.f.width.value'));
      await reveal(tester, width, delta: -200);
      await tester.tap(width);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('exedit.value.from')), '1152');
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK').last);
      await tester.pumpAndSettle();
      final height = find.byKey(const ValueKey('exedit.param.f.height.value'));
      await reveal(tester, height);
      expect(find.descendant(of: height, matching: find.text('576')), findsOneWidget, reason: '0.4 × 2 = 0.8 → 576 px');
    });

    testWidgets('グループ制御: 配下のレイヤーに灰色の場所。移動と色域オーバーライドはグループにだけ', (tester) async {
      const g = PlusEditObject(id: 'g', kind: PlusEditKind.group, layer: 0, start: Duration(seconds: 1), length: Duration(seconds: 2), name: 'グループ制御', groupLayers: 2);
      const v = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 1, start: Duration.zero, length: Duration(seconds: 4), path: '/tmp/v.mp4', name: 'v.mp4');
      await pump(tester, [g, v]);
      final area = tester.getRect(find.byKey(const ValueKey('exedit.groupArea.g')));
      final bar = tester.getRect(find.byKey(const ValueKey('exedit.object.g')));
      expect(area.left, closeTo(bar.left, 1));
      expect(area.width, closeTo(bar.width, 1));
      expect(area.top, greaterThan(bar.bottom - 1), reason: '帯の下');
      expect(area.height, closeTo(44 * 2, 1), reason: '配下の 2 レイヤー');

      Future<void> search(String id) async {
        await tester.tap(find.byKey(ValueKey('exedit.object.$id')));
        await tester.pumpAndSettle();
        await reveal(tester, find.byKey(const ValueKey('exedit.addEffect')));
        await tester.tap(find.byKey(const ValueKey('exedit.addEffect')));
        await tester.pumpAndSettle();
      }

      await search('g');
      expect(find.byKey(const ValueKey('exedit.pick.groupMove')), findsOneWidget);
      expect(find.byKey(const ValueKey('exedit.pick.colorOverride')), findsOneWidget);
      manager.close('exedit.effectSearch');
      manager.close('exedit.object', result: true);
      await tester.pumpAndSettle();
      await search('v');
      expect(find.byKey(const ValueKey('exedit.pick.groupMove')), findsNothing, reason: 'グループだけ');
      expect(find.byKey(const ValueKey('exedit.pick.colorOverride')), findsNothing);
    });
  });

  testWidgets('広告の枠 (D-748): 上の余白と「広告」の文字のぶんを引いた高さを広告に頼み、枠の高さに収まる', (tester) async {
    final sdk = _FakeAdSdk();
    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = errors.add;
    try {
      await tester.pumpWidget(ProviderScope(
        overrides: [
          exportAdSdkProvider.overrideWithValue(sdk),
          exportAdNetworkProvider.overrideWithValue(ExportAdNetwork.admob),
          exportAdAllowedProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: const Scaffold(body: Center(child: SizedBox(width: 360, height: 100, child: ExportAdSlot(maxHeight: 100)))),
        ),
      ));
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = old;
    }
    expect(sdk.asked, lessThan(100));
    expect(sdk.asked, greaterThan(50));
    expect(errors, isEmpty, reason: 'はみ出さない');
    expect(tester.getSize(find.byKey(exportAdSlotKey)).height, lessThanOrEqualTo(100));
  });
}

class ByteDataView {
  ByteDataView(this.data, this.size);
  final ByteData data;
  final int size;
  int sum(int x, int y) => data.getUint8((y * size + x) * 4) + data.getUint8((y * size + x) * 4 + 1) + data.getUint8((y * size + x) * 4 + 2);
  bool lit(int x, int y) => sum(x, y) > 60;
}

class _FakeAdSdk implements ExportAdSdk {
  double asked = 0;
  @override
  Widget buildAd({required ExportAdNetwork network, required ExportAdConfig config, required double width, double maxHeight = 250, required VoidCallback onLoaded, required VoidCallback onFailed}) {
    asked = maxHeight;
    scheduleMicrotask(onLoaded);
    return SizedBox(width: width, height: maxHeight, child: const ColoredBox(color: Colors.green));
  }

  @override
  Future<bool> loadFullscreen({required ExportAdNetwork network, required ExportAdConfig config}) async => false;

  @override
  Future<bool> showFullscreen() async => false;
}
