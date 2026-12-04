import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/l10n.dart';
import '../../session/session_providers.dart' show snsDiagnosticsProvider;
import '../../shell/headers.dart';
import '../demo/recording_launch.dart';
import 'developer_mode.dart';
import 'settings_dsl.dart' show settingsTargetSessionProvider;

class SnsDiagnosticsScreen extends ConsumerStatefulWidget {
  const SnsDiagnosticsScreen({super.key});

  @override
  ConsumerState<SnsDiagnosticsScreen> createState() =>
      _SnsDiagnosticsScreenState();
}

class _SnsDiagnosticsScreenState extends ConsumerState<SnsDiagnosticsScreen> {
  bool _saving = false;

  Future<void> _setLogging(String pluginId, bool enabled) async {
    setState(() => _saving = true);
    try {
      await ref.read(snsDiagnosticsProvider).setEnabled(pluginId, enabled);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsHomeSaveFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _export(BuildContext context, String pluginId) async {
    const name = 'rasq-sns-debug.json';
    final box = context.findRenderObject() as RenderBox?;
    final text = ref.read(snsDiagnosticsProvider).export(pluginId);
    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              Uint8List.fromList(utf8.encode(text)),
              name: name,
              mimeType: 'application/json',
            ),
          ],
          fileNameOverrides: const [name],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.customSnsLogExportFailed)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final session = ref.watch(settingsTargetSessionProvider);
    final developer = ref.watch(developerModeProvider);
    final launch = developer ? RecordingLaunch.maybeOf(context) : null;
    final diagnostics = ref.watch(snsDiagnosticsProvider);
    final id = session?.pluginId;
    return Scaffold(
      appBar: RasqPageHeader(title: l.customSnsDiagnostics),
      body: id == null || !developer
          ? RasqEmptyView(title: l.customSnsDiagnostics)
          : FutureBuilder(
              future: diagnostics.ready,
              builder: (context, ready) => ListenableBuilder(
                listenable: diagnostics,
                builder: (context, _) => ListView(
                  children: [
                    RasqSwitchListTile(
                      key: const ValueKey('settings.sns.diagnosticLogging'),
                      title: l.customSnsLogRecord,
                      subtitle: l.customSnsLogRecordHint,
                      value: diagnostics.enabled(id),
                      onChanged:
                          ready.connectionState == ConnectionState.done &&
                              !_saving
                          ? (value) => _setLogging(id, value)
                          : null,
                    ),
                    RasqListTile(
                      title: l.customSnsLogExport,
                      leading: const Icon(Icons.ios_share),
                      onTap: diagnostics.hasEntries(id)
                          ? () => _export(context, id)
                          : null,
                      chevron: diagnostics.hasEntries(id),
                    ),
                    if (launch != null)
                      RasqListTile(
                        key: const ValueKey('settings.sns.playDemo'),
                        title: l.customPluginDemoPlay,
                        leading: const Icon(Icons.play_arrow),
                        onTap: () => launch.start(context),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
