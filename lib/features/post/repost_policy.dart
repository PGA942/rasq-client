import 'dart:async';
import 'dart:collection' show Queue;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;

import '../../app/providers.dart';

/// 転載禁止の表記 (D-646): 投稿者のプロフィール(名前・自己紹介・項目)か固定投稿に「転載禁止」の表記があれば、
///
/// - ノート画像の追加(`post_image_fow.dart`)の候補に出さない
/// - 他のアプリへ画像付きで共有しない(`share_out.dart`。文字だけのリンクは出せる)
///
/// 画像には引用元(と、一覧では返信元)の人のものも写るので、その人たちも確かめる。**確かめられなければ許さない**
/// (通信の失敗・時間切れ・固定投稿だけ取れなかった)。分からなかった結果は覚えないので、取り直せば通る。
/// 自分のアカウントの投稿は聞きに行かない。判定は端末の中の規則だけで、どこへも送らない。
enum RepostVerdict { allowed, prohibited, unknown }

/// 全角英数記号を半角に、飾り(異体字セレクタ・幅なし)を外して小文字へ。
String _fold(String s) => String.fromCharCodes([
      for (final c in s.runes)
        if (c != 0xFE0F && c != 0x200B)
          if (c == 0x3000) 0x20 else if (c >= 0xFF01 && c <= 0xFF5E) c - 0xFEE0 else if (c == 0x2019) 0x27 else c,
    ]).toLowerCase();

// 日本語・中国語・韓国語は空白を詰めてから見る。「語」と「断り」の間は同じ文の中の 16 字まで、
// 間に「OK・歓迎・自由」などが挟まれば別の話(「転載可、AI学習禁止」)。
final _japanese = RegExp(
  '(?:転載|轉載|转载|転用|再配布|二次配布|再投稿|再アップ|無断使用|無断利用|無断複製)' // l10n-ignore
  '(?:(?!ok|可能|(?<!不)可(?!否)|歓迎|自由|構いません|大丈夫)[^。!?\\n|]){0,16}?' // l10n-ignore
  '(?:禁止|厳禁|不可|お断り|おことわり|ご遠慮|御遠慮|しないで|やめて|止めて|だめ|ダメ|駄目|ng(?![a-z])|×|✕|✖|❌|🚫|🙅' // l10n-ignore
  '|許可しません|許可していません|許可しておりません|認めません|認めていません|お控え|控えて|要許可|許可制|要連絡)' // l10n-ignore
  '(?!では(?:ない|ありません)|じゃ(?:ない|ありません)|していません|しません)', // l10n-ignore
);

/// 「無断転載」だけでも断りとして読む(「無断転載OK」は除く)。
final _japaneseAlone = RegExp('無断(?:での|で|の)?転載(?!は?(?:ok|可(?:能)?|歓迎|自由))'); // l10n-ignore

final _chinese = RegExp(
  '(?:禁止|严禁|嚴禁|请勿|請勿|禁|勿|不要|不得|谢绝|謝絕|拒绝|拒絕)' // l10n-ignore
  '(?:任何|一切|擅自|未经授权|未經授權|私自|二次|無断)?(?:転載|转载|轉載|盗图|盜圖)' // l10n-ignore
  '|(?:未经|未經)[^。!?\\n]{0,6}(?:转载|轉載)', // l10n-ignore
);

final _korean = RegExp(
  '(?:전재|도용|재업로드|재업|퍼가기|리포스트|재배포)[^.!?\\n]{0,8}?(?:금지|불가|하지마|삼가)|무단(?:전재|도용|복제)|불펌', // l10n-ignore
);

// 英語は語の切れ目で見る。
final _english = [
  RegExp(r"\b(?:no|do\s*not|don'?t|never)[\s_-]*(?:re[\s-]?post|re[\s-]?upload|redistribut|reprint)"),
  RegExp(r"\b(?:do\s*not|don'?t|never)\s+(?:(?:use|copy|edit|steal|trace|save|share|modify)(?:\s*,\s*|\s+))+(?:(?:or|and|/)\s*)?re[\s-]?(?:post|upload)"),
  RegExp(r'\b(?:repost|re-post|reupload|re-upload|redistribut)(?:s|ing|ion)?\s*(?:of my (?:art|work|images|photos)\s*)?(?:(?:is|are)\s+)?(?:not allowed|not permitted|prohibited|forbidden|banned|ng\b|❌|🚫)'),
];

/// [text] に転載禁止の表記があるか。
bool prohibitsReposting(String text) {
  if (text.trim().isEmpty) return false;
  final folded = _fold(text);
  for (final r in _english) {
    if (r.hasMatch(folded)) return true;
  }
  final compact = folded.replaceAll(RegExp(r'[^\S\n]+'), '');
  for (final r in [_japanese, _japaneseAlone, _chinese, _korean]) {
    if (r.hasMatch(compact)) return true;
  }
  return false;
}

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
