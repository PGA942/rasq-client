import 'package:rasq_models/rasq_models.dart';

import '../l10n/l10n.dart';

/// 投稿を別の面に抜き出して見せる(引用・通知・返信先・会話のまとまり)ときの文 (D-653)。
/// **`body` を直に出さない**: CW つきの投稿は注意書きだけにする。
extension PostExcerpt on Post {
  bool get hasContentWarning => contentWarning?.isNotEmpty ?? false;

  String excerpt(AppLocalizations l10n) => hasContentWarning ? l10n.homePostCw(contentWarning!) : body;
}

/// 見出し・キーワードの材料にできる投稿。語の抜き出しは引用の本文も読むので、CW つきを引用した投稿も外す。
List<Post> postsForLabels(List<Post> posts) =>
    [for (final p in posts) if (!p.hasContentWarning && !(p.quote?.hasContentWarning ?? false)) p];
