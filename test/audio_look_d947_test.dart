import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/audio_visualizer_fow.dart';
import 'package:rasq_client/features/media/audio_visualizer_video.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_audio.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_effects.dart' show plusEditBuiltinEffects;
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_shapes.dart' show plusEditPaintShape;
import 'package:rasq_overlay/rasq_overlay.dart';

/// D-947 PlusEdit の音声のオブジェクト / D-948 音声書き出しの見た目(色・線・書体・背景の画像と効果)。
void main() {
  Future<ByteData> paint(Size size, void Function(Canvas) draw) async {
    final rec = ui.PictureRecorder();
    draw(Canvas(rec));
    final img = await rec.endRecording().toImage(size.width.round(), size.height.round());
    final data = (await img.toByteData())!;
    img.dispose();
    return data;
  }

  int count(ByteData d, bool Function(int r, int g, int b, int a) test) {
    var n = 0;
    for (var o = 0; o < d.lengthInBytes; o += 4) {
      if (test(d.getUint8(o), d.getUint8(o + 1), d.getUint8(o + 2), d.getUint8(o + 3))) n++;
    }
    return n;
  }

  List<int> px(ByteData d, int width, int x, int y) {
    final o = (y * width + x) * 4;
    return [d.getUint8(o), d.getUint8(o + 1), d.getUint8(o + 2), d.getUint8(o + 3)];
  }

  // 赤 = HSV(0, 100, 100)。
  const red = {'colorMode': 0.0, 'c1': 0.0, 'c2': 100.0, 'c3': 100.0};

  group('D-947 音声のオブジェクト', () {
    test('3 つとも図形の効果として宣言されている', () {
      for (final id in plusEditAudioShapeIds) {
        expect(plusEditBuiltinEffects.where((s) => s.id == id), hasLength(1), reason: id);
      }
    });

    test('波形: 音が大きいほど塗る所が増える。音が無ければ(対称の形で)ほとんど描かない', () async {
      const size = Size(320, 180);
      Future<int> inked(List<double> spectrum, {double style = 0}) async {
        final d = await paint(size, (c) => plusEditPaintShape('audioWave', c, size, {...red, 'style': style, 'bands': 16, 'width': 1.6, 'height': 0.8, 'cx': 0.5, 'cy': 0.5}, audio: PlusEditAudioFrame.fixed(spectrum, 0)));
        return count(d, (r, g, b, a) => a > 0 && r > 128);
      }

      final quiet = await inked(List.filled(16, 0.05));
      final loud = await inked(List.filled(16, 0.9));
      expect(loud, greaterThan(quiet * 4));
      expect(await inked(List.filled(16, 0.0)), lessThan(quiet));
      expect(await inked(List.filled(16, 0.6), style: 2), greaterThan(0), reason: '線の形');
    });

    test('シークバー: 位置まで色、その先は薄い溝', () async {
      const size = Size(400, 100);
      final d = await paint(size, (c) => plusEditPaintShape('audioSeek', c, size, {...red, 'thickness': 0.1, 'knob': 0, 'track': 0.3, 'width': 3.6, 'height': 0.5, 'cx': 0.5, 'cy': 0.5}, audio: PlusEditAudioFrame.fixed(const [], 0.5)));
      final done = px(d, 400, 100, 50), rest = px(d, 400, 300, 50);
      expect(done[0], 255);
      expect(done[3], 255);
      expect(rest[3], lessThan(120), reason: '溝は薄い');
    });

    test('アイコン: 振れ幅で大きくなる(脈打つ)', () async {
      const size = Size(200, 200);
      Future<int> area(double v) async {
        final d = await paint(size, (c) => plusEditPaintShape('audioIcon', c, size, {...red, 'pulse': 1, 'cornerRadius': 0, 'width': 0.5, 'height': 0.5, 'cx': 0.5, 'cy': 0.5}, audio: PlusEditAudioFrame.fixed(List.filled(32, v), 0)));
        return count(d, (r, g, b, a) => a > 0);
      }

      expect(await area(0.9), greaterThan(await area(0)));
    });

    test('合わせる音: その時刻に鳴っている音声のオブジェクト(位置はオブジェクトの中)', () {
      final pcm = AudioPcm(samples: Int16List.fromList([for (var i = 0; i < 24000 * 4; i++) (math.sin(i * 2 * math.pi * 440 / 24000) * 20000).round()]), sampleRate: 24000);
      PlusEditAudioMeters.debugPut('/a.wav', pcm);
      final project = PlusEditProject(canvas: const Size(1280, 720), objects: [
        PlusEditObject(id: 'a', kind: PlusEditKind.audio, layer: 0, start: const Duration(seconds: 1), length: const Duration(seconds: 2), path: '/a.wav'),
        PlusEditObject(id: 'w', kind: PlusEditKind.shape, layer: 1, start: Duration.zero, length: const Duration(seconds: 4), effects: [PlusEditEffect(id: 'e', spec: 'audioWave')]),
      ]);
      expect(PlusEditAudioMeters.needed(project), isTrue);
      expect(PlusEditAudioMeters.frameAt(project, const Duration(milliseconds: 500)), isNull, reason: 'まだ鳴っていない');
      final f = PlusEditAudioMeters.frameAt(project, const Duration(seconds: 2))!;
      expect(f.progress, closeTo(0.5, 1e-6));
      expect(f.level, greaterThan(0.05));
    });
  });

  group('D-948 音声書き出しの見た目', () {
    test('設定: 線 / 書体 / 背景の画像と効果を保存して戻せる', () {
      final c = const AudioVisualizerConfig().copyWith(lineWidth: 2.5, lineCap: AudioVisualizerCap.butt, font: AudioVisualizerFont.file, fontPath: '/keep/font_1.ttf', backgroundImagePath: '/keep/bgimg_1.png', backgroundEffect: AudioBackgroundEffect.blocks, blockNoiseMono: true, effectStrength: 0.8, barColor: const Color(0xFF123456));
      final back = AudioVisualizerConfig.decode(jsonEncode(c.toJson()));
      expect(back, c);
      expect(back.fontFamily, audioVisualizerFontFamily('/keep/font_1.ttf'));
      expect(const AudioVisualizerConfig().copyWith(lineWidth: 99).lineWidth, 3);
      expect(const AudioVisualizerConfig().copyWith(backgroundImagePath: '/x').copyWith(clearBackgroundImage: true).backgroundImagePath, isNull);
    });

    test('線の幅: 棒が太くなる。端が角なら丸より塗る所が多い', () async {
      const size = Size(640, 360);
      final spectrum = List.filled(16, 0.6);
      Future<int> inked(AudioVisualizerConfig c) async {
        final d = await paint(size, (canvas) => paintAudioFrame(canvas, size, spectrum: spectrum, progress: 0, config: c.copyWith(left: AudioVisualizerLeft.none, barColor: const Color(0xFFFF0000), style: AudioVisualizerStyle.bars)));
        return count(d, (r, g, b, a) => r > 200 && g < 50);
      }

      final thin = await inked(const AudioVisualizerConfig().copyWith(lineWidth: 0.5));
      final thick = await inked(const AudioVisualizerConfig().copyWith(lineWidth: 1.4));
      expect(thick, greaterThan(thin * 2));
      expect(await inked(const AudioVisualizerConfig().copyWith(lineWidth: 1.4, lineCap: AudioVisualizerCap.square)), greaterThan(thick));
    });

    test('背景の効果: 振れ幅で変わる(ブロックノイズは音が大きいほど大きく・多く、グリッチは色がずれる、揺れは動く)', () async {
      const size = Size(320, 180);
      // 左半分が白、右半分が黒の背景の画像。
      final bg = await () async {
        final rec = ui.PictureRecorder();
        Canvas(rec)
          ..drawRect(const Rect.fromLTWH(0, 0, 160, 180), Paint()..color = const Color(0xFFFFFFFF))
          ..drawRect(const Rect.fromLTWH(160, 0, 160, 180), Paint()..color = const Color(0xFF000000));
        return rec.endRecording().toImage(320, 180);
      }();
      Future<ByteData> frame(AudioBackgroundEffect e, double level, {bool mono = false, double time = 1}) => paint(size, (canvas) => paintAudioFrame(canvas, size, spectrum: List.filled(16, level), progress: 0, background: bg, time: time, config: const AudioVisualizerConfig().copyWith(left: AudioVisualizerLeft.none, backgroundDim: 0, backgroundEffect: e, blockNoiseMono: mono, effectStrength: 1)));
      int diff(ByteData a, ByteData b) {
        var n = 0;
        for (var o = 0; o < a.lengthInBytes; o += 4) {
          if ((a.getUint8(o) - b.getUint8(o)).abs() + (a.getUint8(o + 1) - b.getUint8(o + 1)).abs() + (a.getUint8(o + 2) - b.getUint8(o + 2)).abs() > 30) n++;
        }
        return n;
      }

      // 同じ音(波形が同じ)の効果なしと比べる。
      final quietBlocks = await frame(AudioBackgroundEffect.blocks, 0.05);
      final loudBlocks = await frame(AudioBackgroundEffect.blocks, 0.9);
      expect(diff(await frame(AudioBackgroundEffect.none, 0.9), loudBlocks), greaterThan(diff(await frame(AudioBackgroundEffect.none, 0.05), quietBlocks) * 2));
      // 3 色: 赤 / 緑 / 青に寄ったブロックで色の付いた画素が増える。白黒: 増えない(色が付いているのは波形とシークバーだけ)。
      bool colored(int r, int g, int b, int a) => (r - g).abs() > 40 || (g - b).abs() > 40;
      final base = count(await frame(AudioBackgroundEffect.none, 0.9), colored);
      expect(count(loudBlocks, colored), greaterThan(base + 500));
      final mono = await frame(AudioBackgroundEffect.blocks, 0.9, mono: true);
      expect(count(mono, colored), lessThanOrEqualTo(base));
      // グリッチ: 白と黒の境目に色(赤 / 青)のにじみが出る。
      final glitch = await frame(AudioBackgroundEffect.glitch, 0.9);
      expect(count(glitch, (r, g, b, a) => (r - b).abs() > 100), greaterThan(0));
      // 揺れ: 時刻で位置が変わる。
      expect(diff(await frame(AudioBackgroundEffect.shake, 0.9, time: 1), await frame(AudioBackgroundEffect.shake, 0.9, time: 2)), greaterThan(0));
      bg.dispose();
    });

    testWidgets('設定 FOW: 色の行の右端にカラーピッカー、背景の画像を選ぶと効果の項目が出る', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final manager = OverlayManager();
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: OverlayHost(manager: manager, child: const SizedBox.expand()))));
      final future = showAudioVisualizerFow(manager, initial: const AudioVisualizerConfig(), pcm: null, position: Duration.zero, host: AudioVisualizerFowHost(pickBackgroundImage: () async => '/keep/bgimg_1.png'));
      await tester.pumpAndSettle();
      final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
      Future<void> tapKey(String key) async {
        await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 80, scrollable: list);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
      }

            await tester.scrollUntilVisible(find.byKey(const ValueKey('viz.bar.custom')), 80, scrollable: list);
      // 行の最後(同じ行なら右、折り返していれば次の行)。
      final custom = tester.getCenter(find.byKey(const ValueKey('viz.bar.custom'))), last = tester.getCenter(find.byKey(const ValueKey('viz.bar.ffffffff')));
      expect(custom.dy > last.dy + 1 || (custom.dy - last.dy).abs() < 1 && custom.dx > last.dx, isTrue);
      await tapKey('viz.cap.butt');
      expect(find.byKey(const ValueKey('viz.effect.blocks')), findsNothing, reason: '背景の絵が無ければ効果は出さない');
      await tapKey('viz.bgimage.pick');
      await tapKey('viz.effect.blocks');
      await tapKey('viz.blocks.mono');
      await tester.tap(find.text('決定'));
      await tester.pumpAndSettle();
      final c = (await future)!;
      expect((c.lineCap, c.backgroundImagePath, c.backgroundEffect, c.blockNoiseMono), (AudioVisualizerCap.butt, '/keep/bgimg_1.png', AudioBackgroundEffect.blocks, true));
    });
  });
}

