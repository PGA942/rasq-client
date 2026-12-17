import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_models/rasq_models.dart';

import '../features/post/post_detail_screen.dart';
import '../features/post/reactions_screen.dart';
import '../features/profile/rasq_account_page_screen.dart';
import '../features/profile/rasq_follows_screen.dart';
import '../features/profile/rasq_post_screen.dart';
import '../features/profile/rasq_reactions_screen.dart';
import '../features/relational/relational_engine.dart';
import '../features/relational/relational_event_screen.dart';
import '../features/trend/trend_screen.dart';
import '../features/users/follows_screen.dart';
import '../features/users/user_page_screen.dart';
import '../shell/nav.dart' show usesTabletShell;
import '../shell/third_column.dart';
import '../backend/rasq_account_page_api.dart';
import 'router.dart';
import '../features/media/viewer_sequence.dart';
import '../features/plugins/media_plugin_panel.dart';
import '../features/media/plusedit/plusedit_screen.dart' show PlusEditArgs;
import '../features/plugins/pro_media_editor_screen.dart';
import '../features/web/web_column.dart';
import 'dart:typed_data';
import '../l10n/l10n.dart';

/// Navigation helpers shared by rows/screens.
/// 最後に開いたトレンド TL(検索のタブの長押しの「最後に開いたトレンドへ」、2026-11-23)。アプリを閉じるまで覚える。
final lastOpenedTrend = ValueNotifier<({String tag, String? account})?>(null);

extension RasqNavigation on BuildContext {
  /// 現在地がタブ(StatefulShellRoute)配下か。
  ///
  /// **タブ外**(リスト/クリップ/設定などアプリ直下のページ)からタブ配下の
  /// ルートを push すると、base 側と push 側で StatefulShellRoute のページ
  /// (キー = `ValueKey(route.hashCode)`)が二重マッチして
  /// `!keyReservation.contains(key)` アサーションで落ちる(実機で再現)。
  /// タブ外からはアプリ直下の複製ルート(`/post` `/user` `/trend`)へ push する。
  bool get _inTab {
    final loc = GoRouterState.of(this).matchedLocation;
    // オーバーレイ(FOW)の context はタブの状態を返すが、見えているのがアプリ直下の画面(全画面ビューワーなど)なら
    // タブ外扱いにする (D-204: ビューワーの FOW から投稿へ遷移すると二重マッチで落ちていた)。
    final visible = visibleLocationOf(GoRouter.of(this).routerDelegate.currentConfiguration);
    return _isTabLocation(loc) && _isTabLocation(visible);
  }

  /// Opens the thread screen for [post] (nested in the current tab so the
  /// global nav stays visible; タブ外ではアプリ直下ルートへ).
  void pushPost(Post post) {
    // RASQ の投稿 (D-276) は、RASQ のスレッド画面へ。
    if (isRasqPost(post)) {
      pushRasqPost(post.id);
      return;
    }
    // 全画面のメディアなどの上から (D-705): 幅の広い画面では閉じてタブへ戻り、第3カラムに開く。
    if (!_inTab && openOverFullScreen(this, (c, base) => openPostInThirdColumn(c, post, base: base))) return;
    final base = _inTab ? _tabBase : '';
    final loc = '$base/post/${Uri.encodeComponent(post.id)}';
    // ペインモデル (D-057): タブレット幅では第3カラム(current)に開く。
    if (_inTab && openPageInPanes(this, id: 'post:${post.key}', title: appL10n.appNavPostTitle, location: loc, extra: post, builder: (_) => PostDetailScreen(postId: post.id, initial: post))) return;
    push(loc, extra: post);
  }

