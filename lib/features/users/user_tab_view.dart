import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/providers.dart';
import '../../app/router.dart' show routerProvider;
import '../../l10n/l10n.dart';
import '../../shell/third_column.dart' show fowColumnOf;
import '../relational/relational_engine.dart';
import '../settings/settings_dsl.dart' show settingsAreaProvider;
import '../trend/tendency_controls.dart';
import '../trend/tendency_profile.dart';
import '../nodeprog/tl_components.dart' show TlDisplayMode;
import '../home/home_screen.dart' show TimelineEdgeTile;
import 'user_providers.dart';

/// ユーザーページのタブの並べ替え・絞り込み (D-514)。
///
/// 選んでいるタブをもう一度押すと、フッター付きのふつうの FOW で開く(D-521。D-514 ではタブにつながったパネル)。中身は
/// - 検索: 読み込んだこの人の投稿を本文で絞る(端末の中で。SNS の口にはユーザーを指定した投稿の検索が無い)
/// - 指向性 / 刺激性: トレンドの傾向 FOW (D-153 / D-470) と同じ採点([tendencyScorer])と同じ部品([TendencyControls]、D-518)。
///   指向性は好きなジャンル / 好きな例(トレンドの設定のもの)への近さのしきい値、刺激性はレーダーの各感情の上限。隠すのは
///   TL と同じく**上限を超えたぶんの合計**が [tendencyStimulusHideAt] 以上の投稿(D-514 では 1 つでも超えたら隠していた)
/// - 表示: ピン留め / リノート / 引用ノート / ダイジェスト(小表示、D-156 のインラインフレーム)
/// - 並べ替え: 新しい順(SNS の並び)/ 古い順 / リアクション数(返信欄の D-070 と同じ)/ 傾向に合う順(TL の `tendency` と同じ適合度)
///
/// 保存は**タブの種類ごとに全員で共通**(KV [userPageTabsKvArea]、キーは [UserPostsFilter] の名前)。返信欄の並び順
/// (`threadReplies`)と同じく、人ごとには持たない(人ごとだと見に行った人の数だけ増え、どこで変えたか分からなくなる)。
/// 検索の語は保存しない(そのページを開いている間だけ)。
enum UserTabSort {
  newest,
  oldest,
  reactions,
  tendency;

  static UserTabSort byName(Object? name) => values.where((s) => s.name == name).firstOrNull ?? newest;

  String label(AppLocalizations l) => switch (this) {
        newest => l.userPageViewSortNewest,
        oldest => l.userPageViewSortOldest,
        reactions => l.userPageViewSortReactions,
        tendency => l.userPageViewSortTendency,
      };
}

enum UserTabMedia {
  video, image, audio, longMedia, other;

  String label(AppLocalizations l) => switch (this) {
    video => l.userPageViewMediaVideo,
    image => l.userPageViewMediaImage,
    audio => l.userPageViewMediaAudio,
    longMedia => l.userPageViewMediaLong,
    other => l.userPageViewMediaOther,
  };

  static UserTabMedia of(MediaItem m) {
    final mime = (m.mimeType ?? '').toLowerCase();
    if (mime.startsWith('audio/')) return audio;
    if (mime.startsWith('video/')) return video;
    if (mime.startsWith('image/')) return image;
    return switch (m.type) {
      MediaType.image || MediaType.gif => image,
      MediaType.video => video,
      MediaType.file => switch (m.fileKind) {
        MediaFileKind.audio => audio,
        MediaFileKind.pdf => longMedia,
        _ => m.fileExtension == 'epub' || mime.startsWith('application/epub+zip') ? longMedia : other,
      },
    };
  }
}

/// 1 つのタブの表示の設定 (D-514)。既定 = 今までの表示(SNS の並び・全部出す・絞らない)。
@immutable
class UserTabView {
  const UserTabView({
    this.sort = UserTabSort.newest,
    this.pinned = true,
    this.pinLimit = 0,
    this.pinReadable = false,
    this.pinPlain = false,
    this.renotes = true,
    this.quotes = true,
    this.relatedRenotes = false,
    this.relatedQuotes = false,
    this.media = const {},
    this.mediaOff = false,
    this.digest = false,
    this.display = TlDisplayMode.timeline,
    this.directionality = 1.0,
    this.stimulus = const {},
  });

  final UserTabSort sort;

  /// ピン留めを上に出す(ノートのタブだけ)。出さないときも、下の選び方は覚えておく(チップを押し直すと戻る、D-877)。
  final bool pinned;

  /// 出す数(0 = 全部)。
  final int pinLimit;

  /// 読める投稿だけ (D-877): Keybase などの持ち主の確認の文・鍵や署名・コードのような表記のものは出さない([isReadablePin])。
  final bool pinReadable;

  /// 注釈(CW)・閲覧注意・公開範囲の制限が無いものだけ (D-877、[isPlainPin])。
  final bool pinPlain;

  List<Post> visiblePins(List<Post> posts) {
    if (!pinned) return const [];
    final kept = [for (final p in posts) if ((!pinReadable || isReadablePin(p)) && (!pinPlain || isPlainPin(p))) p];
    return pinLimit > 0 ? kept.take(pinLimit).toList(growable: false) : kept;
  }

  /// リノート(`repostedBy` のある投稿)を出す。
  final bool renotes;

  /// 引用ノート(`quote` のある投稿)を出す。
  final bool quotes;
  final bool relatedRenotes;
  final bool relatedQuotes;

  /// 選んだ種類のメディアが付いた投稿だけ。空 = 絞り込まない。
  final Set<UserTabMedia> media;

  /// 「メディアで絞り込まない」(D-877)。[media] は前の選び方として覚えておき、チップを押し直すと戻る。
  final bool mediaOff;

  /// メディアで絞り込んでいるか。
  bool get filtersMedia => !mediaOff && media.isNotEmpty;

  /// ダイジェスト = 小表示(D-156 のインラインフレーム: 本文 3 行 + サムネイル)で並べる。
  final bool digest;

  /// 表示モード (D-983): ホームの TL のタブと同じ 3 つ(通常 TL / 会話のまとまり / 投稿した人)。通常 TL 以外では [digest] は使わない。
  final TlDisplayMode display;

