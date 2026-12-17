import 'dart:math' as math;
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'plusedit_audio.dart' show PlusEditAudioFrame, PlusEditAudioMeters;
import 'plusedit_effects.dart';
import 'plusedit_model.dart';
import 'plusedit_vector.dart';
import 'plusedit_shapes.dart' show plusEditPaintShape;

/// PlusEdit の描き方 (D-716 見本 / D-717 書き出し)。
///
/// - 見本: オブジェクトの見た目(動画の面 / 図形)を、効果どおりにウィジェットで包む([PlusEditEffectsPreview])。画面効果は
///   `ImageFilter.shader`、変形は `Transform`、図形は `CustomPaint`。(B) の wasm の画面効果は見本では掛けない(書き出しだけ)。
/// - 書き出し: 1 フレームずつ、レイヤーの順に Canvas で重ねて 1 枚の絵にする([renderPlusEditFrame])。

/// 組み込みのシェーダー(1 度だけ読む)。読めない環境(古い描画エンジンなど)では空。
class PlusEditShaders {
  PlusEditShaders._(this.programs);
  final Map<PlusEditShader, ui.FragmentProgram> programs;

  static Future<PlusEditShaders>? _loading;

  static Future<PlusEditShaders> load() => _loading ??= () async {
        final out = <PlusEditShader, ui.FragmentProgram>{};
        for (final s in PlusEditShader.values) {
          try {
            out[s] = await ui.FragmentProgram.fromAsset('shaders/plusedit_${s.name}.frag');
          } catch (e) {
            debugPrint('exedit: shader ${s.name}: $e');
          }
        }
        return PlusEditShaders._(out);
      }();

  static PlusEditShaders empty() => PlusEditShaders._(const {});
}

/// シェーダーの uniform を入れる(大きさのあと、宣言の順)。
void plusEditSetUniforms(ui.FragmentShader sh, PlusEditShader kind, Size size, Map<String, double> p, {double time = 0, Rect? region, bool imageFilter = false}) {
  sh
    ..setFloat(0, size.width)
    ..setFloat(1, size.height);
  final bounds = region ?? (Offset.zero & size);
  final area = size.isEmpty
      ? const [0.0, 0.0, 1.0, 1.0]
      : [bounds.left / size.width, bounds.top / size.height, bounds.width / size.width, bounds.height / size.height];
  final values = switch (kind) {
    PlusEditShader.edge => [p['strength'] ?? 1, p['threshold'] ?? 0.1, p['mix'] ?? 0],
    PlusEditShader.noise => [p['amount'] ?? 0.3, p['size'] ?? 2, p['mono'] ?? 1, time],
    PlusEditShader.chromatic => [...area, ..._chromaticOffsets(p), imageFilter ? 1.0 : 0.0],
    PlusEditShader.vignette => [...area, p['strength'] ?? 0.55, p['radius'] ?? 0.55, p['softness'] ?? 0.4, imageFilter ? 1.0 : 0.0],
  };
  for (var i = 0; i < values.length; i++) {
    sh.setFloat(2 + i, values[i]);
  }
}

List<double> _chromaticOffsets(Map<String, double> params) {
  if ((params['simple'] ?? 1) >= 0.5) {
    final angle = (params['angle'] ?? 0) * math.pi / 180;
    final distance = params['distance'] ?? 0.012;
    final x = math.cos(angle) * distance;
    final y = math.sin(angle) * distance;
    return [x, y, 0, 0, -x, -y];
  }
  return [
    params['rx'] ?? 0.012, params['ry'] ?? 0,
    params['gx'] ?? 0, params['gy'] ?? 0,
    params['bx'] ?? -0.012, params['by'] ?? 0,
  ];
}

/// 効果の宣言を引く(組み込み + プラグイン)。
typedef PlusEditSpecOf = PlusEditEffectSpec? Function(String id);

PlusEditEffectSpec? plusEditBuiltinSpec(String id) => plusEditBuiltinEffects.where((s) => s.id == id).firstOrNull;

/// 見本: [child](動画の面 / 図形)に、[effects] をかけて包む。[size] = 包むものの大きさ。
class PlusEditEffectsPreview extends StatelessWidget {
  const PlusEditEffectsPreview({super.key, required this.child, required this.effects, required this.size, required this.at, required this.specOf, this.shaders, this.curves = const {}, this.pluginMatrix, this.screenSize});

