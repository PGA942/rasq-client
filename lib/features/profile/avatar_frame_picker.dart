import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';

/// アイコンフレームを選ぶ FOW (D-892、Misskey のアイコンデコレーション)。
///
/// 上に自分のアイコン(猫耳も)にいまの選択を重ねた見本、その下にフレームの一覧(押すと選ぶ / もう一度押すと外す)、選んだ
/// フレームの回転・左右反転・ずれ。絵文字ピッカーの作法: キャンセル(外側のタップ・esc)は何も変えず、決定でサーバーへ送る。
/// フレームは [avatarFrameMax] = 8 つまで(重ねる順 = 選んだ順)。戻り値 = 替えたあとのフレーム(替えなかった / 失敗 → null)。
Future<List<AvatarDecoration>?> showAvatarFramePicker(WidgetRef ref, {required UserSummary me, required SnsSession session}) async {
  final manager = ref.read(overlayManagerProvider);
  const id = 'profile.avatarFrame';
  if (manager.contains(id)) return null;
  final draft = ValueNotifier<List<AvatarDecoration>>([...me.avatarDecorations.take(avatarFrameMax)]);
  try {
    final ok = await manager.showFow<bool>(
      id: id,
      spec: FowSpec(
        title: appL10n.avatarFrameTitle,
        cancelText: appL10n.avatarFrameCancel,
        confirmText: appL10n.avatarFrameSave,
        initialHeightFactor: 0.7,
        minHeightFactor: 0.3,
        maxHeightFactor: 0.92,
      ),
      builder: (_, _) => AvatarFramePickerBody(me: me, session: session, draft: draft),
    );
    if (ok != true) return null;
    return await session.setAvatarDecorations(draft.value);
  } finally {
    draft.dispose();
  }
}

/// 一度に付けられるフレームの数 (D-892)。サーバーのロールの上限がこれより小さければ、決定のときにサーバーが断る。
const avatarFrameMax = 8;

final _optionsProvider = FutureProvider.autoDispose.family<List<AvatarDecorationOption>, SnsSession>((ref, s) => s.avatarDecorationOptions());

class AvatarFramePickerBody extends ConsumerStatefulWidget {
  const AvatarFramePickerBody({super.key, required this.me, required this.session, required this.draft});
  final UserSummary me;
  final SnsSession session;
  final ValueNotifier<List<AvatarDecoration>> draft;

  @override
  ConsumerState<AvatarFramePickerBody> createState() => _AvatarFramePickerBodyState();
}

class _AvatarFramePickerBodyState extends ConsumerState<AvatarFramePickerBody> {
  /// 位置と向きを直しているフレーム(draft の番号)。
  int _active = 0;

