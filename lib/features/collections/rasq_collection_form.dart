import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../backend/rasq_collections_api.dart';
import '../../l10n/l10n.dart';
import '../profile/profile_image_flow.dart' show ProfileEditBanner, pickAndEditProfileImage, profileAvatarAspect, profileHeaderAspectOf;
import '../profile/rasq_profile_edit_screen.dart' show profileImageContentType;

/// 送る画像(バイト + 種類)。
typedef RasqCollectionImageBytes = ({Uint8List bytes, String contentType});

/// RASQ リスト / クリップの作成と編集で使う中身 (D-911): プロフィールの編集と同じ並び(バナー → アイコン → 名前 → 説明 → 公開)。
/// 作成の FOW と編集のページで同じものを使う。値は [RasqCollectionFormController] に持つ。
class RasqCollectionFormController extends ChangeNotifier {
  RasqCollectionFormController({String name = '', String description = '', this.isPublic = false, this.iconUrl, this.bannerUrl, this.defaultIcon})
      : name = TextEditingController(text: name),
        description = TextEditingController(text: description);

  final TextEditingController name;
  final TextEditingController description;
  bool isPublic;

  /// いまの画像(編集のとき)。
  final Uri? iconUrl;
  final Uri? bannerUrl;

  /// 選んだ画像(まだ送っていない)。
  RasqCollectionImageBytes? icon;
  RasqCollectionImageBytes? banner;
  bool removeIcon = false;
  bool removeBanner = false;

  /// 作成のときの既定のアイコン (D-911: Swing の柄から作る)。アイコンを選ばなければこれを送る。
  RasqCollectionImageBytes? defaultIcon;

  /// 送るアイコン: 選んだもの、無ければ既定(外したら無し)。
  RasqCollectionImageBytes? get iconToSend => icon ?? (removeIcon ? null : defaultIcon);

  void update(VoidCallback f) {
    f();
    notifyListeners();
  }

  @override
  void dispose() {
    name.dispose();
    description.dispose();
    super.dispose();
  }
}

class RasqCollectionForm extends ConsumerWidget {
  const RasqCollectionForm({super.key, required this.controller, required this.kind, this.keyPrefix = 'rasqCollectionEdit', this.error, this.imagesNote});
  final RasqCollectionFormController controller;
  final RasqCollectionKind kind;
  final String keyPrefix;
  final String? error;

  /// 画像を選べないとき(端末のクリップ: 公開してから)の説明。null = 選べる。
  final String? imagesNote;

  static const iconSize = 72.0;

  Future<void> _pick(WidgetRef ref, BuildContext context, bool banner) async {
    final x = await pickAndEditProfileImage(ref, context, cropAspectRatio: banner ? profileHeaderAspectOf(null) : profileAvatarAspect);
    if (x == null) return;
    final v = (bytes: x.bytes, contentType: profileImageContentType(x.name, x.mime));
    controller.update(() {
      if (banner) {
        controller.banner = v;
        controller.removeBanner = false;
      } else {
        controller.icon = v;
        controller.removeIcon = false;
      }
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListenableBuilder(listenable: controller, builder: (context, _) => _build(context, ref));

  Widget _build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    final c = controller;
    final isList = kind == RasqCollectionKind.list;
    final editable = imagesNote == null;
    final empty = ColoredBox(color: scheme.surfaceContainerHighest);
    final bannerImage = c.banner != null
        ? Image.memory(c.banner!.bytes, fit: BoxFit.cover)
        : (c.bannerUrl == null || c.removeBanner ? empty : Image.network(c.bannerUrl.toString(), fit: BoxFit.cover, errorBuilder: (_, _, _) => empty));
    final shownIcon = c.icon ?? (c.removeIcon ? null : (c.iconUrl == null ? c.defaultIcon : null));
    final iconImage = shownIcon != null
        ? ClipRRect(key: ValueKey('$keyPrefix.icon.image'), borderRadius: BorderRadius.circular(iconSize * 0.2), child: Image.memory(shownIcon.bytes, width: iconSize, height: iconSize, fit: BoxFit.cover))
        : (c.iconUrl == null || c.removeIcon
            ? Container(
                width: iconSize,
                height: iconSize,
                decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(iconSize * 0.2)),
                child: Icon(isList ? Icons.people_alt_outlined : Icons.workspaces_outlined, size: 32, color: scheme.onPrimaryContainer),
              )
            : RasqAvatar(imageUrl: c.iconUrl, size: iconSize, rounded: true, fallbackLabel: c.name.text));
    final hasIcon = c.icon != null || (c.iconUrl != null && !c.removeIcon) || (c.iconUrl == null && c.defaultIcon != null && !c.removeIcon);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (error != null) Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(error!, key: ValueKey('$keyPrefix.error'), style: RasqTypography.bodySmall.copyWith(color: tokens.danger))),
      ProfileEditBanner(
        keyPrefix: keyPrefix,
        image: bannerImage,
        onChange: editable ? () => _pick(ref, context, true) : () {},
        buttons: [
          if (editable && (c.banner != null || (c.bannerUrl != null && !c.removeBanner)))
            _RoundButton(
              key: ValueKey('$keyPrefix.banner.remove'),
              icon: Icons.delete_outline,
              tooltip: l10n.collectionsMenuRemoveBanner,
              onTap: () => c.update(() {
                c.banner = null;
                c.removeBanner = true;
              }),
            ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, RasqSpacing.sm),
        child: Row(children: [
          GestureDetector(key: ValueKey('$keyPrefix.icon.change'), onTap: editable ? () => _pick(ref, context, false) : null, child: iconImage),
          const SizedBox(width: RasqSpacing.md),
          Expanded(
            child: editable
                ? Wrap(spacing: RasqSpacing.sm, runSpacing: RasqSpacing.xs, children: [
                    OutlinedButton(onPressed: () => _pick(ref, context, false), child: Text(l10n.collectionsMenuChangeIcon)),
                    if (hasIcon)
                      TextButton(
                        key: ValueKey('$keyPrefix.icon.remove'),
                        onPressed: () => c.update(() {
                          c.icon = null;
                          c.removeIcon = true;
                        }),
                        child: Text(l10n.collectionsMenuRemoveIcon),
                      ),
                  ])
                : Text(imagesNote!, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
          ),
        ]),
      ),
      _Labeled(l10n.collectionsEditNameLabel, RasqInput(key: ValueKey('$keyPrefix.name'), controller: c.name, hintText: l10n.collectionsNameHint)),
      _Labeled(l10n.collectionsEditDescriptionLabel, RasqInput(key: ValueKey('$keyPrefix.description'), controller: c.description, hintText: l10n.collectionsDescriptionHint, maxLines: 5)),
      if (isList)
        RasqSwitchListTile(
          key: ValueKey('$keyPrefix.public'),
          title: l10n.collectionsEditPublic,
          subtitle: l10n.collectionsEditPublicHint,
          value: c.isPublic,
          onChanged: (v) => c.update(() => c.isPublic = v),
        ),
    ]);
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled(this.label, this.child);
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: RasqTypography.caption.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 4),
          child,
        ]),
      );
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.surface,
        shape: CircleBorder(side: BorderSide(color: scheme.outlineVariant)),
        child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(4), child: Icon(icon, size: 18))),
      ),
    );
  }
}
