import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_store/rasq_store.dart';

import '../../backend/rasq_account_page_api.dart';
import '../profile/account_preview_fow.dart' show showAccountPreview;
import '../profile/rasq_post_tile.dart';
import '../theme/icon_theme/icon_theme_reader.dart' show iconThemeProvider;
import '../theme/tag_themes/atmos.dart';
import '../post/rasq_selection_area.dart';
import '../theme/tag_themes/tag_themes.dart';
import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../shell/third_column.dart';
import '../../text/inline_spans.dart';
import '../../text/post_excerpt.dart';
import '../compose/compose_target.dart';
import '../compose/composer_sheet.dart';
import '../compose/emoji_picker_fow.dart';
import 'reaction_history.dart';
import 'reaction_mode.dart';
import 'timeline_providers.dart';
import '../post/post_menu.dart';
import '../media/media_reveal.dart';
import '../media/audio_bar.dart' show playMediaInline;
import '../post/open_link.dart' show openLinkFromPost;
import '../web/content_menu.dart' show showContentMenu;
import '../post/share_fow.dart';
import '../plugins/slot_plugins.dart';
import '../vc/astell_post_share.dart';
import 'plugin_actions.dart';
import 'poll_media_view.dart';
import '../swing/osp/swing_osp_io.dart' show mayCarrySwingOsp;
import '../swing/osp/swing_osp_player.dart' show SwingOspBadge;
import 'post_poll.dart';
import 'post_action_auto.dart';
import '../vc/astell_actions.dart';
import '../vc/astell_links.dart';
import '../../backend/orgate_client.dart' show centralBaseUrlProvider;
import '../../backend/rasq_collections_api.dart' show rasqCollectionLinkIn;
import '../../backend/server_info_api.dart' show serverHostLinkIn;
import '../collections/rasq_collection_tile.dart';
import '../servers/server_info_tile.dart';
import '../settings/nsfw_check.dart';
import '../settings/safety.dart';
import '../settings/settings_dsl.dart' show settingValue;
import '../../text/nyaize.dart';
import 'action_bar_config.dart';
import 'account_affinity.dart';
import 'action_bundle_fow.dart';
import 'material_icons.dart';
import 'media_limit.dart';
import 'post_duplicates.dart';
import '../../l10n/l10n.dart';
import '../web/embeds.dart' show EmbedCard, embedDeclsProvider, embedLinkIn;
import '../theme/icon_theme/icon_hint_defaults.dart' show iconHintDefaultsProvider, resolveIconHints;
import '../search/search_recent_users.dart' show SearchActionScope;
import '../users/open_mention.dart';

/// Action handler: `args` carries e.g. `{'reaction': '🎉'}` from the picker.
typedef PostActionHandler = Future<void> Function(ActionDescriptor action, {Map<String, Object?> args});

/// その人の SNS のプロフィールの URL (D-469)。この端末にその SNS のアカウントが無く、アプリ内のユーザーページで引けない人を
/// ブラウザで開くのに使う。分からなければ null。
Uri? snsProfileUrlOf(UserSummary u) {
  final handle = u.handle.replaceFirst(RegExp('^@'), '');
  if (u.account.kind == SnsKind.bluesky) return handle.isEmpty && u.id.isEmpty ? null : Uri.https('bsky.app', '/profile/${handle.isEmpty ? u.id : handle}');
  if (u.account.instance.isEmpty || handle.isEmpty) return null;
  return switch (u.account.kind) {
    SnsKind.misskey || SnsKind.mastodon => Uri.https(u.account.instance, '/@$handle'),
    _ => null,
  };
}

/// Host adapter around the L2 composite [RasqPostTile]: reads the Store
/// (既読 / アクション状態 / 絵文字キャッシュ), parses RSL into spans, maps the
/// plugin's `ActionDescriptor`s to [RasqActionBarItem]s and fills the tile's
/// slots. The tile itself is props-only (D-002: L2 はホスト実装、状態は DSL の外).
///
/// This is exactly the work the RRL renderer will do for a WASM plugin's
/// `PostTile` node later (M3): descriptor + Store → props.
class PostRow extends ConsumerStatefulWidget {
  const PostRow({super.key, required this.post, required this.actions, required this.onAction, this.actionsFor, this.onTap, this.dense = false, this.showReplyParent = true, this.bannerIcon, this.bannerText, this.onActAs, this.compactQuote = false, this.showAllMedia = false, this.hideMedia = false, this.menuPin, this.onAuthorTap, this.actionBarAbove, this.selectableBody = false, this.shareEnd, this.belowAvatar, this.liveEmbeds = false, this.inThread = false, this.threadAbove = false, this.threadBelow = false, this.threadBelowDashed = false, this.initiallyExpanded = false, this.repostedBy, this.previewOnly = false, this.hidePoll = false, this.extraBar = PostExtraBarMode.header, this.dm});

  final Post post;
  /// Draft previews display the configured action bar without running post actions.
  final bool previewOnly;

  /// 増設アクションバー (D-906): タイルのヘッダーに出す(既定)/ 出さない(スレッドのページの開いた投稿 = ページのヘッダーに出す)/
  /// バーだけを描く(スレッドのページのヘッダー)。
  final PostExtraBarMode extraBar;

  /// DM の Discord のような表示 (D-910)。null = ふつうの投稿の形。
  final PostDmLayout? dm;
  final List<ActionDescriptor> actions;
  final PostActionHandler onAction;

  /// アカウント選択 (D-110): 重複コピーへ切り替えたとき、そのコピーで
  /// アクションを実行するためのハンドラ工場。null なら [onAction] のまま。
  final PostActionHandler Function(Post shown)? actionsFor;
  final VoidCallback? onTap;

  /// 本文を直接選べる (D-599、§5 Q6): スレッドの詳細の主役・DM。TL では使わない(押す・長押し・スワイプと取り合うので、
  /// メニューの「テキストを選択」から)。本文の上のタップは [onTap] のまま。
  final bool selectableBody;

  /// Embedded size (通知の投稿タイル系など): smaller avatar, no outer padding.
  final bool dense;

  /// リプライ元投稿の省略タイルを上に出す (D-069)。スレッド展開画面の
  /// ように文脈側が既に親を表示している場合は false。
  final bool showReplyParent;

  /// 上付きバナー行 (D-085): TL プラグインのバッジ(RT 行と同スタイル)。
  final IconData? bannerIcon;
  final String? bannerText;

  /// ↓ で別アカウントのコピーを選んだとき (D-155)。指定が無ければタイルの
  /// タップでそのコピー(= そのアカウント)のスレッドを開く。
  final ValueChanged<Post>? onActAs;

  /// インラインフレームモード (D-156): 引用を小表示(サムネイル最大 4 枚のカード)
  /// にする。TL では false(通常の埋め込みタイル)、スレッド展開/通知などでは true。
  final bool compactQuote;

  /// 埋め込み (D-637) を最初から動かす(開いた投稿)。偽 = スクロールが止まったら動かす。
  final bool liveEmbeds;

  /// スレッド展開画面の行か: 埋め込みはここでだけ出す (D-647)。リプライ元の省略タイルは背の高い形で、押すとその場で開く (D-650)。
  final bool inThread;

  /// スレッドの線 (D-649): 上から来る / 下の返信へ伸びる。
  final bool threadAbove;
  final bool threadBelow;

  /// 下へ伸びる線を点線に(返信が畳まれていて、すぐ下に「さらに表示」があるとき)。
  final bool threadBelowDashed;

  /// リノートの行に出す人(null = [post] の `repostedBy`)。スレッドの画面は、リノートを開いても中身の投稿を読み直すので、
  /// 開いたリノートの人をここで渡す(表示だけ。取り消しなどの判定は [post] のまま)。
  final UserSummary? repostedBy;

  /// 既読の長文でも畳まずに出す(省略タイルを押して開いたもの、D-650)。
  final bool initiallyExpanded;

  /// 添付を 4 枚で畳まず全部並べる(スレッド展開のメイン投稿、D-177)。
  final bool showAllMedia;

  /// 添付を出さない (D-202): ビューワーの FOW に投稿をインライン表示するとき(添付はビューワー本体)。
  final bool hideMedia;

  /// 投票を出さない(全画面の FOW が選択肢を上のブロックに出すとき、D-888)。
  final bool hidePoll;

  /// … のメニューの「固定する / 固定を外す」(D-423。アカウントページの自分の投稿だけ)。
  final PostMenuPin? menuPin;

