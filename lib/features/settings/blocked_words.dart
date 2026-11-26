import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession, SnsSession;

import '../../app/providers.dart';
import 'anti_carry.dart';
import 'settings_dsl.dart' show settingsAreaProvider;

/// ブロックしたワード (D-615)。
///
/// - 端末に持つ(設定の領域 `mute` の `words`。前からプラグインの「ミュートワードに足す」が書いていた所をそのまま使う)。
/// - 1 行 = 1 件: 空白で区切った語は「全部を含む」、`/…/` は正規表現(Misskey の mutedWords と同じ考え方)。大文字小文字は見ない。
/// - 当たる投稿は、全アカウントの TL・検索・通知の投稿から外す(本文・CW・投票・引用の本文)。
/// - 「SNS にも反映」(既定で入): 足す / 外すたびに、ミュートワードに対応した SNS([SnsSession.supportsMutedWords])の
///   ログイン中のアカウントのミュートワードにも足す / 外す。SNS のミュートワードを取り込む口もある([BlockedWords.importFromSns])。
const blockedWordsArea = 'mute';
const blockedWordsKey = 'words';
const blockedWordsSyncKey = 'syncSns';

final blockedWordsProvider = Provider<List<String>>((ref) {
  final raw = ref.watch(settingsAreaProvider(blockedWordsArea)).value?[blockedWordsKey];
  return [for (final w in raw is List ? raw : const []) if (w is String && w.trim().isNotEmpty) w.trim()];
});

final blockedWordsSyncProvider = Provider<bool>((ref) => ref.watch(settingsAreaProvider(blockedWordsArea)).value?[blockedWordsSyncKey] != false);

/// 1 件の当たり方。
@immutable
class _Rule {
  const _Rule.words(this.words) : regex = null;
  const _Rule.regex(this.regex) : words = const [];
  final List<String> words;
  final RegExp? regex;

  bool matches(String lower, String raw) => regex != null ? regex!.hasMatch(raw) : words.every(lower.contains);

  static _Rule? parse(String line) {
    final l = line.trim();
    if (l.isEmpty) return null;
    final end = l.lastIndexOf('/');
    if (l.length > 2 && l.startsWith('/') && end > 0) {
      final flags = l.substring(end + 1);
      try {
        return _Rule.regex(RegExp(l.substring(1, end), caseSensitive: !flags.contains('i'), multiLine: flags.contains('m')));
      } on FormatException {
        return null; // 読めない正規表現は使わない(一覧には残す)
      }
    }
    final words = [for (final w in l.toLowerCase().split(RegExp(r'\s+'))) if (w.isNotEmpty) w];
    return words.isEmpty ? null : _Rule.words(words);
  }
}

/// ブロックしたワードに当たるかを見る。
@immutable
class BlockedWordMatcher {
  BlockedWordMatcher(List<String> lines, {this.antiCarry = AntiCarry.off}) : _rules = [for (final l in lines) ?_Rule.parse(l)];
  final List<_Rule> _rules;

  /// AntiCarryMode (D-711): 載っているサーバーのアカウントで取った投稿の、文化の定型と bot を外す。
  final AntiCarry antiCarry;

  bool get isEmpty => _rules.isEmpty && antiCarry.isOff;

  bool matchesText(String? text) {
    if (_rules.isEmpty || text == null || text.isEmpty) return false;
    final lower = text.toLowerCase();
    return _rules.any((r) => r.matches(lower, text));
  }

  /// 本文・CW・投票の選択肢・引用の本文のどれかが当たるか。
  bool blocks(Post p) {
    if (!antiCarry.isOff && antiCarry.blocks(p)) return true;
    if (_rules.isEmpty) return false;
    final texts = [p.body, ?p.contentWarning, for (final o in p.poll?.options ?? const <PollOption>[]) o.text];
    return texts.any(matchesText) || (p.quote != null && blocks(p.quote!));
  }

  List<Post> filter(List<Post> posts) => isEmpty ? posts : [for (final p in posts) if (!blocks(p)) p];

  /// 通知: メンション / 返信 / 引用 / リノートで、届いた投稿が当たるものは外す。リアクションなど自分の投稿への通知は残す。
  List<NotificationItem> filterNotifications(List<NotificationItem> items) => isEmpty
      ? items
      : [
          for (final n in items)
            if (n.post == null || !_fromOthers(n.kind) || !blocks(n.post!)) n,
        ];

