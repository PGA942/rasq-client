import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../../l10n/l10n.dart';

/// アイコンのテーマの色を選ぶ FOW (D-627): 色相のバーと、彩度 × 明るさの面。
///
/// 絵文字ピッカーの作法(D-061 系): 動かしている間は [onPreview] で編集中の値に入れて見せ、「決定」で確定、
/// キャンセル(余白を押す・esc を含む)は開いたときの色に巻き戻す。アイコンに書けるのは 1 色あたり 4 ビット × 3 なので、
/// 選んだ色は `#rgb` に丸める。決めた色(巻き戻したら null)を返す。
Future<List<int>?> showIconThemeColorPicker(
  OverlayManager manager, {
  required String title,
  required List<int> initial,
  required ValueChanged<List<int>> onPreview,
  int column = 0,
}) async {
  final before = List<int>.of(initial);
  var current = List<int>.of(initial);
  final ok = await manager.showFow<bool>(
    id: iconThemeColorPickerId,
    spec: FowSpec(
      type: FowPanelType.widget,
      title: title,
      cancelText: appL10n.iconThemeColorPickerCancel,
      confirmText: appL10n.iconThemeColorPickerDone,
      closeOnOutsideTap: true,
      columnIndex: column,
      initialHeightFactor: 0.5,
      minHeightFactor: 0.35,
      maxHeightFactor: 0.8,
    ),
    semanticsLabel: title,
    builder: (ctx, handle) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.md),
      child: IconThemeColorPicker(
        initial: initial,
        onChanged: (c) {
          current = c;
          onPreview(c);
        },
      ),
    ),
  );
  if (ok == true) return current;
  onPreview(before);
  return null;
}

const iconThemeColorPickerId = 'iconTheme.colorPicker';

/// 8 ビットの RGB → 4 ビットに丸めた RGB(0x11 刻み。アイコンに書ける色)。
List<int> iconThemeQuantize(List<int> c) => [for (final v in c.take(3)) (v / 17).round().clamp(0, 15) * 17];

/// 色相のバー + 彩度 × 明るさの面 + 見本(`#rgb`)。
class IconThemeColorPicker extends StatefulWidget {
  const IconThemeColorPicker({super.key, required this.initial, required this.onChanged});
  final List<int> initial;
  final ValueChanged<List<int>> onChanged;

  @override
  State<IconThemeColorPicker> createState() => _IconThemeColorPickerState();
}

class _IconThemeColorPickerState extends State<IconThemeColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(Color.fromARGB(255, widget.initial[0], widget.initial[1], widget.initial[2]));

  List<int> get _rgb {
    final c = _hsv.toColor();
    return iconThemeQuantize([(c.r * 255).round(), (c.g * 255).round(), (c.b * 255).round()]);
  }

  void _set(HSVColor next) {
    final before = _rgb;
    setState(() => _hsv = next);
    final after = _rgb;
    if (before[0] != after[0] || before[1] != after[1] || before[2] != after[2]) widget.onChanged(after);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rgb = _rgb;
    final hex = '#${rgb.map((v) => (v ~/ 17).toRadixString(16)).join()}';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 彩度(横)× 明るさ(縦)。
      LayoutBuilder(builder: (context, c) {
        final size = Size(c.maxWidth, 180);
        void at(Offset p) => _set(_hsv.withSaturation((p.dx / size.width).clamp(0.0, 1.0)).withValue(1 - (p.dy / size.height).clamp(0.0, 1.0)));
        return GestureDetector(
          key: const ValueKey('iconTheme.colorPicker.sv'),
          onPanDown: (d) => at(d.localPosition),
          onPanUpdate: (d) => at(d.localPosition),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
            child: CustomPaint(size: size, painter: _SvPainter(_hsv)),
          ),
        );
      }),
      const SizedBox(height: RasqSpacing.md),
      // 色相。
      LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth;
        void at(Offset p) => _set(_hsv.withHue((p.dx / w).clamp(0.0, 1.0) * 360));
        return GestureDetector(
          key: const ValueKey('iconTheme.colorPicker.hue'),
          onPanDown: (d) => at(d.localPosition),
          onPanUpdate: (d) => at(d.localPosition),
          child: CustomPaint(size: Size(w, 28), painter: _HuePainter(_hsv.hue, scheme.outline)),
        );
      }),
      const SizedBox(height: RasqSpacing.md),
      Row(children: [
        Container(
          key: const ValueKey('iconTheme.colorPicker.swatch'),
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: Color.fromARGB(255, rgb[0], rgb[1], rgb[2]), borderRadius: BorderRadius.circular(8), border: Border.all(color: scheme.outlineVariant)),
        ),
        const SizedBox(width: RasqSpacing.sm),
        Text(hex, key: const ValueKey('iconTheme.colorPicker.hex'), style: const TextStyle(fontFamily: 'monospace', fontSize: 15)),
        const SizedBox(width: RasqSpacing.sm),
        Expanded(child: Text(context.l10n.iconThemeColorPickerNote, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))),
      ]),
    ]);
  }
}

class _SvPainter extends CustomPainter {
  _SvPainter(this.hsv);
  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final hue = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    canvas.drawRect(rect, Paint()..shader = LinearGradient(colors: [Colors.white, hue]).createShader(rect));
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black]).createShader(rect));
    final p = Offset(hsv.saturation * size.width, (1 - hsv.value) * size.height);
    canvas.drawCircle(p, 9, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white);
    canvas.drawCircle(p, 9, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.black54);
  }

  @override
  bool shouldRepaint(_SvPainter old) => old.hsv != hsv;
}

class _HuePainter extends CustomPainter {
  _HuePainter(this.hue, this.outline);
  final double hue;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = RRect.fromRectAndRadius(Rect.fromLTWH(0, 6, size.width, size.height - 12), const Radius.circular(8));
    canvas.drawRRect(bar, Paint()..shader = LinearGradient(colors: [for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h.toDouble() % 360, 1, 1).toColor()]).createShader(bar.outerRect));
    final x = hue / 360 * size.width;
    final knob = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, size.height / 2), width: 8, height: size.height), const Radius.circular(4));
    canvas.drawRRect(knob, Paint()..color = Colors.white);
    canvas.drawRRect(knob, Paint()
      ..style = PaintingStyle.stroke
      ..color = outline);
  }

  @override
  bool shouldRepaint(_HuePainter old) => old.hue != hue;
}