  void pushReactions(Post post) {
    // RASQ の投稿 (D-294) は、RASQ の「リアクションを表示」へ。
    if (isRasqPost(post)) {
      pushRasqPostReactions(post.id);
      return;
    }
    // 第3カラム内 (D-061): matchedLocation は第2カラムのルートを指すため、
    // entry 自身の location を基準にする(そのままだとリンクが切れる)。
    final pane = PaneScope.maybeOf(this)?.entry;
    final base = pane?.location ?? GoRouterState.of(this).matchedLocation;
    final loc = '$base/reactions';
    if ((pane != null || _inTab) && openPageInPanes(this, id: 'reactions:${post.key}', title: appL10n.appNavReactionsTitle, location: loc, extra: post, builder: (_) => ReactionsScreen(postId: post.id, initial: post))) return;
    push(loc, extra: post);
  }

  String get _tabBase {
    final loc = GoRouterState.of(this).matchedLocation;
    return loc.startsWith(Routes.dm)
        ? Routes.dm
        : loc.startsWith(Routes.search)
            ? Routes.search
            : loc.startsWith(Routes.notifications)
                ? Routes.notifications
                : loc.startsWith(Routes.vc)
                    ? Routes.vc
                    : Routes.home;
  }

  void pushClip(ClipInfo clip) => push('/clips/detail', extra: clip);
  /// ユーザーページ。[account] (D-469) = その人を**引いたアカウント**(`AccountId.key`。投稿なら `post.account`、一覧なら
  /// 一覧を引いたアカウント)。Misskey / Mastodon の人の id はそのサーバーの中でだけ通じるので、ページもそのアカウントの
  /// セッションで引く。null = 従来どおり(その人自身のアカウントがログイン中ならそれ、無ければ現在のアカウント)。
  void pushUser(UserSummary user, {String? account}) {
    if (!_inTab && openOverFullScreen(this, (c, base) => openUserInThirdColumn(c, user, account: account, base: base))) return;
    final loc = '${_inTab ? _tabBase : ''}/user/${Uri.encodeComponent(user.id)}${_accountQuery(account)}';
    if (_inTab && openPageInPanes(this, id: 'user:${user.key}${account == null ? '' : '@$account'}', title: user.displayName, location: loc, extra: user, builder: (_) => UserPageScreen(userId: user.id, initial: user, account: account))) return;
    push(loc, extra: user);
  }
  /// RASQ アカウントページ (D-425): ユーザーページと同じく、幅の広い画面(≥840dp)では**第3カラム**に開く
  /// (第3カラムのページから開けば、居たページは第2カラムへ移る、D-057)。狭い画面とタブの外は、これまでどおり全画面のルート。
  /// [fromSns] = SNS のヘッダーの手がかりから来たとき、見ていた SNS アカウント(`kind:instance:handle`、D-591)。
  /// ページは、その SNS アカウントをつないでいなければ注意を出す。
  void pushRasqAccount(String handle, {String? fromSns}) {
    if (handle.isEmpty) return;
    final inTab = _inTab;
    var loc = inTab ? Routes.rasqAccountIn(_tabBase, handle) : Routes.rasqAccount(handle);
    if (fromSns != null) loc = '$loc?from=${Uri.encodeQueryComponent(fromSns)}';
    if (inTab && openPageInPanes(this, id: 'rasq:${handle.toLowerCase()}', title: '@$handle', location: loc, builder: (_) => RasqAccountPageScreen(key: ValueKey('rasqPage.$handle'), handle: handle, fromSns: fromSns))) return;
    push(loc);
  }

  /// RASQ の投稿のスレッド (D-941): SNS の投稿の詳細 ([pushPost]) と同じく、幅の広い画面(≥840dp)では**第3カラム**に開く
  /// (第3カラムのページから開けば、居たページは第2カラムへ移る、D-057)。全画面のメディアなどの上からは閉じてタブへ戻る (D-705)。
  /// 狭い画面とタブの外は、これまでどおり全画面のルート。
  void pushRasqPost(String id) {
    if (id.isEmpty) return;
    if (!_inTab && openOverFullScreen(this, (c, base) => openRasqPostInThirdColumn(c, id, base: base))) return;
    final inTab = _inTab;
    final loc = inTab ? Routes.rasqPostIn(_tabBase, id) : Routes.rasqPost(id);
    if (inTab && openPageInPanes(this, id: 'rasqPost:$id', title: appL10n.appNavPostTitle, location: loc, builder: (_) => RasqPostScreen(key: ValueKey('rasqPost.$id'), postId: id))) return;
    push(loc);
  }

