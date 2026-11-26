import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'exedit_effects.dart';
import 'exedit_model.dart';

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
void exEditSetUniforms(ui.FragmentShader sh, ExEditShader kind, Size size, Map<String, double> p, {double time = 0}) {
  sh
    ..setFloat(0, size.width)
    ..setFloat(1, size.height);
  final values = switch (kind) {
    ExEditShader.edge => [p['strength'] ?? 1, p['threshold'] ?? 0.1, p['mix'] ?? 0],
    ExEditShader.noise => [p['amount'] ?? 0.3, p['size'] ?? 2, p['mono'] ?? 1, time],
  };
  for (var i = 0; i < values.length; i++) {
    sh.setFloat(2 + i, values[i]);
  }
}

/// 効果の宣言を引く(組み込み + プラグイン)。
typedef ExEditSpecOf = ExEditEffectSpec? Function(String id);

ExEditEffectSpec? exEditBuiltinSpec(String id) => exEditBuiltinEffects.where((s) => s.id == id).firstOrNull;

/// 見本: [child](動画の面 / 図形)に、[effects] をかけて包む。[size] = 包むものの大きさ。
class ExEditEffectsPreview extends StatelessWidget {
  const ExEditEffectsPreview({super.key, required this.child, required this.effects, required this.size, required this.at, required this.specOf, this.shaders, this.curves = const {}});
  final Widget child;
  final List<(ExEditEffect, ExEditObject)> effects;
  final Size size;
  final Duration at;
  final ExEditSpecOf specOf;
  final ExEditShaders? shaders;
  final Map<String, List<double>> curves;

  @override
  Widget build(BuildContext context) {
    var w = child;
    for (final (e, owner) in effects) {
      final spec = specOf(e.spec);
      if (spec == null) continue;
      final p = e.valuesAt(owner.progressAt(at), spec, curves: curves);
      switch (spec.kind) {
        case ExEditEffectKind.transform:
          if (spec.id == 'rotate3d') {
            w = Transform(transform: exEditRotate3d(size, rx: p['rx'] ?? 0, ry: p['ry'] ?? 0, rz: p['rz'] ?? 0, perspective: p['perspective'] ?? 0.4), child: w);
          }
        case ExEditEffectKind.pixel:
          for (final sh in spec.shaders) {
            final program = shaders?.programs[sh];
            if (program == null) continue;
            final s = program.fragmentShader();
            exEditSetUniforms(s, sh, size, p, time: at.inMilliseconds / 1000);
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
  ExEditShapePainter(this.object, this.at, this.specOf, {this.curves = const {}});
  final ExEditObject object;
  final Duration at;
  final ExEditSpecOf specOf;
  final Map<String, List<double>> curves;

  @override
  void paint(Canvas canvas, Size size) => paintExEditShape(canvas, size, object, at, specOf, curves: curves);

  @override
  bool shouldRepaint(ExEditShapePainter old) => old.object != object || old.at != at;
}

void paintExEditShape(Canvas canvas, Size size, ExEditObject o, Duration at, ExEditSpecOf specOf, {Map<String, List<double>> curves = const {}}) {
  for (final e in o.effects) {
    if (!e.enabled) continue;
    final spec = specOf(e.spec);
    if (spec?.kind != ExEditEffectKind.shape) continue;
    final p = e.valuesAt(o.progressAt(at), spec, curves: curves);
    if (spec!.id == 'fan') exEditPaintFan(canvas, size, p);
    // プラグインの図形は [ExEditPluginHooks.shape] の命令で描く(exedit_plugins.dart)。
    return;
  }
}

/// 書き出しのフレームで、プラグインに頼む口((B) 画面効果・図形・変形)。無ければ組み込みだけ。
abstract class ExEditPluginHooks {
  /// (B) 画面効果: RGBA を加工して返す(同じ大きさ)。
  Future<Uint8List?> pixels(ExEditEffectSpec spec, Uint8List rgba, int width, int height, Map<String, double> params, double time);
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
}) async {
  final visible = [
    for (final o in project.objects)
      if ((o.kind == ExEditKind.video || o.kind == ExEditKind.shape) && o.start <= at && at < o.end) o,
  ]..sort((a, b) => a.layer != b.layer ? a.layer.compareTo(b.layer) : a.start.compareTo(b.start));
  final w = out.width.round(), h = out.height.round();
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, Offset.zero & out)..drawRect(Offset.zero & out, Paint()..color = Colors.black);
  for (final o in visible) {
    var layer = await _layerImage(o, at, out, frames[o.id], specOf, curves);
    if (layer == null) continue;
    final transforms = <Matrix4>[];
    for (final (e, owner) in project.effectsFor(o, at)) {
      final spec = specOf(e.spec);
      if (spec == null || spec.kind == ExEditEffectKind.shape) continue;
      final p = e.valuesAt(owner.progressAt(at), spec, curves: curves);
      switch (spec.kind) {
        case ExEditEffectKind.transform:
          if (spec.id == 'rotate3d') transforms.add(exEditRotate3d(out, rx: p['rx'] ?? 0, ry: p['ry'] ?? 0, rz: p['rz'] ?? 0, perspective: p['perspective'] ?? 0.4));
        case ExEditEffectKind.pixel:
          for (final sh in spec.shaders) {
            final program = shaders?.programs[sh];
            if (program == null) continue;
            layer = await _throughShader(layer!, program, sh, out, p, at.inMilliseconds / 1000);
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
    canvas.drawImage(layer!, Offset.zero, Paint()..color = Color.fromRGBO(0, 0, 0, o.opacity.clamp(0, 1).toDouble()));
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
      paint = paint..colorFilter = ColorFilter.matrix(exEditColorMatrix(brightness: f.brightness, contrast: f.contrast, saturation: f.saturation));
    }
    c2.drawImage(image, Offset.zero, paint);
    final next = await r2.endRecording().toImage(w, h);
    image.dispose();
    image = next;
  }
  return image;
}

/// オブジェクトの面を、画面の大きさの絵にする(位置・大きさを当てる)。
Future<ui.Image?> _layerImage(ExEditObject o, Duration at, Size out, ui.Image? frame, ExEditSpecOf specOf, Map<String, List<double>> curves) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, Offset.zero & out);
  final rect = o.isTransformed ? Rect.fromLTWH(o.x * out.width, o.y * out.height, out.width * o.scale, out.height * o.scale) : Offset.zero & out;
  if (o.kind == ExEditKind.video) {
    if (frame == null) return null;
    final src = Offset.zero & Size(frame.width.toDouble(), frame.height.toDouble());
    final fitted = applyBoxFit(BoxFit.contain, src.size, rect.size);
    final dst = Alignment.center.inscribe(fitted.destination, rect);
    canvas.drawImageRect(frame, Alignment.center.inscribe(fitted.source, src), dst, Paint()..filterQuality = FilterQuality.medium);
  } else {
    canvas.save();
    canvas.translate(rect.left, rect.top);
    paintExEditShape(canvas, rect.size, o, at, specOf, curves: curves);
    canvas.restore();
  }
  return rec.endRecording().toImage(out.width.round(), out.height.round());
}

Future<ui.Image> _throughShader(ui.Image src, ui.FragmentProgram program, ExEditShader kind, Size out, Map<String, double> p, double time) async {
  final sh = program.fragmentShader();
  exEditSetUniforms(sh, kind, out, p, time: time);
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
