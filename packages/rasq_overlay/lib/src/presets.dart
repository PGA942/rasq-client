import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart' show RasqSlideBar;

import 'fow.dart';
import 'overlay_entry.dart';
import 'overlay_layer.dart';
import 'overlay_l10n.dart';
import 'overlay_manager.dart';
import 'tethered_panel.dart';

/// Convenience presets on top of [OverlayManager]. These are host-owned L4
/// surfaces; plugins reach them only through host functions (fow.open / alert).
extension OverlayPresets on OverlayManager {
  /// Bottom sheet with grab handle, optional title row (キャンセル / タイトル / 決定).
  Future<T?> showBottomSheet<T>({
    required String id,
    required WidgetBuilder builder,
    String? title,
    String? cancelText = kOverlayDefaultCancel,
    String? confirmText,
    VoidCallback? onConfirm,
    String? ownerId,
    double? maxHeightFactor = 0.9,
    // false の間は確定ボタンを押せない(同意のチェックなど、中身がそろうまで進ませない)。
    ValueListenable<bool>? confirmEnabled,
  }) async {
    final result = await show(RasqOverlayEntry(
      id: id,
      layer: OverlayLayer.bottomSheet,
      alignment: Alignment.bottomCenter,
      ownerId: ownerId,
      semanticsLabel: title,
      builder: (context, handle) {
        final scheme = Theme.of(context).colorScheme;
        final media = MediaQuery.of(context);
        return Material(
          color: scheme.surface,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: media.size.height * (maxHeightFactor ?? 0.9)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 8),
              Container(width: 40, height: 4, decoration: BoxDecoration(color: scheme.onSurface, borderRadius: BorderRadius.circular(2))),
              if (title != null || cancelText != null || confirmText != null)
                SizedBox(
                  height: 44,
                  child: Row(children: [
                    if (cancelText != null)
                      TextButton(onPressed: handle.cancel, child: Text(overlayCancelLabel(context, cancelText), style: TextStyle(color: scheme.onSurfaceVariant)))
                    else
                      const SizedBox(width: 80),
                    Expanded(child: Center(child: Text(title ?? '', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)))),
                    if (confirmText != null)
                      ValueListenableBuilder<bool>(
                        valueListenable: confirmEnabled ?? const AlwaysStoppedAnimation(true),
                        builder: (context, enabled, _) => TextButton(
                          onPressed: enabled
                              ? () {
                                  onConfirm?.call();
                                  handle.close(result: true);
                                }
                              : null,
                          child: Text(confirmText, style: TextStyle(color: enabled ? scheme.primary : scheme.onSurfaceVariant)),
                        ),
                      )
                    else
                      const SizedBox(width: 80),
                  ]),
                ),
              Flexible(child: SafeArea(top: false, child: builder(context))),
            ]),
          ),
        );
      },
    ));
    return result as T?;
  }

  /// Alert / confirm dialog. Modal: barrier taps are ignored (明示的操作必須).
  Future<bool> showAlert({
    required String id,
    required String title,
    String? message,
    String confirmText = 'OK',
    String? cancelText,
    bool destructive = false,
    String? ownerId,
  }) async {
    final result = await show(RasqOverlayEntry(
      id: id,
      layer: OverlayLayer.modal,
      alignment: Alignment.center,
      ownerId: ownerId,
      semanticsLabel: title,
      builder: (context, handle) {
        final scheme = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Material(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                if (message != null) ...[const SizedBox(height: 8), Text(message, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center)],
                const SizedBox(height: 12),
                // 入りきらない長さの文言は縦に積む(横に並べると、はみ出す)。
                OverflowBar(alignment: MainAxisAlignment.end, overflowAlignment: OverflowBarAlignment.end, children: [
                  if (cancelText != null) TextButton(onPressed: () => handle.close(result: false), child: Text(cancelText)),
                  TextButton(
                    onPressed: () => handle.close(result: true),
                    child: Text(confirmText, style: TextStyle(color: destructive ? scheme.error : scheme.primary, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ]),
            ),
          ),
        );
      },
    ));
    return result == true;
  }

  /// 選択式のポップアップ (D-177): タイトル + 縦に並ぶ選択肢(下書きの「上書き / 新規保存 /
  /// 変更を破棄 / キャンセル」など)。選ばれた値を返す。[cancelText] の行と barrier 外は null。
  Future<T?> showChoiceAlert<T>({
    required String id,
    required String title,
    required List<RasqAlertChoice<T>> choices,
    String? message,
    String? cancelText = kOverlayDefaultCancel,
    String? ownerId,
  }) async {
    final result = await show(RasqOverlayEntry(
      id: id,
      layer: OverlayLayer.modal,
      alignment: Alignment.center,
      ownerId: ownerId,
      semanticsLabel: title,
      builder: (context, handle) {
        final scheme = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Material(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                if (message != null) ...[const SizedBox(height: 8), Text(message, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center)],
                const SizedBox(height: 12),
                for (final c in choices)
                  TextButton(
                    key: c.key,
                    onPressed: () => handle.close(result: c.value),
                    child: Text(c.label, style: TextStyle(color: c.destructive ? scheme.error : scheme.primary, fontWeight: c.primary ? FontWeight.w700 : FontWeight.w400)),
                  ),
                if (cancelText != null) TextButton(onPressed: handle.cancel, child: Text(overlayCancelLabel(context, cancelText), style: TextStyle(color: scheme.onSurfaceVariant))),
              ]),
            ),
          ),
        );
      },
    ));
    return result is T ? result : null;
  }

  /// Function Override Widget: docked, resizable bottom panel.
  /// `builder` receives the handle so the content can close itself with a result.
  Future<T?> showFow<T>({
    required String id,
    required OverlayWidgetBuilder builder,
    FowSpec? spec,
    String? ownerId,
    String? semanticsLabel,
    OverlayBarrierBehavior? barrierBehavior,
    VoidCallback? onBarrierTap,
    ValueListenable<bool>? barrierEnabled,
  }) async {
    final result = await show(RasqOverlayEntry(
      id: id,
      layer: OverlayLayer.fow,
      alignment: Alignment.bottomCenter,
      ownerId: ownerId,
      semanticsLabel: semanticsLabel ?? spec?.title,
      fow: spec ?? FowSpec(),
      barrierBehavior: barrierBehavior,
      onBarrierTap: onBarrierTap,
      barrierEnabled: barrierEnabled,
      builder: builder,
    ));
    return result as T?;
  }

  /// Dropdown menu anchored to a widget (長押しメニュー / ソート選択 / アカウント切替).
  /// [dense] = compact variant for small sort menus.
  ///
  /// [tetherAnchorChild] を渡すと、**ボタンにつながった形**([TetheredPanel]、D-513)で出す: 「…」などのボタンから開くメニュー。
  /// 渡すのは元のボタンのアイコン(パネルがボタンを覆うので、首の中に同じものを描く)。[tetherSide] = 開く側(入らなければ反対)。
  Future<T?> showDropdown<T>({
    required String id,
    required Rect anchor,
    required List<RasqDropdownItem<T>> items,
    String? ownerId,
    bool dense = false,
    Widget? tetherAnchorChild,
    TetherSide tetherSide = TetherSide.below,
  }) async {
    for (final open in entries) {
      if (_dropdownEntries[open] == true && open.id != ownerId && open.id != id) {
        close(open.id, reason: OverlayCloseReason.replaced);
      }
    }
    final legacy = legacyDropdownMenus;
    final width = legacy ? (dense ? 220.0 : 260.0) : (dense ? 300.0 : 340.0);
    Widget menu(OverlayHandle handle) {
      void onPick(T value) => handle.close(result: _Picked(value));
      return legacy
          ? _DropdownList<T>(id: id, items: items, dense: dense, onPick: onPick)
          : DropdownActionGrid<T>(id: id, items: items, dense: dense, onPick: onPick);
    }

    final spec = FowSpec(
      anchor: anchor,
      useAnchorColumn: true,
      barrierAboveOtherFows: true,
      tether: FowTether(anchorChild: tetherAnchorChild, preferredSide: tetherSide, width: width, fitContent: true),
      aboveSidebar: true,
      showHandle: false,
      resizable: false,
    );
    final fow = RasqOverlayEntry(
      id: id,
      layer: OverlayLayer.fow,
      ownerId: ownerId,
      fow: spec,
      barrierBehavior: OverlayBarrierBehavior.dismissDiscard,
      builder: (_, handle) => menu(handle),
    );
    // Draw above sheets and video, or use the dropdown layer while FOW is suspended.
    final useDropdownLayer = isFowSuspended(fow) ||
        entries.any((e) => e.layer == OverlayLayer.bottomSheet || e.layer == OverlayLayer.vcVideo || e.layer == OverlayLayer.modal);
    final entry = useDropdownLayer
        ? RasqOverlayEntry(
            id: id,
            layer: OverlayLayer.dropdown,
            ownerId: ownerId,
            builder: (context, handle) {
              final content = menu(handle);
              Widget panel(double progress) => TetheredPanel(
                    key: ValueKey('$id.tether'),
                    anchor: anchor,
                    width: width,
                    preferredSide: tetherSide,
                    progress: progress,
                    anchorChild: tetherAnchorChild,
                    onAnchorTap: handle.cancel,
                    child: content,
                  );
              final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
              return SizedBox.expand(
                child: still
                    ? panel(1)
                    : TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 140),
                        curve: Curves.easeOutCubic,
                        builder: (_, progress, _) => panel(progress),
                      ),
              );
            },
          )
        : fow;
    _dropdownEntries[entry] = true;
    return _unwrap<T>(await show(entry));
  }
}

