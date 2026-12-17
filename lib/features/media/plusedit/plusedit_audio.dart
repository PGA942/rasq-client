import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart' show Icons, IconData;

import '../audio_visualizer_video.dart' show AudioPcm, loadAudioPcm, spectrumAt;
import 'plusedit_effects.dart' show PlusEditEffectKind, PlusEditEffectSpec, PlusEditParamSpec;
import 'plusedit_model.dart';

/// **音声のオブジェクト** (D-947、ユーザー指定 2026-12-17「PlusEdit に音声書き出し関連オブジェクト(波形 / アイコン / シークバー)」):
/// 図形のオブジェクトの中身に、音声に合わせて動く 3 つ — 波形・アイコン(振れ幅で脈打つ)・シークバー。
///
/// 合わせる音は「その時刻に鳴っている、いちばん下のレイヤーの音声」(音声のオブジェクトが無ければ動画の音)。位置(シークバー)は
/// その音声のオブジェクトの中での位置。標本は [PlusEditAudioMeters] が素材ごとに 1 度だけ読む(読めない素材は動かないまま)。
const plusEditAudioShapeIds = ['audioWave', 'audioIcon', 'audioSeek'];

bool plusEditIsAudioShape(String id) => plusEditAudioShapeIds.contains(id);

Map<String, String> _l(String ja, String en) => {'ja': ja, 'en': en};
PlusEditParamSpec _p(String name, String ja, String en, {double min = 0, double max = 1, double value = 0, bool integer = false, String? px}) =>
    PlusEditParamSpec(name, label: _l(ja, en), min: min, max: max, value: value, integer: integer, px: px);

List<PlusEditParamSpec> _place({double w = 1.6, double h = 0.45}) => [
      _p('width', '横幅', 'Width', max: 2, value: w, px: 'short'),
      _p('height', '高さ', 'Height', max: 2, value: h, px: 'short'),
      _p('cx', '中心 X', 'Center X', value: 0.5, px: 'w'),
      _p('cy', '中心 Y', 'Center Y', value: 0.5, px: 'h'),
    ];

List<PlusEditParamSpec> _color({double h = 218, double s = 69, double v = 99}) => [
      const PlusEditParamSpec('colorMode', label: {'ja': '色の指定', 'en': 'Color'}, max: 1, integer: true, toggle: true, onLabel: {'ja': 'RGB', 'en': 'RGB'}, offLabel: {'ja': 'HSV', 'en': 'HSV'}, onLeft: true),
      _p('c1', '色相', 'Hue', max: 360, value: h),
      _p('c2', '彩度', 'Saturation', max: 100, value: s),
      _p('c3', '明度', 'Value', max: 100, value: v),
    ];

PlusEditParamSpec _cap() => _p('cap', '線の端(0 丸 / 1 角 / 2 切りっぱなし)', 'Line ends (0 round / 1 square / 2 butt)', max: 2, value: 0, integer: true);

/// 音声のオブジェクトの宣言(図形の効果のひとつ)。
final plusEditAudioShapeSpecs = <PlusEditEffectSpec>[
  PlusEditEffectSpec(id: 'audioWave', kind: PlusEditEffectKind.shape, label: _l('音声の波形', 'Audio waveform'), params: [
    _p('style', '形(0 対称 / 1 棒 / 2 線)', 'Style (0 mirror / 1 bars / 2 line)', max: 2, value: 0, integer: true),
    _p('bands', '帯域の数', 'Bands', min: 8, max: 128, value: 48, integer: true),
    _p('lineWidth', '線の幅', 'Line width', min: 0.1, max: 3, value: 1),
    _cap(),
    _p('gain', '振れ幅の倍率', 'Gain', min: 0.2, max: 3, value: 1),
    ..._place(),
    ..._color(),
  ]),
  PlusEditEffectSpec(id: 'audioIcon', kind: PlusEditEffectKind.shape, label: _l('音声のアイコン', 'Audio icon'), params: [
    _p('pulse', '脈打つ強さ', 'Pulse', max: 1, value: 0.35),
    _p('cornerRadius', '角の丸み(1 で円)', 'Corner radius (1 = circle)', value: 0.3),
    _p('glyph', '絵(0 音符 / 1 マイク / 2 波 / 3 ヘッドホン)', 'Glyph (0 note / 1 mic / 2 wave / 3 headphones)', max: 3, value: 0, integer: true),
    ..._place(w: 0.5, h: 0.5),
    ..._color(),
  ]),
  PlusEditEffectSpec(id: 'audioSeek', kind: PlusEditEffectKind.shape, label: _l('音声のシークバー', 'Audio seek bar'), params: [
    _p('thickness', '太さ', 'Thickness', min: 0.002, max: 0.1, value: 0.012, px: 'short'),
    _p('knob', 'つまみの大きさ(太さに対して)', 'Knob size (× thickness)', max: 5, value: 2.6),
    _p('track', '溝の濃さ', 'Track opacity', value: 0.3),
    _cap(),
    ..._place(w: 1.6, h: 0.1),
    ..._color(),
  ]),
];

