import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_models/rasq_models.dart';

import '../features/post/post_detail_screen.dart';
import '../features/post/reactions_screen.dart';
import '../features/profile/rasq_account_page_screen.dart';
import '../features/relational/relational_engine.dart';
import '../features/relational/relational_event_screen.dart';
import '../features/trend/trend_screen.dart';
import '../features/users/follows_screen.dart';
import '../features/users/user_page_screen.dart';
import '../shell/third_column.dart';
import '../backend/rasq_account_page_api.dart';
import 'router.dart';
import '../features/media/viewer_sequence.dart';
import '../features/plugins/media_plugin_panel.dart';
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
      push(Routes.rasqPost(post.id));
      return;
    }
    final base = _inTab ? _tabBase : '';
    final loc = '$base/post/${Uri.encodeComponent(post.id)}';
    // ペインモデル (D-057): タブレット幅では第3カラム(current)に開く。
    if (_inTab && openPageInPanes(this, id: 'post:${post.key}', title: appL10n.appNavPostTitle, location: loc, extra: post, builder: (_) => PostDetailScreen(postId: post.id, initial: post))) return;
    push(loc, extra: post);
  }

  void pushReactions(Post post) {
    // RASQ の投稿 (D-294) は、RASQ の「リアクションを表示」へ。
    if (isRasqPost(post)) {
      push(Routes.rasqPostReactions(post.id));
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
  void pushFollows(UserSummary user, {required bool followers, String? account}) {
    final query = [if (followers) 'tab=followers', if (account != null) 'account=${Uri.encodeQueryComponent(account)}'];
    final loc = '${_inTab ? _tabBase : ''}/user/${Uri.encodeComponent(user.id)}/follows${query.isEmpty ? '' : '?${query.join('&')}'}';
    if (_inTab && openPageInPanes(this, id: 'follows:${user.key}:$followers${account == null ? '' : '@$account'}', title: followers ? appL10n.appNavFollowersTitle : appL10n.appNavFollowingTitle, location: loc, extra: user, builder: (_) => FollowsScreen(userId: user.id, initialFollowers: followers, user: user, account: account))) return;
    push(loc, extra: user);
  }
  void pushFollowRequests() => push('${Routes.notifications}/requests');
  void pushMuteBlock() => push('${Routes.settings}/mute-block');
  /// 全画面表示。タイムラインの一覧([ViewerSequenceScope])の中から開いたら、その並びでスワイプを続ける (D-565)。
  void openViewer(Post post, int index) => push(Routes.viewer, extra: MediaViewerArgs(post: post, index: index, sequence: ViewerSequenceScope.maybeOf(this)));

  /// プロフィールのアイコン / バナーを全画面で (D-177)。
  void openImage(Uri url, {String? title}) => push(Routes.imageViewer, extra: (url: url, title: title));

  /// 添付の加工 (D-173): 基本 = pro_image_editor、プラグインはそこからバイパス。[cropAspectRatio](幅 / 高さ、D-598)を渡すと
  /// 切り抜きをその比率に固定する(プロフィールのアイコン / ヘッダー)。null = 今まで通り(自由)。
  Future<MediaEditResult?> pushProMediaEditor({required Uint8List bytes, required String name, required String mimeType, List<ProEditorExtraAction> extraActions = const [], double? cropAspectRatio}) =>
      push<MediaEditResult>(Routes.mediaEditorPro, extra: ProMediaEditorArgs(bytes: bytes, name: name, mimeType: mimeType, extraActions: extraActions, cropAspectRatio: cropAspectRatio));

  /// トレンドTL。[account] (D-397) = そのアカウント(`AccountId.key`)で開く(トレンドを出したアカウント /
  /// 「別のアカウントで開く」)。null = 現在のアカウント。
  void pushTrend(String tag, {String? account}) {
    lastOpenedTrend.value = (tag: tag, account: account);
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