  /// アイコン / 名前のタップ。null = 作者のユーザーページを、**投稿を引いたアカウント**(`post.account`)で開く (D-469)。
  /// この端末にその SNS のアカウントが無い投稿(アカウントページ / RASQ リストの読むだけの投稿)は、ブラウザで開くなどに差し替える。
  final VoidCallback? onAuthorTap;

  /// アクションバーをタイルの**上**に出す (D-569: 全画面の「投稿アクションバー付き FOW」)。渡すと、バー(リアクションのチップ込み、
  /// 無ければ null)をこれで包んで投稿の上に置き、タイルの中には出さない。バーは複製ではなく**この投稿の実物のバー**なので、
  /// ピッカー / バンドルはタイムラインと同じく押したボタンにつながって出る。
  final Widget Function(Widget? bar)? actionBarAbove;

  /// 共有の画像の見本 (D-612): 共有のボタンの代わりに、アクションバーの右端に置くもの(「Share by RASQ」)。
  final Widget? shareEnd;

  /// アイコンの下に置くもの(他のアプリへ共有する画像の QR、D-631)。[RasqPostTile.belowAvatar]。
  final Widget? belowAvatar;

  /// リプライ元の添付サマリー(「N件の添付ファイル」「1件の添付リンク」)。
  static String? attachmentSummaryOf(Post p) {
    if (p.media.isNotEmpty) return appL10n.homePostAttachmentFiles(p.media.length);
    if (p.linkUrl != null) return appL10n.homePostAttachmentLink;
    return null;
  }

  /// Host icon registry: plugin icon names → Material glyphs (until the RASQ
  /// icon font lands).
  static const Map<String, IconData> _icons = {
    'subdirectory_arrow_left': Icons.subdirectory_arrow_left,
    'repeat': Icons.repeat,
    'repeat_on': Icons.repeat_on,
    'add_reaction_outlined': Icons.add_reaction_outlined,
    'add_reaction': Icons.add_reaction,
    'star_border': Icons.star_border,
    'star': Icons.star,
    'favorite_border': Icons.favorite_border,
    'favorite': Icons.favorite,
    'ios_share': Icons.ios_share,
    'bookmark_border': Icons.bookmark_border,
    'bookmark': Icons.bookmark,
  };

  /// 投稿ボタンの小さい表 → Material の全アイコン表 (D-249: 宣言のアイコン名はどのバーでも同じように引く)。
  static IconData iconFor(String? name, IconData fallback) => _icons[name] ?? materialIconByName(name) ?? fallback;

  @override
  ConsumerState<PostRow> createState() => _PostRowState();
}

class _PostRowState extends ConsumerState<PostRow> {
  /// Ephemeral: user expanded a collapsed (既読) post in this session.
  bool _expanded = false;

  /// DM の表示 (D-910): 長押しで、もともとのアクションバーを出した。
  bool _dmBarOpen = false;

  /// 本文と名前の解析の使い回し (D-550): 本文・名前・絵文字の表が同じ間は、作り直しのたびに MFM を解析し直さない。
  ({String body, String name, Map<String, Uri?> emojis, List<RasqSpan> spans, List<RasqSpan> nameSpans})? _parsed;

  /// アカウント選択 (D-110): ↓ で選んだ別アカウントのコピー。表示と
  /// アクションがこのコピーに切り替わる。
  Post? _actAs;

  Post get post => _actAs ?? widget.post;

  /// 本文の @メンション (D-660): `@name` は書いた人のサーバーの人。引くのは投稿を受け取ったアカウント
  /// (↓ で選んでいればそのアカウント)。解析は覚える([_parsed])ので、投稿は押したときに読む。
  void _openBodyMention(String handle, String? host) =>
      openMention(context, ref, handle: handle, host: host ?? post.author.account.instance, account: post.account.key);

  @override
  void didUpdateWidget(PostRow old) {
    super.didUpdateWidget(old);
    // 行が別の投稿に使い回されたら、↓ の切り替えは持ち越さない (D-282)。自動実行も新しい投稿について頼み直す。
    if (old.post.key != widget.post.key) {
      _actAs = null;
      _autoPlugins = null;
    }
  }

  /// 自動実行を頼んだときのプラグイン一覧。同じ一覧・同じ投稿なら二度頼まない(投稿ごとに 1 回は [PostActionAutoRuns] が守る)。
  /// プラグインが後から読み込まれる(起動直後の読み直し / ストアからの追加)と一覧が変わるので、build のたびに見る。
  List<PluginAction>? _autoPlugins;