/// その時刻の音: 標本と、音声の中での時刻・位置。
class PlusEditAudioFrame {
  PlusEditAudioFrame(this.pcm, this.sourceAt, this.progress);

  /// 決め打ちの音(テスト・見本用)。
  PlusEditAudioFrame.fixed(List<double> spectrum, this.progress)
      : pcm = null,
        sourceAt = Duration.zero,
        _fixed = spectrum;

  final AudioPcm? pcm;
  final Duration sourceAt;

  /// オブジェクトの中での位置(0〜1)。
  final double progress;
  List<double>? _fixed;
  final _cache = <int, List<double>>{};

  /// 帯域の高さ(0〜1、左 = 低音)。
  List<double> spectrum(int bands) {
    final f = _fixed;
    if (f != null) {
      if (f.length == bands || f.isEmpty) return f;
      return [for (var i = 0; i < bands; i++) f[(i * f.length / bands).floor().clamp(0, f.length - 1)]];
    }
    return _cache.putIfAbsent(bands, () => spectrumAt(pcm!, sourceAt, bands: bands, decay: 0));
  }

  /// いまの振れ幅(0〜1、帯域の平均を少し持ち上げたもの)。
  double get level {
    final s = spectrum(32);
    if (s.isEmpty) return 0;
    return math.min(1, math.sqrt(s.fold(0.0, (a, b) => a + b) / s.length) * 1.3);
  }
}

/// 素材ごとの標本(1 度だけ読む)。
class PlusEditAudioMeters {
  PlusEditAudioMeters._();

  static final _pcm = <String, AudioPcm>{};
  static final _loading = <String, Future<void>>{};

  /// 音を拾う素材(音声 → 無ければ動画)。
  static Iterable<PlusEditObject> _sources(PlusEditProject p) {
    final audio = p.objects.where((o) => o.kind == PlusEditKind.audio && o.path != null);
    return audio.isNotEmpty ? audio : p.objects.where((o) => o.kind == PlusEditKind.video && o.path != null);
  }

  /// 音声のオブジェクトを使っているか。
  static bool needed(PlusEditProject p) => p.objects.any((o) => o.kind == PlusEditKind.shape && o.effects.any((e) => plusEditIsAudioShape(e.spec)));

  /// 標本を読んでおく(読めない素材は飛ばす)。[onLoaded] = 新しく読めたとき(見本を描き直す)。
  static Future<void> prepare(PlusEditProject p, Directory work, {void Function()? onLoaded}) async {
    if (!needed(p)) return;
    for (final o in _sources(p)) {
      final path = o.path!;
      if (_pcm.containsKey(path)) continue;
      await (_loading[path] ??= () async {
        try {
          _pcm[path] = await loadAudioPcm(File(path), work);
          onLoaded?.call();
        } catch (_) {
          // 音の無い動画など。
        }
      }());
    }
  }

  /// 読み込み済みとして入れる(テスト用)。
  static void debugPut(String path, AudioPcm pcm) => _pcm[path] = pcm;