  /// 画面の大きさ(グループの移動は画面に対する割合、D-750)。null = [size]。
  final Size? screenSize;
  final Widget child;
  final List<(PlusEditEffect, PlusEditObject)> effects;
  final Size size;
  final Duration at;
  final PlusEditSpecOf specOf;
  final PlusEditShaders? shaders;
  final Map<String, List<double>> curves;

  /// プラグインの変形の、いまの行列(届いていなければ null = かけない、D-719)。
  final Matrix4? Function(PlusEditEffect effect)? pluginMatrix;

  @override
  Widget build(BuildContext context) {
    var w = child;
    for (final (e, owner) in effects) {
      final spec = specOf(e.spec);
      if (spec == null) continue;
      final p = e.valuesAt(owner.progressAt(at), spec, curves: curves);
      switch (spec.kind) {
        case PlusEditEffectKind.transform:
          if (spec.pluginId != null) {
            final m = pluginMatrix?.call(e);
            if (m != null) w = Transform(transform: m, child: w);
          } else if (spec.id == 'rotate3d') {
            w = Transform(transform: plusEditRotate3d(size, rx: p['rx'] ?? 0, ry: p['ry'] ?? 0, rz: p['rz'] ?? 0, perspective: p['perspective'] ?? 0.4), child: w);
          } else if (spec.id == 'groupMove') {
            final s = screenSize ?? size;
            w = Transform.translate(offset: Offset((p['dx'] ?? 0) * s.width, (p['dy'] ?? 0) * s.height), child: w);
          }
        case PlusEditEffectKind.pixel:
          if (spec.id == 'colorOverride') w = ColorFiltered(colorFilter: ColorFilter.matrix(plusEditColorOverrideMatrix(p)), child: w);
          if (!ui.ImageFilter.isShaderFilterSupported) continue;
          for (final sh in spec.shaders) {
            final program = shaders?.programs[sh];
            if (program == null) continue;
            final s = program.fragmentShader();
            plusEditSetUniforms(s, sh, size, p, time: at.inMilliseconds / 1000, imageFilter: true);
            w = ImageFiltered(imageFilter: ui.ImageFilter.shader(s), child: w);
          }
        case PlusEditEffectKind.shape:
          break; // 図形は中身([PlusEditShapePainter])。
      }
    }
    return w;
  }
}

/// 図形のオブジェクトの中身(配下の最初の図形の効果で描く)。
class PlusEditShapePainter extends CustomPainter {
  PlusEditShapePainter(this.object, this.at, this.specOf, {this.curves = const {}, this.pluginOps, this.audio});
  final PlusEditObject object;

  /// その時刻の音(音声のオブジェクト、D-947)。
  final PlusEditAudioFrame? audio;
  final Duration at;
  final PlusEditSpecOf specOf;
  final Map<String, List<double>> curves;
  final List<PlusEditDrawOp>? pluginOps;

  @override
  void paint(Canvas canvas, Size size) => paintPlusEditShape(canvas, size, object, at, specOf, curves: curves, pluginOps: pluginOps, audio: audio);

  @override
  bool shouldRepaint(PlusEditShapePainter old) => old.object != object || old.at != at || old.pluginOps != pluginOps || old.audio != audio;
}

void paintPlusEditShape(Canvas canvas, Size size, PlusEditObject o, Duration at, PlusEditSpecOf specOf, {Map<String, List<double>> curves = const {}, List<PlusEditDrawOp>? pluginOps, PlusEditAudioFrame? audio}) {
  for (final e in o.effects) {
    if (!e.enabled) continue;
    final spec = specOf(e.spec);
    if (spec?.kind != PlusEditEffectKind.shape) continue;
    final p = e.valuesAt(o.progressAt(at), spec, curves: curves);
    if (spec!.pluginId != null) {
      // プラグインの図形 (D-719): 命令で描く。
      for (final op in pluginOps ?? const <PlusEditDrawOp>[]) {
        op.paint(canvas, size);
      }
    } else {
      plusEditPaintShape(spec.id, canvas, size, p, audio: audio);
    }
    return;
  }
}

/// 図形のオブジェクトの、最初の図形の効果(プラグインかどうかを見る)。
(PlusEditEffect, PlusEditEffectSpec)? plusEditShapeEffect(PlusEditObject o, PlusEditSpecOf specOf) {
  for (final e in o.effects) {
    if (!e.enabled) continue;
    final spec = specOf(e.spec);
    if (spec?.kind == PlusEditEffectKind.shape) return (e, spec!);
  }
  return null;
}

