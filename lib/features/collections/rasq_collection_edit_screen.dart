import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/rasq_collections_api.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import 'rasq_collection_form.dart';
import 'rasq_collections.dart';

/// RASQ リスト / クリップの編集 (D-903): プロフィールの編集と同じ並び(バナー → アイコン → 名前 → 説明)。リストは公開 / 非公開も。
/// 画像は選んで全画面の加工画面を通し、保存で送る(やめたら何も変えない)。中身は作成の FOW と共通 ([RasqCollectionForm]、D-911)。
class RasqCollectionEditScreen extends ConsumerStatefulWidget {
  const RasqCollectionEditScreen({super.key, required this.collection});
  final RasqCollection collection;

  @override
  ConsumerState<RasqCollectionEditScreen> createState() => _RasqCollectionEditScreenState();
}

class _RasqCollectionEditScreenState extends ConsumerState<RasqCollectionEditScreen> {
  late final _form = RasqCollectionFormController(
    name: widget.collection.name,
    description: widget.collection.description ?? '',
    isPublic: widget.collection.isPublic,
    iconUrl: widget.collection.iconUrl,
    bannerUrl: widget.collection.bannerUrl,
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final api = ref.read(rasqCollectionsApiProvider);
    final c = widget.collection;
    final f = _form;
    final name = f.name.text.trim();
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
      await api.update(c.id, name: name, description: f.description.text.trim(), isPublic: isList && f.isPublic != c.isPublic ? f.isPublic : null);
      if (f.icon != null) await api.setImage(c.id, RasqCollectionImage.icon, f.icon);
      if (f.removeIcon && c.iconUrl != null) await api.setImage(c.id, RasqCollectionImage.icon, null);
      if (f.banner != null) await api.setImage(c.id, RasqCollectionImage.banner, f.banner);
      if (f.removeBanner && c.bannerUrl != null) await api.setImage(c.id, RasqCollectionImage.banner, null);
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
    final isList = widget.collection.kind == RasqCollectionKind.list;
    return Scaffold(
      appBar: RasqPageHeader(
        title: isList ? l10n.collectionsEditListTitle : l10n.collectionsEditClipTitle,
        actions: [TextButton(key: const ValueKey('rasqCollectionEdit.save'), onPressed: _busy ? null : _save, child: Text(l10n.collectionsSave))],
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 48), children: [
        RasqCollectionForm(controller: _form, kind: widget.collection.kind, error: _error),
      ]),
    );
  }
}
