import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';
import '../../session/session_providers.dart' show emojiCacheProvider;
import '../emoji/emoji_index_providers.dart' show emojiIndexDirProvider;
import '../profile/icon_hash.dart' show iconHashProvider;

/// キャッシュの削除 (D-980、ユーザー指定 2026-12-18「キャッシュの削除機能」)。設定 → このアプリについて → キャッシュ。
///
/// 消してよいもの(作り直せるもの)だけを、種類ごとに大きさを出して消す:
/// - **一時ファイル**(端末の一時フォルダー: 書き出しの途中のファイル・保存の前の写しなど)。**10 分以内に触ったものは残す**
///   (書き出しの最中のファイルを消さないため)。
/// - **アプリのキャッシュ**(端末のキャッシュフォルダー)。Swing の P2P の写し(`swing_p2p`)は**残す**(ほかの端末へ渡す分)。
/// - **絵文字の検索の索引**(`emoji_index`)。次に絵文字のピッカーを開いたときに作り直す。
/// - **メモリのキャッシュ**(画像・カスタム絵文字の URL・アイコンの見分け)。大きさは出さない。
///
/// 下書き・設定・ログイン・入れたモデル / パック・Swing の写しは消さない(キャッシュではない)。
@immutable
class CacheDirs {
  const CacheDirs({this.temp, this.appCache, this.emojiIndex});
  final Directory? temp;
  final Directory? appCache;
  final Directory? emojiIndex;
}

/// 消す場所(テストで差し替える)。Web には無い。
final cacheDirsProvider = FutureProvider<CacheDirs>((ref) async {
  if (kIsWeb) return const CacheDirs();
  Future<Directory?> safe(Future<Directory> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  return CacheDirs(
    temp: await safe(getTemporaryDirectory),
    appCache: await safe(getApplicationCacheDirectory),
    emojiIndex: await safe(ref.read(emojiIndexDirProvider)),
  );
});

/// アプリのキャッシュの中で残すもの(Swing の P2P の写し)。
const cacheKeepNames = {'swing_p2p'};

/// 書き出しの最中のファイルを消さないため、これより新しく触ったものは残す。
const cacheTempGrace = Duration(minutes: 10);

/// [dir] の中のファイルの大きさの合計。[skip] の名前のもの(直下)は数えない。
Future<int> cacheDirSize(Directory? dir, {Set<String> skip = const {}}) async {
  if (dir == null || !await dir.exists()) return 0;
  var total = 0;
  try {
    await for (final e in dir.list(followLinks: false)) {
      if (skip.contains(_name(e))) continue;
      if (e is File) {
        try {
          total += await e.length();
        } catch (_) {}
      } else if (e is Directory) {
        total += await cacheDirSize(e);
      }
    }
  } catch (_) {}
  return total;
}

/// [dir] の中身を消す(フォルダーそのものは残す)。[skip] の名前のもの(直下)は残す。[olderThan] を渡すと、それより新しく触った
/// ファイル(と、それを含むフォルダー)は残す。消した大きさを返す。
Future<int> clearCacheDir(Directory? dir, {Set<String> skip = const {}, DateTime? olderThan}) async {
  if (dir == null || !await dir.exists()) return 0;
  var freed = 0;
  try {
    await for (final e in dir.list(followLinks: false)) {
      if (skip.contains(_name(e))) continue;
      try {
        if (e is File) {
          if (olderThan != null && (await e.lastModified()).isAfter(olderThan)) continue;
          final n = await e.length();
          await e.delete();
          freed += n;
        } else if (e is Directory) {
          freed += await clearCacheDir(e, olderThan: olderThan);
          if (await e.list().isEmpty) await e.delete();
        } else if (e is Link) {
          await e.delete();
        }
      } catch (_) {} // 使用中などで消せないものは残す
    }
  } catch (_) {}
  return freed;
}

String _name(FileSystemEntity e) => e.uri.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? '';

/// キャッシュの種類。
enum CacheKind { temp, appCache, emojiIndex, memory }

/// 種類ごとの大きさ(memory は null)。
final cacheSizesProvider = FutureProvider.autoDispose<Map<CacheKind, int>>((ref) async {
  final d = await ref.watch(cacheDirsProvider.future);
  return {
    CacheKind.temp: await cacheDirSize(d.temp),
    CacheKind.appCache: await cacheDirSize(d.appCache, skip: cacheKeepNames),
    CacheKind.emojiIndex: await cacheDirSize(d.emojiIndex),
  };
});

/// [kind] のキャッシュを消す。消した大きさ(メモリは 0)。
Future<int> clearCache(WidgetRef ref, CacheKind kind) async {
  final d = await ref.read(cacheDirsProvider.future);
  final freed = switch (kind) {
    CacheKind.temp => await clearCacheDir(d.temp, olderThan: DateTime.now().subtract(cacheTempGrace)),
    CacheKind.appCache => await clearCacheDir(d.appCache, skip: cacheKeepNames),
    CacheKind.emojiIndex => await clearCacheDir(d.emojiIndex),
    CacheKind.memory => 0,
  };
  if (kind == CacheKind.memory) {
    final images = PaintingBinding.instance.imageCache;
    images.clear();
    images.clearLiveImages();
    ref.invalidate(emojiCacheProvider);
    ref.invalidate(iconHashProvider);
  }
  ref.invalidate(cacheSizesProvider);
  return freed;
}

/// 大きさの表記(KB / MB / GB、1024 区切り)。
String formatCacheBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var v = bytes / 1024;
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(v >= 100 ? 0 : 1)} ${units[i]}';
}