  /// [at] で鳴っている音(いちばん下のレイヤー)。無ければ null(波形は平ら・シークバーは 0)。
  static PlusEditAudioFrame? frameAt(PlusEditProject p, Duration at) {
    final playing = [
      for (final o in _sources(p))
        if (o.start <= at && at < o.end && _pcm.containsKey(o.path)) o,
    ]..sort((a, b) => a.layer.compareTo(b.layer));
    final o = playing.firstOrNull;
    if (o == null) return null;
    final into = at - o.start;
    final source = o.sourceIn + Duration(microseconds: (into.inMicroseconds * o.speed).round());
    final progress = o.length.inMicroseconds <= 0 ? 0.0 : (into.inMicroseconds / o.length.inMicroseconds).clamp(0.0, 1.0);
    return PlusEditAudioFrame(_pcm[o.path]!, source, progress);
  }
}

StrokeCap _capOf(double v) => switch (v.round()) {
      1 => StrokeCap.square,
      2 => StrokeCap.butt,
      _ => StrokeCap.round,
    };

const _glyphs = <IconData>[Icons.music_note_rounded, Icons.mic_rounded, Icons.graphic_eq_rounded, Icons.headphones_rounded];

/// 音声のオブジェクトを描く。[color] = 色の 3 つ組から。音が無ければ静かなときの形。
void plusEditPaintAudioShape(String id, Canvas canvas, Size size, Map<String, double> p, Color color, PlusEditAudioFrame? audio) {
  final short = math.min(size.width, size.height);
  final w = (p['width'] ?? 1.6) * short, h = (p['height'] ?? 0.45) * short;
  final c = Offset((p['cx'] ?? 0.5) * size.width, (p['cy'] ?? 0.5) * size.height);
  final area = Rect.fromCenter(center: c, width: w, height: h);
  if (area.isEmpty) return;
  switch (id) {
    case 'audioWave':
      final n = (p['bands'] ?? 48).round().clamp(8, 128);
      final gain = p['gain'] ?? 1;
      final spectrum = audio?.spectrum(n) ?? List<double>.filled(n, 0);
      final style = (p['style'] ?? 0).round();
      final cap = _capOf(p['cap'] ?? 0);
      final step = area.width / n;
      final lineWidth = (p['lineWidth'] ?? 1).clamp(0.05, 5.0);
      final mirror = style == 0;
      final base = mirror ? area.center.dy : area.bottom;
      final reach = mirror ? area.height / 2 : area.height;
      if (style == 2) {
        final path = Path();
        for (var i = 0; i < n; i++) {
          final x = area.left + (i + 0.5) * step, y = base - reach * (spectrum[i] * gain).clamp(0.0, 1.0);
          i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
        canvas.drawPath(
            path,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = math.max(1, short * 0.008 * lineWidth)
              ..strokeJoin = cap == StrokeCap.round ? StrokeJoin.round : StrokeJoin.miter
              ..strokeCap = cap);
      } else {
        // 棒: 幅 = 間隔 × 0.64 × 線の幅(間隔を超えない)。端は線の端の指定(丸 = 半円、角 / 切りっぱなし = 四角)。
        final bw = math.min(step * 0.95, step * 0.64 * lineWidth);
        final paint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = bw
          ..strokeCap = cap;
        final minLen = cap == StrokeCap.butt ? short * 0.004 : 0.0;
        // 角 / 丸は端が線の太さの半分だけはみ出すので、その分を引いて枠に収める。
        final inset = cap == StrokeCap.butt ? 0.0 : bw / 2;
        for (var i = 0; i < n; i++) {
          final x = area.left + (i + 0.5) * step;
          final len = math.max(minLen, math.max(0.0, reach - inset) * (spectrum[i] * gain).clamp(0.0, 1.0));
          if (mirror) {
            canvas.drawLine(Offset(x, base - len), Offset(x, base + len), paint);
          } else {
            canvas.drawLine(Offset(x, base - inset), Offset(x, base - inset - len), paint);
          }
        }
      }
    case 'audioIcon':
      final level = audio?.level ?? 0;
      final grow = 1 + (p['pulse'] ?? 0.35) * level * 0.5;
      final side = math.min(area.width, area.height) * grow;
      final box = Rect.fromCenter(center: c, width: side, height: side);
      final corner = (p['cornerRadius'] ?? 0.3).clamp(0.0, 1.0) * side / 2;
      canvas.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(corner)), Paint()..color = color);
      final glyph = _glyphs[(p['glyph'] ?? 0).round().clamp(0, _glyphs.length - 1)];
      final ink = color.computeLuminance() > 0.55 ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
      final builder = ParagraphBuilder(ParagraphStyle(fontFamily: glyph.fontFamily, fontSize: side * 0.6))
        ..pushStyle(TextStyle(color: ink, fontFamily: glyph.fontFamily, fontSize: side * 0.6))
        ..addText(String.fromCharCode(glyph.codePoint));
      final para = builder.build()..layout(ParagraphConstraints(width: side));
      canvas.drawParagraph(para, Offset(box.left + (side - para.maxIntrinsicWidth) / 2, box.top + (side - para.height) / 2));
    case 'audioSeek':
      final t = math.max(1.0, (p['thickness'] ?? 0.012) * short);
      final cap = _capOf(p['cap'] ?? 0);
      final y = area.center.dy;
      final inset = cap == StrokeCap.butt ? 0.0 : t / 2;
      final l = area.left + inset, r = area.right - inset;
      if (r <= l) return;
      final at = l + (r - l) * (audio?.progress ?? 0);
      final line = Paint()
        ..strokeWidth = t
        ..strokeCap = cap;
      canvas.drawLine(Offset(l, y), Offset(r, y), line..color = color.withValues(alpha: (p['track'] ?? 0.3).clamp(0.0, 1.0)));
      if (at > l) canvas.drawLine(Offset(l, y), Offset(at, y), line..color = color);
      final knob = (p['knob'] ?? 2.6) * t / 2;
      if (knob > 0) canvas.drawCircle(Offset(at, y), knob, Paint()..color = color);
  }
}