  void _toggle(AvatarDecorationOption o) {
    final list = [...widget.draft.value];
    final at = list.indexWhere((d) => d.id == o.id);
    if (at >= 0) {
      // もう選んでいるもの: 直している最中なら外す、そうでなければ直す対象にする。
      if (at == _active) {
        list.removeAt(at);
        _active = (list.length - 1).clamp(0, avatarFrameMax);
      } else {
        _active = at;
      }
    } else {
      if (list.length >= avatarFrameMax) return;
      list.add(AvatarDecoration(id: o.id, url: o.url));
      _active = list.length - 1;
    }
    setState(() {});
    widget.draft.value = list;
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final draft = widget.draft;
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final options = ref.watch(_optionsProvider(widget.session));
    return ValueListenableBuilder<List<AvatarDecoration>>(
      valueListenable: draft,
      builder: (context, chosen, _) {
        final active = chosen.isEmpty ? -1 : _active.clamp(0, chosen.length - 1);
        final current = active < 0 ? null : chosen[active];
        void update(AvatarDecoration Function(AvatarDecoration d) f) {
          if (current == null) return;
          draft.value = [for (var i = 0; i < chosen.length; i++) i == active ? f(chosen[i]) : chosen[i]];
        }

        return ListView(key: const ValueKey('avatarFrame.body'), padding: const EdgeInsets.all(RasqSpacing.md), children: [
          // 見本: 猫耳も含めて、実際の描き方で。
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: RasqAvatar(
                key: const ValueKey('avatarFrame.preview'),
                imageUrl: me.avatarUrl,
                size: 96,
                fallbackLabel: me.displayName,
                catEars: me.isCat,
                decorations: chosen,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: RasqSpacing.xs),
            child: Text(l.avatarFrameCount(chosen.length, avatarFrameMax), key: const ValueKey('avatarFrame.count'), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
          ),
          options.when(
            loading: () => const RasqLoading(),
            error: (e, _) => Text(l.avatarFrameLoadFailed('$e'), style: RasqTypography.bodySmall.copyWith(color: scheme.error)),
            data: (list) => list.isEmpty
                ? Text(l.avatarFrameEmpty, style: RasqTypography.bodySmall)
                : Wrap(spacing: RasqSpacing.sm, runSpacing: RasqSpacing.sm, children: [
                    for (final o in list)
                      Tooltip(
                        message: o.description.isEmpty ? o.name : '${o.name}\n${o.description}',
                        child: InkWell(
                          key: ValueKey('avatarFrame.option.${o.id}'),
                          borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
                          onTap: () => _toggle(o),
                          child: Container(
                            width: 72,
                            height: 72,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              border: Border.all(color: current?.id == o.id ? scheme.primary : (chosen.any((d) => d.id == o.id) ? scheme.primary.withValues(alpha: 0.5) : scheme.outlineVariant), width: chosen.any((d) => d.id == o.id) ? 2 : 1),
                              borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
                            ),
                            child: Stack(children: [
                              Positioned.fill(child: Image(image: rasqMediaImage(context, o.url, decodeWidth: 128), fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink())),
                              if (o.roleIds.isNotEmpty) Positioned(right: 0, top: 0, child: Icon(Icons.lock_outline, size: 14, color: scheme.onSurfaceVariant)),
                              // 選んだ順(重ねる順)の番号。
                              if (chosen.indexWhere((d) => d.id == o.id) case final n when n >= 0)
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  child: CircleAvatar(radius: 9, backgroundColor: scheme.primary, child: Text('${n + 1}', style: TextStyle(fontSize: 10, color: scheme.onPrimary, fontWeight: FontWeight.w700))),
                                ),
                            ]),
                          ),
                        ),
                      ),
                  ]),
          ),
          if (current != null) ...[
            const SizedBox(height: RasqSpacing.md),
            RasqSectionHeader(title: l.avatarFrameAdjust),
            _slider(l.avatarFrameAngle, current.angle, -0.5, 0.5, (v) => update((d) => _copy(d, angle: v))),
            _slider(l.avatarFrameOffsetX, current.offsetX, -0.25, 0.25, (v) => update((d) => _copy(d, offsetX: v))),
            _slider(l.avatarFrameOffsetY, current.offsetY, -0.25, 0.25, (v) => update((d) => _copy(d, offsetY: v))),
            SwitchListTile(key: const ValueKey('avatarFrame.flip'), contentPadding: EdgeInsets.zero, title: Text(l.avatarFrameFlip), value: current.flipH, onChanged: (v) => update((d) => _copy(d, flipH: v))),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('avatarFrame.remove'),
                onPressed: () {
                  final list = [...chosen]..removeAt(active);
                  setState(() => _active = (list.length - 1).clamp(0, avatarFrameMax));
                  draft.value = list;
                },
                icon: const Icon(Icons.close),
                label: Text(l.avatarFrameRemove),
              ),
            ),
          ],
        ]);
      },
    );
  }

  static AvatarDecoration _copy(AvatarDecoration d, {double? angle, bool? flipH, double? offsetX, double? offsetY}) =>
      AvatarDecoration(id: d.id, url: d.url, angle: angle ?? d.angle, flipH: flipH ?? d.flipH, offsetX: offsetX ?? d.offsetX, offsetY: offsetY ?? d.offsetY);

  Widget _slider(String label, double value, double min, double max, ValueChanged<double> onChanged) => Row(children: [
        SizedBox(width: 72, child: Text(label, style: RasqTypography.bodySmall)),
        Expanded(child: Slider(value: value.clamp(min, max), min: min, max: max, divisions: 20, onChanged: onChanged)),
      ]);
}