  /// post.action の temp (契約 v0.14 §2.9、D-305): タイルが作られたら、自動実行できるボタンを投稿ごとに 1 回呼ぶ。
  void _scheduleAutoPluginActions(List<PluginAction> plugins) {
    if (identical(_autoPlugins, plugins)) return;
    _autoPlugins = plugins;
    if (isRasqPost(widget.post) || !hasAutoPostActions(plugins)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final acc = post.account;
      runAutoPostActions(
        ref,
        postKey: post.key,
        settingsKey: acc.key,
        plugins: plugins,
        payload: astellPostPayloadOf(post),
        account: _pluginAccount(acc),
        column: fowColumnOf(context),
        onComposerOpen: _composerOpenFor(acc, fowColumnOf(context)),
      );
    });
  }

  static Map<String, Object?> _pluginAccount(AccountId acc) => {'sns': acc.kind.name, 'instance': acc.instance, 'handle': acc.handle};

  /// プラグインが開くコンポーザーも、↓ で切り替えたアカウントで (D-278)。
  void Function(String text, Uint8List? media, String? mime, String? name) _composerOpenFor(AccountId acc, int column) =>
      (text, media, mime, name) => showComposer(ref, const ComposeNormal(), initialText: text, column: column, postAs: ref.read(sessionsProvider).value?.allSessions.where((s) => s.account.key == acc.key).firstOrNull, initialFiles: media == null ? null : [ComposerInitialFile(bytes: media, name: name ?? 'plugin.png', mimeType: mime)]);

  /// [_actAs] 中はそのコピーでアクションを実行する。
  /// 検索のタイムラインの中 ([SearchActionScope]、D-608) では、アクションしたらこの投稿の人を検索欄の「最近の人」に入れる
  /// (取り消しは入れない)。
  PostActionHandler get _onAction {
    final handler = (_actAs != null && widget.actionsFor != null) ? widget.actionsFor!(post) : widget.onAction;
    final record = SearchActionScope.maybeOf(context);
    if (record == null) return handler;
    final shown = post;
    return (a, {args = const {}}) {
      if (args['forceUndo'] != true) record(shown.author, shown.account.key);
      return handler(a, args: args);
    };
  }

  /// いま自分が付けているリアクション (D-281)。投稿の `myReaction` は取得したときのものなので、この画面で付けた / 外したぶんは
  /// アクションの状態から読む: 外していれば null、付け直していれば、ボタンのアイコンと同じ絵文字のチップ。
  String? get _myReaction {
    final a = widget.actions.where((x) => x.genreTag == 'Reaction').firstOrNull;
    if (a == null) return post.myReaction;
    final st = ref.watch(actionStateOfProvider((postKey: post.key, actionId: a.id)));
    if (!st.done) return null;
    // 付けた後にサーバーから読み直したもの (D-898) があればそれ(付け直しても元のリアクションが残らない)。
    if (st.reactions case final now?) return now.mine;
    for (final r in post.reactions.keys) {
      if (st.iconText != null && r == st.iconText) return r;
      if (st.iconUrl != null && post.reactionEmojis[r] == st.iconUrl) return r;
    }
    return st.iconText == null && st.iconUrl == null ? post.myReaction : null;
  }

  /// タップの実行: プラグインのボタン (D-176) はスロット登録簿へ、それ以外は SNS のアクションへ。
  Future<void> _run(ActionDescriptor a, {Map<String, Object?> args = const {}}) => isPluginActionId(a.id) ? _runPlugin(a) : _onAction(a, args: args);

  Future<void> _runPlugin(ActionDescriptor a) async {
    final pa = ref.read(pluginActionsProvider).where((x) => x.id == a.id).firstOrNull;
    if (pa == null) return;
    final acc = post.account;
    final column = fowColumnOf(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final message = await ref.read(slotPluginsProvider.notifier).postAction(
      pa.plugin,
      actionId: pa.decl.id,
      post: astellPostPayloadOf(post),
      account: _pluginAccount(acc),
      column: column,
      onComposerOpen: _composerOpenFor(acc, column),
    );
    if (message != null && message.isNotEmpty) messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  static const _collapseLines = 3;

  /// タイルのタップ。↓ で別アカウントを選んでいる間は、そのコピーで以降の画面を開く (D-155)。
  VoidCallback? get _tileTap => _actAs != null && widget.onActAs == null ? () => context.pushPost(_actAs!) : widget.onTap;

  @override
  Widget build(BuildContext context) {
    // RASQ の投稿 (D-283。TL のソース「RASQ の投稿」)は、どの画面でも RASQ のタイルで描く(SNS のアクションは効かない)。
    if (isRasqPost(widget.post)) {
      final original = ref.watch(rasqFeedPostsProvider.select((m) => m[widget.post.id]));
      return original == null ? const SizedBox.shrink() : RasqPostTileView(post: original, onChanged: () {}, onOpen: widget.onTap ?? () => context.pushPost(widget.post));
    }
    final tokens = RasqTokens.of(context);
    final emojis = watchPostEmojis(ref, post); // その投稿のアカウントのサーバー + 投稿の絵文字 (D-706)
    final isRead = ref.watch(isReadProvider(post.key));
    final safety = ref.watch(safetySettingsProvider);
    // 隠した重複コピー (D-110): あれば ↓(アカウント選択)を出す。
    // 自分の投稿の分だけを見る (D-550: 表全体を見ると、どれか 1 つの投稿の重複が替わるたびに全部の行が作り直される)。
    final alternates = ref.watch(postAlternatesProvider.select((m) => m[widget.post.key])) ?? const <Post>[];
    // RASQ Atmos (D-584、既定は無効): 本文のハッシュタグに付いた SVG のアイコンと、アクションのアニメーション。
    _atmos = ref.watchAtmos(post);

    // 省略表示: 既読かつ長文の投稿は先頭数行 + 「展開する」(Store 状態 → props).
    final lineCount = '\n'.allMatches(post.body).length + 1;
    // 注意書き(CW)のある投稿は畳まない (D-652): 畳んだ形には注意書きが無く、本文の先頭が出てしまう。本文は CW の中に隠れている。
    final warned = post.contentWarning?.isNotEmpty ?? false;
    final collapsible = !warned && isRead && !_expanded && !widget.initiallyExpanded && (lineCount > _collapseLines || post.body.length > 140);

    final memo = _parsed;
    final parsed = memo != null && memo.body == post.body && memo.name == post.author.displayName && identical(memo.emojis, emojis)
        ? memo
        : _parsed = (
            body: post.body,
            name: post.author.displayName,
            emojis: emojis,
            spans: InlineSpans.parse(post.body, emojis: emojis, onLink: (u) => openLinkFromPost(context, u), onMention: _openBodyMention, onHashtag: (t) => context.pushTrend(t)),
            nameSpans: InlineSpans.name(post.author, emojis: emojis),
          );
    // 猫の話し方 (D-891): Misskey の Cat の人の本文は、文字の部分だけ な → にゃ(設定「タイムラインの表示」で消せる)。
    final catSpeak = post.author.isCat && post.author.account.kind == SnsKind.misskey && settingValue(ref, 'appearance.timeline', 'catSpeak', true) != false;
    final spans = catSpeak ? nyaizeSpans(parsed.spans) : parsed.spans;
    final nameSpans = parsed.nameSpans;

    // 作者のアイコンに埋め込まれたテーマの予約 3 ビット (D-580): アイコンの枠(角丸 / 丸)と添付の並び(横 / 縦・詰める)。
    // 読めないうち / 読めないアイコンは既定の並び(横、D-589)。
    final authorAvatar = post.author.avatarUrl;
    final hints = authorAvatar == null ? null : ref.watch(iconThemeProvider(authorAvatar.toString())).value?.basic.hints;
    // 3 ビットの無い人は、見る側の既定 (D-613、設定「タイムラインの表示」)。
    final resolved = resolveIconHints(hints, ref.watch(iconHintDefaultsProvider));
    final arrangement = resolved.arrangement;
    // 横に送る並びでは、既定では 4 枚までにしない (D-589)。スレッドの展開では縦に全部。
    final limitFour = ref.watch(mediaLimitFourProvider);

    // content slot
    final Widget content;
    // 本文の絵文字 / コード / リンクの長押しのメニュー (D-917)。共有の画像を作るときは出さない。
    Widget menu(Widget child) => widget.shareEnd == null ? RasqContentMenuScope(onLongPress: showContentMenu, child: child) : child;
    if (collapsible) {
      content = menu(RasqCollapsedPost(spans: spans, maxLines: _collapseLines, onExpand: () => setState(() => _expanded = true)));
    } else {
      Widget body = post.body.isNotEmpty ? menu(RasqRichText(spans, style: RasqTypography.body)) : const SizedBox.shrink();
      // 本文を直接選べる (D-599)。選ぶ範囲(SelectionArea)は押すのも取るので、本文の上のタップはその中で受け直す。
      // DM の表示 (D-910) では長押しをアクションバーに使うので、本文の選択は … の「テキストを選択」から。
      if (widget.selectableBody && widget.dm == null && post.body.isNotEmpty) {
        final tap = _tileTap;
        body = RasqSelectionArea(key: const ValueKey('post.body.selectable'), child: tap == null ? body : GestureDetector(onTap: tap, child: body));
      }
      // AsTell のリンクを含む投稿 (D-160): 本文の下にルームのタイル(ブックマーク/通知/見てみる)。
      final astellId = astellRoomIdIn(post.body);
      if (astellId != null) body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [body, AstellPostTile(roomId: astellId)]);
      // RASQ リスト / クリップの共有リンク (D-345): 本文の下にそのタイル。無ければ、サーバーそのものへのリンクにサーバー情報タイル
      // (インスタンスでなければ何も出ない)。タイルは 1 つだけ(AsTell → コレクション → サーバーの順)。
      final collection = astellId == null ? rasqCollectionLinkIn(post.body) : null;
      final serverHost = astellId == null && collection == null ? serverHostLinkIn(post.body, exclude: {?ref.watch(centralBaseUrlProvider)?.host}) : null;
      if (collection != null) body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [body, RasqCollectionPostTile(idOrCode: collection.ref)]);
      if (serverHost != null) body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [body, ServerInfoPostTile(host: serverHost)]);
      // 埋め込み (D-637): スレッド展開画面だけ (D-647。TL では取りに行きもしない)。ほかのタイルが無く、本文の URL が埋め込みの宣言に合えば、本文の下にカード(CW の投稿は CW の中に入る)。
      final embed = widget.inThread && astellId == null && collection == null && serverHost == null && post.quote == null ? embedLinkIn(post.body, ref.watch(embedDeclsProvider)) : null;
      if (embed != null) body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [body, EmbedCard(decl: embed.decl, url: embed.url, liveFromStart: widget.liveEmbeds)]);
      final cw = post.contentWarning;
      content = (cw != null && cw.isNotEmpty) ? RasqContentWarning(cw: cw, initiallyOpen: safety.openCw, child: _CwBody(post: post, body: body, showAllMedia: widget.showAllMedia, arrangement: arrangement, limitFour: limitFour, interactive: widget.shareEnd == null)) : body;
    }
    // When a CW is present, media/poll/quote live *inside* the CW reveal;
    // otherwise they fill the tile's own slots.
    final hasCw = !collapsible && (post.contentWarning?.isNotEmpty ?? false);
    // 閲覧注意メディアの表示設定 (D-044: sns.safety) を適用。
    final (mediaItems, mediaIndex) = safety.applyToPost(post);
    // 開いたメディアは 1 枚ずつ、全画面表示と共有 (D-510)。
    final revealed = watchRevealedMedia(ref, post);

    // アクションバー編集(ホスト構成): リスト束ね・並び替え・非表示を適用して Props 化。
    // プラグインのボタン (D-176): このアカウントのスロット設定で有効なものを、タグの近い既存ボタンのバンドルへ。
    // 投稿が流れてきたアカウントの構成とアクションで出す (D-200): 複数サービスの合流 TL では、
    // 現在のアカウントのバーではなく、その投稿のアカウント(SNS)のボタン群と並びに上書きする。
    final rasqPreview = widget.previewOnly && isRasqPost(post);
    final configKey = rasqPreview ? rasqPostConfigKey : post.account.key;
    final ownSession = rasqPreview ? null : ref.watch(sessionForAccountProvider(post.account.key));
    final foreign = ownSession != null && ownSession.account != ref.watch(currentAccountProvider) && widget.actions.isNotEmpty;
    final snsActions = foreign ? ownSession.actions : widget.actions;
    final plugins = rasqPreview ? ref.watch(pluginActionsForProvider(configKey)) : ref.watch(pluginActionsProvider);
    if (!widget.previewOnly && widget.extraBar != PostExtraBarMode.only) _scheduleAutoPluginActions(plugins);
    final merged = mergePluginActions(
      config: ref.watch(actionBarConfigProvider(configKey)),
      snsActions: snsActions,
      plugins: plugins,
      settings: ref.watch(slotActionSettingsProvider(slotSettingsKeyFor(configKey, post.account.key))),
      prefs: ref.watch(actionButtonPrefsProvider),
    );
    final entries = merged.config.apply(merged.actions);
    // 増設アクションバー (D-906): 並べたボタンだけを、ヘッダーの … の左に詰めて。投稿のアカウントごとの構成(既定は空)。
    final extraEntries = widget.previewOnly || widget.actions.isEmpty || widget.extraBar == PostExtraBarMode.hidden
        ? const <ActionBarEntry>[]
        : () {
            final extraKey = ActionBarConfigStore.extraKey(post.account.key);
            final extraConfig = ref.watch(actionBarConfigProvider(extraKey));
            final m = mergePluginActions(
              config: extraConfig,
              snsActions: snsActions,
              plugins: plugins,
              settings: ref.watch(slotActionSettingsProvider(slotSettingsKeyFor(extraKey, post.account.key))),
              prefs: ref.watch(actionButtonPrefsProvider),
            );
            // 自動のバンドル(プラグインボタンをタグの近いボタンに束ねる)は増設のバーでは作らない: 利用者が並べたものだけ。
            return extraConfig.applyPlacedOnly(m.actions);
          }();
    // リアクションの受け方 (D-321): 投稿の SNS の `Reaction` の宣言(絵文字でリアクションできるか)と、投稿の「いいねのみ」から決める。
    // 合流 TL では、表示中のアカウントではなく投稿のアカウントの宣言を先に見る(Misskey のバーで Bluesky の投稿を見ていても、いいねとして出す)。
    final reactionMode = reactionModeOf(post, [...?ownSession?.actions, ...widget.actions].where((a) => a.genreTag == 'Reaction').firstOrNull);
    if (widget.extraBar == PostExtraBarMode.only) return _withExtraBar(extraEntries, RasqTokens.of(context), reactionMode, null) ?? const SizedBox.shrink();
    // 角丸のチップ(絵文字 + 数)は、絵文字でリアクションできる投稿だけ。いいねだけの投稿は、数をいいねのボタンに出す。
    // チップ: リアクションした後にサーバーから読み直した今の状態 (D-898) があればそれ、無ければ取得したときの投稿のもの。
    final reactionAction = widget.actions.where((x) => x.genreTag == 'Reaction').firstOrNull;
    final nowReactions = reactionAction == null ? null : ref.watch(actionStateOfProvider((postKey: post.key, actionId: reactionAction.id))).reactions;
    final chipReactions = nowReactions?.reactions ?? post.reactions;
    final chipEmojis = nowReactions == null ? post.reactionEmojis : {...post.reactionEmojis, ...nowReactions.emojis};
    final showChips = reactionMode == PostReactionMode.emoji && chipReactions.isNotEmpty;
    final actionItems = [
      for (final e in entries)
        switch (e) {
          SingleActionEntry() => _item(e.action, tokens, reactionMode),
          ActionListEntry() => _listItem(e),
        },
    ];

    final Widget? bar = widget.actions.isEmpty && !showChips && !widget.previewOnly
        ? null
        : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              // 投稿内のリアクション数表示 (D-040): アクションバーの上に
              // 角丸タイル(絵文字+数、自分のはハイライト、タップで同調/解除)。
              if (showChips)
                RasqReactionChips(
                  reactions: chipReactions,
                  emojiUrls: chipEmojis,
                  myReaction: _myReaction,
                  // チップにリアクションしたユーザー(アイコン+名前)を表示
                  // (D-042)。チップを開いたときだけ SNS API を叩く。
                  usersLoader: (r) async {
                    final s = ref.read(sessionForAccountProvider(post.account.key));
                    if (s == null) return const [];
                    try {
                      return [for (final e in (await s.reactions(post.id, type: r, limit: 10)).items) e.user];
                    } catch (_) {
                      return const [];
                    }
                  },
                  onTap: (r) {
                    final a = widget.actions.where((x) => x.genreTag == 'Reaction').firstOrNull;
                    if (a == null) return;
                    if (r == _myReaction) {
                      // 自分の → 確認なしで取り消す (D-281)。
                      _onAction(a, args: const {'forceUndo': true}).catchError((_) {});
                    } else {
                      _onAction(a, args: {'reaction': r}).then((_) => ref.read(reactionHistoryProvider.notifier).record(r)).catchError((_) {});
                    }
                  },
                ),
              if ((widget.actions.isNotEmpty || widget.previewOnly) && (widget.dm == null || _dmBarOpen)) RasqActionBar(items: actionItems, end: widget.shareEnd, trailing: [
                // 添付の「4 枚まで」の切り替え (D-589): 横に送る並びで 5 枚以上のときだけ。長押しでアクションバーの編集へ。
                if (!widget.hideMedia && ref.watch(mediaLimitButtonProvider) && mediaLimitApplies(count: mediaItems.length, arrangement: arrangement, showAll: widget.showAllMedia)) const MediaLimitToggleButton(),
                // 共有の FOW はふつうのフッター付きの FOW (D-521。D-513 ではボタンにつながった形だった)。共有の画像の見本では出さない (D-612)。
                if (widget.shareEnd == null) RasqActionButton.icon(icon: Icons.ios_share, tooltip: context.l10n.homePostShare, onTap: () => showPostShareFow(ref, post, column: fowColumnOf(context))),
              ]),
            ]);
    final displayedBar = widget.previewOnly && bar != null
        ? IgnorePointer(child: ExcludeFocus(child: bar))
        : bar;
    final tile = RasqPostTile(
      author: post.author,
      createdAt: post.createdAt,
      nameSpans: nameSpans,
      avatarRounded: resolved.rounded,
      // DM の表示 (D-910): アイコンの下(続きのメッセージはアイコンの場所)に、リアクションと … だけのバー。
      belowAvatar: widget.dm != null && !widget.previewOnly ? _dmBar(post, tokens, reactionMode, reactionAction) : widget.belowAvatar,
      continued: widget.dm?.continued ?? false,
      // 長押しで、もともとのアクションバーを開く / 閉じる (D-910)。
      onLongPress: widget.dm == null || widget.previewOnly ? null : () => setState(() => _dmBarOpen = !_dmBarOpen),
      repostedBy: widget.repostedBy ?? post.repostedBy,
      // リノートの行 (D-907): 押すとリノートした人のページ、長押しで報告など。
      onRepostedByTap: widget.previewOnly || (widget.repostedBy ?? post.repostedBy) == null ? null : () => context.pushUser((widget.repostedBy ?? post.repostedBy)!, account: post.account.key),
      onRepostedByLongPress: widget.previewOnly || (widget.repostedBy ?? post.repostedBy) == null ? null : (anchor) => showRenoteMenu(context, ref, post, (widget.repostedBy ?? post.repostedBy)!, anchor),
      bannerIcon: widget.bannerIcon,
      bannerText: widget.bannerText,
      promotion: _atmosPromotion(),
      dense: widget.dense,
      threadAbove: widget.threadAbove || (widget.inThread && widget.showReplyParent && post.replyTo != null),
      threadBelow: widget.threadBelow,
      threadBelowDashed: widget.threadBelowDashed,
      content: content,
      // 端末の中の閲覧注意の判定 (D-697): スクロールが止まったら。
      media: !collapsible && !hasCw && !widget.hideMedia && mediaItems.isNotEmpty ? NsfwIdleCheck(post: post, child: RasqMediaGrid(maxHeight: widget.showAllMedia ? null : RasqSizes.inlineMediaMaxHeight, items: mediaItems, revealed: revealed, onReveal: (id) => ref.read(mediaRevealProvider.notifier).reveal(post, id), maxVisible: mediaMaxVisible(count: mediaItems.length, arrangement: arrangement, showAll: widget.showAllMedia, limitFour: limitFour), arrangement: arrangement, overflowAxis: widget.showAllMedia ? Axis.vertical : Axis.horizontal, onTapTile: (i) => context.openViewer(post, mediaIndex[i]), onPlayTile: (i) => playMediaInline(ref, mediaItems[i], post: post, column: fowColumnOf(context)), tileOverlay: post.poll == null && !mayCarrySwingOsp(post) ? null : (i) => _tileOverlay(post, mediaIndex[i], interactive: widget.shareEnd == null))) : null,
      poll: !collapsible && !hasCw && post.poll != null && !widget.hidePoll ? PostPoll(key: ValueKey('poll.${post.key}'), post: post, interactive: widget.shareEnd == null) : null,
      quote: !collapsible && !hasCw && post.quote != null ? (widget.compactQuote ? InlinePostFrame(post: post.quote!) : quoteTile(context, post.quote!, emojis: emojis, safety: safety)) : null,
      actionBar: widget.actionBarAbove != null ? null : displayedBar,
      // ↓ で別アカウントを選んでいる間は、そのコピーで以降の画面を開く (D-155)。
      onTap: widget.previewOnly ? null : _tileTap,
      // 作者の id は投稿を引いたサーバーのもの (D-469): 作者自身のアカウント(`post.author.account`)ではなく、
      // 投稿が流れてきたアカウント(↓ で選んだコピーならそのアカウント)のセッションでページを引く。
      onAuthorTap: widget.previewOnly ? null : (widget.onAuthorTap ?? () => context.pushUser(post.author, account: post.account.key)),
      // アイコンの長押し (D-776): RASQ アカウントとほかの SNS のアカウントのプレビュー。
      onAuthorLongPress: widget.previewOnly ? null : (anchor) => unawaited(showAccountPreview(ref, post.author, anchor: anchor, account: post.account.key, column: fowColumnOf(context))),
      onMore: widget.previewOnly || widget.dm != null ? null : (anchor) => showPostMenu(context, ref, post, anchor, pin: widget.menuPin, tetherIcon: const Icon(Icons.more_horiz, size: 20)),
      // アカウント選択 (D-110/D-111): 複数アカウントに流れてきた同一投稿は
      // 1 枚に畳まれる — ヘッダー右上(… の左)の ↓ でどのアカウントとして
      // 見る/反応するかを選ぶ(アクションバーはずらさない)。
      headerAction: widget.previewOnly ? null : _withExtraBar(extraEntries, tokens, reactionMode, _withAtmosBadge(alternates.isEmpty
          ? null
          : Builder(builder: (ctx) {
              return RasqIconButton(
                icon: Icons.keyboard_arrow_down,
                size: 20,
                tooltip: context.l10n.homePostSelectAccount,
                onPressed: () async {
                  final box = ctx.findRenderObject() as RenderBox;
                  final manager = ref.read(overlayManagerProvider);
                  final picked = await manager.showDropdown<Post>(
                    id: 'post.actAs.${widget.post.key}',
                    anchor: box.localToGlobal(Offset.zero) & box.size,
                    dense: true,
                    items: [
                      RasqDropdownItem('${widget.post.account}', widget.post, checked: post.key == widget.post.key),
                      for (final a in alternates) RasqDropdownItem('${a.account}', a, checked: post.key == a.key),
                    ],
                  );
                  if (picked != null && mounted) {
                    setState(() => _actAs = picked.key == widget.post.key ? null : picked);
                    // スレッド展開画面 (D-155): 選んだアカウントで開き直す。
                    if (_actAs != null) widget.onActAs?.call(_actAs!);
                  }
                },
              );
            }))),
    );
    // リプライ元の省略タイル (D-069): TL に流れてきたリプライは、1 つ前の
    // 投稿をワイヤーフレーム p.5(DM ルームの「1件の添付リンク」)の形で
    // 上に出し、スレッド線で繋ぐ。タップで元投稿のスレッドへ。
    final parent = post.replyTo;
    final above = widget.actionBarAbove;
    if (above != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        above(bar),
        if (parent != null && widget.showReplyParent) _parentRow(parent),
        tile,
      ]);
    }
    if (widget.dm != null) {
      final held = KeyedSubtree(key: ValueKey('dm.message.${post.key}'), child: tile);
      if (parent == null || !widget.showReplyParent) return held;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [_parentRow(parent), held]);
    }
    if (parent == null || !widget.showReplyParent) return tile;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _parentRow(parent),
      tile,
    ]);
  }

  Widget _parentRow(Post parent) => widget.inThread
      ? ThreadParentRow(key: ValueKey('threadParent.${parent.key}'), post: parent, actions: widget.actions)
      : ReplyParentRow(post: parent);

  /// この投稿に付いた Atmos (D-584)。build のたびに読み直す(無効なら null)。
  TagThemeEntry? _atmos;

  /// リノートの行と同じ形の「**#タグ** プロモーション」(Atmos が付いた投稿。タグは本文に書かれた綴り)。
  InlineSpan? _atmosPromotion() {
    final atmos = _atmos;
    if (atmos == null) return null;
    return TextSpan(children: [
      TextSpan(text: '#${postHashtagAsWritten(post, atmos.tag)}', style: const TextStyle(fontWeight: FontWeight.w700)),
      TextSpan(text: ' ${context.l10n.atmosPromotion}'),
    ]);
  }

  /// 名前の行の右に Atmos の SVG アイコン(↓ のボタンがあればその左)。
  /// DM のアクションバー (D-910): リアクション(無ければ出さない)と …(ふつうの投稿と同じドロップダウン)。アイコンの幅に収まるよう縮める。
  /// 横に並べる (D-912)。続きのメッセージ(アイコン無し)ではアイコンの場所に置く。
  Widget _dmBar(Post post, RasqTokens tokens, PostReactionMode reactionMode, ActionDescriptor? reaction) {
    final more = Builder(
      builder: (ctx) => RasqActionButton.icon(
        key: ValueKey('dm.more.${post.key}'),
        icon: Icons.more_horiz,
        tooltip: MaterialLocalizations.of(ctx).moreButtonTooltip,
        onTap: () {
          final box = ctx.findRenderObject() as RenderBox;
          showPostMenu(context, ref, post, box.localToGlobal(Offset.zero) & box.size, tetherIcon: const Icon(Icons.more_horiz, size: 20));
        },
      ),
    );
    final react = reaction == null ? null : RasqActionBar(layout: RasqActionBarLayout.compact, items: [_item(reaction, tokens, reactionMode)]);
    return FittedBox(
      key: ValueKey('dm.bar.${post.key}'),
      fit: BoxFit.scaleDown,
      alignment: Alignment.topCenter,
      // アイコンの幅はふつうの投稿と同じ (D-912)。リアクションと … は横に並べ、幅に収まるよう縮める。
      child: RasqDenseActions(child: Row(mainAxisSize: MainAxisSize.min, children: [?react, more])),
    );
  }

  /// 増設アクションバー (D-906) を、ヘッダーの右上(… の左、↓ / Atmos の印より左)に詰めて置く。
  Widget? _withExtraBar(List<ActionBarEntry> entries, RasqTokens tokens, PostReactionMode reactionMode, Widget? action) {
    if (entries.isEmpty) return action;
    final bar = RasqActionBar(
      key: ValueKey('post.extraBar.${widget.post.key}'),
      layout: RasqActionBarLayout.compact,
      items: [
        for (final e in entries)
          switch (e) {
            SingleActionEntry() => _item(e.action, tokens, reactionMode),
            ActionListEntry() => _listItem(e),
          },
      ],
    );
    return action == null ? bar : Row(mainAxisSize: MainAxisSize.min, children: [bar, action]);
  }

  Widget? _withAtmosBadge(Widget? action) {
    final atmos = _atmos;
    if (atmos == null || atmos.badge == null) return action;
    final badge = AtmosBadge(entry: atmos);
    return action == null ? badge : Row(mainAxisSize: MainAxisSize.min, children: [badge, action]);
  }

  /// アクションのボタンを押したら、そのアクションに付いた Atmos のアニメーションも再生する(実行は待たない・変えない)。
  ValueChanged<Rect> _withAtmosAnimation(ActionDescriptor a, ValueChanged<Rect> run) {
    final trigger = _atmos?.animationFor(a);
    if (trigger == null) return run;
    return (anchor) {
      playAtmosAnimation(context, trigger, anchor);
      run(anchor);
    };
  }

  /// ActionDescriptor + ActionState (Store) → ActionBar props.
  RasqActionBarItem _item(ActionDescriptor a, RasqTokens tokens, PostReactionMode reactionMode) {
    final st = ref.watch(actionStateOfProvider((postKey: post.key, actionId: a.id)));
    final isReaction = a.genreTag == 'Reaction';
    final isRepost = a.genreTag == 'Repost';
    // いいねだけの投稿の SNS のリアクションボタン (D-321): 絵文字のアイコン / 予測 / ピッカーを使わない。数はここに出す。
    final likeButton = isReaction && reactionMode != PostReactionMode.emoji && !isPluginActionId(a.id);
    // 「いいねのみ」の Misskey のノートは、ボタンも ❤ に(RASQ の投稿の「いいねのみ」と同じ)。
    final likeOnly = likeButton && reactionMode == PostReactionMode.likeOnly;
    final icon = likeOnly ? Icons.favorite_border : PostRow.iconFor(a.icon, Icons.circle_outlined);
    final doneIcon = likeOnly ? Icons.favorite : (a.doneIcon == null ? null : PostRow.iconFor(a.doneIcon, icon));
    // 予測絵文字の表示 (D-041): リアクションしていない**全ての投稿**で、
    // 表示されたタイミングにパッシブ計算(純ローカル、ネットワーク/ML なし)。
    // Unicode はテキスト、カスタムは投稿の reactionEmojis から画像で表示。
    // 絵文字でリアクションできない投稿 (D-321) は、付けた絵文字(❤ / ⭐)にも予測にも差し替えない。
    String? iconText = likeButton ? null : st.iconText;
    Uri? iconUrl = likeButton ? null : st.iconUrl;
    var predictedIcon = false;
    if (iconText == null && iconUrl == null && isReaction && !st.done && reactionMode == PostReactionMode.emoji) {
      final predicted = ref.watch(reactionHistoryProvider).value == null ? null : ref.read(reactionHistoryProvider.notifier).predictFor(post);
      if (predicted != null) {
        final remote = remoteReactionName(predicted);
        if (remote != null) {
          // 他サーバーの絵文字 (D-278): 同じ名前の絵文字が自サーバーにあれば、それを予測として出す(押すとそれが付く)。
          // 無ければ何も出さない(押すとピッカーが開く)。
          // 引くのは、**投稿が流れてきたアカウント**のサーバー (D-284。総合 TL では、表示中のアカウントとは限らない)。
          iconUrl = ref.watch(accountEmojiUrlProvider((account: post.account.key, name: remote))).value;
        } else if (predicted.startsWith(':')) {
          iconUrl = post.reactionEmojis[predicted];
        } else {
          iconText = predicted;
        }
        predictedIcon = iconText != null || iconUrl != null;
      }
    }
    // 首の中に描くボタンの見た目(ボタンにつながったパネル、D-512 / D-517)。
    final glyph = iconText != null ? Text(iconText, style: const TextStyle(fontSize: 17)) : iconUrl != null ? rasqIconImage(iconUrl, size: 20, fallback: icon) : Icon(icon, size: 20);
    return RasqActionBarItem(
      id: a.id,
      label: likeOnly ? appL10n.homePostLike : a.label,
      icon: icon,
      // リノートのボタンは、済みでも無効にしない (D-274): 完了アイコンの宣言が無いと部品が無効化するので、同じアイコンを渡す
      // (何度でもリノート / 引用でき、取り消しはリノートの帯の … やドロップダウンから)。
      doneIcon: doneIcon ?? (isRepost ? icon : null),
      done: st.done,
      // いいねの数 (D-321): チップを出さないぶん、ボタンに。アクション id の数が無ければ、プラグインの規約の `reaction` 欄
      // (Mastodon / mixi2 はお気に入り数をここに載せる)→ リアクションの合計。
      count: st.count ?? post.counts[a.id] ?? (likeButton ? post.counts['reaction'] ?? (post.reactions.isEmpty ? null : post.reactionTotal) : null),
      showCount: likeButton || a.countSource != CountSource.none,
      enabled: st.enabled,
      // ブックマーク済みは黄色系 (D-905)。ブックマークの絵のアクション(Misskey の favorite / Mastodon の bookmark)。
      doneColor: isReaction ? tokens.live : (icon == Icons.bookmark_border || icon == Icons.bookmark || a.id == 'bookmark' ? RasqColors.bookmark : null),
      iconUrl: iconUrl,
      iconText: iconText,
      // 予測はグレースケール+70%減光で「未実行」を区別 (D-042)。
      mutedIcon: predictedIcon,
      // Repost はデフォルトの**アクションバンドル**(D-039): タップで
      // リノート / 引用ノートのドロップダウン(ユーザー編集のリスト化とは
      // 別で、(+) の編集導線には出ない組み込みバンドル)。
      onAnchorTap: _withAtmosAnimation(a, isRepost ? (anchor) => _repostBundle(a, st, anchor) : (anchor) => _performReactionAware(a, st, anchor, reactionMode, glyph: glyph)),
      // リアクション: 長押しで絵文字ピッカー FOW → 選んだ絵文字で実行。
      // ピッカーは**実物のリアクションボタンにアンカー**する (D-065:
      // 基本下付き・余白不足で上付き。D-055 の複製バーは置かない)。
      // 絵文字でリアクションできない投稿 (D-321: Mastodon / Bluesky / mixi2、Misskey の「いいねのみ」)では、長押ししてもピッカーを開かない。
      // 長押し (D-512): リアクションはボタンにつながった**すぐ選べる絵文字**(指を滑らせて離すと付く。ピッカー全体は「その他」から)、
      // リノートはバンドル(リノート / 引用 / 別のアカウントで)を同じ選び方で。
      onAnchorLongPress: isRepost
          ? (anchor) => _repostBundle(a, st, anchor, holding: true)
          : isReaction && reactionMode == PostReactionMode.emoji
              ? (anchor) => _openReactionPicker(a, anchor, glyph: glyph, compact: true)
              : raiRedirectLongPress(context, ref, a.id),
    );
  }

  /// 短押し。リアクションは**予測絵文字**を添えて実行する (D-039:
  /// 事前学習なしのヒューリスティック — 自分の履歴 × 投稿に付いている
  /// リアクション。reaction-predictor モデル配線後は ml.infer に置換)。
  ///
  /// **付けられる予測が無いときは、ピッカーを開く** (D-278): だれもリアクションしていなくて履歴も無い / 予測が他サーバーの絵文字で、
  /// 同じ名前のものが自サーバーに無い。以前は絵文字を添えずに送っていて、SNS 側の既定(👍)が付いていた。
  /// [_actAs] で別のアカウントに切り替えているときは、そのアカウントで付ける(以前は元のアカウントで付けていた)。
  ///
  /// 絵文字でリアクションできない投稿 (D-321) では予測もピッカーも使わない: いいねだけの SNS はボタンの入り切り、
  /// Misskey の「いいねのみ」のノートは ❤ を付ける。
  Future<void> _performReactionAware(ActionDescriptor a, ActionState st, Rect anchor, PostReactionMode mode, {Widget? glyph}) async {
    // リアクション済みなら、確認なしで取り消す (D-281)。
    if (a.genreTag == 'Reaction' && st.done) return _onAction(a, args: const {'forceUndo': true}).catchError((_) {});
    if (a.genreTag == 'Reaction' && mode == PostReactionMode.likeOnly && !isPluginActionId(a.id)) return _onAction(a, args: const {'reaction': likeOnlyReaction}).catchError((_) {});
    if (a.genreTag != 'Reaction' || !a.iconPerPost || mode != PostReactionMode.emoji) return _run(a).catchError((_) {});
    // 待つ前に、実行先を掴む(待っている間に行が別の投稿に使い回されても、押した投稿に付ける。D-282)。
    final shown = post;
    final handler = _onAction;
    final predicted = ref.read(reactionHistoryProvider.notifier).predictFor(shown);
    final reaction = predicted == null ? null : await _sendable(predicted);
    if (!mounted) return;
    if (reaction == null) return post.key == shown.key ? _openReactionPicker(a, anchor, glyph: glyph) : null;
    await handler(a, args: {'reaction': reaction}).then((_) => ref.read(reactionHistoryProvider.notifier).record(reaction)).catchError((_) {});
  }

  /// 予測を、このアカウントのサーバーで付けられる形に。付けられなければ null。
  Future<String?> _sendable(String predicted) async {
    final remote = remoteReactionName(predicted);
    if (remote == null) return predicted;
    final session = ref.read(sessionForAccountProvider(post.account.key)) ?? ref.read(currentSnsSessionProvider);
    try {
      return await session?.emojiUrl(remote) == null ? null : ':$remote:';
    } catch (_) {
      return null;
    }
  }

  /// リアクションの絵文字ピッカー。**実物のリアクションボタンにアンカー**する (D-065: 基本下付き・余白不足で上付き)。
  /// [glyph] があれば**ボタンにつながった形**(首の中にボタンの見た目、D-517)。
  ///
  /// **開いた時点の投稿と実行先を掴んでおく** (D-282): ピッカーを開いている間に TL へ投稿が足されると、この行の State が別の投稿に
  /// 使い回されることがあり、選んだ瞬間の `post` / `_onAction` を読むと、隣の投稿にリアクションしてしまっていた。
  void _openReactionPicker(ActionDescriptor a, Rect anchor, {Widget? glyph, bool compact = false}) {
    final target = post;
    final handler = _onAction;
    // 行が作り直されて(TL の取り直しなど)この State が捨てられたあとに選ばれても動くよう、ref もここで読んでおく。
    final history = ref.read(reactionHistoryProvider.notifier);
    openEmojiPicker(ref, compact: compact, closeOnPick: true, title: context.l10n.homePostReaction, column: fowColumnOf(context), anchor: anchor, anchorChild: glyph, accountKey: target.account.key,
        predictionContext: '${target.contentWarning ?? ''} ${target.body} ${target.quote?.body ?? ''}',
        existingReactions: target.reactions, onPick: (e) {
      handler(a, args: {'reaction': e}).then((_) => history.record(e)).catchError((_) {});
    });
  }

  ActionDescriptor? get _repostAction => widget.actions.where((a) => a.genreTag == 'Repost').firstOrNull;

  /// この投稿が**自分のリノート**として流れてきているか (D-276)。ここでだけ、リノートのバンドルが「リノートを取り消す」になる。
  bool get _canUndoRepost {
    final by = post.repostedBy;
    if (by == null || _repostAction == null) return false;
    final sessions = ref.read(sessionsProvider).value?.allSessions ?? const <AccountSession>[];
    // 名前の形(大文字小文字・@host)の違いは見ない (D-421)。
    // Bluesky は DID でも (D-423。ハンドルを変えたあとでも自分)。
    return sessions.any((s) => sameAccountIdentity(s.account, by.account)) || isOwnBlueskyId(sessions, by.id);
  }

  /// リノート / 引用に使うコピー (D-280)。いまのコピーのままなら null(↓ で選んでいる / 見えているのが 1 アカウントだけ /
  /// 自分のリノートの取り消し / 予測がいまのアカウント)。
  Post? _predictedCopy() {
    if (_actAs != null || widget.actionsFor == null || _canUndoRepost) return null;
    final copies = [widget.post, ...ref.read(postAlternatesProvider)[widget.post.key] ?? const <Post>[]];
    if (copies.length < 2) return null;
    final key = pickActingAccount(ref, widget.post, [for (final c in copies) c.account.key]);
    final copy = copies.where((c) => c.account.key == key).firstOrNull;
    return copy == null || copy.key == widget.post.key ? null : copy;
  }

  /// リノート/引用ノートの組み込みバンドル (D-039)。
  Future<void> _repostBundle(ActionDescriptor a, ActionState st, Rect anchor, {bool holding = false}) async {
    // ドロップダウンはやめて、バンドル FOW に統一 (D-277)。
    // ボタンは入り切りにしない (D-274 → D-276): ふつうの投稿では、いつ押しても「リノート」(何度でも)。
    // 自分のリノートとして流れてきたタイルでだけ、1 つ目が「リノートを取り消す」になる。
    // どのアカウントでリノートするか (D-280): 同じ投稿が複数のアカウントに見えていて、↓ で選んでいなければ、予測したアカウントで。
    // だまって切り替えない: 別のアカウントになるときは、行の名前に「(@… で)」と出す。
    final target = _predictedCopy();
    final handler = target == null ? _onAction : widget.actionsFor!(target);
    final via = target == null ? '' : context.l10n.homePostRepostVia(target.account.handle, target.account.instance);
    // 名前はリテラルのまま持つ(RAi の操作リファレンスが、この文字列でボタンを探す)。
    const renoteLabel = 'リノート'; // l10n-ignore(RAi の操作リファレンスが探す名前)
    const quoteLabel = '引用ノート'; // l10n-ignore(RAi の操作リファレンスが探す名前)
    final picked = await showBundleMenuFow<String>(
      ref.read(overlayManagerProvider),
      id: 'actionbar.repost.${post.key}',
      title: a.label,
      anchor: anchor,
      column: fowColumnOf(context),
      holding: holding,
      anchorChild: RasqSkinIcon(PostRow.iconFor(a.icon, Icons.repeat), size: 20, color: st.done ? RasqTokens.of(context).live : null),
      items: [
        if (_canUndoRepost) BundleMenuItem(value: 'undo', label: context.l10n.homePostUndoRepost, icon: Icons.repeat, destructive: true) else BundleMenuItem(value: 'renote', label: '$renoteLabel$via', icon: Icons.repeat),
        BundleMenuItem(value: 'quote', label: '$quoteLabel$via', icon: Icons.format_quote),
      ],
    );
    if (!mounted) return;
    switch (picked) {
      case 'renote':
        await handler(a, args: const {'forceUndo': false}).catchError((_) {});
      case 'undo':
        await _onAction(a, args: const {'forceUndo': true}).catchError((_) {});
      case 'quote':
        if (!mounted) return;
        await showComposer(ref, ComposeQuote(target ?? post), column: fowColumnOf(context));
    }
  }

  /// アクションリスト(束ね)ボタン: タップでアイコンから出るバンドル FOW (D-210)。
  RasqActionBarItem _listItem(ActionListEntry entry) => RasqActionBarItem(
        id: 'list:${entry.list.id}',
        label: entry.list.name,
        icon: bundleIconOf(entry.list, entry.members),
        iconUrl: bundleIconUrlOf(entry.list),
        showCount: false,
        onAnchorTap: (anchor) => showActionBundleMenuFow(ref, anchor: anchor, entry: entry, column: fowColumnOf(context), onPick: (a) => _run(a).catchError((_) {})),
        // 長押しで、指を滑らせて離して選ぶ (D-512)。
        onAnchorLongPress: (anchor) => showActionBundleMenuFow(ref, anchor: anchor, entry: entry, column: fowColumnOf(context), holding: true, onPick: (a) => _run(a).catchError((_) {})),
      );


  /// 引用: 投稿カード(埋め込みサイズ)を再利用.
  /// メディアのタイルに重ねるもの: 投票の選択肢の投票ボタン (D-888) と、1 枚目の「▶ Swing OSP」(D-894)。
  static Widget? _tileOverlay(Post post, int mediaIndex, {required bool interactive}) {
    final vote = post.poll == null ? null : PollMediaVoteBadge(post: post, mediaIndex: mediaIndex, interactive: interactive);
    final osp = mediaIndex == 0 && interactive && mayCarrySwingOsp(post) ? SwingOspBadge(post: post) : null;
    if (vote == null || osp == null) return vote ?? osp;
    return Stack(fit: StackFit.expand, children: [vote, osp]);
  }

  static Widget quoteTile(BuildContext context, Post q, {Map<String, Uri?> emojis = const {}, SafetySettings safety = const SafetySettings()}) {
    final (mediaItems, _) = safety.applyToPost(q);
    final excerpt = q.excerpt(context.l10n);
    return RasqPostTile(
      variant: RasqPostTileVariant.embedded,
      author: q.author,
      createdAt: q.createdAt,
      nameSpans: InlineSpans.name(q.author, emojis: emojis),
      content: excerpt.isNotEmpty ? RasqRichText(InlineSpans.parse(excerpt, emojis: emojis), style: RasqTypography.bodySmall, maxLines: 6, overflow: TextOverflow.ellipsis) : const SizedBox.shrink(),
      media: mediaItems.isNotEmpty ? RasqMediaGrid(maxHeight: RasqSizes.inlineMediaMaxHeight, items: mediaItems) : null,
      onTap: () => context.pushPost(q),
    );
  }
}