  /// RASQ の投稿の「リアクションを表示」(D-941): スレッドと同じく、幅の広い画面では第3カラムに。
  void pushRasqPostReactions(String id) {
    final pane = PaneScope.maybeOf(this)?.entry;
    final inTab = _inTab;
    final loc = inTab ? '${Routes.rasqPostIn(_tabBase, id)}/reactions' : Routes.rasqPostReactions(id);
    if ((pane != null || inTab) && openPageInPanes(this, id: 'rasqReactions:$id', title: appL10n.appNavReactionsTitle, location: loc, builder: (_) => RasqReactionsScreen(postId: id))) return;
    push(loc);
  }

  /// 関連TL のイベントのページ (D-434): アカウントページ (D-425) と同じく、幅の広い画面では**第3カラム**に開く
  /// (第3カラムのページから開けば、居たページは第2カラムへ移る)。狭い画面とタブの外は、これまでどおり全画面のルート。
  /// イベントは端末の中で組んだもの(ディープリンクは無い)なので、ルートには extra で渡す。
  void pushRelationalEvent(ConversationEvent event) {
    final inTab = _inTab;
    final loc = inTab ? '$_tabBase${Routes.relationalEvent}' : Routes.relationalEvent;
    if (inTab && openPageInPanes(this, id: 'relational:${event.id}', title: appL10n.appNavPostTitle, location: loc, extra: event, builder: (_) => RelationalEventScreen(event: event))) return;
    push(loc, extra: event);
  }

  /// プラグインの Web カラム (D-634): ほかのページと同じく、幅の広い画面のタブの中では**第3カラム**、ほかは全画面のルート。
  void pushWebColumn(WebColumnSession session) {
    final inTab = _inTab;
    final loc = inTab ? '$_tabBase${Routes.webColumn}' : Routes.webColumn;
    if (inTab && openPageInPanes(this, id: 'web:${session.pluginId}', title: session.initialUrl.host, location: loc, extra: session, builder: (_) => WebColumnScreen(session: session))) return;
    push(loc, extra: session);
  }

  /// フォロー中 / フォロワーの一覧。[account] (D-469) は [pushUser] と同じ(ユーザーページを引いたアカウント)。
  /// RASQ アカウントのフォロー中 / フォロワー (D-929)。
  void pushRasqFollows(String handle, {required bool followers}) {
    final loc = '${_inTab ? Routes.rasqAccountIn(_tabBase, handle) : Routes.rasqAccount(handle)}/follows${followers ? '?tab=followers' : ''}';
    if (_inTab && openPageInPanes(this, id: 'rasqFollows:${handle.toLowerCase()}:$followers', title: followers ? appL10n.appNavFollowersTitle : appL10n.appNavFollowingTitle, location: loc, builder: (_) => RasqFollowsScreen(handle: handle, initialFollowers: followers))) return;
    push(loc);
  }
  void pushFollows(UserSummary user, {required bool followers, String? account}) {
    final query = [if (followers) 'tab=followers', if (account != null) 'account=${Uri.encodeQueryComponent(account)}'];
    final loc = '${_inTab ? _tabBase : ''}/user/${Uri.encodeComponent(user.id)}/follows${query.isEmpty ? '' : '?${query.join('&')}'}';
    if (_inTab && openPageInPanes(this, id: 'follows:${user.key}:$followers${account == null ? '' : '@$account'}', title: followers ? appL10n.appNavFollowersTitle : appL10n.appNavFollowingTitle, location: loc, extra: user, builder: (_) => FollowsScreen(userId: user.id, initialFollowers: followers, user: user, account: account))) return;
    push(loc, extra: user);
  }
  void pushFollowRequests() => push('${Routes.notifications}/requests');
  /// [notifications] = ミュートのタブの「通知のミュート」を開く (D-725)。
  void pushMuteBlock({bool notifications = false}) => push('${Routes.settings}/mute-block${notifications ? '?mute=notifications' : ''}');
  /// 全画面表示。タイムラインの一覧([ViewerSequenceScope])の中から開いたら、その並びでスワイプを続ける (D-565)。
  void openViewer(Post post, int index) => push(Routes.viewer, extra: MediaViewerArgs(post: post, index: index, sequence: ViewerSequenceScope.maybeOf(this)));