  /// 指向性 0(狭い)〜1(広い = 絞らない)。[TendencyProfile.directionality] と同じ向き。
  final double directionality;

  /// 刺激性: 感情 → 上限 0〜1(無い = 1 = 制限なし)。トレンドの既定 (D-470) とは違い、ここの既定は制限なし
  /// (人のページは自分で見に行くもの。隠す基準は TL と同じ、D-518)。
  final Map<String, double> stimulus;

  static const defaults = UserTabView();

  /// 見え方が既定か(出さない / 絞り込まないときに覚えている前の選び方は見ない、D-877)。タブの点・リセットに使う。
  bool get isDefault => _effective == defaults;

  UserTabView get _effective => UserTabView(
        sort: sort,
        pinned: pinned,
        pinLimit: pinned ? pinLimit : 0,
        pinReadable: pinned && pinReadable,
        pinPlain: pinned && pinPlain,
        renotes: renotes,
        quotes: quotes,
        relatedRenotes: renotes && relatedRenotes,
        relatedQuotes: quotes && relatedQuotes,
        media: filtersMedia ? media : const {},
        digest: digest,
        display: display,
        directionality: directionality,
        stimulus: stimulus,
      );

  double stimulusCap(String emotion) => (stimulus[emotion] ?? 1.0).clamp(0.0, 1.0);

  bool get limitsStimulus => stimulus.values.any((v) => v < 1.0);
  bool get limitsDirection => directionality < 1.0;

  UserTabView copyWith({UserTabSort? sort, bool? pinned, int? pinLimit, bool? pinReadable, bool? pinPlain, bool? renotes, bool? quotes, bool? relatedRenotes, bool? relatedQuotes, Set<UserTabMedia>? media, bool? mediaOff, bool? digest, TlDisplayMode? display, double? directionality, Map<String, double>? stimulus}) => UserTabView(
        sort: sort ?? this.sort,
        pinned: pinned ?? this.pinned,
        pinLimit: pinLimit ?? this.pinLimit,
        pinReadable: pinReadable ?? this.pinReadable,
        pinPlain: pinPlain ?? this.pinPlain,
        renotes: renotes ?? this.renotes,
        quotes: quotes ?? this.quotes,
        relatedRenotes: relatedRenotes ?? this.relatedRenotes,
        relatedQuotes: relatedQuotes ?? this.relatedQuotes,
        media: media ?? this.media,
        mediaOff: mediaOff ?? this.mediaOff,
        digest: digest ?? this.digest,
        display: display ?? this.display,
        directionality: directionality ?? this.directionality,
        stimulus: stimulus ?? this.stimulus,
      );

  /// 採点に使うプロファイル: 好きなジャンル / 好きな例 / 好きではないもの は [base](トレンドの設定)、しきい値と上限はこのタブの値。
  TendencyProfile profileOn(TendencyProfile? base) => (base ?? const TendencyProfile()).copyWith(enabled: true, snsDefault: false, directionality: directionality, stimulus: {...stimulus});

  Map<String, Object?> toJson() => {
        if (sort != UserTabSort.newest) 'sort': sort.name,
        if (!pinned) 'pinned': false,
        if (pinLimit > 0) 'pinLimit': pinLimit,
        if (pinReadable) 'pinReadable': true,
        if (pinPlain) 'pinPlain': true,
        if (!renotes) 'renotes': false,
        if (!quotes) 'quotes': false,
        if (relatedRenotes) 'relatedRenotes': true,
        if (relatedQuotes) 'relatedQuotes': true,
        if (media.isNotEmpty) 'media': [for (final m in UserTabMedia.values) if (media.contains(m)) m.name],
        if (mediaOff) 'mediaOff': true,
        if (digest) 'digest': true,
        if (display != TlDisplayMode.timeline) 'display': display.name,
        if (directionality < 1.0) 'directionality': directionality,
        if (limitsStimulus) 'stimulus': {for (final e in stimulus.entries) if (e.value < 1.0) e.key: e.value},
      };

