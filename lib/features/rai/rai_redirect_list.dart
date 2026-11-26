import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../home/plugin_actions.dart' show pluginActionsProvider;
import '../settings/settings_dsl.dart';
import 'rai_llm.dart' show raiModelSpecs;
import 'rai_redirect.dart';

/// 設定 → RAi →「RAi に渡すアクション」(D-701、HANDOFF 2026-11-26): いま動いているプラグインの、RAi に渡すアクション
/// (`redirect: rai`)を並べ、保存した値(使うモデル・開いたら送るか)を見せる。押すと投稿のボタンの長押しと同じ編集
/// ([editRaiRedirect]、置き場 `rai.redirect.actions`)。キャンセルすれば何も保存しない。
Future<void> showRaiRedirectList(BuildContext context, WidgetRef ref) => showDialog<void>(
      context: context,
      builder: (ctx) => Consumer(builder: (ctx, ref, _) {
        final actions = [for (final a in ref.watch(pluginActionsProvider)) if (a.decl.redirectsToRai) a];
        final prefs = ref.watch(settingsAreaProvider(raiRedirectArea)).value ?? const <String, Object?>{};
        final l = ctx.l10n;
        return AlertDialog(
          title: Text(l.settingsSectionsRaiRedirectsTitle),
          content: SizedBox(
            width: 420,
            child: actions.isEmpty
                ? Text(l.settingsSectionsRaiRedirectsEmpty, key: const ValueKey('raiRedirects.empty'))
                : ListView(shrinkWrap: true, children: [
                    for (final a in actions)
                      Builder(builder: (_) {
                        final key = '${a.plugin.id}/${a.decl.id}';
                        final saved = prefs[key] is Map ? prefs[key] as Map : const {};
                        final model = raiModelSpecs.where((m) => m.id == saved['model']).firstOrNull?.label ?? l.raiModelsRedirectCurrent;
                        final submit = saved['submit'] == true ? l.settingsSectionsRaiRedirectsSubmitOn : l.settingsSectionsRaiRedirectsSubmitOff;
                        return ListTile(
                          key: ValueKey('raiRedirects.$key'),
                          contentPadding: EdgeInsets.zero,
                          title: Text('${a.plugin.manifest.name} · ${a.decl.label}'),
                          subtitle: Text('$model / $submit'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => editRaiRedirect(ctx, ref, key),
                        );
                      }),
                  ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(MaterialLocalizations.of(ctx).closeButtonLabel))],
        );
      }),
    );