  /// プロフィールのアイコン / バナーを全画面で (D-177)。
  void openImage(Uri url, {String? title}) => push(Routes.imageViewer, extra: (url: url, title: title));

  /// 添付の加工 (D-173): 基本 = pro_image_editor、プラグインはそこからバイパス。[cropAspectRatio](幅 / 高さ、D-598)を渡すと
  /// 切り抜きをその比率に固定する(プロフィールのアイコン / ヘッダー)。null = 今まで通り(自由)。
  /// [deferVideo] (D-742) = 動画の書き出しは呼んだ側で裏で(結果は [MediaEditResult.deferred] のことがある)。
  Future<MediaEditResult?> pushProMediaEditor({required Uint8List bytes, required String name, required String mimeType, List<ProEditorExtraAction> extraActions = const [], double? cropAspectRatio, bool deferVideo = false, MediaEditorOverlay? overlay}) =>
      push<MediaEditResult>(Routes.mediaEditorPro, extra: ProMediaEditorArgs(bytes: bytes, name: name, mimeType: mimeType, extraActions: extraActions, cropAspectRatio: cropAspectRatio, deferVideo: deferVideo, overlay: overlay));

  /// PlusEdit モード (D-713)。アプリのナビゲーターに積む(ルートに積むと FOW が画面の裏に出る、D-728)。
  /// [defer] (D-742) = 書き出しは呼んだ側で裏で(結果は [MediaEditResult.deferred])。
  /// [layers] / [reference] (D-767) = 通常の編集で置いたレイヤー(絵のオブジェクトとして持ってくる)。
  /// [overlay] / [backToEditor] (D-770) = 通常の編集で重ねていた透明なコマ / 「通常の編集に戻る」を出す。
  Future<MediaEditResult?> pushPlusEdit({required Uint8List bytes, required String name, bool defer = false, List<ProEditorLayerExport> layers = const [], Size? reference, MediaEditorOverlay? overlay, bool backToEditor = false}) =>
      push<MediaEditResult>(Routes.plusEdit, extra: PlusEditArgs(bytes: bytes, name: name, defer: defer, layers: layers, reference: reference, overlay: overlay, backToEditor: backToEditor));

  /// トレンドTL。[account] (D-397) = そのアカウント(`AccountId.key`)で開く(トレンドを出したアカウント /
  /// 「別のアカウントで開く」)。null = 現在のアカウント。
  void pushTrend(String tag, {String? account}) {
    lastOpenedTrend.value = (tag: tag, account: account);
    if (!_inTab &&
        openOverFullScreen(this, (c, _) => openPageInThirdColumn(c, id: 'trend:$tag${account == null ? '' : '@$account'}', title: '#$tag', location: '${Routes.search}/trend/${Uri.encodeComponent(tag)}${_trendQuery(account)}', builder: (_) => TrendScreen(tag: tag, account: account)))) {
      return;
    }
    final loc = '${_inTab ? '${Routes.search}/trend' : '/trend'}/${Uri.encodeComponent(tag)}${_trendQuery(account)}';
    if (_inTab && openPageInPanes(this, id: 'trend:$tag${account == null ? '' : '@$account'}', title: '#$tag', location: loc, builder: (_) => TrendScreen(tag: tag, account: account))) return;
    push(loc);
  }