/// インラインフレームの小表示 (D-156): 別の面に埋め込む投稿のコンパクトなカード
/// (小アバター + 名前 + 本文 3 行 + 左にサムネイル最大 4 枚)。タップでスレッドへ。
/// 使う面: スレッド展開の引用 / リアクション表示の対象投稿 / 通知の投稿の引用 /
/// アクションからのジャンル選択。TL の引用表示だけは通常の埋め込みタイル。
class InlinePostFrame extends ConsumerWidget {
  const InlinePostFrame({super.key, required this.post, this.onTap, this.maxLines = 3, this.badge});
  final Post post;
  final VoidCallback? onTap;
  final int maxLines;
  final Widget? badge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final emojis = watchPostEmojis(ref, post); // その投稿のアカウントのサーバー + 投稿の絵文字 (D-706)
    final safety = ref.watch(safetySettingsProvider);
    // タイルと同じ答え (D-648): 閲覧注意と CW の添付は、小表示でもぼかす。
    final (mediaItems, _) = safety.applyToPost(post);
    final cw = post.contentWarning;
    final body = (cw != null && cw.isNotEmpty) ? context.l10n.homePostCw(cw) : post.body;
    final shown = [for (final m in mediaItems) if (_hasPicture(m)) m];
    final thumbs = <Uri>[for (final m in shown) m.thumbnailUrl ?? m.url];
    return RasqInlinePostCard(
      author: post.author,
      nameSpans: InlineSpans.name(post.author, emojis: emojis),
      content: body.isNotEmpty
          ? RasqRichText(InlineSpans.parse(body, emojis: emojis), style: RasqTypography.bodySmall, maxLines: maxLines, overflow: TextOverflow.ellipsis)
          : Text(mediaItems.isNotEmpty ? context.l10n.homePostAttachments(mediaItems.length) : '', style: RasqTypography.caption),
      thumbnails: thumbs,
      hiddenThumbnails: {for (final (i, m) in shown.indexed) if (m.sensitive) i},
      mediaCount: mediaItems.length,
      badge: badge,
      onTap: onTap ?? () => context.pushPost(post),
    );
  }
}