/// プラグインに頼む口((B) 画面効果・変形・図形、D-718 / D-719)。無ければ組み込みだけ。
abstract class PlusEditPluginHooks {
  /// (B) 画面効果: RGBA を加工して返す(同じ大きさ)。書き出しだけ。
  Future<Uint8List?> pixels(PlusEditEffectSpec spec, Uint8List rgba, int width, int height, Map<String, double> params, double time);

  /// 変形: 画面の画素の座標にかける 4×4(列優先の 16 個)。
  Future<Matrix4?> transform(PlusEditEffectSpec spec, Size size, Map<String, double> params, double time);

  /// 図形: 描く命令。
  Future<List<PlusEditDrawOp>?> shape(PlusEditEffectSpec spec, Size size, Map<String, double> params, double time);
}

/// プラグインの図形の描く命令 (D-719)。座標は画面の幅 / 高さに対する割合、半径は短い辺に対する割合、角度は度。
/// `stroke` = 線の太さ(画素、0 = 塗る)、`color` = `#RRGGBB` / `#AARRGGBB`。
@immutable
class PlusEditDrawOp {
  const PlusEditDrawOp(this.op, this.v, {this.color = const Color(0xFFFFFFFF), this.stroke = 0});
  final String op;
  final Map<String, double> v;
  final Color color;
  final double stroke;

  static PlusEditDrawOp? fromJson(Object? j) {
    if (j is! Map || j['op'] is! String) return null;
    final op = j['op'] as String;
    if (!const {'fan', 'circle', 'rect', 'line'}.contains(op)) return null;
    Color color = const Color(0xFFFFFFFF);
    final c = j['color'];
    if (c is String && c.startsWith('#')) {
      final hex = c.substring(1);
      final n = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
      if (n != null && (hex.length == 6 || hex.length == 8)) color = Color(n);
    }
    return PlusEditDrawOp(
      op,
      {for (final e in j.entries) if (e.value is num) '${e.key}': (e.value as num).toDouble()},
      color: color,
      stroke: ((j['stroke'] as num?)?.toDouble() ?? 0).clamp(0, 200).toDouble(),
    );
  }

  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = stroke > 0 ? PaintingStyle.stroke : PaintingStyle.fill
      ..strokeWidth = stroke;
    double x(String k) => (v[k] ?? 0) * size.width;
    double y(String k) => (v[k] ?? 0) * size.height;
    final r = (v['r'] ?? 0) * (size.shortestSide);
    switch (op) {
      case 'circle':
        canvas.drawCircle(Offset(x('cx'), y('cy')), r, paint);
      case 'rect':
        canvas.drawRect(Rect.fromLTWH(x('x'), y('y'), x('w'), y('h')), paint);
      case 'line':
        canvas.drawLine(Offset(x('x1'), y('y1')), Offset(x('x2'), y('y2')), paint..style = PaintingStyle.stroke..strokeWidth = stroke <= 0 ? 1 : stroke);
      case 'fan':
        const deg = 3.141592653589793 / 180;
        final sweep = (v['sweep'] ?? 90).clamp(0, 360) * deg;
        final c = Offset(x('cx'), y('cy'));
        final path = sweep >= 2 * 3.141592653589793 - 1e-6
            ? (Path()..addOval(Rect.fromCircle(center: c, radius: r)))
            : (Path()
              ..moveTo(c.dx, c.dy)
              ..arcTo(Rect.fromCircle(center: c, radius: r), (v['start'] ?? 0) * deg, sweep, false)
              ..close());
        canvas.drawPath(path, paint);
    }
  }
}