  /// トレンドTL上で検索を続ける(現在の結果画面を置き換える)。開いているアカウント [account] はそのまま。
  void replaceTrend(String tag, {String? account}) {
    // 第3カラム内 (D-061): entry を差し替える(第2カラムへは移さない)。
    if (replacePageInPane(this, id: 'trend:$tag${account == null ? '' : '@$account'}', title: '#$tag', location: '${Routes.search}/trend/${Uri.encodeComponent(tag)}${_trendQuery(account)}', builder: (_) => TrendScreen(tag: tag, account: account))) return;
    final loc = GoRouterState.of(this).matchedLocation;
    final base = loc.startsWith('/trend') ? '/trend' : '${Routes.search}/trend';
    pushReplacement('$base/${Uri.encodeComponent(tag)}${_trendQuery(account)}');
  }

  void pushDmRoom(DmRoom room) => push(Routes.dmRoom(room.peer.id), extra: room);
}

/// タブの上に重ねて開く全画面の画面 (D-705): メディアの全画面表示・共有リンクの着地、そこから開いたアプリ直下の投稿 /
/// ユーザー / トレンド / RASQ アカウントのページ。
bool _isOverTabPage(String loc) =>
    loc.startsWith(Routes.viewer) || loc.startsWith(Routes.openLink) || RegExp(r'^/(post|user|trend|rasq)/').hasMatch(loc);

/// 積まれている画面を下から順に(タブ = その見えている場所 1 つ、push した画面 = 1 つずつ)。アプリ全体の ShellRoute の中も辿る。
List<String> _pagesOf(List<RouteMatchBase> matches) => [
      for (final m in matches)
        if (m is ShellRouteMatch && m.route is StatefulShellRoute)
          visibleLocationOf(RouteMatchList(matches: [m], uri: Uri.parse(m.matchedLocation), pathParameters: const {}))
        else if (m is ShellRouteMatch)
          ..._pagesOf(m.matches)
        else if (m is ImperativeRouteMatch)
          visibleLocationOf(m.matches)
        else
          m.matchedLocation,
    ];

/// タブまで戻るのに閉じる画面の数 (D-705)。一番上から、全画面の画面([_isOverTabPage])だけを数えてタブに着けばその数、
/// ほかの画面(設定・リストなど)を挟む / タブが無ければ null。
@visibleForTesting
int? overTabPagesToClose(RouteMatchList config) {
  var n = 0;
  for (final loc in _pagesOf(config.matches).reversed) {
    if (_isTabLocation(loc)) return n;
    if (!_isOverTabPage(loc)) return null;
    n++;
  }
  return null;
}

/// 全画面のメディア / Safari などから来た共有リンクの着地の上から、投稿・ユーザーなどを開く (D-705、ユーザー指摘 2026-11-26
/// 「カラム分割表示が効かなくなる」)。前はタブの外として全画面のページに積み、幅の広い画面でもカラムが消えていた。
/// 幅の広い画面(≥840dp)では、重なった全画面の画面を閉じてタブへ戻り、[open] で第3カラムに開く(true)。
/// 狭い画面・タブまで戻れない(設定などの上)なら false(呼び出し側が今までどおり全画面で開く)。
/// [open] には入れ物と、戻ったタブの場所の頭(`/home` など)を渡す。
bool openOverFullScreen(BuildContext context, void Function(ProviderContainer container, String tabBase) open) {
  if (!usesTabletShell(MediaQuery.sizeOf(context).width)) return false;
  final router = GoRouter.of(context);
  final config = router.routerDelegate.currentConfiguration;
  final close = overTabPagesToClose(config);
  final container = ProviderScope.containerOf(context, listen: false);
  if (close == null) {
    // リンクから起動した(下にタブが無い): ホームへ移ってから開く。
    final visible = visibleLocationOf(config);
    if (!_isOverTabPage(visible) || router.canPop()) return false;
    router.go(Routes.home);
  } else {
    for (var i = 0; i < close && router.canPop(); i++) {
      router.pop();
    }
  }
  WidgetsBinding.instance.addPostFrameCallback((_) => open(container, tabBaseOf(visibleLocationOf(router.routerDelegate.currentConfiguration))));
  WidgetsBinding.instance.ensureVisualUpdate();
  return true;
}