  static UserTabView fromJson(Object? raw) {
    if (raw is! Map) return defaults;
    final st = raw['stimulus'];
    final media = raw['media'];
    final pinLimit = raw['pinLimit'];
    return UserTabView(
      sort: UserTabSort.byName(raw['sort']),
      pinned: raw['pinned'] != false,
      pinLimit: pinLimit is int && pinLimit > 0 ? pinLimit : 0,
      pinReadable: raw['pinReadable'] == true,
      pinPlain: raw['pinPlain'] == true,
      renotes: raw['renotes'] != false,
      quotes: raw['quotes'] != false,
      relatedRenotes: raw['relatedRenotes'] == true,
      relatedQuotes: raw['relatedQuotes'] == true,
      media: {if (media is List) for (final m in UserTabMedia.values) if (media.contains(m.name)) m},
      mediaOff: raw['mediaOff'] == true,
      digest: raw['digest'] == true,
      display: TlDisplayMode.byName(raw['display']),
      directionality: ((raw['directionality'] as num?) ?? 1.0).toDouble().clamp(0.0, 1.0),
      stimulus: st is Map ? {for (final e in st.entries) if (e.value is num) '${e.key}': (e.value as num).toDouble().clamp(0.0, 1.0)} : const {},
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UserTabView &&
      other.sort == sort &&
      other.pinned == pinned &&
      other.pinLimit == pinLimit &&
      other.pinReadable == pinReadable &&
      other.pinPlain == pinPlain &&
      other.mediaOff == mediaOff &&
      other.renotes == renotes &&
      other.quotes == quotes &&
      other.relatedRenotes == relatedRenotes &&
      other.relatedQuotes == relatedQuotes &&
      setEquals(other.media, media) &&
      other.digest == digest &&
      other.display == display &&
      other.directionality == directionality &&
      mapEquals({for (final e in stimulus.entries) if (e.value < 1.0) e.key: e.value}, {for (final e in other.stimulus.entries) if (e.value < 1.0) e.key: e.value});

  @override
  int get hashCode => Object.hash(sort, pinned, pinLimit, pinReadable, pinPlain, mediaOff, renotes, quotes, relatedRenotes, relatedQuotes, Object.hashAllUnordered(media), digest, display, directionality, Object.hashAllUnordered([for (final e in stimulus.entries) if (e.value < 1.0) '${e.key}=${e.value}']));
}

/// 読めるピン留めか (D-877): 持ち主の確認(Keybase など)の文・鍵や署名・コードのような表記は読めないものとして外す。
/// - コードの囲み(```)・PGP / Keybase の署名の枠(`-----BEGIN`・`BEGIN KEYBASE`)
/// - 確認の決まり文句(keybase.io・「Verifying my(self / identity)」・「I hereby claim」・openpgp4fpr・did:plc: など)
/// - 空白の無い 32 字以上の英数字の並び(鍵・指紋・トークン)
/// - 文字の半分以上が英数字と記号だけの行で、空白で区切られた語が少ない(貼り付けた値)
bool isReadablePin(Post p) {
  final text = [p.body, p.contentWarning ?? ''].join('\n');
  final lower = text.toLowerCase();
  if (text.contains('```') || lower.contains('-----begin') || lower.contains('begin keybase')) return false;
  const proofs = ['keybase.io', 'keybase proof', 'verifying myself', 'verifying my identity', 'verifying my account', 'i hereby claim', 'openpgp4fpr', 'did:plc:', 'proof of ownership', '本人確認', '所有の確認'];
  if (proofs.any(lower.contains)) return false;
  if (RegExp(r'[A-Za-z0-9+/=_\-]{32,}').hasMatch(text)) return false;
  final letters = text.replaceAll(RegExp(r'\s'), '');
  if (letters.length >= 24) {
    final code = RegExp(r'[\x21-\x7E]').allMatches(letters).length;
    final words = text.trim().split(RegExp(r'\s+')).length;
    if (code == letters.length && words * 12 < letters.length) return false;
  }
  return true;
}

/// 注釈(CW)・閲覧注意・公開範囲の制限が無いピン留めか (D-877)。公開範囲はだれでも見られるもの(公開 / ホーム / 未収載)だけ。
bool isPlainPin(Post p) {
  if ((p.contentWarning ?? '').trim().isNotEmpty) return false;
  if ([...p.media, ...?p.quote?.media].any((m) => m.sensitive)) return false;
  if (p.isDirect || p.localOnly) return false;
  return switch (p.visibility) { null || 'public' || 'home' || 'unlisted' => true, _ => false };
}

/// 検索の語に合うか(空白で区切った語を全部含む。本文 / CW / 引用の本文 / 添付の説明)。大文字小文字は見ない。
bool userPostMatches(Post p, String query) {
  final terms = query.toLowerCase().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
  if (terms.isEmpty) return true;
  final text = [p.body, p.contentWarning ?? '', p.quote?.body ?? '', for (final m in p.media) m.alt ?? ''].join('\n').toLowerCase();
  return terms.every(text.contains);
}

/// 投稿の並びに設定を掛ける(純関数、D-514)。[base] = トレンドの設定(指向性の好きなジャンル / 例)。
/// [sorted] = false なら絞るだけで並べ替えない(ピン留めの並び)。
List<Post> applyUserTabView(List<Post> posts, UserTabView v, {String query = '', TendencyProfile? base, bool sorted = true}) {
  final needsProfile = v.limitsStimulus || v.limitsDirection || v.sort == UserTabSort.tendency;
  final profile = needsProfile ? v.profileOn(base) : null;
  final engine = v.relatedRenotes || v.relatedQuotes ? ConversationEngine() : null;
  final comparison = engine == null ? posts : [
    for (final p in posts) p.quote == null ? p : p.copyWith(body: '${p.body} ${p.quote!.body}'),
  ];

  bool keep(int i, Post p) {
    if (!v.renotes && p.repostedBy != null) return false;
    if (!v.quotes && p.quote != null) return false;
    if (!userPostMatches(p, query)) return false;
    if (v.filtersMedia && ![...p.media, ...?p.quote?.media].any((m) => v.media.contains(UserTabMedia.of(m)))) return false;
    if (engine != null && ((v.relatedRenotes && p.repostedBy != null) || (v.relatedQuotes && p.quote != null))) {
      final related = (i > 0 && engine.linksNeighbours(comparison[i], comparison[i - 1])) ||
          (i + 1 < posts.length && engine.linksNeighbours(comparison[i], comparison[i + 1]));
      if (!related) return false;
    }
    // 刺激性: 上限を超えたぶんの合計が TL と同じ境目以上なら隠す (D-518。D-514 では 1 つでも超えたら隠していたが、トレンドの
    // 指向性 / 刺激性と同じ部品にしたので、同じレーダーの形が同じ投稿を隠すように揃えた)。
    if (v.limitsStimulus && tendencyScorer.stimulusPenaltyOf(p, profile!) >= tendencyStimulusHideAt) return false;
    // 指向性: 好きなジャンル / 例が無ければ落とさない(TL と同じ)。好きではないものも落とす。
    if (v.limitsDirection && (tendencyScorer.isDisliked(p, profile!) || (profile.hasDirection && tendencyScorer.directionOf(p, profile) < profile.directionThreshold))) return false;
    return true;
  }

  final kept = [for (final (i, p) in posts.indexed) if (keep(i, p)) p];
  if (!sorted) return kept;
  List<Post> byScore(double Function(Post) score) {
    final scored = [for (final (i, p) in kept.indexed) (i, p, score(p))];
    scored.sort((a, b) => b.$3 != a.$3 ? b.$3.compareTo(a.$3) : a.$1.compareTo(b.$1));
    return [for (final s in scored) s.$2];
  }

  return switch (v.sort) {
    UserTabSort.newest => kept,
    UserTabSort.oldest => kept.reversed.toList(),
    UserTabSort.reactions => byScore((p) => p.reactionTotal.toDouble()),
    UserTabSort.tendency => byScore((p) => tendencyScorer.score(p, profile!).value),
  };
}

// ── 保存 ────────────────────────────────────────────────────────────

/// 置き場(`userPageTabs.v1`。キー = [UserPostsFilter] の名前、値 = [UserTabView.toJson]。既定に戻したら消す)。
const userPageTabsKvArea = 'userPageTabs';

/// タブの設定(読み込み中 / 無ければ既定)。
UserTabView watchUserTabView(WidgetRef ref, UserPostsFilter tab) => UserTabView.fromJson(ref.watch(settingsAreaProvider(userPageTabsKvArea)).value?[tab.name]);

/// 覚えている前の選び方(出さない / 絞り込まないときの、D-877)も残すので、まったく既定のときだけ消す。
Future<void> saveUserTabView(WidgetRef ref, UserPostsFilter tab, UserTabView v) => ref.read(settingsAreaProvider(userPageTabsKvArea).notifier).set(tab.name, v == UserTabView.defaults ? null : v.toJson());

/// 設定 → 表示 →「プロフィールのタブの表示を既定に戻す」(D-701): 確かめてから、すべてのタブの保存値を消す(検索の語は保存していない)。
Future<void> resetUserTabViews(BuildContext context, WidgetRef ref) async {
  final l = context.l10n;
  final ok = await ref.read(overlayManagerProvider).showAlert(
        id: 'userTabs.reset',
        title: l.settingsSectionsAppearanceUserTabsResetTitle,
        message: l.settingsSectionsAppearanceUserTabsResetConfirm,
        confirmText: MaterialLocalizations.of(context).okButtonLabel,
        cancelText: MaterialLocalizations.of(context).cancelButtonLabel,
      );
  if (!ok) return;
  final store = ref.read(settingsAreaProvider(userPageTabsKvArea).notifier);
  for (final t in UserPostsFilter.values) {
    await store.set(t.name, null);
  }
  if (context.mounted) ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(l.settingsSectionsAppearanceUserTabsResetDone)));
}

