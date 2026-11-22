import 'dart:async';
import 'dart:collection' show Queue;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;

import '../../app/providers.dart';
import 'repost_notice.dart';

export 'repost_notice.dart' show prohibitsReposting;

/// 使用・転載禁止の表記 (D-646): 投稿者のプロフィール(名前・自己紹介・項目)か固定投稿に「使用 / 転載を禁止する」意味の表記
/// ([prohibitsReposting]、`repost_notice.dart`)があれば、
///
/// - ノート画像の追加(`post_image_fow.dart`)の候補に出さない
/// - 他のアプリへ画像付きで共有しない(`share_out.dart`。文字だけのリンクは出せる)
///
/// 画像には引用元(と、一覧では返信元)の人のものも写るので、その人たちも確かめる。**確かめられなければ許さない**
/// (通信の失敗・時間切れ・固定投稿だけ取れなかった)。分からなかった結果は覚えないので、取り直せば通る。
/// 自分のアカウントの投稿は聞きに行かない。判定は端末の中の規則だけで、どこへも送らない。
enum RepostVerdict { allowed, prohibited, unknown }

/// プロフィールと固定投稿から。
RepostVerdict repostVerdictOf(UserProfile p) {
  final texts = [
    p.summary.displayName,
    ?p.description,
    for (final f in p.fields) '${f.name}: ${f.value}',
    for (final pin in p.pinnedPosts) ...[?pin.contentWarning, pin.body],
  ];
  if (texts.any(prohibitsReposting)) return RepostVerdict.prohibited;
  return p.pinnedPostsUnavailable ? RepostVerdict.unknown : RepostVerdict.allowed;
}

/// 人ごとに確かめて、しばらく覚える。
class RepostPolicy {
  RepostPolicy(this._ref);
  final Ref _ref;

  static const _keep = Duration(minutes: 10);
  static const _timeout = Duration(seconds: 10);
  static const _cacheSize = 1000;
  static const _maxConcurrent = 3;

  final _known = <String, ({RepostVerdict verdict, DateTime at})>{};
  final _pending = <String, Future<RepostVerdict>>{};
  final _queue = Queue<Completer<void>>();
  var _running = 0;

  /// 投稿を画像にしてよいか。[withReplyParent] = 返信元も写る(一覧のタイル)。[authorOnly] = 写るのは作者のものだけ(メディアの共有)。
  Future<RepostVerdict> ofPost(Post post, {bool withReplyParent = false, bool authorOnly = false}) async {
    var subject = post;
    // AsTell で共有された投稿は作者の id を持たない(`share:<名前>`、サーバーも当てにならない)。投稿を引き直す。
    if (post.author.id.startsWith('share:')) {
      final session = _ref.read(sessionForAccountProvider(post.account.key));
      if (session == null) return RepostVerdict.unknown;
      try {
        subject = await session.post(post.id).timeout(_timeout);
      } catch (e) {
        debugPrint('repost policy: post ${post.id}: $e');
        return RepostVerdict.unknown;
      }
    }
    final people = <String, UserSummary>{};
    void collect(Post p) {
      people[p.author.id] = p.author;
      if (authorOnly) return;
      if (p.quote case final q?) collect(q);
      if (!withReplyParent) return;
      if (p.replyTo case final r?) collect(r);
    }

    collect(subject);
    final verdicts = await Future.wait([for (final u in people.values) ofUser(post.account, u)]);
    if (verdicts.contains(RepostVerdict.prohibited)) return RepostVerdict.prohibited;
    return verdicts.contains(RepostVerdict.unknown) ? RepostVerdict.unknown : RepostVerdict.allowed;
  }

  /// [viewer] のアカウントで見えている [user]。
  Future<RepostVerdict> ofUser(AccountId viewer, UserSummary user) async {
    if (_isOwn(user.account)) return RepostVerdict.allowed;
    if (prohibitsReposting(user.displayName) || prohibitsReposting(user.bio ?? '')) return RepostVerdict.prohibited;
    final key = '${viewer.key}|${user.id}';
    final hit = _known[key];
    if (hit != null && DateTime.now().difference(hit.at) < _keep) return hit.verdict;
    return _pending[key] ??= _fetch(viewer, user, key).whenComplete(() {
      _pending.remove(key);
    });
  }

  bool _isOwn(AccountId a) => (_ref.read(sessionsProvider).value?.sessions ?? const <AccountSession>[]).any((s) =>
      s.account.kind == a.kind && s.account.instance.toLowerCase() == a.instance.toLowerCase() && s.account.handle.toLowerCase() == a.handle.toLowerCase());

  Future<RepostVerdict> _fetch(AccountId viewer, UserSummary user, String key) async {
    final session = _ref.read(sessionForAccountProvider(viewer.key));
    if (session == null || user.id.isEmpty) return RepostVerdict.unknown;
    if (_running >= _maxConcurrent) {
      final turn = Completer<void>();
      _queue.add(turn);
      await turn.future;
    } else {
      _running++;
    }
    try {
      final verdict = repostVerdictOf(await session.user(user.id).timeout(_timeout));
      if (verdict != RepostVerdict.unknown) {
        _known.remove(key);
        _known[key] = (verdict: verdict, at: DateTime.now());
        if (_known.length > _cacheSize) _known.remove(_known.keys.first);
      }
      return verdict;
    } catch (e) {
      debugPrint('repost policy: user ${user.id}: $e');
      return RepostVerdict.unknown;
    } finally {
      if (_queue.isEmpty) {
        _running--;
      } else {
        _queue.removeFirst().complete();
      }
    }
  }
}

final repostPolicyProvider = Provider<RepostPolicy>(RepostPolicy.new);