/// **音声書き出しのオブジェクトの自動配置** (D-961、ユーザー指定 2026-12-17「音声書き出し時の波形などのオブジェクトの自動配置」):
/// 音声から開いた PlusEdit(D-944)で、音声のアイコン(上)・波形(中ほど)・シークバー(下)を音声の長さぶん置く。
/// 音声書き出し(Visualizer)の既定の並びと同じく、画面の縦に 3 段。レイヤーは音声より上の空いた所から。
///
/// 音声のオブジェクトがもう置いてあれば何もしない(2 回目に開いたとき・プロジェクトを読み直したとき)。音声が無ければ何もしない。
PlusEditProject plusEditAutoAudioLayout(PlusEditProject p, {required String Function() newId, required String name}) {
  if (PlusEditAudioMeters.needed(p)) return p;
  final sounds = p.objects.where((o) => o.kind == PlusEditKind.audio).toList();
  if (sounds.isEmpty) return p;
  final start = sounds.fold(sounds.first.start, (a, o) => o.start < a ? o.start : a);
  final end = sounds.fold(sounds.first.end, (a, o) => o.end > a ? o.end : a);
  final length = end - start;
  if (length <= Duration.zero) return p;
  const layout = <(String, Map<String, double>)>[
    ('audioIcon', {'cy': 0.3, 'width': 0.42, 'height': 0.42}),
    ('audioWave', {'cy': 0.66, 'width': 1.5, 'height': 0.32}),
    ('audioSeek', {'cy': 0.87, 'width': 1.5, 'height': 0.08}),
  ];
  var q = p;
  var layer = sounds.fold(0, (a, o) => math.max(a, o.layer)) + 1;
  for (final (spec, params) in layout) {
    while (!q.isFree(layer, start, length)) {
      layer++;
    }
    q = q.add(PlusEditObject(
      id: newId(),
      kind: PlusEditKind.shape,
      layer: layer,
      start: start,
      length: length,
      name: name,
      effects: [PlusEditEffect(id: newId(), spec: spec, params: {for (final e in params.entries) e.key: PlusEditParam(e.value)})],
    ));
    layer++;
  }
  return q;
}
