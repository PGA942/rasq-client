import 'dart:math' as math;
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'exedit_effects.dart';
import 'exedit_model.dart';
import 'exedit_vector.dart';
import 'exedit_shapes.dart' show exEditPaintShape;

/// ExEdit の描き方 (D-716 見本 / D-717 書き出し)。
///
/// - 見本: オブジェクトの見た目(動画の面 / 図形)を、効果どおりにウィジェットで包む([ExEditEffectsPreview])。画面効果は
///   `ImageFilter.shader`、変形は `Transform`、図形は `CustomPaint`。(B) の wasm の画面効果は見本では掛けない(書き出しだけ)。
/// - 書き出し: 1 フレームずつ、レイヤーの順に Canvas で重ねて 1 枚の絵にする([renderExEditFrame])。

/// 組み込みのシェーダー(1 度だけ読む)。読めない環境(古い描画エンジンなど)では空。
class ExEditShaders {
  ExEditShaders._(this.programs);
  final Map<ExEditShader, ui.FragmentProgram> programs;

  static Future<ExEditShaders>? _loading;

  static Future<ExEditShaders> load() => _loading ??= () async {
        final out = <ExEditShader, ui.FragmentProgram>{};
        for (final s in ExEditShader.values) {
          try {
            out[s] = await ui.FragmentProgram.fromAsset('shaders/exedit_${s.name}.frag');
          } catch (e) {
            debugPrint('exedit: shader ${s.name}: $e');
          }
        }
        return ExEditShaders._(out);
      }();

  static ExEditShaders empty() => ExEditShaders._(const {});
}