/// リプライ元投稿の省略タイル(ホスト接着、D-069): RSL の 1 行抜粋・
/// 添付サマリー・タップ遷移を [RasqReplyParentTile] の Props に写す。
/// TL のリプライ(PostRow が上に積む)で使う。スレッド展開画面は [ThreadParentRow] (D-650)。
class ReplyParentRow extends ConsumerWidget {
  const ReplyParentRow({super.key, required this.post, this.onTap});

  /// リプライ元(親)の投稿。
  final Post post;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final emojis = watchPostEmojis(ref, post); // その投稿のアカウントのサーバー + 投稿の絵文字 (D-706)
    final cw = post.contentWarning;
    final spans = InlineSpans.parse(cw != null && cw.isNotEmpty ? context.l10n.homePostCw(cw) : post.body, emojis: emojis);
    return RasqReplyParentTile(
      author: post.author,
      attachmentSummary: PostRow.attachmentSummaryOf(post),
      content: RasqRichText(spans, style: RasqTypography.caption.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: onTap ?? () => context.pushPost(post),
    );
  }
}

bool _hasPicture(MediaItem m) => m.type == MediaType.image || m.type == MediaType.video || m.type == MediaType.gif;

/// スレッド展開画面の 1 つ前の投稿 (D-650): 背の高い省略タイル(正方形の見本つき)。押すとその場でふつうの投稿の形に変わる
/// (その投稿のスレッドへは、開いたあとのタイルを押して移る。返信ボタンも同じくその投稿のスレッドへ = 返信欄の宛先がその投稿になる)。
class ThreadParentRow extends ConsumerStatefulWidget {
  const ThreadParentRow({super.key, required this.post, required this.actions, this.lineAbove = false});