// ── パネル ──────────────────────────────────────────────────────────

const userTabViewPanelId = 'user.tabView';

/// 並べ替え・絞り込みのパネル (D-514)。変えたらすぐ一覧に効く(保存もすぐ)。
///
/// 閉じ方 (D-557、絵文字ピッカーの作法): 見出しの**「決定」= そのまま確定**、**「キャンセル」= 開いたときの状態へ巻き戻す**
/// (並べ替え・表示・指向性 / 刺激性・検索の語)。タブのもう一度のタップ / 別の画面へ移って閉じたときも、キャンセルと同じ。
/// 「リセット」は検索欄の横(既定に戻すだけで、閉じない)。下のフッターは件数だけ。
/// [column] = 開いたカラム(D-481、[fowColumnOf])。[query] = このページのこのタブの検索の語。
/// [chartHeld] = 指が指向性 / 刺激性の欄に触れている間 true(ページはその間、横のスワイプと戻るジェスチャーを止める)。
///
/// 出し方 (D-521): **ふつうの FOW**(カラムの下にドック、ハンドル / 見出し / フッター。共有 FOW と同じ)。D-514 / D-518 では
/// タブにつながった形([showTetheredPanel])だった。後ろの一覧は触れたまま(絞り込みの結果を見ながら変えられる)。
///
/// 見た目 (D-517 / D-518): 見出し(タイトル)→ 検索欄(検索画面と同じ丸い枠)→ 太い下線の節(並べ替え / 表示 / 指向性・刺激性)。
/// 下は FOW の標準のフッター([FowFooter]: 件数)。カラムが広ければ指向性 / 刺激性を横に並べる。
Future<void> showUserTabViewPanel(
  BuildContext ctx,
  WidgetRef ref, {
  required UserPostsFilter tab,
  required String tabLabel,
  required ValueNotifier<String> query,
  required ValueNotifier<bool> chartHeld,
  ({String id, UserPostsFilter filter, String? account})? postsKey,
  List<Post> Function()? posts,
  int column = 0,
  bool hasPinned = false,
  bool usesRenoteLabel = true,
}) async {
  final manager = ref.read(overlayManagerProvider);
  if (manager.contains(userTabViewPanelId)) {
    manager.close(userTabViewPanelId);
    return;
  }
  // キャンセルで巻き戻す先(開いたときの状態)。巻き戻しはページが閉じたあとでも書けるよう、container から。
  final container = ProviderScope.containerOf(ctx, listen: false);
  final initialView = UserTabView.fromJson(container.read(settingsAreaProvider(userPageTabsKvArea)).value?[tab.name]);
  final initialQuery = query.value;
  final search = TextEditingController(text: query.value);
  void onText() => query.value = search.text;
  search.addListener(onText);
  // 別の画面へ移ったら閉じる(「このタイムラインから探す」と同じ作法、D-338)。
  final router = ref.read(routerProvider);
  void onNavigate() => manager.close(userTabViewPanelId);
  router.routerDelegate.addListener(onNavigate);
  final scheme = Theme.of(ctx).colorScheme;
  bool? confirmed;
  try {
    confirmed = await manager.showFow<bool>(
      id: userTabViewPanelId,
      spec: FowSpec(
        type: FowPanelType.widget,
        title: ctx.l10n.userPageViewTitle(tabLabel),
        // 見出し: キャンセル / 題 / 決定(D-557)。
        headerLeading: TextButton(
          key: const ValueKey('user.tabView.cancel'),
          onPressed: () => manager.close(userTabViewPanelId, reason: OverlayCloseReason.discard),
          child: Text(ctx.l10n.userPageViewCancel, style: TextStyle(color: scheme.onSurfaceVariant)),
        ),
        headerTrailing: TextButton(
          key: const ValueKey('user.tabView.confirm'),
          onPressed: () => manager.close(userTabViewPanelId, result: true),
          child: Text(ctx.l10n.userPageViewConfirm, style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700)),
        ),
        initialHeightFactor: 0.6,
        minHeightFactor: 0.3,
        maxHeightFactor: 0.92,
        dockAboveFooter: true,
        columnIndex: column,
        footer: UserTabViewPanelFooter(tab: tab, query: query, postsKey: postsKey, posts: posts),
      ),
      builder: (_, _) => SingleChildScrollView(
        key: const ValueKey('user.tabView.panel'),
        child: UserTabViewPanelBody(tab: tab, tabLabel: tabLabel, search: search, query: query, chartHeld: chartHeld, postsKey: postsKey, hasPinned: hasPinned, usesRenoteLabel: usesRenoteLabel, column: column),
      ),
    );
  } finally {
    router.routerDelegate.removeListener(onNavigate);
    chartHeld.value = false;
    search.removeListener(onText);
    search.dispose();
    // 決定でなければ、開いたときの状態へ巻き戻す(検索の語も)。変わっていたときだけ書く。アプリごと閉じた
    // (container が捨てられた)ときは、巻き戻す先も無いので何もしない。
    if (confirmed != true) {
      try {
        query.value = initialQuery;
      } catch (_) {}
      try {
        final now = UserTabView.fromJson(container.read(settingsAreaProvider(userPageTabsKvArea)).value?[tab.name]);
        if (jsonEncode(now.toJson()) != jsonEncode(initialView.toJson())) {
          await container.read(settingsAreaProvider(userPageTabsKvArea).notifier).set(tab.name, initialView == UserTabView.defaults ? null : initialView.toJson());
        }
      } on StateError catch (e) {
        debugPrint('user tab view rollback: $e');
      }
    }
  }
}

