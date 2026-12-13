import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../settings/settings_dsl.dart';
import 'rai_pack.dart';

/// パックのファイル(.raipack / .zip)を選ぶ口(テストで差し替える)。null = やめた。
final raiPackPickerProvider = Provider<Future<Uint8List?> Function()>((ref) => () async {
      final f = await fs.openFile(acceptedTypeGroups: [fs.XTypeGroup(label: appL10n.raiPackPickerLabel, extensions: const ['raipack', 'zip'])]);
      return f == null ? null : await f.readAsBytes();
    });

/// RAi のパック (D-916): いつもの RAi / 読み込んだパックから選ぶ・読み込む・消す・音を鳴らすか。
class RaiPackScreen extends ConsumerStatefulWidget {
  const RaiPackScreen({super.key});

  @override
  ConsumerState<RaiPackScreen> createState() => _RaiPackScreenState();
}

class _RaiPackScreenState extends ConsumerState<RaiPackScreen> {
  String? _error;
  bool _busy = false;

  String _errorText(AppLocalizations l, RaiPackException e) => switch (e.error) {
        RaiPackError.tooLarge => l.raiPackErrorTooLarge,
        RaiPackError.notZip => l.raiPackErrorNotZip,
        RaiPackError.noManifest => l.raiPackErrorNoManifest,
        RaiPackError.unsupportedFormat => l.raiPackErrorFormat(e.detail),
        RaiPackError.badManifest => l.raiPackErrorManifest(e.detail),
        RaiPackError.missingFile => l.raiPackErrorMissing(e.detail),
        RaiPackError.badFile => l.raiPackErrorBadFile(e.detail),
      };

  Future<void> _import() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final bytes = await ref.read(raiPackPickerProvider)();
      if (bytes == null) return;
      final pack = await importRaiPack(ref, bytes);
      if (mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.l10n.raiPackImported(pack.name))));
    } on RaiPackException catch (e) {
      if (mounted) setState(() => _error = _errorText(context.l10n, e));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final entries = ref.watch(raiPackEntriesProvider);
    final active = ref.watch(raiActivePackIdProvider);
    Widget mark(bool on) => Icon(on ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 22, color: on ? scheme.primary : scheme.outline);
    return Scaffold(
      appBar: RasqPageHeader(title: l.raiPackTitle, onBack: () => Navigator.of(context).maybePop()),
      body: ListView(key: const ValueKey('rai.pack'), padding: const EdgeInsets.only(bottom: RasqSpacing.xl), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, RasqSpacing.xs),
          child: Text(l.raiPackIntro, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        ),
        RasqListTile(
          key: const ValueKey('rai.pack.default'),
          title: l.raiPackDefault,
          leading: mark(active == null),
          chevron: false,
          onTap: () => selectRaiPack(ref, null),
        ),
        for (final e in entries)
          RasqListTile(
            key: ValueKey('rai.pack.${e.id}'),
            title: e.name,
            subtitle: e.author.isEmpty ? null : e.author,
            leading: mark(active == e.id),
            chevron: false,
            onTap: () => selectRaiPack(ref, e.id),
            trailing: RasqIconButton(
              key: ValueKey('rai.pack.delete.${e.id}'),
              icon: Icons.delete_outline,
              size: 20,
              tooltip: l.raiPackDelete,
              onPressed: () => deleteRaiPack(ref, e.id),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              key: const ValueKey('rai.pack.import'),
              onPressed: _busy ? null : _import,
              icon: const Icon(Icons.file_open_outlined),
              label: Text(l.raiPackImport),
            ),
          ),
        ),
        if (_error != null) RasqNotice.warning(key: const ValueKey('rai.pack.error'), text: _error!, margin: const EdgeInsets.symmetric(horizontal: RasqSpacing.page)),
        RasqSwitchListTile(
          title: l.raiPackSound,
          subtitle: l.raiPackSoundHint,
          value: ref.watch(raiPackSoundOnProvider),
          onChanged: (v) => ref.read(settingsAreaProvider(raiPackArea).notifier).set('sound', v),
        ),
      ]),
    );
  }
}
