import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../settings/settings_dsl.dart';
import 'rai_llm.dart';

const raiRedirectLimit = 4096;

/// Only the locally saved preference on a manually invoked plugin action may submit.
class RaiLaunch {
  const RaiLaunch(this.text, {this.model, this.submit = false});
  final String text;
  final String? model;
  final bool submit;

  @override
  bool operator ==(Object other) =>
      other is RaiLaunch && other.text == text && other.model == model && other.submit == submit;

  @override
  int get hashCode => Object.hash(text, model, submit);
}

final raiInputProvider = Provider.autoDispose<TextEditingController>((ref) {
  final controller = TextEditingController();
  ref.onDispose(controller.dispose);
  return controller;
});

const raiRedirectArea = 'rai.redirect.actions';

Future<void> editRaiRedirect(BuildContext context, WidgetRef ref, String action) async {
  final prefs = await ref.read(settingsAreaProvider(raiRedirectArea).future);
  if (!context.mounted) return;
  final current = prefs[action];
  final saved = current is Map ? current : const {};
  final known = raiModelSpecs.any((v) => v.id == saved['model']);
  var model = known ? saved['model'] as String : '';
  var submit = saved['submit'] == true;
  final save = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(
    builder: (ctx, set) => AlertDialog(
      title: Text(ctx.l10n.raiModelsRedirectTitle),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButton<String>(isExpanded: true, value: model, items: [
          DropdownMenuItem(value: '', child: Text(ctx.l10n.raiModelsRedirectCurrent)),
          for (final m in raiModelSpecs) DropdownMenuItem(value: m.id, child: Text(m.label)),
        ], onChanged: (v) => set(() => model = v ?? '')),
        SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(ctx.l10n.raiModelsRedirectSubmit),
          value: submit, onChanged: (v) => set(() => submit = v)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel)),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(MaterialLocalizations.of(ctx).okButtonLabel)),
      ],
    ),
  ));
  if (save == true && context.mounted) {
    await ref.read(settingsAreaProvider(raiRedirectArea).notifier).set(action, {'model': model, 'submit': submit});
  }
}