/// パネルの中身(テストとプレビューからも組める)。
class UserTabViewPanelBody extends ConsumerWidget {
  const UserTabViewPanelBody({super.key, required this.tab, required this.tabLabel, required this.search, required this.query, required this.chartHeld, this.postsKey, this.hasPinned = false, this.usesRenoteLabel = true, this.column = 0});

  /// 開いたカラム(ピン留め / メディアの FOW も同じカラムに、D-877)。
  final int column;
  final UserPostsFilter tab;
  final String tabLabel;
  final TextEditingController search;
  final ValueNotifier<String> query;
  final ValueNotifier<bool> chartHeld;
  final ({String id, UserPostsFilter filter, String? account})? postsKey;
  final bool hasPinned;
  final bool usesRenoteLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final v = watchUserTabView(ref, tab);
    final base = ref.watch(tendencyProfileProvider).value;
    void set(UserTabView next) => saveUserTabView(ref, tab, next);
    Widget chip(String key, String text, bool selected, VoidCallback onTap) => RasqFilterChip(key: ValueKey('user.tabView.$key'), item: RasqFilterChipItem(label: text, selected: selected, onTap: onTap));
    // 表示の欄のチップ (D-877): `∨` = 選ぶ(ドロップダウン / FOW)、それ以外 = 前の選び方と「出さない」の切り替え。
    Widget split(String key, String label, bool active, {required VoidCallback onToggle, required ValueChanged<Rect> onPick}) => RasqFilterChip(
          key: ValueKey('user.tabView.$key'),
          item: RasqFilterChipItem(label: label, selected: active, dropdown: true, onTap: onToggle, onAnchorTap: onPick),
        );
    Future<void> pickFrom<T>(String key, Rect anchor, List<RasqDropdownItem<T>> items, ValueChanged<T> onSelect) async {
      final choice = await ref.read(overlayManagerProvider).showDropdown<T>(
        id: '$userTabViewPanelId.$key', ownerId: userTabViewPanelId, anchor: anchor, items: items, dense: true,
      );
      if (choice != null && context.mounted) onSelect(choice);
    }
    List<RasqDropdownItem<String>> repostOptions(bool shown, bool related) => [
      RasqDropdownItem(l.userPageViewShowAll, 'all', checked: shown && !related),
      RasqDropdownItem(l.userPageViewShowRelated, 'related', checked: shown && related),
      RasqDropdownItem(l.userPageViewHide, 'hide', checked: !shown),
    ];
    Widget chips(List<Widget> children) => Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          child: Wrap(spacing: RasqSpacing.xs, runSpacing: RasqSpacing.xs, children: children),
        );
    final noDirection = !(base?.hasDirection ?? false);
    // 検索欄: 検索画面 / 「このタイムラインから探す」と同じ丸い枠(onSurface の線)。
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(RasqSizes.searchBarHeight), borderSide: BorderSide(color: scheme.onSurface, width: 1.2));
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, 0, RasqSpacing.xs, RasqSpacing.xs),
        child: Row(children: [
          Expanded(
            child: SizedBox(
          height: RasqSizes.searchBarHeight,
          child: TextField(
            key: const ValueKey('user.tabView.search'),
            controller: search,
            style: Theme.of(context).textTheme.bodySmall,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hintText: l.userPageViewSearchHint(tabLabel),
              prefixIcon: Icon(Icons.search, size: 20, color: scheme.onSurface),
              prefixIconConstraints: const BoxConstraints(minWidth: RasqSizes.minTap, minHeight: RasqSizes.searchBarHeight),
              suffixIcon: ValueListenableBuilder<String>(
                valueListenable: query,
                builder: (_, q, _) => q.isEmpty ? const SizedBox.shrink() : IconButton(key: const ValueKey('user.tabView.search.clear'), iconSize: 16, visualDensity: VisualDensity.compact, onPressed: search.clear, icon: const Icon(Icons.close)),
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(borderSide: BorderSide(color: scheme.primary, width: 1.5)),
            ),
          ),
            ),
          ),
          // リセット (D-557、前はフッター): 既定に戻し、検索の語も消す。閉じない(確定は「決定」)。
          ValueListenableBuilder<String>(
            valueListenable: query,
            builder: (_, q, _) => TextButton(
              key: const ValueKey('user.tabView.reset'),
              onPressed: v.isDefault && q.isEmpty
                  ? null
                  : () {
                      search.clear();
                      set(UserTabView.defaults);
                    },
              child: Text(l.userPageViewReset),
            ),
          ),
        ]),
      ),
      RasqSectionHeader(title: l.userPageViewSortLabel, topMargin: RasqSpacing.xs),
      chips([
        for (final s in UserTabSort.values) chip('sort.${s.name}', s.label(l), v.sort == s, () => set(v.copyWith(sort: s))),
      ]),
      RasqSectionHeader(title: l.userPageViewShowLabel, topMargin: RasqSpacing.sm),
      chips([
        // ピン留め (D-877): `∨` = 数・読めるものだけ・制限の無いものだけを選ぶ FOW。
        if (hasPinned)
          split('pinned', v.pinLimit > 0 ? l.userPageViewShowPinnedCount(v.pinLimit) : l.userPageViewShowPinned, v.pinned,
            onToggle: () => set(v.copyWith(pinned: !v.pinned)),
            onPick: (_) => showUserTabPinsFow(context, ref, tab: tab, column: column)),
        // リノート / 引用 (D-877): 押すと「前の選び方(全部 / 関連だけ)」と「出さない」を行き来する(前の選び方は出さない間も覚えておく)。
        split('renotes', usesRenoteLabel ? l.userPageViewShowRenotes : l.userPageViewShowReposts, v.renotes,
          onToggle: () => set(v.copyWith(renotes: !v.renotes)),
          onPick: (anchor) => pickFrom('renotes', anchor, repostOptions(v.renotes, v.relatedRenotes),
            (choice) => set(choice == 'hide' ? v.copyWith(renotes: false) : v.copyWith(renotes: true, relatedRenotes: choice == 'related')))),
        split('quotes', l.userPageViewShowQuotes, v.quotes,
          onToggle: () => set(v.copyWith(quotes: !v.quotes)),
          onPick: (anchor) => pickFrom('quotes', anchor, repostOptions(v.quotes, v.relatedQuotes),
            (choice) => set(choice == 'hide' ? v.copyWith(quotes: false) : v.copyWith(quotes: true, relatedQuotes: choice == 'related')))),
        // メディア (D-877): `∨` = 種類を選ぶ FOW(いくつでも)。押すと前の選び方と「絞り込まない」を行き来する(まだ選んでいなければ FOW)。
        split('media', v.filtersMedia ? l.userPageViewShowMediaCount(v.media.length) : l.userPageViewShowMedia, v.filtersMedia,
          onToggle: () => v.media.isEmpty ? showUserTabMediaFow(context, ref, tab: tab, column: column) : set(v.copyWith(mediaOff: !v.mediaOff)),
          onPick: (_) => showUserTabMediaFow(context, ref, tab: tab, column: column)),
        chip('digest', l.userPageViewShowDigest, v.digest, () => set(v.copyWith(digest: !v.digest))),
      ]),
      // 表示モード (D-983): ホームの TL のタブと同じ。
      RasqSectionHeader(title: l.nodeprogTimelineDisplayHeader, topMargin: RasqSpacing.sm),
      chips([
        for (final m in TlDisplayMode.values) chip('display.${m.name}', m.label, v.display == m, () => set(v.copyWith(display: m))),
      ]),
      RasqSectionHeader(title: l.userPageViewTendencyLabel, topMargin: RasqSpacing.sm),
      // トレンドの指向性 / 刺激性と同じ部品 (D-518)。指が触れている間、ページの横のスワイプ(タブの切り替え / 戻る)を止める
      // (レーダーの軸とスライダーのつまみを横に動かせるように、D-514)。
      TendencyControls(
        key: const ValueKey('user.tabView.chart'),
        keyPrefix: 'user.tabView.tendency',
        radarKey: const ValueKey('user.tabView.radar'),
        directionality: v.directionality,
        onDirectionality: (x) => set(v.copyWith(directionality: x)),
        stimulusCap: v.stimulusCap,
        onStimulus: (axis, x) => set(v.copyWith(stimulus: {...v.stimulus, axis: x})),
        directivityTitle: l.userPageViewDirectivityTitle,
        directivitySubtitle: noDirection ? l.userPageViewDirectivityNoGenres : l.trendProfileDirectivitySubtitle,
        stimulusTitle: l.userPageViewStimulusTitle,
        // ここの既定は制限なし。
        onStimulusReset: v.limitsStimulus ? () => set(v.copyWith(stimulus: const {})) : null,
        onHold: (held) => chartHeld.value = held,
      ),
      const SizedBox(height: RasqSpacing.xs),
    ]);
  }
}