/// 場所 → そのタブの頭(`/home` / `/search` / `/notifications` / `/dm` / `/vc`)。
String tabBaseOf(String loc) => loc.startsWith(Routes.dm)
    ? Routes.dm
    : loc.startsWith(Routes.search)
        ? Routes.search
        : loc.startsWith(Routes.notifications)
            ? Routes.notifications
            : loc.startsWith(Routes.vc)
                ? Routes.vc
                : Routes.home;

/// 投稿を第3カラムに(pushPost と同じ id / 見出し)。
void openPostInThirdColumn(ProviderContainer container, Post post, {String base = Routes.home}) => openPageInThirdColumn(container,
    id: 'post:${post.key}', title: appL10n.appNavPostTitle, location: '$base/post/${Uri.encodeComponent(post.id)}', extra: post, builder: (_) => PostDetailScreen(postId: post.id, initial: post));

/// RASQ の投稿のスレッドを第3カラムに(pushRasqPost と同じ id / 見出し、D-941)。
void openRasqPostInThirdColumn(ProviderContainer container, String id, {String base = Routes.home}) => openPageInThirdColumn(container,
    id: 'rasqPost:$id', title: appL10n.appNavPostTitle, location: Routes.rasqPostIn(base, id), builder: (_) => RasqPostScreen(key: ValueKey('rasqPost.$id'), postId: id));

/// ユーザーのページを第3カラムに(pushUser と同じ id / 見出し)。
void openUserInThirdColumn(ProviderContainer container, UserSummary user, {String? account, String base = Routes.home}) => openPageInThirdColumn(container,
    id: 'user:${user.key}${account == null ? '' : '@$account'}',
    title: user.displayName,
    location: '$base/user/${Uri.encodeComponent(user.id)}${_accountQuery(account)}',
    extra: user,
    builder: (_) => UserPageScreen(userId: user.id, initial: user, account: account));

bool _isTabLocation(String loc) => loc.startsWith(Routes.home) || loc.startsWith(Routes.search) || loc.startsWith(Routes.vc) || loc.startsWith(Routes.notifications) || loc.startsWith(Routes.dm);

/// いま見えている画面の場所 (D-179): `RouteMatchList.uri` は push で積んだ画面を含まないので、
/// 一番上の一致(シェルの中 / 積んだ画面)まで辿る。
String visibleLocationOf(RouteMatchList config) {
  if (config.isEmpty) return '/';
  RouteMatchBase m = config.matches.last;
  while (m is ShellRouteMatch) {
    m = m.matches.last;
  }
  if (m is ImperativeRouteMatch) return visibleLocationOf(m.matches);
  return m.matchedLocation;
}

/// 同じ画面か(末尾の `/` は無視)。
bool sameRoute(String a, String b) => _norm(a) == _norm(b);
String _norm(String s) => s.length > 1 && s.endsWith('/') ? s.substring(0, s.length - 1) : s;

/// 履歴(積まれている画面)に [route] の画面があるか (D-204: あればそこまで戻る)。
bool routeInHistory(RouteMatchList config, String route) {
  bool walk(RouteMatchBase m) {
    if (m is ImperativeRouteMatch) return m.matches.matches.any(walk);
    if (m is ShellRouteMatch) return m.matches.any(walk);
    return sameRoute(m.matchedLocation, route);
  }
  return config.matches.any(walk);
}

/// トレンドTL のアカウント指定 (D-397): `?account=<AccountId.key>`。
String _trendQuery(String? account) => account == null ? '' : '?account=${Uri.encodeQueryComponent(account)}';

/// ユーザーページ / フォロー一覧を引くアカウントのクエリ (D-469)。
String _accountQuery(String? account) => account == null ? '' : '?account=${Uri.encodeQueryComponent(account)}';