  static bool _fromOthers(NotificationKind k) => const {NotificationKind.mention, NotificationKind.reply, NotificationKind.quote, NotificationKind.repost}.contains(k);
}

/// 語の並びそのもの(読み込み前後で同じ空の並びなら変わらない。見る側を無駄に作り直さない)。
final blockedWordsSignatureProvider = Provider<String>((ref) => ref.watch(blockedWordsProvider).join('\n'));

final blockedWordMatcherProvider = Provider<BlockedWordMatcher>((ref) {
  final sig = ref.watch(blockedWordsSignatureProvider);
  return BlockedWordMatcher(sig.isEmpty ? const [] : sig.split('\n'), antiCarry: ref.watch(antiCarryProvider));
});

/// SNS へ反映した結果(アカウントの表記 → 誤り。うまくいったアカウントは入らない)。
typedef BlockedWordsSyncResult = ({int synced, Map<String, Object> failures});

/// ブロックしたワードの読み書き(端末 + SNS への反映)。
class BlockedWords {
  BlockedWords(this.ref);
  final Ref ref;

  Future<List<String>> _local() async {
    final raw = (await ref.read(settingsAreaProvider(blockedWordsArea).future))[blockedWordsKey];
    return [for (final w in raw is List ? raw : const []) if (w is String && w.trim().isNotEmpty) w.trim()];
  }

  Future<void> _save(List<String> words) => ref.read(settingsAreaProvider(blockedWordsArea).notifier).set(blockedWordsKey, words);

  /// ミュートワードに対応した、ログイン中の SNS アカウント。
  Iterable<(AccountSession, SnsSession)> _syncTargets() sync* {
    final registry = ref.read(pluginRegistryProvider);
    for (final a in ref.read(usableSessionsProvider)) {
      final s = registry.session(a);
      if (s.supportsMutedWords) yield (a, s);
    }
  }

  /// [edit] で SNS のミュートワードを書き換える(対応しているアカウントごと)。
  Future<BlockedWordsSyncResult> _syncEach(List<String> Function(List<String> remote) edit) async {
    var synced = 0;
    final failures = <String, Object>{};
    for (final (a, s) in _syncTargets()) {
      try {
        final remote = await s.mutedWords();
        final next = edit(remote);
        if (!listEquals(next, remote)) await s.setMutedWords(next);
        synced++;
      } catch (e) {
        failures['${a.account}'] = e;
      }
    }
    return (synced: synced, failures: failures);
  }

  static String _key(String w) => w.trim().toLowerCase();

  /// 足す。「SNS にも反映」なら、対応している SNS のミュートワードにも。
  Future<BlockedWordsSyncResult?> add(String word) async {
    final w = word.trim();
    if (w.isEmpty) return null;
    final cur = await _local();
    if (!cur.any((x) => _key(x) == _key(w))) await _save([...cur, w]);
    if (!ref.read(blockedWordsSyncProvider)) return null;
    return _syncEach((remote) => remote.any((x) => _key(x) == _key(w)) ? remote : [...remote, w]);
  }

  /// 外す。「SNS にも反映」なら、SNS のミュートワードからも。
  Future<BlockedWordsSyncResult?> remove(String word) async {
    final cur = await _local();
    await _save([for (final x in cur) if (_key(x) != _key(word)) x]);
    if (!ref.read(blockedWordsSyncProvider)) return null;
    return _syncEach((remote) => [for (final x in remote) if (_key(x) != _key(word)) x]);
  }

  /// SNS のミュートワードを取り込む(端末に無いものを足す)。足した数。
  Future<({int added, Map<String, Object> failures})> importFromSns() async {
    final cur = await _local();
    final have = {for (final x in cur) _key(x)};
    final added = <String>[];
    final failures = <String, Object>{};
    for (final (a, s) in _syncTargets()) {
      try {
        for (final w in await s.mutedWords()) {
          if (have.add(_key(w))) added.add(w);
        }
      } catch (e) {
        failures['${a.account}'] = e;
      }
    }
    if (added.isNotEmpty) await _save([...cur, ...added]);
    return (added: added.length, failures: failures);
  }

  Future<void> setSync(bool v) => ref.read(settingsAreaProvider(blockedWordsArea).notifier).set(blockedWordsSyncKey, v);
}

final blockedWordsActionsProvider = Provider<BlockedWords>(BlockedWords.new);
