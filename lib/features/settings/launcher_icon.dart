import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../app/router.dart' show Routes;
import '../../l10n/l10n.dart';
import '../../shell/headers.dart' show RasqPageHeader;

/// ホーム画面のアプリのアイコン(Obsidian の verified 系のアイコンへの差し替え)。端末の口は `rasq/launcher_icon`
/// (`get` / `set`、iOS は代わりのアイコン、Android は activity-alias)。
const launcherIconChannel = MethodChannel('rasq/launcher_icon');

/// 端末が対応しているか(iOS / Android のアプリだけ)。
bool get launcherIconSupported => !kIsWeb && {TargetPlatform.iOS, TargetPlatform.android}.contains(defaultTargetPlatform);

/// 選べるアイコン: 端末に渡す値 → 見本の絵(`assets/brand/launcher/`)。
const launcherIconChoices = <String, String>{
  'default': 'assets/brand/launcher/default.png',
  'VerifiedPerson': 'assets/brand/launcher/verified_person.png',
  'VerifiedCompany': 'assets/brand/launcher/verified_company.png',
  'VerifiedGovernment': 'assets/brand/launcher/verified_government.png',
};

String launcherIconLabel(BuildContext context, String key) {
  final l = context.l10n;
  return switch (key) {
    'VerifiedPerson' => l.settingsSectionsIconPerson,
    'VerifiedCompany' => l.settingsSectionsIconCompany,
    'VerifiedGovernment' => l.settingsSectionsIconGovernment,
    _ => l.settingsSectionsIconDefault,
  };
}

/// 設定の「アプリの外観」の行: いまのアイコンを小さく見せ、押すと見本のページ (D-708)。
class LauncherIconSetting extends StatefulWidget {
  const LauncherIconSetting({super.key});
  @override
  State<LauncherIconSetting> createState() => _LauncherIconSettingState();
}

class _LauncherIconSettingState extends State<LauncherIconSetting> {
  String? value;

  @override
  void initState() {
    super.initState();
    if (launcherIconSupported) _load();
  }

  Future<void> _load() async {
    try {
      final current = await launcherIconChannel.invokeMethod<String>('get');
      if (mounted) setState(() => value = current);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!launcherIconSupported || value == null) return const SizedBox.shrink();
    final key = launcherIconChoices.containsKey(value) ? value! : 'default';
    return ListTile(
      key: const ValueKey('settings.launcherIcon'),
      title: Text(context.l10n.settingsSectionsLauncherIcon),
      subtitle: Text(launcherIconLabel(context, key)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset(launcherIconChoices[key]!, width: 32, height: 32)),
        const Icon(Icons.chevron_right),
      ]),
      onTap: () async {
        await context.push(Routes.settingsLauncherIcon);
        if (mounted) await _load();
      },
    );
  }
}

/// アプリのアイコンの見本のページ (D-708、ユーザー指定 2026-11-26「プレビューページを開く感じ」)。上にホーム画面に並んだときの
/// 見本(壁紙の上のアイコンと「RASQ」の名前)、下に選べるアイコン。選ぶと見本が替わり、「このアイコンにする」で端末に渡す。
class LauncherIconScreen extends StatefulWidget {
  const LauncherIconScreen({super.key, this.initial});

  /// テスト用: 端末に聞かずに、いまのアイコンをこれにする。
  final String? initial;

  @override
  State<LauncherIconScreen> createState() => _LauncherIconScreenState();
}

class _LauncherIconScreenState extends State<LauncherIconScreen> {
  String? _current;
  String _picked = 'default';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) {
      _current = _picked = widget.initial!;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    String? v;
    try {
      v = await launcherIconChannel.invokeMethod<String>('get');
    } on MissingPluginException {
      v = null;
    } on PlatformException {
      v = null;
    }
    if (!mounted) return;
    setState(() {
      _current = launcherIconChoices.containsKey(v) ? v : 'default';
      _picked = _current!;
    });
  }

  Future<void> _apply() async {
    setState(() => _busy = true);
    try {
      await launcherIconChannel.invokeMethod<void>('set', _picked);
      if (mounted) setState(() => _current = _picked);
    } on MissingPluginException {
      return;
    } on PlatformException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? e.code)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: RasqPageHeader(title: l.settingsSectionsLauncherIcon),
      body: ListView(padding: const EdgeInsets.all(RasqSpacing.page), children: [
        // ホーム画面の見本。
        Container(
          key: const ValueKey('launcherIcon.preview'),
          height: 200,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B3A67), Color(0xFF6F5DE8), Color(0xFFE88BB4)]),
          ),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: ClipRRect(
                key: ValueKey('launcherIcon.preview.$_picked'),
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(launcherIconChoices[_picked]!, width: 80, height: 80),
              ),
            ),
            const SizedBox(height: 6),
            const Text('RASQ', style: TextStyle(color: Colors.white, fontSize: 13, shadows: [Shadow(blurRadius: 4)])),
          ]),
        ),
        const SizedBox(height: RasqSpacing.lg),
        Wrap(spacing: RasqSpacing.md, runSpacing: RasqSpacing.md, alignment: WrapAlignment.center, children: [
          for (final e in launcherIconChoices.entries)
            InkWell(
              key: ValueKey('launcherIcon.choice.${e.key}'),
              borderRadius: BorderRadius.circular(16),
              onTap: _busy ? null : () => setState(() => _picked = e.key),
              child: Container(
                width: 96,
                padding: const EdgeInsets.all(RasqSpacing.sm),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: e.key == _picked ? scheme.primary : scheme.outlineVariant, width: e.key == _picked ? 2 : 1),
                ),
                child: Column(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.asset(e.value, width: 56, height: 56)),
                  const SizedBox(height: 4),
                  Text(launcherIconLabel(context, e.key), style: RasqTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (e.key == _current) Icon(Icons.check_circle, size: 16, color: scheme.primary),
                ]),
              ),
            ),
        ]),
        const SizedBox(height: RasqSpacing.lg),
        FilledButton(
          key: const ValueKey('launcherIcon.apply'),
          onPressed: _busy || _picked == _current || !launcherIconSupported ? null : _apply,
          child: Text(l.settingsSectionsLauncherIconApply),
        ),
        if (!launcherIconSupported) ...[
          const SizedBox(height: RasqSpacing.sm),
          Text(l.settingsSectionsLauncherIconUnsupported, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), textAlign: TextAlign.center),
        ],
      ]),
    );
  }
}