// ── ピン留め / メディアの FOW (D-877) ──────────────────────────────────

const userTabPinsFowId = '$userTabViewPanelId.pins';
const userTabMediaFowId = '$userTabViewPanelId.media';

/// 選んで閉じる FOW の共通 (絵文字ピッカーの作法): 変えたらすぐ一覧に効き、「決定」= そのまま、「キャンセル」/ 外 = 開いたときへ巻き戻す。
Future<void> _showTabViewPicker(BuildContext ctx, WidgetRef ref, {required String id, required UserPostsFilter tab, required String title, required WidgetBuilder body, double height = 0.45, int column = 0}) async {
  final manager = ref.read(overlayManagerProvider);
  if (manager.contains(id)) {
    manager.close(id);
    return;
  }
  final container = ProviderScope.containerOf(ctx, listen: false);
  final initial = UserTabView.fromJson(container.read(settingsAreaProvider(userPageTabsKvArea)).value?[tab.name]);
  final scheme = Theme.of(ctx).colorScheme;
  final l = ctx.l10n;
  final confirmed = await manager.showFow<bool>(
    id: id,
    ownerId: manager.contains(userTabViewPanelId) ? userTabViewPanelId : null,
    spec: FowSpec(
      type: FowPanelType.widget,
      title: title,
      headerLeading: TextButton(
        key: ValueKey('$id.cancel'),
        onPressed: () => manager.close(id, reason: OverlayCloseReason.discard),
        child: Text(l.userPageViewCancel, style: TextStyle(color: scheme.onSurfaceVariant)),
      ),
      headerTrailing: TextButton(
        key: ValueKey('$id.confirm'),
        onPressed: () => manager.close(id, result: true),
        child: Text(l.userPageViewConfirm, style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700)),
      ),
      initialHeightFactor: height,
      minHeightFactor: 0.25,
      maxHeightFactor: 0.9,
      dockAboveFooter: true,
      columnIndex: column,
      closeOnOutsideTap: true,
    ),
    builder: (c, _) => body(c),
  );
  if (confirmed == true) return;
  try {
    final now = UserTabView.fromJson(container.read(settingsAreaProvider(userPageTabsKvArea)).value?[tab.name]);
    if (now != initial) await container.read(settingsAreaProvider(userPageTabsKvArea).notifier).set(tab.name, initial == UserTabView.defaults ? null : initial.toJson());
  } on StateError catch (e) {
    debugPrint('user tab picker rollback: $e');
  }
}

/// ピン留めの FOW (D-877): 出す数 / 読めるものだけ / 注釈・公開範囲の制限が無いものだけ。出さないのはチップを押す。
Future<void> showUserTabPinsFow(BuildContext ctx, WidgetRef ref, {required UserPostsFilter tab, int column = 0}) => _showTabViewPicker(
      ctx, ref, id: userTabPinsFowId, tab: tab, column: column, title: ctx.l10n.userPageViewPinsTitle,
      body: (_) => UserTabPinsBody(tab: tab),
    );