/// 1 フレームを描く (D-717)。[frames] = その時刻の動画のオブジェクトの絵(id → 絵、まだ大きさを合わせていない)。
/// 返す絵は [out] の大きさ。
Future<ui.Image> renderPlusEditFrame({
  required PlusEditProject project,
  required Duration at,
  required Size out,
  required Map<String, ui.Image> frames,
  required PlusEditSpecOf specOf,
  PlusEditShaders? shaders,
  PlusEditPluginHooks? hooks,
  Map<String, List<double>> curves = const {},
  bool transparent = false,
}) async {
  final visible = [
    for (final o in project.objects)
      if (o.isVisual && o.start <= at && at < o.end) o,
  ]..sort((a, b) => a.layer != b.layer ? a.layer.compareTo(b.layer) : a.start.compareTo(b.start));
  final w = out.width.round(), h = out.height.round();
  // 音声のオブジェクト (D-947): その時刻の音(標本は書き出しの前に [PlusEditAudioMeters.prepare] で読んである)。
  final audio = PlusEditAudioMeters.frameAt(project, at);
  final rec = ui.PictureRecorder();
  // [transparent] (D-770): 地を黒で塗らない(通常の編集へ戻すときの透明な焼き込み)。
  final canvas = Canvas(rec, Offset.zero & out);
  if (!transparent) canvas.drawRect(Offset.zero & out, Paint()..color = Colors.black);
  for (final o in visible) {
    List<PlusEditDrawOp>? ops;
    if (o.kind == PlusEditKind.shape && hooks != null) {
      final se = plusEditShapeEffect(o, specOf);
      if (se != null && se.$2.pluginId != null) ops = await hooks.shape(se.$2, out, se.$1.valuesAt(o.progressAt(at), se.$2, curves: curves), at.inMilliseconds / 1000);
    }
    var layer = await _layerImage(o, at, out, frames[o.id], specOf, curves, ops, audio);
    if (layer == null) continue;
    final rect = o.rectAt(out, o.progressAt(at), curves: curves);
    final transforms = <Matrix4>[];
    // 色域オーバーライド (D-750): 重ねるときの色の行列(対角だけなので、掛け合わせる)。
    var tint = const [1.0, 1.0, 1.0, 1.0];
    for (final (e, owner) in project.effectsFor(o, at)) {
      final spec = specOf(e.spec);
      if (spec == null || spec.kind == PlusEditEffectKind.shape) continue;
      final p = e.valuesAt(owner.progressAt(at), spec, curves: curves);
      switch (spec.kind) {
        case PlusEditEffectKind.transform:
          if (spec.pluginId != null) {
            final m = await hooks?.transform(spec, out, p, at.inMilliseconds / 1000);
            if (m != null) transforms.add(m);
          } else if (spec.id == 'rotate3d') {
            transforms.add(plusEditRotate3d(out, rx: p['rx'] ?? 0, ry: p['ry'] ?? 0, rz: p['rz'] ?? 0, perspective: p['perspective'] ?? 0.4));
          } else if (spec.id == 'groupMove') {
            transforms.add(Matrix4.translationValues((p['dx'] ?? 0) * out.width, (p['dy'] ?? 0) * out.height, 0));
          }
        case PlusEditEffectKind.pixel:
          if (spec.id == 'colorOverride') {
            final m = plusEditColorOverrideMatrix(p);
            tint = [tint[0] * m[0], tint[1] * m[6], tint[2] * m[12], tint[3] * m[18]];
          }
          for (final sh in spec.shaders) {
            final program = shaders?.programs[sh];
            if (program == null) continue;
            layer = await _throughShader(layer!, program, sh, out, p, at.inMilliseconds / 1000, rect);
          }
          if (spec.wasmPixels && hooks != null) layer = await _throughPlugin(layer!, hooks, spec, p, at.inMilliseconds / 1000) ?? layer;
        case PlusEditEffectKind.shape:
          break;
      }
    }
    canvas.save();
    for (final m in transforms) {
      canvas.transform(m.storage);
    }
    final drawPaint = Paint()..color = Color.fromRGBO(0, 0, 0, (o.propAt('opacity', o.progressAt(at), curves: curves) * tint[3]).clamp(0, 1).toDouble());
    if (tint[0] != 1 || tint[1] != 1 || tint[2] != 1) {
      drawPaint.colorFilter = ColorFilter.matrix([tint[0], 0, 0, 0, 0, 0, tint[1], 0, 0, 0, 0, 0, tint[2], 0, 0, 0, 0, 0, 1, 0]);
    }
    canvas.drawImage(layer!, Offset.zero, drawPaint);
    canvas.restore();
    layer.dispose();
  }
  var image = await rec.endRecording().toImage(w, h);
  // フィルタのオブジェクト(色の補正、その時間だけ全体に)とシーンのぼかし。
  final filters = [for (final f in project.objects) if (f.kind == PlusEditKind.filter && f.start <= at && at < f.end) f];
  if (filters.isNotEmpty || project.blur > 0) {
    final r2 = ui.PictureRecorder();
    final c2 = Canvas(r2, Offset.zero & out);
    var paint = Paint();
    if (project.blur > 0) paint.imageFilter = ui.ImageFilter.blur(sigmaX: project.blur, sigmaY: project.blur, tileMode: TileMode.clamp);
    for (final f in filters) {
      final fp = f.progressAt(at);
      paint = paint..colorFilter = ColorFilter.matrix(plusEditColorMatrix(brightness: f.propAt('brightness', fp, curves: curves), contrast: f.propAt('contrast', fp, curves: curves), saturation: f.propAt('saturation', fp, curves: curves)));
    }
    c2.drawImage(image, Offset.zero, paint);
    final next = await r2.endRecording().toImage(w, h);
    image.dispose();
    image = next;
  }
  return image;
}

