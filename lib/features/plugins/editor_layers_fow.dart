import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../l10n/l10n.dart';

/// 通常の編集のレイヤーの FOW (D-783、ユーザー指定 2026-11-30「通常編集画面にレイヤー確認 FOW(タップでオブジェクトが最前面に
/// プレビューされる & 目隠しボタンで一時的に隠したり位置関係を変えたりできるようにする)」)。
///
/// - 上ほど前(pro_image_editor の `activeLayers` は後ろほど前)。
/// - 押す = いちばん前にして見せる(もう一度押すか、閉じると元の位置へ)。
/// - 目のボタン = 一時的に隠す(レイヤーを外して覚えておき、見せるとき元の位置へ戻す)。隠したものは書き出しに入らない。
/// - つまんで動かす = 重なりの順を変える。
class EditorLayersController {
  EditorLayersController();

  /// 隠しているもの(外す前の位置と一緒に)。編集の画面が持ち続ける。
  final hidden = <({Layer layer, int index})>[];

  /// いま前に出して見せているもの(元の位置)。
  ({String id, int index})? _front;

  /// 前に出しているものを元の位置へ。
  void restoreFront(ProImageEditorState editor) {
    final f = _front;
    _front = null;
    if (f == null) return;
    final i = editor.activeLayers.indexWhere((l) => l.id == f.id);
    if (i >= 0 && i != f.index) editor.moveLayerListPosition(oldIndex: i, newIndex: math.min(f.index, editor.activeLayers.length - 1));
  }

  /// [layer] をいちばん前にして見せる(もう一度で戻す)。
  void toggleFront(ProImageEditorState editor, Layer layer) {
    final was = _front?.id;
    restoreFront(editor);
    if (was == layer.id) return;
    final i = editor.activeLayers.indexWhere((l) => l.id == layer.id);
    if (i < 0) return;
    _front = (id: layer.id, index: i);
    final last = editor.activeLayers.length - 1;
    if (i != last) editor.moveLayerListPosition(oldIndex: i, newIndex: last);
  }

  bool isFront(Layer layer) => _front?.id == layer.id;

  /// 隠す。
  void hide(ProImageEditorState editor, Layer layer) {
    if (_front?.id == layer.id) restoreFront(editor);
    final i = editor.activeLayers.indexWhere((l) => l.id == layer.id);
    if (i < 0) return;
    hidden.add((layer: layer, index: i));
    editor.removeLayer(layer);
  }

  /// 見せる(隠す前の位置へ)。
  void show(ProImageEditorState editor, Layer layer) {
    final h = hidden.where((x) => x.layer.id == layer.id).firstOrNull;
    if (h == null) return;
    hidden.remove(h);
    editor.addLayer(h.layer, blockSelectLayer: true);
    final last = editor.activeLayers.length - 1;
    final to = math.min(h.index, last);
    if (to != last) editor.moveLayerListPosition(oldIndex: last, newIndex: to);
  }

  /// 一覧の並び(上ほど前)で [from] を [to] へ。
  void reorder(ProImageEditorState editor, int from, int to) {
    restoreFront(editor);
    final n = editor.activeLayers.length;
    if (from >= n || to >= n) return;
    editor.moveLayerListPosition(oldIndex: n - 1 - from, newIndex: n - 1 - to);
  }
}

/// レイヤーの FOW を開く。[describe] = レイヤーの名前と印(呼ぶ側が、ステッカー・ノート・フィルターなどを見分ける)。
Future<void> showEditorLayersFow({
  required OverlayManager manager,
  required BuildContext context,
  required ProImageEditorState editor,
  required EditorLayersController controller,
  required (String, IconData) Function(Layer layer) describe,
}) async {
  final l = context.l10n;
  try {
    await manager.showFow<void>(
      id: 'media.pro.layers',
      spec: FowSpec(title: l.pluginsMediaLayers, cancelText: MaterialLocalizations.of(context).closeButtonTooltip, initialHeightFactor: 0.5),
      builder: (ctx, _) => StatefulBuilder(builder: (ctx, setLocal) {
        final scheme = Theme.of(ctx).colorScheme;
        final shown = editor.activeLayers.reversed.toList();
        Widget eye(Layer layer, {required bool hidden}) => IconButton(
              key: ValueKey('media.pro.layers.eye.${layer.id}'),
              tooltip: hidden ? l.pluginsMediaLayerShow : l.pluginsMediaLayerHide,
              icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: () => setLocal(() => hidden ? controller.show(editor, layer) : controller.hide(editor, layer)),
            );
        return Material(
          type: MaterialType.transparency,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 4, RasqSpacing.page, 4),
              child: Text(l.pluginsMediaLayersHint, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
            ),
            if (shown.isEmpty && controller.hidden.isEmpty)
              Padding(padding: const EdgeInsets.all(RasqSpacing.md), child: Text(l.pluginsMediaLayersEmpty, key: const ValueKey('media.pro.layers.empty'), style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant))),
            Expanded(
              child: ListView(children: [
                ReorderableListView(
                  key: const ValueKey('media.pro.layers.list'),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  onReorderItem: (from, to) => setLocal(() => controller.reorder(editor, from, to)),
                  children: [
                    for (var i = 0; i < shown.length; i++)
                      () {
                        final layer = shown[i];
                        final (name, icon) = describe(layer);
                        final front = controller.isFront(layer);
                        return ListTile(
                          key: ValueKey('media.pro.layers.${layer.id}'),
                          dense: true,
                          selected: front,
                          leading: Icon(icon),
                          title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          onTap: () => setLocal(() => controller.toggleFront(editor, layer)),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            eye(layer, hidden: false),
                            ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
                          ]),
                        );
                      }(),
                  ],
                ),
                for (final h in controller.hidden)
                  () {
                    final (name, icon) = describe(h.layer);
                    return ListTile(
                      key: ValueKey('media.pro.layers.hidden.${h.layer.id}'),
                      dense: true,
                      enabled: true,
                      leading: Icon(icon, color: scheme.onSurfaceVariant.withValues(alpha: 0.5)),
                      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: 0.6))),
                      subtitle: Text(l.pluginsMediaLayerHidden, style: RasqTypography.caption),
                      trailing: eye(h.layer, hidden: true),
                    );
                  }(),
              ]),
            ),
          ]),
        );
      }),
    );
  } finally {
    // 閉じたら、前に出して見せていたものを元の位置へ。
    controller.restoreFront(editor);
  }
}
