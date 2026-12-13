import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../backend/rasq_collections_api.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../profile/profile_image_flow.dart' show ProfileEditBanner, pickAndEditProfileImage, profileAvatarAspect, profileHeaderAspectOf;
import '../profile/rasq_profile_edit_screen.dart' show profileImageContentType;
import 'rasq_collections.dart';

/// RASQ リスト / クリップの編集 (D-903): プロフィールの編集と同じ並び(バナー → アイコン → 名前 → 説明)。リストは公開 / 非公開も。
/// 画像は選んで全画面の加工画面を通し、保存で送る(やめたら何も変えない)。
class RasqCollectionEditScreen extends ConsumerStatefulWidget {
  const RasqCollectionEditScreen({super.key, required this.collection});
  final RasqCollection collection;

  @override
  ConsumerState<RasqCollectionEditScreen> createState() => _RasqCollectionEditScreenState();
}

typedef _Image = ({Uint8List bytes, String contentType});

class _RasqCollectionEditScreenState extends ConsumerState<RasqCollectionEditScreen> {
  late final _name = TextEditingController(text: widget.collection.name);
  late final _description = TextEditingController(text: widget.collection.description ?? '');
  late bool _public = widget.collection.isPublic;
  _Image? _icon;
  _Image? _banner;
  bool _removeIcon = false;
  bool _removeBanner = false;
  bool _busy = false;
  String? _error;

  static const _iconSize = 72.0;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pick(bool banner) async {
    final x = await pickAndEditProfileImage(ref, context, cropAspectRatio: banner ? profileHeaderAspectOf(null) : profileAvatarAspect);
    if (x == null || !mounted) return;
    final v = (bytes: x.bytes, contentType: profileImageContentType(x.name, x.mime));
    setState(() {
      if (banner) {
        _banner = v;
        _removeBanner = false;
      } else {
        _icon = v;
        _removeIcon = false;
      }
    });
  }

  Future<void> _save() async {
    final api = ref.read(rasqCollectionsApiProvider);
    final c = widget.collection;
    final name = _name.text.trim();
    if (api == null || _busy) return;
    if (name.isEmpty) {
      setState(() => _error = context.l10n.collectionsNameHint);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final isList = c.kind == RasqCollectionKind.list;
      await api.update(c.id, name: name, description: _description.text.trim(), isPublic: isList && _public != c.isPublic ? _public : null);
      if (_icon != null) await api.setImage(c.id, RasqCollectionImage.icon, _icon);
      if (_removeIcon && c.iconUrl != null) await api.setImage(c.id, RasqCollectionImage.icon, null);
      if (_banner != null) await api.setImage(c.id, RasqCollectionImage.banner, _banner);
      if (_removeBanner && c.bannerUrl != null) await api.setImage(c.id, RasqCollectionImage.banner, null);
      ref.invalidate(rasqCollectionProvider(c.id));
      if (c.code != null) ref.invalidate(rasqCollectionProvider(c.code!));
      invalidateRasqCollections(ref);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = context.l10n.collectionsActionFailed('$e'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    final c = widget.collection;
    final isList = c.kind == RasqCollectionKind.list;
    final empty = ColoredBox(color: scheme.surfaceContainerHighest);
    final bannerImage = _banner != null
        ? Image.memory(_banner!.bytes, fit: BoxFit.cover)
        : (c.bannerUrl == null || _removeBanner ? empty : Image.network(c.bannerUrl.toString(), fit: BoxFit.cover, errorBuilder: (_, _, _) => empty));
    final iconImage = _icon != null
        ? ClipRRect(borderRadius: BorderRadius.circular(_iconSize * 0.2), child: Image.memory(_icon!.bytes, width: _iconSize, height: _iconSize, fit: BoxFit.cover))
        : (c.iconUrl == null || _removeIcon
            ? Container(
                width: _iconSize,
                height: _iconSize,
                decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(_iconSize * 0.2)),
                child: Icon(isList ? Icons.people_alt_outlined : Icons.workspaces_outlined, size: 32, color: scheme.onPrimaryContainer),
              )
            : RasqAvatar(imageUrl: c.iconUrl, size: _iconSize, rounded: true, fallbackLabel: c.name));
    return Scaffold(
      appBar: RasqPageHeader(
        title: isList ? l10n.collectionsEditListTitle : l10n.collectionsEditClipTitle,
        actions: [TextButton(key: const ValueKey('rasqCollectionEdit.save'), onPressed: _busy ? null : _save, child: Text(l10n.collectionsSave))],
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 48), children: [
        if (_error != null) Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(_error!, key: const ValueKey('rasqCollectionEdit.error'), style: RasqTypography.bodySmall.copyWith(color: tokens.danger))),
        ProfileEditBanner(
          keyPrefix: 'rasqCollectionEdit',
          image: bannerImage,
          onChange: () => _pick(true),
          buttons: [
            if (_banner != null || (c.bannerUrl != null && !_removeBanner))
              _RoundButton(
                key: const ValueKey('rasqCollectionEdit.banner.remove'),
                icon: Icons.delete_outline,
                tooltip: l10n.collectionsMenuRemoveBanner,
                onTap: () => setState(() {
                  _banner = null;
                  _removeBanner = true;
                }),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, RasqSpacing.sm),
          child: Row(children: [
            GestureDetector(key: const ValueKey('rasqCollectionEdit.icon.change'), onTap: () => _pick(false), child: iconImage),
            const SizedBox(width: RasqSpacing.md),
            Expanded(
              child: Wrap(spacing: RasqSpacing.sm, runSpacing: RasqSpacing.xs, children: [
                OutlinedButton(onPressed: () => _pick(false), child: Text(l10n.collectionsMenuChangeIcon)),
                if (_icon != null || (c.iconUrl != null && !_removeIcon))
                  TextButton(
                    key: const ValueKey('rasqCollectionEdit.icon.remove'),
                    onPressed: () => setState(() {
                      _icon = null;
                      _removeIcon = true;
                    }),
                    child: Text(l10n.collectionsMenuRemoveIcon),
                  ),
              ]),
            ),
          ]),
        ),
        _Labeled(l10n.collectionsEditNameLabel, RasqInput(key: const ValueKey('rasqCollectionEdit.name'), controller: _name, hintText: l10n.collectionsNameHint)),
        _Labeled(l10n.collectionsEditDescriptionLabel, RasqInput(key: const ValueKey('rasqCollectionEdit.description'), controller: _description, hintText: l10n.collectionsDescriptionHint, maxLines: 5)),
        if (isList)
          RasqSwitchListTile(
            key: const ValueKey('rasqCollectionEdit.public'),
            title: l10n.collectionsEditPublic,
            subtitle: l10n.collectionsEditPublicHint,
            value: _public,
            onChanged: (v) => setState(() => _public = v),
          ),
      ]),
    );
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
