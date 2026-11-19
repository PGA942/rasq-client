import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../plugins/slot_plugins.dart' show SlotIds, slotPluginsForProvider;
import '../search/search_cdn.dart';
import 'settings_dsl.dart' show settingsAreaProvider;

/// 設定「キャッシュネットワークの設定」(D-620、docs/SEARCH_CDN.md §4): CDN の URL、宣言の様子(名前・取り決め・メディアの種類)、
/// `search.media` のプラグインの有効 / 無効。
class SearchCdnScreen extends ConsumerStatefulWidget {
  const SearchCdnScreen({super.key});
  @override
  ConsumerState<SearchCdnScreen> createState() => _SearchCdnScreenState();
}

class _SearchCdnScreenState extends ConsumerState<SearchCdnScreen> {
  final _url = TextEditingController();
  bool _filled = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = _url.text.trim();
    await ref.read(settingsAreaProvider(searchCdnArea).notifier).set(searchCdnUrlKey, v);
    ref.invalidate(searchCdnInfoProvider);
  }

  Future<void> _setPlugin(String id, bool on) async {
    final cur = {for (final x in (ref.read(settingsAreaProvider(searchCdnArea)).value?[searchCdnPluginsOffKey] as List? ?? const [])) '$x'};
    on ? cur.remove(id) : cur.add(id);
    await ref.read(settingsAreaProvider(searchCdnArea).notifier).set(searchCdnPluginsOffKey, cur.toList());
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final area = ref.watch(settingsAreaProvider(searchCdnArea)).value;
    if (!_filled && area != null) {
      _filled = true;
      _url.text = area[searchCdnUrlKey] as String? ?? '';
    }
    final configured = ref.watch(searchCdnUrlProvider) != null;
    final info = ref.watch(searchCdnInfoProvider);
    final off = {for (final x in (area?[searchCdnPluginsOffKey] as List? ?? const [])) '$x'};
    final plugins = ref.watch(slotPluginsForProvider(SlotIds.searchMedia));
    final status = !configured
        ? l.settingsSearchCdnNotSet
        : info.isLoading
            ? '…'
            : info.value == null
                ? l.settingsSearchCdnUnreachable
                : l.settingsSearchCdnConnected(info.value!.name ?? info.value!.base.host);
    return Scaffold(
      appBar: RasqPageHeader(title: l.settingsSearchCdnTitle),
      body: ListView(children: [
        RasqCaption(l.settingsSearchCdnCaption, padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, 0)),
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.sm, 0),
          child: Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('searchCdn.url'),
                controller: _url,
                keyboardType: TextInputType.url,
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(labelText: l.settingsSearchCdnUrl, hintText: 'https://cdn.example', isDense: true),
              ),
            ),
            TextButton(key: const ValueKey('searchCdn.save'), onPressed: _save, child: Text(l.settingsSearchCdnSave)),
          ]),
        ),
        RasqSectionHeader(title: l.settingsSearchCdnStatus),
        RasqValueListTile(key: const ValueKey('searchCdn.status'), title: l.settingsSearchCdnStatus, value: status),
        if (info.value case final i?) ...[
          RasqValueListTile(title: l.settingsSearchCdnProtocol, value: i.protocol),
          RasqValueListTile(
            key: const ValueKey('searchCdn.media'),
            title: l.settingsSearchCdnMedia,
            value: i.hasMedia ? [for (final t in i.mediaTypes) t.type].join(' / ') : l.settingsSearchCdnMediaNone,
          ),
        ],
        RasqSectionHeader(title: l.settingsSearchCdnPlugins),
        if (plugins.isEmpty)
          Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(l.settingsSearchCdnPluginsNone, style: RasqTypography.bodySmall))
        else
          for (final p in plugins)
            RasqSwitchListTile(
              key: ValueKey('searchCdn.plugin.${p.id}'),
              title: p.manifest.name,
              subtitle: p.manifest.description,
              value: !off.contains(p.id),
              onChanged: (v) => _setPlugin(p.id, v),
            ),
        const SizedBox(height: RasqSpacing.xl),
      ]),
    );
  }
}