/// シェーダーの uniform を入れる(大きさのあと、宣言の順)。
void exEditSetUniforms(ui.FragmentShader sh, ExEditShader kind, Size size, Map<String, double> p, {double time = 0, Rect? region, bool imageFilter = false}) {
  sh
    ..setFloat(0, size.width)
    ..setFloat(1, size.height);
  final bounds = region ?? (Offset.zero & size);
  final area = size.isEmpty
      ? const [0.0, 0.0, 1.0, 1.0]
      : [bounds.left / size.width, bounds.top / size.height, bounds.width / size.width, bounds.height / size.height];
  final values = switch (kind) {
    ExEditShader.edge => [p['strength'] ?? 1, p['threshold'] ?? 0.1, p['mix'] ?? 0],
    ExEditShader.noise => [p['amount'] ?? 0.3, p['size'] ?? 2, p['mono'] ?? 1, time],
    ExEditShader.chromatic => [...area, ..._chromaticOffsets(p), imageFilter ? 1.0 : 0.0],
    ExEditShader.vignette => [...area, p['strength'] ?? 0.55, p['radius'] ?? 0.55, p['softness'] ?? 0.4, imageFilter ? 1.0 : 0.0],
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
typedef ExEditSpecOf = ExEditEffectSpec? Function(String id);

ExEditEffectSpec? exEditBuiltinSpec(String id) => exEditBuiltinEffects.where((s) => s.id == id).firstOrNull;

/// 見本: [child](動画の面 / 図形)に、[effects] をかけて包む。[size] = 包むものの大きさ。
class ExEditEffectsPreview extends StatelessWidget {
  const ExEditEffectsPreview({super.key, required this.child, required this.effects, required this.size, required this.at, required this.specOf, this.shaders, this.curves = const {}, this.pluginMatrix, this.screenSize});

  /// 画面の大きさ(グループの移動は画面に対する割合、D-750)。null = [size]。
  final Size? screenSize;
  final Widget child;
  final List<(ExEditEffect, ExEditObject)> effects;
  final Size size;
  final Duration at;
  final ExEditSpecOf specOf;
  final ExEditShaders? shaders;
  final Map<String, List<double>> curves;

  /// プラグインの変形の、いまの行列(届いていなければ null = かけない、D-719)。
  final Matrix4? Function(ExEditEffect effect)? pluginMatrix;

  @override
  Widget build(BuildContext context) {
    var w = child;
    for (final (e, owner) in effects) {
      final spec = specOf(e.spec);
      if (spec == null) continue;
      final p = e.valuesAt(owner.progressAt(at), spec, curves: curves);
      switch (spec.kind) {
        case ExEditEffectKind.transform:
          if (spec.pluginId != null) {
            final m = pluginMatrix?.call(e);
            if (m != null) w = Transform(transform: m, child: w);
          } else if (spec.id == 'rotate3d') {
            w = Transform(transform: exEditRotate3d(size, rx: p['rx'] ?? 0, ry: p['ry'] ?? 0, rz: p['rz'] ?? 0, perspective: p['perspective'] ?? 0.4), child: w);
          } else if (spec.id == 'groupMove') {
            final s = screenSize ?? size;
            w = Transform.translate(offset: Offset((p['dx'] ?? 0) * s.width, (p['dy'] ?? 0) * s.height), child: w);
          }
        case ExEditEffectKind.pixel:
          if (spec.id == 'colorOverride') w = ColorFiltered(colorFilter: ColorFilter.matrix(exEditColorOverrideMatrix(p)), child: w);
          if (!ui.ImageFilter.isShaderFilterSupported) continue;
          for (final sh in spec.shaders) {
            final program = shaders?.programs[sh];
            if (program == null) continue;
            final s = program.fragmentShader();
            exEditSetUniforms(s, sh, size, p, time: at.inMilliseconds / 1000, imageFilter: true);
            w = ImageFiltered(imageFilter: ui.ImageFilter.shader(s), child: w);
          }
        case ExEditEffectKind.shape:
          break; // 図形は中身([ExEditShapePainter])。
      }
    }
    return w;
  }
}

/// 図形のオブジェクトの中身(配下の最初の図形の効果で描く)。
class ExEditShapePainter extends CustomPainter {
  ExEditShapePainter(this.object, this.at, this.specOf, {this.curves = const {}, this.pluginOps});
  final ExEditObject object;
  final Duration at;
  final ExEditSpecOf specOf;
  final Map<String, List<double>> curves;
  final List<ExEditDrawOp>? pluginOps;

  @override
  void paint(Canvas canvas, Size size) => paintExEditShape(canvas, size, object, at, specOf, curves: curves, pluginOps: pluginOps);

  @override
  bool shouldRepaint(ExEditShapePainter old) => old.object != object || old.at != at || old.pluginOps != pluginOps;
}

void paintExEditShape(Canvas canvas, Size size, ExEditObject o, Duration at, ExEditSpecOf specOf, {Map<String, List<double>> curves = const {}, List<ExEditDrawOp>? pluginOps}) {
  for (final e in o.effects) {
    if (!e.enabled) continue;
    final spec = specOf(e.spec);
    if (spec?.kind != ExEditEffectKind.shape) continue;
    final p = e.valuesAt(o.progressAt(at), spec, curves: curves);
    if (spec!.pluginId != null) {
      // プラグインの図形 (D-719): 命令で描く。
      for (final op in pluginOps ?? const <ExEditDrawOp>[]) {
        op.paint(canvas, size);
      }
    } else {
      exEditPaintShape(spec.id, canvas, size, p);
    }
    return;
  }
}

/// 図形のオブジェクトの、最初の図形の効果(プラグインかどうかを見る)。
(ExEditEffect, ExEditEffectSpec)? exEditShapeEffect(ExEditObject o, ExEditSpecOf specOf) {
  for (final e in o.effects) {
    if (!e.enabled) continue;
    final spec = specOf(e.spec);
    if (spec?.kind == ExEditEffectKind.shape) return (e, spec!);
  }
  return null;
}

/// プラグインに頼む口((B) 画面効果・変形・図形、D-718 / D-719)。無ければ組み込みだけ。
abstract class ExEditPluginHooks {
  /// (B) 画面効果: RGBA を加工して返す(同じ大きさ)。書き出しだけ。
  Future<Uint8List?> pixels(ExEditEffectSpec spec, Uint8List rgba, int width, int height, Map<String, double> params, double time);

  /// 変形: 画面の画素の座標にかける 4×4(列優先の 16 個)。
  Future<Matrix4?> transform(ExEditEffectSpec spec, Size size, Map<String, double> params, double time);

  /// 図形: 描く命令。
  Future<List<ExEditDrawOp>?> shape(ExEditEffectSpec spec, Size size, Map<String, double> params, double time);
}

/// プラグインの図形の描く命令 (D-719)。座標は画面の幅 / 高さに対する割合、半径は短い辺に対する割合、角度は度。
/// `stroke` = 線の太さ(画素、0 = 塗る)、`color` = `#RRGGBB` / `#AARRGGBB`。
@immutable
class ExEditDrawOp {
  const ExEditDrawOp(this.op, this.v, {this.color = const Color(0xFFFFFFFF), this.stroke = 0});
  final String op;
  final Map<String, double> v;
  final Color color;
  final double stroke;

  static ExEditDrawOp? fromJson(Object? j) {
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
    return ExEditDrawOp(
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
Future<ui.Image> renderExEditFrame({
  required ExEditProject project,
  required Duration at,
  required Size out,
  required Map<String, ui.Image> frames,
  required ExEditSpecOf specOf,
  ExEditShaders? shaders,
  ExEditPluginHooks? hooks,
  Map<String, List<double>> curves = const {},
  bool transparent = false,
}) async {
  final visible = [
    for (final o in project.objects)
      if (o.isVisual && o.start <= at && at < o.end) o,
  ]..sort((a, b) => a.layer != b.layer ? a.layer.compareTo(b.layer) : a.start.compareTo(b.start));
  final w = out.width.round(), h = out.height.round();
  final rec = ui.PictureRecorder();
  // [transparent] (D-770): 地を黒で塗らない(通常の編集へ戻すときの透明な焼き込み)。
  final canvas = Canvas(rec, Offset.zero & out);
  if (!transparent) canvas.drawRect(Offset.zero & out, Paint()..color = Colors.black);
  for (final o in visible) {
    List<ExEditDrawOp>? ops;
    if (o.kind == ExEditKind.shape && hooks != null) {
      final se = exEditShapeEffect(o, specOf);
      if (se != null && se.$2.pluginId != null) ops = await hooks.shape(se.$2, out, se.$1.valuesAt(o.progressAt(at), se.$2, curves: curves), at.inMilliseconds / 1000);
    }
    var layer = await _layerImage(o, at, out, frames[o.id], specOf, curves, ops);
    if (layer == null) continue;
    final rect = o.rectAt(out, o.progressAt(at), curves: curves);
    final transforms = <Matrix4>[];
    // 色域オーバーライド (D-750): 重ねるときの色の行列(対角だけなので、掛け合わせる)。
    var tint = const [1.0, 1.0, 1.0, 1.0];
    for (final (e, owner) in project.effectsFor(o, at)) {
      final spec = specOf(e.spec);
      if (spec == null || spec.kind == ExEditEffectKind.shape) continue;
      final p = e.valuesAt(owner.progressAt(at), spec, curves: curves);
      switch (spec.kind) {
        case ExEditEffectKind.transform:
          if (spec.pluginId != null) {
            final m = await hooks?.transform(spec, out, p, at.inMilliseconds / 1000);
            if (m != null) transforms.add(m);
          } else if (spec.id == 'rotate3d') {
            transforms.add(exEditRotate3d(out, rx: p['rx'] ?? 0, ry: p['ry'] ?? 0, rz: p['rz'] ?? 0, perspective: p['perspective'] ?? 0.4));
          } else if (spec.id == 'groupMove') {
            transforms.add(Matrix4.translationValues((p['dx'] ?? 0) * out.width, (p['dy'] ?? 0) * out.height, 0));
          }
        case ExEditEffectKind.pixel:
          if (spec.id == 'colorOverride') {
            final m = exEditColorOverrideMatrix(p);
            tint = [tint[0] * m[0], tint[1] * m[6], tint[2] * m[12], tint[3] * m[18]];
          }
          for (final sh in spec.shaders) {
            final program = shaders?.programs[sh];
            if (program == null) continue;
            layer = await _throughShader(layer!, program, sh, out, p, at.inMilliseconds / 1000, rect);
          }
          if (spec.wasmPixels && hooks != null) layer = await _throughPlugin(layer!, hooks, spec, p, at.inMilliseconds / 1000) ?? layer;
        case ExEditEffectKind.shape:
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
  final filters = [for (final f in project.objects) if (f.kind == ExEditKind.filter && f.start <= at && at < f.end) f];
  if (filters.isNotEmpty || project.blur > 0) {
    final r2 = ui.PictureRecorder();
    final c2 = Canvas(r2, Offset.zero & out);
    var paint = Paint();
    if (project.blur > 0) paint.imageFilter = ui.ImageFilter.blur(sigmaX: project.blur, sigmaY: project.blur, tileMode: TileMode.clamp);
    for (final f in filters) {
      final fp = f.progressAt(at);
      paint = paint..colorFilter = ColorFilter.matrix(exEditColorMatrix(brightness: f.propAt('brightness', fp, curves: curves), contrast: f.propAt('contrast', fp, curves: curves), saturation: f.propAt('saturation', fp, curves: curves)));
    }
    c2.drawImage(image, Offset.zero, paint);
    final next = await r2.endRecording().toImage(w, h);
    image.dispose();
    image = next;
  }
  return image;
}

/// オブジェクトの面を、画面の大きさの絵にする(位置・大きさを当てる)。
Future<ui.Image?> _layerImage(ExEditObject o, Duration at, Size out, ui.Image? frame, ExEditSpecOf specOf, Map<String, List<double>> curves, List<ExEditDrawOp>? ops) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, Offset.zero & out);
  final rect = o.rectAt(out, o.progressAt(at), curves: curves);
  // 動画の素材のフレームと、絵のオブジェクト (D-767) は、枠に収めて描く。
  if (o.kind == ExEditKind.video || o.kind == ExEditKind.image) {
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
    paintExEditVector(canvas, o, rect, rotationDeg: o.propAt('rotation', o.progressAt(at), curves: curves));
  } else {
    canvas.save();
    canvas.translate(rect.left, rect.top);
    paintExEditShape(canvas, rect.size, o, at, specOf, curves: curves, pluginOps: ops);
    canvas.restore();
  }
  return rec.endRecording().toImage(out.width.round(), out.height.round());
}

Future<ui.Image> _throughShader(ui.Image src, ui.FragmentProgram program, ExEditShader kind, Size out, Map<String, double> p, double time, Rect region) async {
  final sh = program.fragmentShader();
  exEditSetUniforms(sh, kind, out, p, time: time, region: region);
  sh.setImageSampler(0, src);
  final rec = ui.PictureRecorder();
  Canvas(rec, Offset.zero & out).drawRect(Offset.zero & out, Paint()..shader = sh);
  final next = await rec.endRecording().toImage(out.width.round(), out.height.round());
  src.dispose();
  sh.dispose();
  return next;
}

Future<ui.Image?> _throughPlugin(ui.Image src, ExEditPluginHooks hooks, ExEditEffectSpec spec, Map<String, double> p, double time) async {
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
