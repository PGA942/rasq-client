import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../../app/providers.dart' show overlayManagerProvider;
import '../../../l10n/l10n.dart';
import '../../../shell/third_column.dart' show fowColumnOf;
import '../../theme/icon_theme/icon_theme_color_picker.dart' show IconThemeColorPicker;

const penColorPickerId = 'svgpaint.colorPicker';

/// ペンの色のカラーピッカー (D-920): 色相のバー・彩度 × 明るさの面と、HSV / RGB を切り替えて数で変える欄(アイコンのテーマの
/// ピッカー D-627 / D-739 と同じ部品を、8 ビットのまま使う)。
///
/// 絵文字ピッカーの作法: 動かしている間は [onPreview]、「決定」で選んだ色を返す。キャンセル(余白・esc を含む)は null
/// (巻き戻しは呼ぶ側)。ProviderScope が無いとき(テスト・プレビュー)は下から出るシートで同じことをする。
Future<Color?> showPenColorPicker(BuildContext context, {required Color initial, required ValueChanged<Color> onPreview}) async {
  final title = context.l10n.pluginsPaintColorPicker;
  var current = initial;
  Widget body() => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.md),
        child: IconThemeColorPicker(
          initial: [(initial.r * 255).round(), (initial.g * 255).round(), (initial.b * 255).round()],
          fullRange: true,
          keyPrefix: penColorPickerId,
          onChanged: (c) {
            current = Color.fromARGB(255, c[0], c[1], c[2]);
            onPreview(current);
          },
        ),
      );
  OverlayManager? manager;
  try {
    manager = ProviderScope.containerOf(context, listen: false).read(overlayManagerProvider);
  } on StateError {
    manager = null;
  }
  if (manager == null) {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            TextButton(key: const ValueKey('$penColorPickerId.cancel'), onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.l10n.iconThemeColorPickerCancel)),
            Expanded(child: Text(title, textAlign: TextAlign.center, style: RasqTypography.title)),
            TextButton(key: const ValueKey('$penColorPickerId.done'), onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.l10n.iconThemeColorPickerDone)),
          ]),
          Flexible(child: body()),
        ]),
      ),
    );
    return ok == true ? current : null;
  }
  final ok = await manager.showFow<bool>(
    id: penColorPickerId,
    spec: FowSpec(
      type: FowPanelType.widget,
      title: title,
      cancelText: appL10n.iconThemeColorPickerCancel,
      confirmText: appL10n.iconThemeColorPickerDone,
      closeOnOutsideTap: true,
      columnIndex: context.mounted ? fowColumnOf(context) : 0,
      initialHeightFactor: 0.55,
      minHeightFactor: 0.35,
      maxHeightFactor: 0.85,
    ),
    semanticsLabel: title,
    builder: (ctx, handle) => body(),
  );
  return ok == true ? current : null;
}