/// オブジェクトの面を、画面の大きさの絵にする(位置・大きさを当てる)。
Future<ui.Image?> _layerImage(PlusEditObject o, Duration at, Size out, ui.Image? frame, PlusEditSpecOf specOf, Map<String, List<double>> curves, List<PlusEditDrawOp>? ops, PlusEditAudioFrame? audio) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, Offset.zero & out);
  final rect = o.rectAt(out, o.progressAt(at), curves: curves);
  // 動画の素材のフレームと、絵のオブジェクト (D-767) は、枠に収めて描く。
  if (o.kind == PlusEditKind.video || o.kind == PlusEditKind.image) {
    if (frame == null) return null;
    final src = Offset.zero & Size(frame.width.toDouble(), frame.height.toDouble());
    final fitted = applyBoxFit(BoxFit.contain, src.size, rect.size);
    final dst = Alignment.center.inscribe(fitted.destination, rect);
    // 向き・反転 (D-773): 枠の中心のまわり。
    final deg = o.propAt('rotation', o.progressAt(at), curves: curves);
    final turned = deg != 0 || o.flipX || o.flipY;
    if (turned) {
      canvas
        ..save()
        ..translate(dst.center.dx, dst.center.dy)
        ..rotate(deg * math.pi / 180)
        ..scale(o.flipX ? -1.0 : 1.0, o.flipY ? -1.0 : 1.0)
        ..translate(-dst.center.dx, -dst.center.dy);
    }
    canvas.drawImageRect(frame, Alignment.center.inscribe(fitted.source, src), dst, Paint()..filterQuality = FilterQuality.medium);
    if (turned) canvas.restore();
  } else if (o.isVector) {
    // ベクター (D-774): レイヤーのデータで描く。
    paintPlusEditVector(canvas, o, rect, rotationDeg: o.propAt('rotation', o.progressAt(at), curves: curves));
  } else {
    canvas.save();
    canvas.translate(rect.left, rect.top);
    paintPlusEditShape(canvas, rect.size, o, at, specOf, curves: curves, pluginOps: ops, audio: audio);
    canvas.restore();
  }
  return rec.endRecording().toImage(out.width.round(), out.height.round());
}

Future<ui.Image> _throughShader(ui.Image src, ui.FragmentProgram program, PlusEditShader kind, Size out, Map<String, double> p, double time, Rect region) async {
  final sh = program.fragmentShader();
  plusEditSetUniforms(sh, kind, out, p, time: time, region: region);
  sh.setImageSampler(0, src);
  final rec = ui.PictureRecorder();
  Canvas(rec, Offset.zero & out).drawRect(Offset.zero & out, Paint()..shader = sh);
  final next = await rec.endRecording().toImage(out.width.round(), out.height.round());
  src.dispose();
  sh.dispose();
  return next;
}

Future<ui.Image?> _throughPlugin(ui.Image src, PlusEditPluginHooks hooks, PlusEditEffectSpec spec, Map<String, double> p, double time) async {
  final data = await src.toByteData(format: ui.ImageByteFormat.rawRgba);
  if (data == null) return null;
  final outBytes = await hooks.pixels(spec, data.buffer.asUint8List(), src.width, src.height, p, time);
  if (outBytes == null || outBytes.length != src.width * src.height * 4) return null;
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(outBytes, src.width, src.height, ui.PixelFormat.rgba8888, done.complete);
  final next = await done.future;
  src.dispose();
  return next;
}