  final Post post;
  final List<ActionDescriptor> actions;
  final bool lineAbove;

  @override
  ConsumerState<ThreadParentRow> createState() => _ThreadParentRowState();
}

class _ThreadParentRowState extends ConsumerState<ThreadParentRow> with AutomaticKeepAliveClientMixin {
  var _open = false;

  // 開いたものは、画面の外へ送っても畳まない。
  @override
  bool get wantKeepAlive => _open;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final post = widget.post;
    if (_open) {
      return PostRow(
        key: ValueKey('threadParent.open.${post.key}'),
        post: post,
        actions: widget.actions,
        onAction: (a, {args = const {}}) {
          if (a.genreTag != 'Reply') return ref.read(timelineProvider(TimelineKind.home).notifier).perform(post, a, args: args);
          context.pushPost(post);
          return Future<void>.value();
        },
        onTap: () => context.pushPost(post),
        showReplyParent: false,
        inThread: true,
        initiallyExpanded: true,
        threadAbove: widget.lineAbove,
        threadBelow: true,
      );
    }
    final emojis = watchPostEmojis(ref, post); // その投稿のアカウントのサーバー + 投稿の絵文字 (D-706)
    final (media, _) = ref.watch(safetySettingsProvider).applyToPost(post);
    final picture = media.where(_hasPicture).firstOrNull;
    final cw = post.contentWarning;
    final spans = InlineSpans.parse(cw != null && cw.isNotEmpty ? context.l10n.homePostCw(cw) : post.body, emojis: emojis);
    return RasqReplyParentTile(
      tall: true,
      lineAbove: widget.lineAbove,
      author: post.author,
      attachmentSummary: PostRow.attachmentSummaryOf(post),
      preview: picture == null ? null : picture.thumbnailUrl ?? picture.url,
      previewHidden: picture?.sensitive ?? false,
      content: RasqRichText(spans, style: RasqTypography.caption.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant), maxLines: 2, overflow: TextOverflow.ellipsis),
      onTap: () {
        setState(() => _open = true);
        updateKeepAlive();
      },
    );
  }
}