final _dropdownEntries = Expando<bool>();

/// メニューの答え: 項目を押した([_Picked])か、外から `close(id, result: 値)` で渡された値そのもの。
T? _unwrap<T>(Object? result) => switch (result) { _Picked(:final value) => value is T ? value : null, T v => v, _ => null };

/// 選んだ値(null の値も「選んだ」と分かるように包む)。
class _Picked {
  const _Picked(this.value);
  final Object? value;
}

/// ドロップダウンの項目を四角いアクションボタンで並べる (D-974)。横に 3 つ(狭ければ 2 つ)、高さは中身に合わせ、多ければスクロール。
class DropdownActionGrid<T> extends StatelessWidget {
  const DropdownActionGrid({super.key, required this.id, required this.items, required this.onPick, this.dense = false});
  final String id;
  final List<RasqDropdownItem<T>> items;
  final ValueChanged<T> onPick;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, c) {
      const gap = 8.0, pad = 10.0;
      final w = c.maxWidth.isFinite ? c.maxWidth : 340.0;
      final cols = w < 240 ? 2 : 3;
      final tileW = ((w - pad * 2 - gap * (cols - 1)) / cols).floorToDouble();
      final grid = Padding(
        key: ValueKey('$id.menu'),
        padding: const EdgeInsets.all(pad),
        child: Wrap(spacing: gap, runSpacing: gap, children: [
          for (var i = 0; i < items.length; i++)
            SizedBox(
              width: tileW,
              child: _ActionTile(
                inkKey: ValueKey('dropdown.$id.$i'),
                item: items[i],
                dense: dense,
                scheme: scheme,
                onTap: items[i].enabled ? () => onPick(items[i].value) : null,
              ),
            ),
        ]),
      );
      return OverlayMenuScroll(child: grid);
    });
  }
}

