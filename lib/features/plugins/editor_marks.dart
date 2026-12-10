import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart' show overlayManagerProvider;
import '../../l10n/l10n.dart';
import '../settings/settings_dsl.dart' show settingsAreaProvider;

/// QR・透かしのオブジェクト (D-785 / D-786、ユーザー指定 2026-11-30「QR / 透かしオブジェクトを追加」): 通常の編集の下段バーから
/// 置く(PlusEdit へは、素材の「テキスト・ステッカー」で開く通常の編集から、ほかのオブジェクトと同じく持っていく)。選んだもの・
/// 打ったものはこの置き場に残す(次に開いたときの既定)。
const editorMarksArea = 'editor.marks';

/// 透かしの設定 (D-786、ユーザー指定 2026-11-30「名前 + 複数種類のマスク(sample などの文字系 / 自作サインなどの記号ループ系 /
/// ノイズ生成器のノイズ)から選んで付与。Shared by RASQ も選べる。選択 / 入力内容は保存」)。
@immutable
class WatermarkConfig {
  const WatermarkConfig({this.name = true, this.sharedByRasq = false, this.mask = 'text', this.text = 'SAMPLE', this.symbols = '✦', this.opacity = 0.35, this.seed = 1});

  /// 名前(表示名と @ハンドル)を右下に。
  final bool name;

  /// 「Shared by RASQ」を左下に。
  final bool sharedByRasq;

  /// 全体に敷くもの: `none` / `text`(斜めの文字)/ `symbols`(記号のくり返し)/ `noise`(ノイズ)。
  final String mask;
  final String text;
  final String symbols;
  final double opacity;

  /// ノイズの種(置くたびに変える)。
  final int seed;

  static const masks = ['none', 'text', 'symbols', 'noise'];

  factory WatermarkConfig.fromMap(Map<String, Object?> m) => WatermarkConfig(
        name: m['name'] as bool? ?? true,
        sharedByRasq: m['sharedByRasq'] as bool? ?? false,
        mask: masks.contains(m['mask']) ? m['mask']! as String : 'text',
        text: (m['text'] as String?)?.trim().isNotEmpty == true ? m['text']! as String : 'SAMPLE',
        symbols: (m['symbols'] as String?)?.trim().isNotEmpty == true ? m['symbols']! as String : '✦',
        opacity: ((m['opacity'] as num?)?.toDouble() ?? 0.35).clamp(0.05, 1.0),
      );

  Map<String, Object?> toMap() => {'name': name, 'sharedByRasq': sharedByRasq, 'mask': mask, 'text': text, 'symbols': symbols, 'opacity': opacity};

  WatermarkConfig copyWith({bool? name, bool? sharedByRasq, String? mask, String? text, String? symbols, double? opacity, int? seed}) => WatermarkConfig(
        name: name ?? this.name,
        sharedByRasq: sharedByRasq ?? this.sharedByRasq,
        mask: mask ?? this.mask,
        text: text ?? this.text,
        symbols: symbols ?? this.symbols,
        opacity: opacity ?? this.opacity,
        seed: seed ?? this.seed,
      );
}

