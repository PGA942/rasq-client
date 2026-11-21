import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../settings/settings_dsl.dart';
import 'embeds.dart' show embedsOfficialKey;
import 'web_login_store.dart';

/// 全ての設定 → プラグイン → **Web ページのログイン** (D-635、docs/PLUGIN_WEB_2026-11-21.md §3.2 / §3.3)。
///
/// - 分け方: プラグインごと / RASQ アカウントごと(既定)/ アプリ全体で 1 つ。
/// - **セーフモード**: オンの間は分け方を灰色にし、プラグインごとに固定。見守り中の端末はいつもセーフモード。
/// - **発行済みのログインの置き場**(通知専用のアクセストークンの「発行済みのトークン」と同じ形): プラグイン・ドメイン・最後に使った日、
///   1 つずつ「消す」(ログインも消える)。アカウントの置き場を消すと、その配下のプラグインごとの置き場も消える。
class WebLoginSettingsScreen extends ConsumerWidget {
  const WebLoginSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final area = ref.watch(settingsAreaProvider(webLoginSettingsArea)).value ?? const <String, Object?>{};
    final store = ref.read(settingsAreaProvider(webLoginSettingsArea).notifier);
    final supervised = ref.watch(childGateProvider).supervised;
    final safe = supervised || area['safeMode'] == true;
    final scope = WebLoginScope.parse(area['scope']);
    final issued = issuedWebLoginStores(area);
    final scheme = Theme.of(context).colorScheme;

    Future<void> remove(IssuedWebLoginStore s) async {
      final under = s.store.scope == WebLoginScope.account && s.store.accountKey != null ? webLoginStoresUnder(issued, s.store.accountKey!) : [s];
      final ids = {for (final x in under) x.store.id};
      await store.set('stores', [for (final x in issued) if (!ids.contains(x.store.id)) x.toJson()]);
      final backend = ref.read(webLoginStoreBackendProvider);
      for (final x in under) {
        await backend.remove(x.store);
      }
    }

    return Scaffold(
      appBar: RasqPageHeader(title: l.webLoginSettingsTitle),
      body: ListView(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, RasqSpacing.xs),
          child: Text(l.webLoginSettingsLead, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        ),
        RasqSwitchListTile(
          key: const ValueKey('webLogin.safeMode'),
          title: l.webLoginSafeModeTitle,
          subtitle: supervised ? l.webLoginSafeModeSupervised : l.webLoginSafeModeSubtitle,
          value: safe,
          enabled: !supervised,
          onChanged: supervised ? null : (v) => store.set('safeMode', v),
        ),
        RasqSectionHeader(title: l.webLoginScopeTitle),
        for (final (v, label, sub) in [
          (WebLoginScope.plugin, l.webLoginScopePlugin, l.webLoginScopePluginSubtitle),
          (WebLoginScope.account, l.webLoginScopeAccount, l.webLoginScopeAccountSubtitle),
          (WebLoginScope.app, l.webLoginScopeApp, l.webLoginScopeAppSubtitle),
        ])
          RasqRadioListTile<WebLoginScope>(
            key: ValueKey('webLogin.scope.${v.name}'),
            title: label,
            subtitle: sub,
            value: v,
            groupValue: safe ? WebLoginScope.plugin : scope,
            enabled: !safe,
            onChanged: safe ? null : (v) => store.set('scope', v.name),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.md),
          child: Text(l.webLoginStrongNote, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        ),
        RasqSectionHeader(title: l.webEmbedsTitle),
        RasqSwitchListTile(
          key: const ValueKey('webLogin.officialEmbeds'),
          title: l.webEmbedsOfficialTitle,
          subtitle: l.webEmbedsOfficialSubtitle,
          value: area[embedsOfficialKey] != false,
          onChanged: (v) => store.set(embedsOfficialKey, v),
        ),
        RasqSectionHeader(title: l.webLoginStoresTitle(issued.length, webLoginStoreLimit)),
        if (issued.isEmpty)
          RasqListTile(key: const ValueKey('webLogin.stores.empty'), title: l.webLoginStoresEmpty, chevron: false, enabled: false),
        for (final s in issued)
          RasqListTile(
            key: ValueKey('webLogin.store.${s.store.id}'),
            title: switch (s.store.scope) {
              WebLoginScope.plugin => s.pluginName ?? s.store.pluginId ?? s.store.id,
              WebLoginScope.account => l.webLoginStoreAccount,
              WebLoginScope.app => l.webLoginScopeApp,
            },
            subtitle: l.webLoginStoreSubtitle(s.hosts.isEmpty ? '—' : s.hosts.join(l.storeListSeparator), MaterialLocalizations.of(context).formatShortDate(s.lastUsed)),
            chevron: false,
            trailing: TextButton(
              key: ValueKey('webLogin.store.${s.store.id}.remove'),
              onPressed: () => remove(s),
              child: Text(l.webLoginStoreRemove, style: TextStyle(color: scheme.error)),
            ),
          ),
      ]),
    );
  }
}