/// メディアの FOW (D-877): 種類を横に並べ、いくつでも選べる。先頭に「メディアで絞り込まない」。
Future<void> showUserTabMediaFow(BuildContext ctx, WidgetRef ref, {required UserPostsFilter tab, int column = 0}) => _showTabViewPicker(
      ctx, ref, id: userTabMediaFowId, tab: tab, column: column, title: ctx.l10n.userPageViewMediaTitle, height: 0.32,
      body: (_) => UserTabMediaBody(tab: tab),
    );

class UserTabPinsBody extends ConsumerWidget {
  const UserTabPinsBody({super.key, required this.tab});
  final UserPostsFilter tab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final v = watchUserTabView(ref, tab);
    void set(UserTabView next) => saveUserTabView(ref, tab, next);
    return ListView(key: const ValueKey('user.tabView.pins'), padding: const EdgeInsets.only(bottom: RasqSpacing.md), children: [
      RasqSectionHeader(title: l.userPageViewPinsCount, topMargin: RasqSpacing.xs),
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
        child: Wrap(spacing: RasqSpacing.xs, runSpacing: RasqSpacing.xs, children: [
          for (final n in const [0, 1, 2, 3, 4, 5, 10])
            RasqFilterChip(
              key: ValueKey('user.tabView.pins.count.$n'),
              item: RasqFilterChipItem(label: n == 0 ? l.userPageViewShowAll : '$n', selected: v.pinned && v.pinLimit == n, onTap: () => set(v.copyWith(pinned: true, pinLimit: n))),
            ),
        ]),
      ),
      RasqSectionHeader(title: l.userPageViewPinsWhich, topMargin: RasqSpacing.sm),
      RasqSwitchListTile(
        key: const ValueKey('user.tabView.pins.readable'),
        title: l.userPageViewPinsReadable,
        subtitle: l.userPageViewPinsReadableHint,
        value: v.pinReadable,
        onChanged: (x) => set(v.copyWith(pinned: true, pinReadable: x)),
      ),
      RasqSwitchListTile(
        key: const ValueKey('user.tabView.pins.plain'),
        title: l.userPageViewPinsPlain,
        subtitle: l.userPageViewPinsPlainHint,
        value: v.pinPlain,
        onChanged: (x) => set(v.copyWith(pinned: true, pinPlain: x)),
      ),
    ]);
  }
}

class UserTabMediaBody extends ConsumerWidget {
  const UserTabMediaBody({super.key, required this.tab});
  final UserPostsFilter tab;

  static IconData iconOf(UserTabMedia m) => switch (m) {
        UserTabMedia.video => Icons.movie_outlined,
        UserTabMedia.image => Icons.image_outlined,
        UserTabMedia.audio => Icons.audiotrack_outlined,
        UserTabMedia.longMedia => Icons.menu_book_outlined,
        UserTabMedia.other => Icons.insert_drive_file_outlined,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final v = watchUserTabView(ref, tab);
    void set(UserTabView next) => saveUserTabView(ref, tab, next);
    Widget card(String key, IconData icon, String label, bool selected, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(right: RasqSpacing.sm),
          child: Material(
            color: selected ? scheme.primaryContainer : scheme.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RasqSizes.radiusSm), side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant)),
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              selected: selected,
              button: true,
              child: InkWell(
                key: ValueKey('user.tabView.media.$key'),
                onTap: onTap,
                child: SizedBox(
                  width: 92,
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: RasqTypography.caption.copyWith(color: selected ? scheme.onPrimaryContainer : scheme.onSurface)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.sm),
        child: Text(l.userPageViewMediaHint, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
      ),
      SizedBox(
        height: 92,
        child: ListView(
          key: const ValueKey('user.tabView.media.list'),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
          children: [
            // 絞り込まない: 選んだ種類は覚えておく(チップを押し直すと戻る)。
            card('off', Icons.filter_alt_off_outlined, l.userPageViewMediaOff, !v.filtersMedia, () => set(v.copyWith(mediaOff: true))),
            for (final m in UserTabMedia.values)
              card(m.name, iconOf(m), m.label(l), v.filtersMedia && v.media.contains(m), () {
                // 絞り込まない状態から選んだら、その種類だけから始める(前の選び方に足さない)。
                final next = v.filtersMedia ? ({...v.media}..toggle(m)) : {m};
                set(v.copyWith(media: next, mediaOff: next.isEmpty));
              }),
          ],
        ),
      ),
    ]);
  }
}

extension on Set<UserTabMedia> {
  void toggle(UserTabMedia m) {
    if (!remove(m)) add(m);
  }
}

/// パネルのフッター (D-517): 件数(読み込んだうち表示している数)。FOW の標準のフッター([FowFooter])。
/// リセットは検索欄の横、閉じる(決定 / キャンセル)は見出しへ移した (D-557)。
class UserTabViewPanelFooter extends ConsumerWidget {
  const UserTabViewPanelFooter({super.key, required this.tab, required this.query, this.postsKey, this.posts});
  final UserPostsFilter tab;
  final ValueNotifier<String> query;
  final ({String id, UserPostsFilter filter, String? account})? postsKey;

  /// 数える投稿(RASQ アカウントページ、D-878: SNS の口ではなく、ページが読んだ投稿)。無ければ [postsKey] の SNS の投稿。
  final List<Post> Function()? posts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final v = watchUserTabView(ref, tab);
    final base = ref.watch(tendencyProfileProvider).value;
    final posts = this.posts?.call() ?? (postsKey == null ? null : ref.watch(userPostsProvider(postsKey!)).value?.items);
    return ValueListenableBuilder<String>(
      valueListenable: query,
      builder: (_, q, _) => FowFooter(
        leading: posts == null ? null : Text(l.userPageViewCount(applyUserTabView(posts, v, query: q, base: base, sorted: false).length, posts.length), key: const ValueKey('user.tabView.count')),
      ),
    );
  }
}

/// 最初に開くタブ (D-902): ページの種類([page] = `sns` / `rasq`)ごとに、タブの名前([ids] の 1 つ)を [userPageTabsKvArea] に持つ。
/// 無い / 今は無いタブなら先頭。
int watchUserPageDefaultTab(WidgetRef ref, String page, List<String> ids) {
  final v = ref.watch(settingsAreaProvider(userPageTabsKvArea)).value?['defaultTab.$page'];
  final i = v is String ? ids.indexOf(v) : -1;
  return i < 0 ? 0 : i;
}