/// 透かしを描く(画面いっぱいの大きさで)。[displayName] / [handle] = 自分の名前。
class WatermarkPainter extends CustomPainter {
  WatermarkPainter(this.config, {required this.displayName, required this.handle});
  final WatermarkConfig config;
  final String displayName;
  final String handle;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final short = size.shortestSide;
    final a = config.opacity.clamp(0.0, 1.0);
    final ink = Colors.white.withValues(alpha: a);
    final shadow = [Shadow(color: Colors.black.withValues(alpha: a * 0.6), blurRadius: short * 0.006)];
    TextPainter tp(String s, double fontSize, {FontWeight weight = FontWeight.w700}) =>
        TextPainter(text: TextSpan(text: s, style: TextStyle(color: ink, fontSize: fontSize, fontWeight: weight, shadows: shadow)), textDirection: TextDirection.ltr)..layout();
    switch (config.mask) {
      case 'text' || 'symbols':
        // 斜めに敷き詰める(文字)/ まっすぐ格子にくり返す(記号)。
        final diagonal = config.mask == 'text';
        final p = tp(diagonal ? config.text : config.symbols, short * (diagonal ? 0.07 : 0.06));
        final stepX = p.width + short * (diagonal ? 0.12 : 0.08), stepY = p.height + short * (diagonal ? 0.12 : 0.08);
        canvas.save();
        if (diagonal) {
          canvas
            ..translate(size.width / 2, size.height / 2)
            ..rotate(-math.pi / 6)
            ..translate(-size.width / 2, -size.height / 2);
        }
        final pad = math.max(size.width, size.height) * (diagonal ? 0.5 : 0);
        var row = 0;
        for (var y = -pad; y < size.height + pad; y += stepY) {
          final shift = row.isOdd ? stepX / 2 : 0.0;
          for (var x = -pad - shift; x < size.width + pad; x += stepX) {
            p.paint(canvas, Offset(x, y));
          }
          row++;
        }
        canvas.restore();
        p.dispose();
      case 'noise':
        final rnd = math.Random(config.seed);
        final dot = math.max(1.0, short / 360);
        final count = (size.width * size.height / (dot * dot * 18)).clamp(500, 60000).round();
        final paint = Paint();
        for (var i = 0; i < count; i++) {
          final v = rnd.nextDouble();
          paint.color = (v > 0.5 ? Colors.white : Colors.black).withValues(alpha: a * (0.3 + 0.7 * rnd.nextDouble()));
          canvas.drawRect(Rect.fromLTWH(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height, dot, dot), paint);
        }
    }
    final margin = short * 0.03;
    if (config.name) {
      final n = tp(handle.isEmpty ? displayName : '$displayName  @$handle', short * 0.035);
      n.paint(canvas, Offset(size.width - n.width - margin, size.height - n.height - margin));
      n.dispose();
    }
    if (config.sharedByRasq) {
      final s = tp('Shared by RASQ', short * 0.032, weight: FontWeight.w800);
      s.paint(canvas, Offset(margin, size.height - s.height - margin));
      s.dispose();
    }
  }

  @override
  bool shouldRepaint(WatermarkPainter old) => old.config != config || old.displayName != displayName || old.handle != handle;
}

/// QR のオブジェクトの見た目(白地に黒、まわりに余白)。
Widget editorQrWidget(String data, double size) => Container(
      width: size,
      height: size,
      color: Colors.white,
      padding: EdgeInsets.all(size * 0.06),
      child: QrImageView(
        data: data,
        padding: EdgeInsets.zero,
        backgroundColor: Colors.white,
        eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
        dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
      ),
    );

/// QR の中身を聞く FOW。[initial] = 前に打ったもの(無ければ自分のプロフィールの URL)。null = やめた。
Future<String?> showEditorQrFow(WidgetRef ref, {required String initial}) async {
  final manager = ref.read(overlayManagerProvider);
  final l = ref.context.l10n;
  final text = TextEditingController(text: initial);
  try {
    final ok = await manager.showFow<bool>(
      id: 'media.pro.qr',
      spec: FowSpec(title: l.pluginsMediaQrTitle, cancelText: MaterialLocalizations.of(ref.context).cancelButtonLabel, confirmText: l.pluginsMediaPlace, confirmMode: FowConfirmMode.confirm, initialHeightFactor: 0.5),
      builder: (ctx, _) => Material(
        type: MaterialType.transparency,
        child: ListenableBuilder(
          listenable: text,
          builder: (ctx, _) => ListView(padding: const EdgeInsets.all(RasqSpacing.page), children: [
            RasqInput(key: const ValueKey('media.pro.qr.text'), controller: text, hintText: l.pluginsMediaQrHint),
            const SizedBox(height: RasqSpacing.md),
            if (text.text.trim().isNotEmpty) Center(child: editorQrWidget(text.text.trim(), 160)),
          ]),
        ),
      ),
    );
    final v = text.text.trim();
    if (ok != true || v.isEmpty) return null;
    await ref.read(settingsAreaProvider(editorMarksArea).notifier).set('qr', v);
    return v;
  } finally {
    text.dispose();
  }
}