class CacheScreen extends ConsumerStatefulWidget {
  const CacheScreen({super.key});

  @override
  ConsumerState<CacheScreen> createState() => _CacheScreenState();
}

class _CacheScreenState extends ConsumerState<CacheScreen> {
  final _busy = <CacheKind>{};

  String _title(CacheKind k) => switch (k) {
        CacheKind.temp => context.l10n.cacheTempTitle,
        CacheKind.appCache => context.l10n.cacheAppTitle,
        CacheKind.emojiIndex => context.l10n.cacheEmojiIndexTitle,
        CacheKind.memory => context.l10n.cacheMemoryTitle,
      };

  String _caption(CacheKind k) => switch (k) {
        CacheKind.temp => context.l10n.cacheTempCaption,
        CacheKind.appCache => context.l10n.cacheAppCaption,
        CacheKind.emojiIndex => context.l10n.cacheEmojiIndexCaption,
        CacheKind.memory => context.l10n.cacheMemoryCaption,
      };

  Future<void> _clear(Iterable<CacheKind> kinds) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l10n = context.l10n;
    setState(() => _busy.addAll(kinds));
    var freed = 0;
    try {
      for (final k in kinds) {
        freed += await clearCache(ref, k);
      }
    } finally {
      if (mounted) setState(() => _busy.removeAll(kinds));
    }
    messenger?.showSnackBar(SnackBar(content: Text(l10n.cacheCleared(formatCacheBytes(freed)))));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final sizes = ref.watch(cacheSizesProvider);
    final scheme = Theme.of(context).colorScheme;
    final total = sizes.value?.values.fold<int>(0, (a, b) => a + b);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.cacheTitle)),
      body: ListView(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, RasqSpacing.sm),
          child: Text(l10n.cacheCaption, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
        ),
        for (final k in CacheKind.values)
          RasqListTile(
            key: ValueKey('cache.${k.name}'),
            title: _title(k),
            subtitle: [
              if (k != CacheKind.memory) sizes.value == null ? l10n.cacheMeasuring : formatCacheBytes(sizes.value![k] ?? 0),
              _caption(k),
            ].join(' · '),
            trailing: _busy.contains(k)
                ? const SizedBox(width: 20, height: 20, child: RasqLoading())
                : TextButton(key: ValueKey('cache.${k.name}.clear'), onPressed: () => _clear([k]), child: Text(l10n.cacheClear)),
          ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.all(RasqSpacing.page),
          child: FilledButton.icon(
            key: const ValueKey('cache.clearAll'),
            onPressed: _busy.isNotEmpty ? null : () => _clear(CacheKind.values),
            icon: const Icon(Icons.cleaning_services_outlined, size: 18),
            label: Text(total == null ? l10n.cacheClearAll : l10n.cacheClearAllSize(formatCacheBytes(total))),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
          child: Text(l10n.cacheKeeps, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        ),
      ]),
    );
  }
}