/// Body shown under an opened CW: text + media + poll + quote together.
class _CwBody extends ConsumerWidget {
  const _CwBody({required this.post, required this.body, this.showAllMedia = false, this.arrangement = RasqMediaArrangement.auto, this.limitFour = false, this.interactive = true});
  final Post post;
  final Widget body;
  final bool showAllMedia;
  final RasqMediaArrangement arrangement;
  final bool limitFour;
  final bool interactive;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final emojis = watchPostEmojis(ref, post); // その投稿のアカウントのサーバー + 投稿の絵文字 (D-706)
    final safety = ref.watch(safetySettingsProvider);
    final (mediaItems, mediaIndex) = safety.applyToPost(post);
    final revealed = watchRevealedMedia(ref, post);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      body,
      if (mediaItems.isNotEmpty) ...[const SizedBox(height: RasqSpacing.sm), NsfwIdleCheck(post: post, child: RasqMediaGrid(maxHeight: showAllMedia ? null : RasqSizes.inlineMediaMaxHeight, items: mediaItems, revealed: revealed, onReveal: (id) => ref.read(mediaRevealProvider.notifier).reveal(post, id), maxVisible: mediaMaxVisible(count: mediaItems.length, arrangement: arrangement, showAll: showAllMedia, limitFour: limitFour), arrangement: arrangement, overflowAxis: showAllMedia ? Axis.vertical : Axis.horizontal, onTapTile: (i) => context.openViewer(post, mediaIndex[i]), tileOverlay: post.poll == null && !mayCarrySwingOsp(post) ? null : (i) => _PostRowState._tileOverlay(post, mediaIndex[i], interactive: interactive)))],
      if (post.poll != null) ...[const SizedBox(height: RasqSpacing.sm), PostPoll(key: ValueKey('poll.${post.key}'), post: post, interactive: interactive)],
      if (post.quote != null) ...[const SizedBox(height: RasqSpacing.sm), _PostRowState.quoteTile(context, post.quote!, emojis: emojis, safety: safety)],
    ]);
  }
}

