import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../l10n/l10n.dart';

class LauncherIconSetting extends StatefulWidget {
  const LauncherIconSetting({super.key});
  @override
  State<LauncherIconSetting> createState() => _LauncherIconSettingState();
}

class _LauncherIconSettingState extends State<LauncherIconSetting> {
  static const channel = MethodChannel('rasq/launcher_icon');
  String? value;
  bool busy = false;
  bool get supported => !kIsWeb && {TargetPlatform.iOS, TargetPlatform.android}.contains(defaultTargetPlatform);

  @override
  void initState() {
    super.initState();
    if (supported) _load();
  }

  Future<void> _load() async {
    try {
      final current = await channel.invokeMethod<String>('get');
      if (mounted) setState(() => value = current);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!supported || value == null) return const SizedBox.shrink();
    final l = context.l10n;
    final choices = {'default': l.settingsSectionsIconDefault, 'VerifiedPerson': l.settingsSectionsIconPerson,
      'VerifiedCompany': l.settingsSectionsIconCompany, 'VerifiedGovernment': l.settingsSectionsIconGovernment};
    return ListTile(title: Text(l.settingsSectionsLauncherIcon), trailing: DropdownButton<String>(
      value: choices.containsKey(value) ? value : 'default',
      items: [for (final choice in choices.entries) DropdownMenuItem(value: choice.key, child: Text(choice.value))],
      onChanged: busy ? null : (next) async {
        if (next == null || next == value) return;
        setState(() => busy = true);
        try {
          await channel.invokeMethod<void>('set', next);
          if (mounted) setState(() => value = next);
        } on PlatformException catch (e) {
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? e.code)));
        } finally {
          if (mounted) setState(() => busy = false);
        }
      },
    ));
  }
}