/// 出さないタブ (D-930): ページの種類ごとに、タブの名前の並びを [userPageTabsKvArea] の `hiddenTabs.<page>` に持つ。
Set<String> watchUserPageHiddenTabs(WidgetRef ref, String page) {
  final v = ref.watch(settingsAreaProvider(userPageTabsKvArea)).value?['hiddenTabs.$page'];
  return v is List ? {for (final e in v) if (e is String) e} : const {};
}

/// 出すタブ(元の並びの番号)と、その中で最初に開くタブの位置 (D-930)。全部を消していたら全部出す。
({List<int> visible, int initial}) watchUserPageTabs(WidgetRef ref, String page, List<String> ids) {
  final hidden = watchUserPageHiddenTabs(ref, page);
  var visible = [for (final (i, id) in ids.indexed) if (!hidden.contains(id)) i];
  if (visible.isEmpty) visible = [for (var i = 0; i < ids.length; i++) i];
  final at = visible.indexOf(watchUserPageDefaultTab(ref, page, ids));
  return (visible: visible, initial: at < 0 ? 0 : at);
}

/// タブの並びの右端の「最初に開くタブ」のボタン (D-902)。押すと、タブの名前のドロップダウン(今のものに印)。
/// [canHide] = タブごとに出す / 出さないも選べる FOW にする (D-930、RASQ アカウントのページ)。決定で保存、キャンセルで元のまま。
class UserPageDefaultTabButton extends ConsumerWidget {
  const UserPageDefaultTabButton({super.key, required this.page, required this.ids, required this.labels, this.canHide = false});
  final String page;
  final List<String> ids;
  final List<String> labels;
  final bool canHide;

  Future<void> _openTabsFow(BuildContext anchor, WidgetRef ref, Rect rect) async {
    final l = anchor.l10n;
    final store = ref.read(settingsAreaProvider(userPageTabsKvArea).notifier);
    final hidden = ValueNotifier<Set<String>>({...watchUserPageHiddenTabs(ref, page)});
    final first = ValueNotifier<String>(ids[watchUserPageDefaultTab(ref, page, ids)]);
    final ok = await ref.read(overlayManagerProvider).showFow<bool>(
          id: 'userPage.tabs',
          spec: FowSpec(
            title: l.usersTabsSettings,
            cancelText: l.usersTabsCancel,
            confirmText: l.usersTabsDone,
            confirmMode: FowConfirmMode.confirm,
            anchor: rect,
            columnIndex: fowColumnOf(anchor),
            initialHeightFactor: 0.5,
          ),
          builder: (_, handle) => ListenableBuilder(
            listenable: Listenable.merge([hidden, first]),
            builder: (context, _) => ListView(key: const ValueKey('userPage.tabs.list'), children: [
              for (final (i, id) in ids.indexed)
                RasqListTile(
                  key: ValueKey('userPage.tabs.$id'),
                  title: labels[i],
                  chevron: false,
                  // 最初に開くタブ(出しているタブだけ選べる)。
                  leading: IconButton(
                    key: ValueKey('userPage.tabs.first.$id'),
                    tooltip: l.usersDefaultTab,
                    onPressed: hidden.value.contains(id) ? null : () => first.value = id,
                    icon: Icon(first.value == id ? Icons.star : Icons.star_border, color: first.value == id ? Theme.of(context).colorScheme.primary : null),
                  ),
                  trailing: Switch(
                    key: ValueKey('userPage.tabs.show.$id'),
                    value: !hidden.value.contains(id),
                    onChanged: (on) {
                      final next = {...hidden.value};
                      on ? next.remove(id) : next.add(id);
                      // 全部は消せない(1 つは残す)。
                      if (next.length >= ids.length) return;
                      hidden.value = next;
                      // 最初に開くタブを消したら、残っているうちの先頭へ。
                      if (next.contains(first.value)) first.value = ids.firstWhere((e) => !next.contains(e));
                    },
                  ),
                ),
            ]),
          ),
        );
    if (ok == true) {
      await store.set('hiddenTabs.$page', hidden.value.isEmpty ? null : [for (final id in ids) if (hidden.value.contains(id)) id]);
      await store.set('defaultTab.$page', first.value == ids.first ? null : first.value);
    }
    hidden.dispose();
    first.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = watchUserPageDefaultTab(ref, page, ids);
    return Builder(builder: (anchor) => RasqIconButton(
          key: ValueKey('userPage.defaultTab.$page'),
          icon: Icons.settings_outlined,
          tooltip: canHide ? context.l10n.usersTabsSettings : context.l10n.usersDefaultTab,
          onPressed: () async {
            final box = anchor.findRenderObject()! as RenderBox;
            final rect = box.localToGlobal(Offset.zero) & box.size;
            if (canHide) return _openTabsFow(anchor, ref, rect);
            final messenger = ScaffoldMessenger.maybeOf(context);
            final l = context.l10n;
            final pick = await ref.read(overlayManagerProvider).showDropdown<String>(
              id: 'userPage.defaultTab',
              anchor: rect,
              items: [for (final (i, id) in ids.indexed) RasqDropdownItem(labels[i], id, checked: i == current)],
            );
            if (pick == null) return;
            await ref.read(settingsAreaProvider(userPageTabsKvArea).notifier).set('defaultTab.$page', pick == ids.first ? null : pick);
            messenger?.showSnackBar(SnackBar(content: Text(l.usersDefaultTabSet(labels[ids.indexOf(pick)]))));
          },
        ));
  }
}

/// ユーザーページの投稿のタブのいちばん上の「新しい投稿を読み込む」(D-902)。押したときだけ読む(見えただけでは読まない)。
/// ヘッダーより上まで引っ張っても同じ [onLoad]。
class UserPageReloadTile extends StatelessWidget {
  const UserPageReloadTile({super.key, required this.onLoad});
  final Future<void> Function() onLoad;

  static final _still = ChangeNotifier();

  @override
  Widget build(BuildContext context) => TimelineEdgeTile(
        scroll: _still,
        label: context.l10n.homeLoadNewer,
        busyLabel: context.l10n.homeLoadingNewer,
        onLoad: onLoad,
        autoLoad: false,
      );
}