/// バンドルのアイコン (D-210): `member:<id>` はそのメンバーのアイコン、`material:<name>` は Material Icon、
/// 無指定 / 不明は apps。
IconData bundleIconOf(ActionListDef list, List<ActionDescriptor> members) {
  final spec = list.icon;
  if (spec == null) return Icons.apps;
  if (spec.startsWith('member:')) {
    final id = spec.substring('member:'.length);
    final m = members.where((a) => a.id == id).firstOrNull;
    return m == null ? Icons.apps : PostRow.iconFor(m.icon, Icons.apps);
  }
  if (spec.startsWith('material:')) {
    final name = spec.substring('material:'.length);
    return materialIconByName(name) ?? PostRow.iconFor(name, Icons.apps);
  }
  return Icons.apps;
}

/// バンドルのアイコンの描画 (D-212): 写真(`file:`)は画像、それ以外はアイコン。
Widget bundleIconWidget(ActionListDef list, List<ActionDescriptor> members, {required double size, Color? color}) {
  final url = bundleIconUrlOf(list);
  if (url != null) return rasqIconImage(url, size: size, fallback: bundleIconOf(list, members));
  return Icon(bundleIconOf(list, members), size: size, color: color);
}

/// `file:<path>`(写真)のときの画像。
Uri? bundleIconUrlOf(ActionListDef list) {
  final spec = list.icon;
  if (spec == null || !spec.startsWith('file:')) return null;
  return Uri.file(spec.substring('file:'.length));
}

/// 増設アクションバーの出し方 (D-906)。
enum PostExtraBarMode {
  /// 投稿のタイルのヘッダー(… の左)。
  header,

  /// 出さない(スレッドのページの開いた投稿。バーはページのヘッダーに)。
  hidden,

  /// バーだけ(スレッドのページのヘッダーの … の左)。
  only,
}

/// DM の Discord のような表示の 1 通 (D-910)。
@immutable
class PostDmLayout {
  const PostDmLayout({this.continued = false});

  /// 同じ人の 1 分以内の続き(アイコンと名前を省く)。
  final bool continued;
}