class _DropdownList<T> extends StatelessWidget {
  const _DropdownList({required this.id, required this.items, required this.onPick, required this.dense});

  final String id;
  final List<RasqDropdownItem<T>> items;
  final ValueChanged<T> onPick;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return OverlayMenuScroll(
      child: Padding(
        key: ValueKey('$id.menu'),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, item) in items.indexed) ...[
              _row(item, i, scheme),
              if (i < items.length - 1) Divider(height: 1, color: scheme.outlineVariant),
            ],
          ],
        ),
      ),
    );
  }

  Widget _row(RasqDropdownItem<T> item, int index, ColorScheme scheme) {
    final color = item.destructive ? scheme.error : (item.accent ? scheme.primary : scheme.onSurface);
    final icon = item.checked ? Icons.check : item.icon;
    return InkWell(
      key: ValueKey('dropdown.$id.$index'),
      onTap: item.enabled ? () => onPick(item.value) : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: dense ? 34 : 44),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: dense ? 12 : 16, vertical: 6),
          child: Opacity(
            opacity: item.enabled ? 1 : 0.45,
            child: Row(children: [
              if (icon != null) ...[
                Icon(icon, size: dense ? 14 : 18, color: item.checked ? scheme.primary : color),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(item.label, style: TextStyle(fontSize: dense ? 12.5 : 14, fontWeight: FontWeight.w600, color: color)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.inkKey, required this.item, required this.dense, required this.scheme, required this.onTap});

  /// 押すところ(InkWell)の鍵 = 前のドロップダウンの項目の鍵。
  final Key inkKey;
  final RasqDropdownItem<Object?> item;
  final bool dense;
  final ColorScheme scheme;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = item.destructive ? scheme.error : (item.accent ? scheme.primary : scheme.onSurface);
    final faded = onTap == null;
    return Opacity(
      opacity: faded ? 0.45 : 1,
      child: Material(
        color: item.checked ? scheme.primaryContainer.withValues(alpha: 0.6) : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: item.checked ? BorderSide(color: scheme.primary, width: 1.5) : BorderSide.none,
        ),
        child: InkWell(
          key: inkKey,
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: dense ? 56 : 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                if (item.checked)
                  Icon(Icons.check, size: dense ? 16 : 18, color: scheme.primary)
                else if (item.icon != null)
                  Icon(item.icon, size: dense ? 18 : 20, color: color),
                if (item.checked || item.icon != null) const SizedBox(height: 4),
                // 長い項目は折り返す(はみ出しで overflow にしない)。
                Text(
                  item.label,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: dense ? 12 : 13, fontWeight: FontWeight.w600, color: color),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A menu owns its scroll position even when its anchor is in another scrollable.
class OverlayMenuScroll extends StatefulWidget {
  const OverlayMenuScroll({super.key, required this.child});
  final Widget child;
  @override
  State<OverlayMenuScroll> createState() => _OverlayMenuScrollState();
}

class _OverlayMenuScrollState extends State<OverlayMenuScroll> {
  final _controller = ScrollController();
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => RasqSlideBar(controller: _controller,
      child: SingleChildScrollView(controller: _controller, child: widget.child));
}

class RasqDropdownItem<T> {
  const RasqDropdownItem(this.label, this.value, {this.checked = false, this.destructive = false, this.accent = false, this.enabled = true, this.icon});
  final String label;

  /// アクションボタンのアイコン (D-974)。無ければ文字だけ。
  final IconData? icon;
  final T value;
  final bool checked;
  final bool destructive;
  final bool accent;
  final bool enabled;
}

/// [OverlayPresets.showChoiceAlert] の 1 行。
class RasqAlertChoice<T> {
  const RasqAlertChoice(this.label, this.value, {this.primary = false, this.destructive = false, this.key});
  final String label;
  final T value;

  /// 太字(既定の操作)。
  final bool primary;
  final bool destructive;
  final Key? key;
}