/// 透かしの設定の FOW(見本つき)。決めたら保存して返す。null = やめた。
Future<WatermarkConfig?> showEditorWatermarkFow(WidgetRef ref, {required String displayName, required String handle}) async {
  final manager = ref.read(overlayManagerProvider);
  final l = ref.context.l10n;
  final saved = ref.read(settingsAreaProvider(editorMarksArea)).value?['watermark'];
  var config = saved is Map ? WatermarkConfig.fromMap(saved.cast<String, Object?>()) : const WatermarkConfig();
  final text = TextEditingController(text: config.text), symbols = TextEditingController(text: config.symbols);
  String maskLabel(String m) => switch (m) {
        'none' => l.pluginsMediaWatermarkMaskNone,
        'symbols' => l.pluginsMediaWatermarkMaskSymbols,
        'noise' => l.pluginsMediaWatermarkMaskNoise,
        _ => l.pluginsMediaWatermarkMaskText,
      };
  try {
    final ok = await manager.showFow<bool>(
      id: 'media.pro.watermark',
      spec: FowSpec(title: l.pluginsMediaWatermark, cancelText: MaterialLocalizations.of(ref.context).cancelButtonLabel, confirmText: l.pluginsMediaPlace, confirmMode: FowConfirmMode.confirm, initialHeightFactor: 0.7),
      builder: (ctx, _) => StatefulBuilder(
        builder: (ctx, setLocal) => Material(
          type: MaterialType.transparency,
          child: ListView(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 4, RasqSpacing.page, RasqSpacing.md), children: [
            // 見本(16:9 の灰色の上に)。
            AspectRatio(
              aspectRatio: 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ColoredBox(color: const Color(0xFF5A6270), child: CustomPaint(key: const ValueKey('media.pro.watermark.preview'), painter: WatermarkPainter(config, displayName: displayName, handle: handle))),
              ),
            ),
            SwitchListTile(key: const ValueKey('media.pro.watermark.name'), contentPadding: EdgeInsets.zero, title: Text(l.pluginsMediaWatermarkName), value: config.name, onChanged: (v) => setLocal(() => config = config.copyWith(name: v))),
            SwitchListTile(key: const ValueKey('media.pro.watermark.shared'), contentPadding: EdgeInsets.zero, title: Text(l.pluginsMediaWatermarkShared), value: config.sharedByRasq, onChanged: (v) => setLocal(() => config = config.copyWith(sharedByRasq: v))),
            Text(l.pluginsMediaWatermarkMask, style: RasqTypography.caption),
            Wrap(spacing: 6, children: [
              for (final m in WatermarkConfig.masks)
                ChoiceChip(key: ValueKey('media.pro.watermark.mask.$m'), label: Text(maskLabel(m)), selected: config.mask == m, onSelected: (_) => setLocal(() => config = config.copyWith(mask: m, seed: DateTime.now().microsecondsSinceEpoch))),
            ]),
            if (config.mask == 'text')
              Padding(padding: const EdgeInsets.only(top: 8), child: RasqInput(key: const ValueKey('media.pro.watermark.text'), controller: text, hintText: l.pluginsMediaWatermarkText, onChanged: (v) => setLocal(() => config = config.copyWith(text: v.trim().isEmpty ? 'SAMPLE' : v)))),
            if (config.mask == 'symbols')
              Padding(padding: const EdgeInsets.only(top: 8), child: RasqInput(key: const ValueKey('media.pro.watermark.symbols'), controller: symbols, hintText: l.pluginsMediaWatermarkSymbols, onChanged: (v) => setLocal(() => config = config.copyWith(symbols: v.trim().isEmpty ? '✦' : v)))),
            const SizedBox(height: 8),
            Row(children: [
              Text(l.pluginsMediaWatermarkOpacity, style: RasqTypography.caption),
              Expanded(child: Slider(key: const ValueKey('media.pro.watermark.opacity'), value: config.opacity, min: 0.05, max: 1, onChanged: (v) => setLocal(() => config = config.copyWith(opacity: v)))),
            ]),
          ]),
        ),
      ),
    );
    if (ok != true) return null;
    await ref.read(settingsAreaProvider(editorMarksArea).notifier).set('watermark', config.toMap());
    return config;
  } finally {
    text.dispose();
    symbols.dispose();
  }
}
