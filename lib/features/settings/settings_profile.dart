import 'dart:convert';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import 'settings_dsl.dart';

/// **設定のプロファイル** (D-710、ユーザー指定 2026-11-26「プロファイルのインポート/エクスポート機能(設定まわり)」)。
///
/// - 書き出す: 下の [settingsProfileAreas] の設定を 1 つの JSON(`rasq.settings-profile/1`)にして、端末の共有で渡す
///   (ファイルに保存 / ほかの端末へ送る)。
/// - 読み込む: JSON のファイルを選び、中身(いくつの設定か)を見せて確かめてから、載っている設定を**置き換える**
///   (載っていない設定はそのまま)。知らない設定・形の合わない値は読まない。
/// - **載せないもの**: ログイン・接続先のサーバー・トークン・Web のログイン・プロキシ・同意・下書き・覚えた位置などの状態・
///   SNS プラグインの設定(アカウントごと)。設定の値だけで、秘密を持ち出さない。
const settingsProfileSchema = 'rasq.settings-profile/1';

/// 書き出す / 読み込む設定(置き場の名前)。
const settingsProfileAreas = <String>[
  // アプリの外観
  'appearance.theme', 'appearance.icons', 'appearance.display', 'appearance.tileLinks', 'appearance.timeline', 'appearance.columns', 'appearance.motion', 'appearance.video',
  'appearance.fab', 'appearance.mfm', 'appearance.notifications', 'thirdColumn', 'threadReplies', 'home.header', 'userPageTabs',
  'lists.view', 'media.save', 'safety.nsfw',
  // ミュート・ブロック・AntiCarryMode
  'mute', 'block', 'anticarry', 'notifications.mute',
  // プラグインの構成(SNS ごとでないもの)
  'plugins.composer', 'plugins.timeline', 'plugins.emoji', 'plugins.reaction', 'plugins.accountPick', 'plugins.trend', 'slots.global',
  // コンポーザー・通知・RAi・AsTell・関連TL・トレンド
  'composer.prefs', 'notifications.prefs', 'notifications.tabs', 'rai', 'rai.redirect.actions',
  'astell', 'astell.tiles', 'astell.trend', 'astell.background', 'relational.plugins', 'relational.relay', 'relational.trend',
  'trend.cdn', 'trend.emom', 'search.cdn',
];

/// 書き出す: いまの設定 → プロファイルの JSON の文字列(空の設定は載せない)。
Future<String> exportSettingsProfile(ProviderContainer container, {DateTime? now}) async {
  final areas = <String, Object?>{};
  for (final area in settingsProfileAreas) {
    try {
      final v = await container.read(settingsAreaProvider(area).future);
      if (v.isNotEmpty) areas[area] = v;
    } catch (_) {
      // 読めない置き場は飛ばす。
    }
  }
  return const JsonEncoder.withIndent('  ').convert({
    'schema': settingsProfileSchema,
    'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
    'areas': areas,
  });
}

/// 読み込む前の中身。
@immutable
class SettingsProfile {
  const SettingsProfile(this.areas, {this.skipped = const []});

  /// 置き場 → 値(知っている置き場だけ、JSON の値だけ)。
  final Map<String, Map<String, Object?>> areas;

  /// 読まなかった置き場(知らない / 形が合わない)。
  final List<String> skipped;

  int get valueCount => areas.values.fold(0, (a, m) => a + m.length);

  /// プロファイルの JSON を読む。形が合わなければ null。
  static SettingsProfile? parse(String text) {
    Object? j;
    try {
      j = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (j is! Map || j['schema'] != settingsProfileSchema || j['areas'] is! Map) return null;
    final areas = <String, Map<String, Object?>>{};
    final skipped = <String>[];
    for (final e in (j['areas'] as Map).entries) {
      final area = '${e.key}';
      if (!settingsProfileAreas.contains(area) || e.value is! Map) {
        skipped.add(area);
        continue;
      }
      areas[area] = {
        for (final kv in (e.value as Map).entries)
          if (_jsonSafe(kv.value, 0)) '${kv.key}': kv.value,
      };
    }
    return SettingsProfile(areas, skipped: skipped);
  }

  static bool _jsonSafe(Object? v, int depth) {
    if (depth > 8) return false;
    if (v == null || v is bool || v is num || v is String) return true;
    if (v is List) return v.every((x) => _jsonSafe(x, depth + 1));
    if (v is Map) return v.keys.every((k) => k is String) && v.values.every((x) => _jsonSafe(x, depth + 1));
    return false;
  }

  /// 載っている設定を置き換える(載っていない設定はそのまま)。
  Future<void> apply(ProviderContainer container) async {
    for (final e in areas.entries) {
      await container.read(settingsAreaProvider(e.key).notifier).replaceAll(e.value);
    }
  }
}

/// 設定 →「RASQについて」の行: 書き出す。端末の共有で JSON のファイルを渡す。
Future<void> shareSettingsProfile(BuildContext context, WidgetRef ref) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final text = await exportSettingsProfile(container);
  final now = DateTime.now();
  final name = 'rasq-settings-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}.json';
  if (!context.mounted) return;
  final box = context.findRenderObject() as RenderBox?;
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(Uint8List.fromList(utf8.encode(text)), name: name, mimeType: 'application/json')],
    fileNameOverrides: [name],
    sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
  ));
}

/// 設定 →「RASQについて」の行: 読み込む。ファイルを選び、確かめてから置き換える。
Future<void> importSettingsProfile(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final file = await fs.openFile(acceptedTypeGroups: const [fs.XTypeGroup(label: 'JSON', extensions: ['json'], mimeTypes: ['application/json'], uniformTypeIdentifiers: ['public.json'])]);
  if (file == null || !context.mounted) return;
  final profile = SettingsProfile.parse(await file.readAsString());
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (profile == null || profile.areas.isEmpty) {
    messenger?.showSnackBar(SnackBar(content: Text(l.settingsSectionsProfileImportInvalid)));
    return;
  }
  final ok = await ref.read(overlayManagerProvider).showAlert(
        id: 'settings.profile.import',
        title: l.settingsSectionsProfileImportConfirmTitle,
        message: l.settingsSectionsProfileImportConfirmMessage(profile.areas.length, profile.valueCount),
        confirmText: l.settingsSectionsProfileImportConfirm,
        cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
      );
  if (!ok || !context.mounted) return;
  await profile.apply(ProviderScope.containerOf(context, listen: false));
  messenger?.showSnackBar(SnackBar(content: Text(l.settingsSectionsProfileImportDone)));
}
