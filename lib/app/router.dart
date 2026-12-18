import '../features/rai/rai_redirect.dart';
import '../features/rai/rai_providers.dart' show RaiMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart' show rasqUltraLowResource;
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show TimelineKind;

import '../backend/rasq_account.dart' show centralSignedInAccountIdsProvider;
import '../features/catalog/catalog_screen.dart';
import '../features/child_safe/child_safe_links.dart';
import '../features/child_safe/child_safe_providers.dart';
import '../features/child_safe/child_safe_screens.dart';
import '../features/child_safe/guardian_screen.dart';
import '../features/plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../features/dev/review_import.dart';
import '../features/dev/wasm_plugin_screen.dart';
import '../features/dm/dm_room_screen.dart';
import '../features/dm/dm_screen.dart';
import '../features/home/home_screen.dart';
import '../features/login/login_screen.dart';
import '../features/login/sns_login_screen.dart';
import '../features/nodeprog/composer_config_screen.dart';
import '../features/nodeprog/node_editor_screen.dart';
import '../features/nodeprog/timeline_config_screen.dart';
import '../features/nodeprog/tiny_timeline_config.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/post/post_detail_screen.dart';
import '../features/post/reactions_screen.dart';
import '../features/media/media_viewer_screen.dart';
import '../features/media/viewer_sequence.dart';
import '../features/login/bluesky_login_screen.dart';
import '../features/login/mixi2_login_screen.dart';
import '../features/plugins/pro_media_editor_screen.dart';
import '../features/media/plusedit/plusedit_screen.dart' show PlusEditScreen, PlusEditArgs;
import '../features/settings/cache_screen.dart' show CacheScreen;
import '../features/settings/system_video_guide.dart';
import '../features/settings/column_layout_screen.dart';
import '../features/settings/language_screen.dart';
import '../features/settings/launcher_icon.dart' show LauncherIconScreen;
import '../features/compose/quick_emoji_picker.dart';
import '../features/theme/theme_settings_screen.dart';
import '../features/theme/muted_themes_screen.dart';
import '../features/settings/composer_settings_screen.dart';
import '../features/settings/learning_screen.dart';
import '../features/settings/emom_threshold_screen.dart';
import '../features/settings/legal_screen.dart';
import '../features/settings/bug_report_screen.dart';
import '../features/settings/account_security_screen.dart';
import '../features/settings/notify_token_screen.dart';
import '../features/settings/rasq_invites_screen.dart';
import '../features/settings/mute_block_screen.dart';
import '../features/settings/settings_dsl.dart';
import '../features/settings/settings_section_screen.dart';
import '../features/custom/custom_page.dart';
import '../features/custom/custom_plugins_screen.dart';
import '../features/profile/rasq_pages.dart' show RasqMdPage, RasqMdPageEditorScreen, RasqMdPageScreen;
import '../features/swing/swing_composer.dart';
import '../features/swing/swing_viewer.dart';
import '../features/profile/profile_edit_screen.dart';
import '../features/profile/rasq_account_page_screen.dart';
import '../features/profile/rasq_follows_screen.dart';
import '../features/profile/rasq_post_screen.dart';
import '../features/profile/rasq_reactions_screen.dart';
import '../features/profile/rasq_ownership_screens.dart';
import '../features/profile/rasq_profile_edit_screen.dart';
import '../features/profile/rasq_post_archive.dart';
import '../features/clips/clip_timeline_screen.dart';
import '../features/collections/rasq_collection_screen.dart';
import '../features/onboarding/onboarding_previews.dart' show OnboardingShowcaseScreen;
import '../features/onboarding/server_signup.dart';
import '../features/lists/lists_screens.dart';
import '../features/relational/relational_engine.dart';
import '../features/relational/relational_event_screen.dart';
import '../features/web/web_column.dart';
import '../features/web/web_login_settings_screen.dart';
import '../features/bookmarks/bookmarks_screen.dart';
import '../features/device_plans/device_plan_calendar.dart';
import '../features/users/follow_requests_screen.dart';
import '../features/users/follows_screen.dart';
import '../features/users/user_page_screen.dart';
import '../features/users/profile_image_viewer.dart';
import '../features/search/search_screen.dart';
import '../features/settings/action_bar_plugins_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/plugin_demo_screen.dart';
import '../features/settings/backend_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/onboarding/onboarding_steps.dart';
import '../features/onboarding/export_discover_screen.dart';
import '../features/onboarding/history_discover_screen.dart';
import '../features/onboarding/qr_discover_screen.dart';
import '../features/onboarding/sns_discover_screen.dart';
import '../features/onboarding/screen_glimpse.dart' show isValidGlimpseId;
import '../features/onboarding/rasq_register_screen.dart';
import '../features/guest/bundle_qr.dart' show bundleAccountsOfQr, bundleQrLinkHost;
import '../features/guest/bundle_qr_share.dart' show BundleQrScreen;
import '../features/guest/guest_bundle_page_screen.dart';
import '../features/onboarding/feature_tour_screen.dart';
import '../features/onboarding/onboarding_personalize_screen.dart';
import '../features/store/store_featured.dart' show StoreStory, StoreStoryScreen;
import '../features/store/installed_plugins_screen.dart';
import '../features/store/plugin_page_screen.dart';
import '../features/store/review_timeline_screen.dart';
import '../features/store/store_home_screen.dart';
import '../features/store/store_manage_screen.dart';
import '../features/store/plugin_update_screens.dart';
import '../features/store/plugin_versions_screen.dart';
import '../features/store/store_search_screen.dart';
import '../features/rai/rai_achievements_screen.dart';
import '../features/rai/rai_home_screen.dart';
import '../features/trend/trend_screen.dart';
import '../features/vc/astell_open_screen.dart';
import '../features/vc/vc_screen.dart';
import '../shell/app_overlay_root.dart';
import '../shell/nav.dart' show RasqNavTab;
import '../shell/rasq_shell.dart';
import '../shell/scroll_to_top.dart' show ScrollToTopScope;
import 'providers.dart';
import 'recording_mode.dart';
import 'rasq_links.dart';
import '../features/theme/tag_themes/community_tag_screen.dart';
import '../features/settings/rasq_key_screen.dart';
import '../features/settings/search_cdn_screen.dart';
import '../features/settings/tokens_screen.dart';
import '../features/settings/sns_diagnostics_screen.dart';
import '../features/post/open_link.dart' show OpenLinkScreen, openLinkStartLocation;
import '../features/settings/email_link_screen.dart' show EmailLinkScreen, emailLinkStartLocation;
import '../shell/window_controls.dart';
import '../features/profile/user_action_config.dart';

/// Route names (keep in sync with deep links: Push通知→投稿詳細, ブックマーク等).
abstract final class Routes {
  static const home = '/home';
  static const search = '/search';
  static const vc = '/vc';
  static const notifications = '/notifications';
  static const dm = '/dm';

  /// DM のルーム(相手ごと)。
  /// DM の部屋。[branch] = その流れだけ (D-926)、[all] = 流れの一覧を飛ばしてぜんぶ並べる。
  static String dmRoom(String peerId, {String? branch, bool all = false}) =>
      '$dm/room/${Uri.encodeComponent(peerId)}${branch != null ? '?branch=${Uri.encodeComponent(branch)}' : all ? '?view=all' : ''}';
  static const settings = '/settings';

  /// プラグインボタン (D-210): 宣言されたボタンの有効 / 無効と束ねる閾値。
  static const actionBarPlugins = '/settings/actionbar-plugins';
  static const catalog = '/catalog';
  static const wasmDev = '/dev/wasm';
  static const login = '/login';

  /// 初回オンボーディング (D-138): RASQ アカウント作成の案内。
  static const onboarding = '/onboarding';

  /// RASQ アカウントの登録ページ (D-405、前は FOW)。`extra` = この端末でログイン中の SNS アカウントの数。
  static const rasqRegister = '/rasq-register';

  /// サーバーのタイルから始める登録 (D-412): 登録ページ(WebView / 外部のブラウザ)+ RAi の案内。オンボーディング中も開ける。
  static const serverSignup = '/server-signup';

  /// サーバー / RASQ リストの見本のページ (D-412)。D-414 でオンボーディングの流れからは外した(ページは残す)。
  static const onboardingShowcase = '/onboarding-showcase';

  /// 初回オンボーディング v2 (D-414): ① ユーザー名・パスワード・年齢(初回は [onboarding] そのもの)/ ② 規約・チャイルドセーフ
  /// (`extra` = ① の内容)/ ③ SNS アカウントでログイン。
  static const onboardingAccount = '/onboarding/account';
  static const onboardingTerms = '/onboarding/terms';
  static const onboardingSns = '/onboarding/sns';

  /// RASQ の機能の紹介 (D-471): 入れてから最初のログインのあと / 設定・RAi から。`?skip=1` = 見たことがある(「スキップ」を出す)、
  /// `?again=1` = 設定 / RAi から開いた。
  static const featureTour = '/tour';

  /// ログインのあとのオンボーディング (D-831〜D-835): Anti-Carry Mode / 好きなジャンル / おすすめのコミュニティ。入れてから
  /// 最初のログインのあと、機能の紹介の前に 1 度だけ([FeatureTourListener] が開く)。
  static const onboardingPersonalize = '/onboarding-personalize';

  /// SNS サービスを探す画面 (D-414): 画像・コンテンツ / 人 / エクスポート(準備中)/ RAi に聞く。オンボーディング中も開ける。
  static const snsDiscover = '/sns-discover';
  static const snsDiscoverContent = '/sns-discover/content';
  static const snsDiscoverBrowse = '/sns-discover/browse';
  static const snsDiscoverPeople = '/sns-discover/people';
  static const snsDiscoverAsk = '/sns-discover/ask';
  static const snsDiscoverExport = '/sns-discover/export';
  static const snsDiscoverQr = '/sns-discover/qr';
  static const snsDiscoverHistory = '/sns-discover/history';

  /// 探す画面の中から開く RASQ アカウントのページ (D-551): SNS にログインする前でも開ける(`/sns-discover/…` は入口の外)。
  static String snsDiscoverAccount(String handle) => '/sns-discover/account/${Uri.encodeComponent(handle)}';

  /// 登録の前に読む文書(設定の「ヘルプ、法的表示」と同じページ)。オンボーディング中も開ける (D-405)。
  static const termsDoc = '/settings/dsl/about.terms';
  static const privacyDoc = '/settings/dsl/about.privacy';
  static const viewer = '/viewer';

  /// プロフィールのアイコン / バナーの全画面表示 (D-177)。
  static const imageViewer = '/viewer/image';

  static const mediaEditorPro = '/media-editor/pro';

  /// PlusEdit モード (D-713)。アプリのナビゲーター(OverlayHost の下)に積む: FOW が画面の上に出るように (D-728)。
  static const plusEdit = '/media-editor/exedit';
  static const lists = '/lists';
  static const bookmarks = '/bookmarks';
  static const devicePlans = '/bookmarks/plans';
  static const profileEdit = '/profile/edit';

  /// RAi ホーム (D-179)。
  static const rai = '/rai';

  /// RAi ホームを入力欄にフォーカスして開く (D-483: ホーム画面のショートカット「RAiと探す」)。
  static const raiAsk = '/rai?ask=1';

  /// RAi のアチーブメント (D-215)。
  static const raiAchievements = '/rai/achievements';
  static const loginMisskey = '/login/misskey';
  static const loginMastodon = '/login/mastodon';
  static const loginBluesky = '/login/bluesky';

  /// Bluesky のハンドルとアプリパスワードのページ (D-554)。[host] = 前のページで決めた PDS。
  static String loginBlueskyHandle(String host) => '/login/bluesky/handle?host=${Uri.encodeQueryComponent(host)}';
  static const loginMixi2 = '/login/mixi2';

  /// ノードプログラミング画面 (D-090)。`/nodes/<scope>`。TL スコープの
  /// キャンバスは一旦無効化 (D-121) — TL の歯車は [tlConfig] へ。
  static String nodes(String scope) => '/nodes/${Uri.encodeComponent(scope)}';

  /// タイムラインのカスタマイズ(簡略版, D-121)。`/tlconfig/<scope>`。
  static String tlConfig(String scope) => '/tlconfig/${Uri.encodeComponent(scope)}';
  static String tinyTlConfig(String id) => '/tlconfig/tiny/${Uri.encodeComponent(id)}';

  /// カスタムフィードの TL (D-195: Bluesky のフィードジェネレーター)。
  static String feed(String uri) => '/feeds/${Uri.encodeComponent(uri)}';

  /// 投稿先のカスタマイズ (D-126: 完全に別ページ)。
  static const composerConfig = '/composerconfig';

  /// ヘルプ、法的表示 (D-238)。
  static const settingsLegal = '/settings/legal';

  /// アイコン長押しのボタンの並びと条件 (D-975)。
  static const settingsUserActions = '/settings/user-actions';
  static const settingsCache = '/settings/cache';

  /// バグレポート (D-570): 端末に残った例外を見る / 書き出す。設定 → RASQ について。
  static const settingsBugReport = '/settings/bug-report';

  /// コミュハッシュタグのテーマの申請 (D-583、既定は無効。無効のときは「使えません」だけ)。
  static const settingsCommunityTags = '/settings/community-tags';

  /// 通知専用のアクセストークン (D-239)。
  static const settingsNotifyToken = '/settings/notify-token';

  /// アクセストークンの管理 (D-617)。
  static const settingsTokens = '/settings/tokens';
  static String settingsAccountTokens(String accountKey) => '$settingsTokens/${Uri.encodeComponent(accountKey)}';
  static const settingsSnsDiagnostics = '/settings/sns-diagnostics';

  /// Web ページのログイン (D-635)。
  static const settingsWebLogin = '/settings/web-login';

  /// 検索 / トレンドの CDN (D-620)。
  static const settingsSearchCdn = '/settings/search-cdn';

  /// RASQ 向けの別の鍵を取って預ける (D-618)。[accountKey] = `AccountId.key`。
  static String settingsRasqKey(String accountKey) => '/settings/rasq-key/${Uri.encodeComponent(accountKey)}';
  static const settingsLearning = '/settings/learning';

  /// EmoM の閾値 (D-404): トレンドの制限の目安と、その公開。
  static const settingsEmom = '/settings/emom';

  /// カラムの幅 (D-320): 幅の広い画面の小型 / 大型カラムの比。
  static const settingsColumns = '/settings/columns';

  /// 表示の言語 (D-484): システムに合わせる / 対応する言語。
  static const settingsLanguage = '/settings/language';

  /// アプリのアイコンの見本 (D-708)。
  static const settingsLauncherIcon = '/settings/launcher-icon';

  /// すぐ選べる絵文字 (D-512): リアクション / コンポーザーの絵文字のボタンの長押しで並ぶ絵文字。
  static const settingsQuickEmoji = '/settings/quick-emoji';

  /// アプリの外観 → フォントやカラースキーム = 着せ替え (D-335)。
  static const settingsTheme = '/settings/theme';
  /// ミュートしたテーマ (D-587)。
  static const settingsMutedThemes = '/settings/theme-muted';

  /// 持ち主の確認 (D-313): つないだ SNS アカウントごと / RASQ アカウントの Keybase。
  static String rasqSnsVerify(String accountKey) => '/settings/rasq-verify/${Uri.encodeComponent(accountKey)}';
  static const rasqKeybase = '/settings/rasq-keybase';

  /// プラグインストア (M4 / D-120)。
  static const store = '/store';
  /// RASQ アカウントページ (D-270)。
  /// RASQ の投稿のスレッド (D-271)。
  static String rasqPost(String id) => '/rasq-post/${Uri.encodeComponent(id)}';
  static String rasqPostReactions(String id) => '${rasqPost(id)}/reactions';
  /// タブの中の RASQ の投稿のスレッド (D-941、`/home/rasq-post/<id>` など)。
  static String rasqPostIn(String tabBase, String id) => '$tabBase${rasqPost(id)}';
  static String rasqAccount(String handle) => '/rasq/${Uri.encodeComponent(handle)}';

  /// 未ログインのアカウントバンドルの仮のアカウントページ (D-836)。`?id=<台帳の行>`(省くと「この端末のみ」)。
  static const guestBundle = '/rasq-guest';

  /// 複数アカウントの QR の目次を読んだときのアカウントの一覧 (D-838)。`?a=<kind:instance:handle>&a=…`。
  static const bundleQr = '/bundle-qr';

  /// タブの中の RASQ アカウントページ (D-425): 幅の広い画面で第3カラムに開いたページが第2カラムへ移るときの場所
  /// (`/home/rasq/<handle>` など。[tabBase] = タブの根)。
  static String rasqAccountIn(String tabBase, String handle) => '$tabBase${rasqAccount(handle)}';

  /// 関連TL のイベントのページ (D-037)。各タブの下にも置く (D-434)。
  static const relationalEvent = '/relational/event';

  /// プラグインの Web カラム (D-634)。extra = WebColumnSession。
  static const webColumn = '/web';

  /// RASQ リスト / 公開した RASQ クリップ (D-343/D-344)。id か共有コード。
  static String rasqCollection(String idOrCode) => '/rasq-collections/${Uri.encodeComponent(idOrCode)}';
  static String storePlugin(String id) => '/store/plugin/${Uri.encodeComponent(id)}';

  /// ストアのストーリー (D-945)。
  static String storeStory(String id) => '/store/story/${Uri.encodeComponent(id)}';

  /// インストール済み (D-256): 一覧と 1 件のページ(ストアの掲載とは別。掲載が消えていても開ける)。
  static const storeInstalled = '/store/installed';

  /// プラグインを管理 (D-353): ストアホームの歯車から。
  static const storeManage = '/store/manage';

  /// アップデートの設定 / 更新ログ (D-356)、アカウントごとにバージョンを設定 (D-355)。
  static const storeUpdateSettings = '/store/manage/updates';
  static const storeUpdateLog = '/store/manage/updates/log';
  static String storePluginVersions(String id) => '/store/manage/versions/${Uri.encodeComponent(id)}';

  /// カスタムプラグイン (D-357): 一覧(インストール済みのページ型 + 招待コードで参加)/ ページ / 招待コード。
  static const customPlugins = '/custom';
  static String customPage(String pluginId, [Map<String, String> query = const {}]) =>
      Uri(path: '/custom/page/${Uri.encodeComponent(pluginId)}', queryParameters: query.isEmpty ? null : query).toString();
  static String customInvite(String code) => '/custom/invite/${Uri.encodeComponent(code)}';

  /// リンクから開く AsTell ルーム (D-456): `/astell/<UUID か Base58 コード>`。Web クライアント(`/app/astell/<code>`)と
  /// `rasq://astell/<id>` の着地点。
  static String astellRoom(String ref) => '/astell/${Uri.encodeComponent(ref)}';

  /// RASQ の Markdown ページ (D-446): 読む / 編集(`extra` = 公開済みの中身)。
  static String rasqMdPage(String handle, String id, {bool mine = false}) => '/rasq-page/${Uri.encodeComponent(handle)}/${Uri.encodeComponent(id)}${mine ? '?mine=1' : ''}';
  static String rasqMdPageEdit(String id) => '/rasq-page-edit/${Uri.encodeComponent(id)}';

  /// 文字だけの共有のリンクの着地 (D-646): `/open#…`(Web クライアント `/app/open#…`、アプリ `rasq://open#…`)。
  static const openLink = '/open';

  /// メールの確認リンクの着地 (D-856): `/auth/email#p=…&e=…&t=…`(Web 版 `/app/auth/email#…`、アプリ `rasq://auth/email?…`)。
  static const emailLink = '/auth/email';

  /// Swing (D-377): 見る(全画面、作った人から)/ 作る。
  static String swing([String? author]) => author == null ? '/swing' : '/swing?author=${Uri.encodeQueryComponent(author)}';
  static const swingNew = '/swing/new';

  /// 自分の Swing のビューワー (D-410)。
  static const mySwings = '/swing?mine=1';

  /// ホームのタブの中のビューワー (D-413): 幅の広い画面で第3カラムに開いたビューワーが、第2カラムへ移るときの場所。
  static String swingInHome({String? author, bool mine = false}) =>
      mine ? '$home/swing?mine=1' : (author == null ? '$home/swing' : '$home/swing?author=${Uri.encodeQueryComponent(author)}');

  /// プラグインの検索画面 (D-353)。
  static String storeSearch([String q = '']) => q.isEmpty ? '/store/search' : '/store/search?q=${Uri.encodeQueryComponent(q)}';
  static String storeInstalledPlugin(String id) => '/store/installed/${Uri.encodeComponent(id)}';

  /// チャイルドセーフ (D-307): 入口 / 保護者 / 子の設定 / コードでつなぐ / コードでログイン / 設定待ちの鍵。
  static const childSafe = '/child-safe';
  static const childSafeGuardian = '/child-safe/guardian';
  static String childSafeChild(String handle) => '/child-safe/guardian/${Uri.encodeComponent(handle)}';
  static const childSafePair = '/child-safe/pair';
  static const childSafeLogin = '/child-safe/login';
  static const childSafePending = '/child-safe/pending';

  /// レビュー TL (D-137)。
  static String storePluginReviews(String id) => '/store/plugin/${Uri.encodeComponent(id)}/reviews';
}

/// `post/:id` — thread screen, nested under each tab so the global nav stays.
GoRoute get _postRoute => GoRoute(
      path: 'post/:id',
      builder: (_, s) => PostDetailScreen(postId: s.pathParameters['id']!, initial: s.extra is Post ? s.extra as Post : null),
      routes: [
        GoRoute(path: 'reactions', builder: (_, s) => ReactionsScreen(postId: s.pathParameters['id']!, initial: s.extra is Post ? s.extra as Post : null)),
      ],
    );

/// `user/:id` (+ `follows`) — nested under each tab.
GoRoute get _userRoute => GoRoute(
      path: 'user/:id',
      builder: (_, s) => UserPageScreen(userId: s.pathParameters['id']!, initial: s.extra is UserSummary ? s.extra as UserSummary : null, account: s.uri.queryParameters['account']),
      routes: [
        GoRoute(
          path: 'follows',
          builder: (_, s) => FollowsScreen(userId: s.pathParameters['id']!, initialFollowers: s.uri.queryParameters['tab'] == 'followers', user: s.extra is UserSummary ? s.extra as UserSummary : null, account: s.uri.queryParameters['account']),
        ),
      ],
    );

/// `rasq/:handle` — RASQ アカウントページ (D-425)。ユーザーページと同じく各タブの下にも置き、幅の広い画面で
/// 第3カラムに開いたページが第2カラムへ移る(タブの中に積む)ときに使う。タブの外からはアプリ直下の `/rasq/:handle`。
GoRoute get _rasqAccountRoute => GoRoute(
      path: 'rasq/:handle',
      builder: (_, s) => RasqAccountPageScreen(handle: s.pathParameters['handle']!, fromSns: s.uri.queryParameters['from']),
      // フォロー中 / フォロワー (D-929)。
      routes: [GoRoute(path: 'follows', builder: (_, s) => RasqFollowsScreen(handle: s.pathParameters['handle']!, initialFollowers: s.uri.queryParameters['tab'] == 'followers'))],
    );

/// `rasq-post/:id` — RASQ の投稿のスレッド (D-941)。SNS の投稿 (`post/:id`) と同じく各タブの下にも置き、幅の広い画面で
/// 第3カラムに開いたスレッドが第2カラムへ移るときに使う。タブの外からはアプリ直下の `/rasq-post/:id`。
GoRoute get _rasqPostRoute => GoRoute(
      path: 'rasq-post/:id',
      builder: (_, s) => RasqPostScreen(postId: s.pathParameters['id']!),
      routes: [GoRoute(path: 'reactions', builder: (_, s) => RasqReactionsScreen(postId: s.pathParameters['id']!))],
    );

/// `relational/event` — 関連TL のイベントのページ (D-434)。アカウントページ (D-425) と同じく各タブの下にも置き、
/// 第3カラムに開いたページが第2カラムへ移るときに使う。タブの外からはアプリ直下の `/relational/event`。
GoRoute get _relationalEventRoute => GoRoute(path: 'relational/event', builder: (_, s) => RelationalEventScreen(event: s.extra! as ConversationEvent));

/// プラグインの Web カラム (D-634)。中身(WebView)は extra の [WebColumnSession] が持つ(カラムを移っても読み直さない)。
GoRoute get _webColumnRoute => GoRoute(path: 'web', builder: (_, s) => WebColumnScreen(session: s.extra! as WebColumnSession));

/// 入口の振り分け (D-138 → D-301 → D-318)。null = その場所のまま。
///
/// - SNS にログインしていれば(いまの RASQ アカウントに SNS のセッションがあれば)そのまま。オンボーディングにいればホームへ。
/// - SNS にログインしていないとき、**RASQ アカウントに入っていなければ、SNS のログインより先に RASQ アカウントの入口
///   (オンボーディング)へ**。新規の端末(台帳が空)も、ログアウトしたあとも同じ入口。そこから「SNS アカウントだけで使う」を
///   選べば [Routes.login] へ行き、そこに留まる。
/// - 「RASQ アカウントに入っている」= 台帳の「いま」が Central のアカウントで、この端末がそのトークンを持っている
///   ([signedInCentral]。null = 資格情報をまだ読み終えていない → 決まるまで待つ)。D-316 からはログアウトしても台帳に
///   ほかの Central のアカウントが残る / トークンの無い行が残るので、「台帳に Central のアカウントがあるか」では決めない
///   (決めていたので、ログアウトして起動すると RASQ アカウントの入口を飛ばして SNS のログインが出ていた)。
@visibleForTesting
String? entryRedirect({required String loc, required bool loggedIn, required RasqAccountsState? ledger, required Set<String>? signedInCentral}) {
  // 未ログインでも開ける画面: カタログ/開発用、オンボーディング、接続先設定
  // (オンボーディングから Central の接続先を入れるため)。
  // RASQ アカウントへのログイン (D-296) も、オンボーディングから開く。
  // 登録ページと、そこから開く利用規約 / プライバシーポリシー (D-405) も(前は文書がオンボーディングへ戻されて読めなかった)。
  // サーバーのタイルから始める登録のページ (D-412) も。
  const open = {
    Routes.catalog,
    Routes.wasmDev,
    Routes.onboarding,
    Routes.rasqRegister,
    Routes.serverSignup,
    Routes.onboardingShowcase,
    Routes.termsDoc,
    Routes.privacyDoc,
    '${Routes.settings}/server',
    '${Routes.settings}/account-login',
    // パスワードの再設定 (D-419): ログインの画面から。
    '${Routes.settings}/account-reset',
    Routes.childSafeLogin,
    // 共有リンク (D-646): 受け取った人がログインしていなくても、元のサービスへは行ける。
    Routes.openLink,
    // メールの確認リンク (D-856): パスワードの再設定はログインしていなくても使う。
    Routes.emailLink,
  };
  if (loggedIn) return loc == Routes.onboarding ? Routes.home : null;
  // オンボーディング v2 のページと探す画面 (D-414) も。
  if (loc.startsWith(Routes.login) || open.contains(loc) || loc.startsWith('${Routes.onboarding}/') || loc == Routes.snsDiscover || loc.startsWith('${Routes.snsDiscover}/')) return null;
  final central = ledger?.currentCentral;
  if (central == null) return Routes.onboarding;
  if (signedInCentral == null) return null;
  return signedInCentral.contains(central.centralAccountId) ? Routes.login : Routes.onboarding;
}

/// Bridges Riverpod state → GoRouter.refreshListenable.
class _RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  // Navigator under [AppOverlayRoot]; full-screen pages push here.
  final appNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'app');
  final settingsNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'settings');
  final tabsKey = GlobalKey<StatefulNavigationShellState>(debugLabel: 'tabs');
  final refresh = _RouterRefresh();
  ref.listen(sessionsProvider, (_, _) => refresh.refresh());
  ref.listen(rasqAccountsProvider, (_, _) => refresh.refresh());
  // RASQ アカウントのトークン (D-318): 端末の資格情報を読み終えたら / ログアウトしたら、入口を決め直す。
  ref.listen(centralSignedInAccountIdsProvider, (_, _) => refresh.refresh());
  // チャイルドセーフ (D-307): 設定待ちの鍵 / 止めた画面。
  ref.listen(childGateProvider, (_, _) => refresh.refresh());
  ref.onDispose(refresh.dispose);

  Widget buildTabs(BuildContext context, GoRouterState state, StatefulNavigationShell shell) =>
      RasqShell(navigationShell: shell);
  final branches = [
    StatefulShellBranch(routes: [
      GoRoute(path: Routes.home, builder: (_, state) => ScrollToTopScope(
        tab: RasqNavTab.home,
        child: HomeScreen(timelineId: rasqUltraLowResource ? state.uri.queryParameters['tl'] : null),
      ), routes: [
        _postRoute,
        _userRoute,
        _rasqAccountRoute,
        _rasqPostRoute,
        _relationalEventRoute,
        _webColumnRoute,
        // 第3カラムのビューワーが第2カラムへ移るとき (D-413)。
        GoRoute(path: 'swing', builder: (_, s) => SwingViewerScreen(startAuthor: s.uri.queryParameters['author'], mine: s.uri.queryParameters['mine'] == '1')),
      ]),
    ]),
    StatefulShellBranch(routes: [
      GoRoute(path: Routes.search, builder: (_, _) => const ScrollToTopScope(tab: RasqNavTab.search, child: SearchScreen()), routes: [
        GoRoute(path: 'trend/:tag', builder: (_, s) => TrendScreen(tag: s.pathParameters['tag']!, account: s.uri.queryParameters['account'])),
        _postRoute,
        _userRoute,
        _rasqAccountRoute,
        _rasqPostRoute,
        _relationalEventRoute,
        _webColumnRoute,
      ]),
    ]),
    StatefulShellBranch(routes: [GoRoute(path: Routes.vc, builder: (_, _) => const ScrollToTopScope(tab: RasqNavTab.vc, child: VcScreen()), routes: [_postRoute, _userRoute, _rasqAccountRoute, _rasqPostRoute, _relationalEventRoute, _webColumnRoute])]),
    StatefulShellBranch(routes: [GoRoute(path: Routes.notifications, builder: (_, _) => const ScrollToTopScope(tab: RasqNavTab.notifications, child: NotificationsScreen()), routes: [_postRoute, _userRoute, _rasqAccountRoute, _rasqPostRoute, _relationalEventRoute, _webColumnRoute, GoRoute(path: 'requests', builder: (_, _) => const FollowRequestsScreen())])]),
    StatefulShellBranch(routes: [
      GoRoute(path: Routes.dm, builder: (_, _) => const ScrollToTopScope(tab: RasqNavTab.dm, child: DmScreen()), routes: [
        GoRoute(path: 'room/:peerId', builder: (_, s) => DmRoomScreen(peerId: s.pathParameters['peerId']!, room: s.extra is DmRoom ? s.extra as DmRoom : null, branch: s.uri.queryParameters['branch'], all: s.uri.queryParameters['view'] == 'all')),
        _postRoute,
        _userRoute,
        _rasqAccountRoute,
        _rasqPostRoute,
        _relationalEventRoute,
        _webColumnRoute,
      ]),
    ]),
  ];

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.home,
    overridePlatformDefaultLocation: ref.watch(recordingModeProvider),
    refreshListenable: refresh,
    redirect: (context, state) {
      // 外から来たリンク (D-309): Android / iOS はリンクの全体(`rasq://child-safe/pair?code=…`)を場所として渡してくる。
      // チャイルドセーフのリンクはアプリの中の画面へ(コードは入れるだけで送らない)。ほかの `rasq://` は開かずホームへ。
      // 審査中の版の仮インポート (D-436): `rasq://dev-import?url=…` → インポートの画面に URL を入れるだけ(読み込みは押してから)。
      if (state.uri.scheme == reviewImportLinkScheme && state.uri.host == reviewImportLinkHost) return reviewImportDeepLinkLocation(state.uri);
      // Central の Web のページの「アプリで開く」(D-456): `rasq://astell/…` / `rasq://account/…` / `rasq://custom-invite/…`
      // → アプリの中の画面(rasq_links.dart)。チャイルドセーフより先に見る(あちらは `rasq://` を全部受けてホームへ寄せる)。
      final linked = rasqDeepLinkLocation(state.uri);
      if (linked != null) return linked;
      if (state.uri.path == Routes.openLink) {
        if (openLinkStartLocation(state.uri) case final start?) return start;
      }
      if (state.uri.path == Routes.emailLink) {
        if (emailLinkStartLocation(state.uri) case final start?) return start;
      }
      if (state.uri.scheme == childSafeLinkScheme) return childSafeDeepLinkLocation(state.uri) ?? Routes.home;
      final sessions = ref.read(sessionsProvider);
      final ledger = ref.read(rasqAccountsProvider);
      final loc = state.matchedLocation;
      if (sessions.isLoading || ledger.isLoading) return null; // keep splash until storage is read
      // チャイルドセーフ (D-307): 保護者が決めるまで(署名を確かめた制限が無いあいだ)は、設定待ちの画面だけ。
      // ログインし直すための画面(RASQ アカウント / 保護者のコード / 接続先)は開ける。
      final gate = ref.read(childGateProvider);
      if (gate.locked) {
        const whileLocked = {Routes.childSafePending, '${Routes.settings}/account-login', '${Routes.settings}/account-reset', '${Routes.settings}/server', Routes.childSafeLogin};
        return whileLocked.contains(loc) ? null : Routes.childSafePending;
      }
      if (loc == Routes.childSafePending) return Routes.home;
      final blocked = gate.routeBlockReason(loc);
      if (blocked != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(rootMessengerKeyProvider).currentState
          ?..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(blocked))));
        return Routes.home;
      }
      return entryRedirect(
        loc: loc,
        loggedIn: sessions.value?.isLoggedIn ?? false,
        ledger: ledger.value,
        signedInCentral: ref.read(centralSignedInAccountIdsProvider),
      );
    },
    routes: [
      ShellRoute(
        navigatorKey: appNavigatorKey,
        builder: (context, state, child) => AppOverlayRoot(child: child),
        routes: [
          if (rasqUltraLowResource)
            StatefulShellRoute(
              key: tabsKey,
              builder: buildTabs,
              branches: branches,
              navigatorContainerBuilder: (_, shell, children) => children[shell.currentIndex],
            )
          else
            StatefulShellRoute.indexedStack(key: tabsKey, builder: buildTabs, branches: branches),
          // Full-screen pages above the tab shell (ページヘッダー: 戻る＋タイトル＋…),
          // still below the OverlayHost.
          ShellRoute(
            navigatorKey: settingsNavigatorKey,
            builder: (context, state, child) => SettingsNavigationShell(
              location: state.uri,
              tabIndex: tabsKey.currentState?.currentIndex ?? RasqNavTab.home.index,
              onTabSelected: (index) {
                final tabs = tabsKey.currentState;
                if (tabs == null) {
                  context.go(RasqNavTab.values[index].path);
                } else {
                  tabs.goBranch(index);
                }
              },
              child: child,
            ),
            routes: [
              GoRoute(path: Routes.settings, builder: (_, _) => const SettingsLandingScreen(), routes: [
                GoRoute(path: 'user-actions', builder: (_, _) => const UserActionConfigScreen()),
                GoRoute(path: 'cache', builder: (_, _) => const CacheScreen()),
                GoRoute(path: 'mute-block', builder: (_, s) => MuteBlockScreen(notifications: s.uri.queryParameters['mute'] == 'notifications')),
                GoRoute(path: 'dsl/:area', builder: (_, state) => SettingsDslScreen(area: state.pathParameters['area']!)),
                GoRoute(path: 'section/:id', builder: (_, s) => SettingsSectionScreen(sectionId: s.pathParameters['id']!)),
                // その他の設定 → 投稿コンポーザー (D-131)。
                GoRoute(path: 'composer', builder: (_, _) => const ComposerSettingsScreen()),
                GoRoute(path: 'server', builder: (_, _) => const BackendSettingsScreen()),
                GoRoute(path: 'legal', builder: (_, _) => const LegalScreen()),
                GoRoute(path: 'bug-report', builder: (_, _) => const BugReportScreen()),
                GoRoute(path: 'community-tags', builder: (_, _) => const CommunityTagScreen()),
                GoRoute(path: 'notify-token', builder: (_, _) => const NotifyTokenScreen()),
                // アクセストークンの管理 (D-617) と、RASQ 向けの別の鍵を取る画面 (D-618)。
                GoRoute(path: 'tokens', builder: (_, _) => const TokensScreen(), routes: [
                  GoRoute(path: ':key', builder: (_, s) => AccountTokensScreen(accountKey: s.pathParameters['key']!)),
                ]),
                GoRoute(path: 'sns-diagnostics', builder: (_, _) => const SnsDiagnosticsScreen()),
                GoRoute(path: 'web-login', builder: (_, _) => const WebLoginSettingsScreen()),
                // 検索 / トレンドの CDN (D-620)。
                GoRoute(path: 'search-cdn', builder: (_, _) => const SearchCdnScreen()),
                GoRoute(path: 'rasq-key/:key', builder: (_, s) => RasqKeyScreen(accountKey: s.pathParameters['key']!)),
                GoRoute(path: 'rasq-profile', builder: (_, _) => const RasqProfileEditScreen()),
                // 過去の投稿のアーカイブ (D-939): 書き出し(既定)と、自分だけに見える取っておき。
                GoRoute(path: 'rasq-archive', builder: (_, _) => const RasqPostArchiveScreen()),
                GoRoute(path: 'rasq-verify/:key', builder: (_, s) => RasqSnsVerifyScreen(accountKey: s.pathParameters['key']!)),
                GoRoute(path: 'rasq-keybase', builder: (_, _) => const RasqKeybaseScreen()),
                GoRoute(path: 'security', builder: (_, _) => const AccountSecurityScreen()),
                // 招待コード (D-548): 通った利用者が出す。
                GoRoute(path: 'invites', builder: (_, _) => const RasqInvitesScreen()),
                GoRoute(path: 'account-login', builder: (_, _) => const AccountLoginScreen()),
                // パスワードの再設定 (D-419)。`?email=` = ログインの画面で入れていたメール。閉じるとメールを返す。
                GoRoute(
                    path: 'account-reset',
                    builder: (_, s) => AccountResetScreen(initialEmail: s.uri.queryParameters['email'], initialCode: s.extra is AccountResetPrefill ? (s.extra! as AccountResetPrefill).code : null)),
                GoRoute(path: 'learning', builder: (_, _) => const LearningScreen()),
                GoRoute(path: 'emom', builder: (_, _) => const EmomThresholdScreen()),
                GoRoute(path: 'columns', builder: (_, _) => const ColumnLayoutScreen()),
                GoRoute(path: 'language', builder: (_, _) => const LanguageSettingsScreen()),
                GoRoute(path: 'launcher-icon', builder: (_, _) => const LauncherIconScreen()),
                for (final guide in SystemVideoGuide.values)
                  GoRoute(path: 'system-guide/${guide.asset}', builder: (_, _) => SystemVideoGuideScreen(guide: guide)),
                GoRoute(path: 'quick-emoji', builder: (_, _) => const QuickEmojiSettingsScreen()),
                GoRoute(path: 'theme', builder: (_, _) => const ThemeSettingsScreen()),
                GoRoute(path: 'theme-muted', builder: (_, _) => const MutedThemesScreen()),
                // プラグインボタン (D-210): 宣言されたボタン / 束ねる閾値。
                GoRoute(path: 'actionbar-plugins', builder: (_, _) => const ActionBarPluginsScreen()),
              ]),
            ],
          ),
          GoRoute(path: '/rasq-post/:id', parentNavigatorKey: appNavigatorKey, builder: (_, s) => RasqPostScreen(postId: s.pathParameters['id']!)),
          GoRoute(path: '/rasq-post/:id/reactions', parentNavigatorKey: appNavigatorKey, builder: (_, s) => RasqReactionsScreen(postId: s.pathParameters['id']!)),
          GoRoute(path: '/rasq/:handle', parentNavigatorKey: appNavigatorKey, builder: (_, s) => RasqAccountPageScreen(handle: s.pathParameters['handle']!, fromSns: s.uri.queryParameters['from'])),
          // フォロー中 / フォロワー (D-929)。
          GoRoute(path: '/rasq/:handle/follows', parentNavigatorKey: appNavigatorKey, builder: (_, s) => RasqFollowsScreen(handle: s.pathParameters['handle']!, initialFollowers: s.uri.queryParameters['tab'] == 'followers')),
          GoRoute(path: Routes.guestBundle, parentNavigatorKey: appNavigatorKey, builder: (_, s) => GuestBundlePageScreen(recordId: s.uri.queryParameters['id'] ?? RasqAccountsNotifier.localId)),
          GoRoute(path: Routes.bundleQr, parentNavigatorKey: appNavigatorKey, builder: (_, s) => BundleQrScreen(accounts: bundleAccountsOfQr(Uri(scheme: 'rasq', host: bundleQrLinkHost, queryParameters: {'a': s.uri.queryParametersAll['a'] ?? const <String>[]}).toString()))),
          GoRoute(path: '/rasq-collections/:ref', parentNavigatorKey: appNavigatorKey, builder: (_, s) => RasqCollectionScreen(idOrCode: s.pathParameters['ref']!)),
          GoRoute(path: Routes.profileEdit, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const ProfileEditScreen()),
          GoRoute(path: Routes.rai, parentNavigatorKey: appNavigatorKey, builder: (_, s) => rasqUltraLowResource ? const _UltraLowUnavailable() : RaiHomeScreen(ask: s.uri.queryParameters['ask'] == '1',
            mode: s.uri.queryParameters['mode'] == 'instruction' ? RaiMode.instruction : RaiMode.assistant,
            launch: s.extra is RaiLaunch ? s.extra as RaiLaunch : switch (s.uri.queryParameters['text']) {
              final String t when t.isNotEmpty && t.length <= raiRedirectLimit => RaiLaunch(t), _ => null,
            }), routes: [
            GoRoute(path: 'achievements', parentNavigatorKey: appNavigatorKey, builder: (_, _) => rasqUltraLowResource ? const _UltraLowUnavailable() : const RaiAchievementsScreen()),
          ]),
          GoRoute(path: Routes.bookmarks, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const BookmarksScreen()),
          GoRoute(path: Routes.devicePlans, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const DevicePlansScreen()),
          // タブ外(リスト/クリップ/設定などアプリ直下のページ)から開く
          // 投稿/ユーザー/トレンドの複製ルート (D-038)。タブ配下の同ルートを
          // タブ外から push すると StatefulShellRoute のページキーが二重に
          // なって `!keyReservation.contains(key)` で落ちるため、こちらへ。
          GoRoute(path: '/post/:id', parentNavigatorKey: appNavigatorKey, builder: (_, s) => PostDetailScreen(postId: s.pathParameters['id']!, initial: s.extra is Post ? s.extra as Post : null), routes: [
            GoRoute(path: 'reactions', parentNavigatorKey: appNavigatorKey, builder: (_, s) => ReactionsScreen(postId: s.pathParameters['id']!, initial: s.extra is Post ? s.extra as Post : null)),
          ]),
          GoRoute(path: '/user/:id', parentNavigatorKey: appNavigatorKey, builder: (_, s) => UserPageScreen(userId: s.pathParameters['id']!, initial: s.extra is UserSummary ? s.extra as UserSummary : null, account: s.uri.queryParameters['account']), routes: [
            GoRoute(
              path: 'follows',
              parentNavigatorKey: appNavigatorKey,
              builder: (_, s) => FollowsScreen(userId: s.pathParameters['id']!, initialFollowers: s.uri.queryParameters['tab'] == 'followers', user: s.extra is UserSummary ? s.extra as UserSummary : null, account: s.uri.queryParameters['account']),
            ),
          ]),
          GoRoute(
            path: Routes.emailLink,
            parentNavigatorKey: appNavigatorKey,
            builder: (_, s) => EmailLinkScreen(key: ValueKey(s.uri.fragment), fragment: s.uri.fragment),
          ),
          GoRoute(
            path: Routes.openLink,
            parentNavigatorKey: appNavigatorKey,
            builder: (_, s) => OpenLinkScreen(key: ValueKey(s.uri.fragment), fragment: s.uri.fragment),
          ),
          GoRoute(path: '/trend/:tag', parentNavigatorKey: appNavigatorKey, builder: (_, s) => TrendScreen(tag: s.pathParameters['tag']!, account: s.uri.queryParameters['account'])),
          // ノードプログラミング (D-090): TL/トレンド/投稿先のカスタマイズ。
          GoRoute(path: '/nodes/:scope', parentNavigatorKey: appNavigatorKey, builder: (_, s) => NodeEditorScreen(scope: Uri.decodeComponent(s.pathParameters['scope']!))),
          // TL カスタマイズの簡略版 (D-121): コンポーネント積み → グラフに
          // コンパイル。TL の歯車はこちらへ(キャンバスは一旦無効化)。
          GoRoute(path: '/tlconfig/:scope', parentNavigatorKey: appNavigatorKey, builder: (_, s) => TimelineConfigScreen(scope: Uri.decodeComponent(s.pathParameters['scope']!))),
          if (rasqUltraLowResource)
            GoRoute(path: '/tlconfig/tiny/:id', parentNavigatorKey: appNavigatorKey, builder: (_, s) {
              final id = s.pathParameters['id']!;
              return TinyTimelineConfigScreen(kind: s.extra is TimelineKind ? s.extra! as TimelineKind : TimelineKind(id, id));
            }),
          // 投稿先のカスタマイズ (D-126): 完全に別ページ(戻るで 1 つ前へ)。
          GoRoute(path: Routes.composerConfig, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const ComposerConfigScreen()),
          GoRoute(path: '/clips/detail', parentNavigatorKey: appNavigatorKey, builder: (_, state) => ClipTimelineScreen(clip: state.extra! as ClipInfo)),
          GoRoute(path: Routes.relationalEvent, parentNavigatorKey: appNavigatorKey, builder: (_, state) => RelationalEventScreen(event: state.extra! as ConversationEvent)),
          GoRoute(path: Routes.webColumn, parentNavigatorKey: appNavigatorKey, builder: (_, state) => WebColumnScreen(session: state.extra! as WebColumnSession)),
          GoRoute(path: '/feeds/:uri', parentNavigatorKey: appNavigatorKey, builder: (_, s) => FeedTimelineScreen(uri: Uri.decodeComponent(s.pathParameters['uri']!), info: s.extra is FeedInfo ? s.extra as FeedInfo : null)),
          GoRoute(path: Routes.lists, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const ListsScreen(), routes: [
            GoRoute(path: 'import', parentNavigatorKey: appNavigatorKey, builder: (_, _) => const ListImportScreen()),
            GoRoute(path: ':id', parentNavigatorKey: appNavigatorKey, builder: (_, s) => ListDetailScreen(listId: s.pathParameters['id']!, info: s.extra is UserListInfo ? s.extra as UserListInfo : null)),
          ]),
          GoRoute(
            path: Routes.viewer,
            parentNavigatorKey: appNavigatorKey,
            pageBuilder: (_, s) {
              // 並び付き (D-565: 投稿をまたいでスワイプ) / 投稿と番号だけ(これまでの形)。
              final x = switch (s.extra) {
                MediaViewerArgs a => a,
                ({Post post, int index}) r => MediaViewerArgs(post: r.post, index: r.index),
                _ => throw ArgumentError('viewer: extra ${s.extra.runtimeType}'),
              };
              return CustomTransitionPage(child: MediaViewerScreen(post: x.post, initialIndex: x.index, sequence: x.sequence), transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child));
            },
          ),
          GoRoute(
            path: Routes.imageViewer,
            parentNavigatorKey: appNavigatorKey,
            pageBuilder: (_, s) {
              final x = s.extra as ({Uri url, String? title});
              return CustomTransitionPage(child: ProfileImageViewerScreen(url: x.url, title: x.title), transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child));
            },
          ),
          // 添付の加工 (D-173): pro_image_editor(基本)→ プラグインへバイパス。
          GoRoute(
            path: Routes.mediaEditorPro,
            parentNavigatorKey: appNavigatorKey,
            pageBuilder: (_, s) => CustomTransitionPage(child: rasqUltraLowResource ? const _UltraLowUnavailable() : ProMediaEditorScreen(args: s.extra! as ProMediaEditorArgs), transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child)),
          ),
          GoRoute(path: Routes.plusEdit, parentNavigatorKey: appNavigatorKey, builder: (_, s) {
            if (rasqUltraLowResource) return const _UltraLowUnavailable();
            final a = s.extra as PlusEditArgs?;
            return PlusEditScreen(bytes: a?.bytes, name: a?.name ?? 'video.mp4', project: a?.project, deferExport: a?.defer ?? false, importLayers: a?.layers ?? const [], importReference: a?.reference, importOverlay: a?.overlay, backToEditor: a?.backToEditor ?? false);
          }),
          GoRoute(path: Routes.catalog, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const CatalogScreen()),
          // プラグインストア (M4 / D-120)。
          GoRoute(path: Routes.store, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const StoreHomeScreen()),
          GoRoute(path: '/store/story/:id', parentNavigatorKey: appNavigatorKey, builder: (_, s) => StoreStoryScreen(id: s.pathParameters['id']!, story: s.extra is StoreStory ? s.extra as StoreStory : null)),
          GoRoute(path: Routes.storeInstalled, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const InstalledPluginsScreen()),
          GoRoute(path: Routes.storeManage, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const StoreManageScreen()),
          GoRoute(path: Routes.storeUpdateSettings, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const PluginUpdateSettingsScreen()),
          GoRoute(path: Routes.storeUpdateLog, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const PluginUpdateLogScreen()),
          GoRoute(path: '/store/manage/versions/:id', parentNavigatorKey: appNavigatorKey, builder: (_, s) => PluginVersionsScreen(pluginId: s.pathParameters['id']!)),
          GoRoute(path: Routes.customPlugins, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const CustomPluginsScreen()),
          GoRoute(path: pluginDemoLocation, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const PluginDemoScreen()),
          GoRoute(path: snsPluginDemoLocation, parentNavigatorKey: appNavigatorKey, builder: (_, s) => PluginDemoScreen(sns: true, snsPluginId: s.uri.queryParameters['plugin'])),
          GoRoute(
              path: '/custom/page/:id',
              parentNavigatorKey: appNavigatorKey,
              // 入れ物を取る関数などを持つ引数は extra で(RASQ のページの自作プラグイン、D-446)。
              builder: (_, s) => CustomPageScreen(key: ValueKey(s.uri.toString()), args: s.extra is CustomPageArgs ? s.extra as CustomPageArgs : CustomPageArgs.fromState(Uri.decodeComponent(s.pathParameters['id']!), s.uri.queryParameters))),
          GoRoute(path: '/swing', parentNavigatorKey: appNavigatorKey, builder: (_, s) => SwingViewerScreen(startAuthor: s.uri.queryParameters['author'], mine: s.uri.queryParameters['mine'] == '1')),
          GoRoute(path: Routes.swingNew, parentNavigatorKey: appNavigatorKey, builder: (_, s) => rasqUltraLowResource ? const _UltraLowUnavailable() : SwingComposerScreen(draft: s.extra is SwingDraft ? s.extra as SwingDraft : null)),
          GoRoute(path: '/custom/invite/:code', parentNavigatorKey: appNavigatorKey, builder: (_, s) => CustomInviteScreen(code: Uri.decodeComponent(s.pathParameters['code']!))),
          GoRoute(path: '/astell/:ref', parentNavigatorKey: appNavigatorKey, builder: (_, s) => AstellOpenScreen(roomRef: s.pathParameters['ref']!)),
          GoRoute(
              path: '/rasq-page/:handle/:id',
              parentNavigatorKey: appNavigatorKey,
              builder: (_, s) => RasqMdPageScreen(handle: Uri.decodeComponent(s.pathParameters['handle']!), id: Uri.decodeComponent(s.pathParameters['id']!), isMine: s.uri.queryParameters['mine'] == '1')),
          GoRoute(
              path: '/rasq-page-edit/:id',
              parentNavigatorKey: appNavigatorKey,
              builder: (_, s) => RasqMdPageEditorScreen(id: Uri.decodeComponent(s.pathParameters['id']!), published: s.extra is RasqMdPage ? s.extra as RasqMdPage : null)),
          GoRoute(path: '/store/search', parentNavigatorKey: appNavigatorKey, builder: (_, s) => StoreSearchScreen(initialQuery: s.uri.queryParameters['q'] ?? '')),
          GoRoute(
              path: '/store/installed/:id',
              parentNavigatorKey: appNavigatorKey,
              builder: (_, s) => InstalledPluginScreen(pluginId: Uri.decodeComponent(s.pathParameters['id']!))),
          GoRoute(
              path: '/store/plugin/:id',
              parentNavigatorKey: appNavigatorKey,
              builder: (_, s) => PluginPageScreen(pluginId: Uri.decodeComponent(s.pathParameters['id']!))),
          GoRoute(
              path: '/store/plugin/:id/reviews',
              parentNavigatorKey: appNavigatorKey,
              builder: (_, s) => ReviewTimelineScreen(pluginId: Uri.decodeComponent(s.pathParameters['id']!))),
          GoRoute(path: Routes.wasmDev, parentNavigatorKey: appNavigatorKey, builder: (_, s) => WasmPluginScreen(initialUrl: s.uri.queryParameters['url'])),
          GoRoute(path: Routes.onboarding, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const OnboardingScreen(), routes: [
            // `?return=1` = オンボーディングの外から作る (D-419): 作れたら台帳の行を返して元の画面へ。
            GoRoute(path: 'account', parentNavigatorKey: appNavigatorKey, builder: (_, s) => OnboardingAccountScreen(standalone: s.uri.queryParameters['return'] == '1')),
            GoRoute(path: 'terms', parentNavigatorKey: appNavigatorKey, builder: (_, s) => OnboardingTermsScreen(draft: s.extra is OnboardingDraft ? s.extra as OnboardingDraft : null)),
            GoRoute(path: 'sns', parentNavigatorKey: appNavigatorKey, builder: (_, _) => const OnboardingSnsScreen()),
          ]),
          GoRoute(path: Routes.snsDiscover, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const SnsDiscoverScreen(), routes: [
            // `?glimpse=1` = 画面の読み取りの通知をタップして開いた (D-415): 開いたらすぐ 3 秒読み取る(ダミー)。
            // `?glimpse=done&id=…` = Android で読み取り終えた (D-416): そのコマを送る。
            GoRoute(
                path: 'content',
                parentNavigatorKey: appNavigatorKey,
                builder: (_, s) => DiscoverContentScreen(
                    initial: s.extra is DiscoverCapture ? s.extra as DiscoverCapture : null,
                    drop: s.extra is DiscoverDrop ? s.extra as DiscoverDrop : null,
                    startGlimpse: s.uri.queryParameters['glimpse'] == '1',
                    glimpseResultId: s.uri.queryParameters['glimpse'] == 'done' && isValidGlimpseId(s.uri.queryParameters['id']) ? s.uri.queryParameters['id'] : null)),
            GoRoute(path: 'browse', parentNavigatorKey: appNavigatorKey, builder: (_, s) => DiscoverBrowseScreen(query: s.uri.queryParameters['q'] ?? '')),
            GoRoute(path: 'people', parentNavigatorKey: appNavigatorKey, builder: (_, s) => DiscoverPeopleScreen(initialQuery: s.uri.queryParameters['q'])),
            GoRoute(path: 'export', parentNavigatorKey: appNavigatorKey, builder: (_, s) => DiscoverExportScreen(drop: s.extra is DiscoverDrop ? s.extra as DiscoverDrop : null)),
            GoRoute(path: 'qr', parentNavigatorKey: appNavigatorKey, builder: (_, s) => DiscoverQrScreen(drop: s.extra is DiscoverDrop ? s.extra as DiscoverDrop : null)),
            GoRoute(path: 'history', parentNavigatorKey: appNavigatorKey, builder: (_, _) => const DiscoverHistoryScreen()),
            GoRoute(path: 'account/:handle', parentNavigatorKey: appNavigatorKey, builder: (_, s) => RasqAccountPageScreen(handle: s.pathParameters['handle']!)),
            GoRoute(path: 'ask', parentNavigatorKey: appNavigatorKey, builder: (_, s) => DiscoverAskScreen(initialText: s.uri.queryParameters['q'])),
          ]),
          // ログインのあとのオンボーディング (D-831〜D-835)。
          GoRoute(path: Routes.onboardingPersonalize, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const OnboardingPersonalizeScreen()),
          // RASQ の機能の紹介 (D-471)。
          GoRoute(
              path: Routes.featureTour,
              parentNavigatorKey: appNavigatorKey,
              builder: (_, s) => FeatureTourScreen(canSkip: s.uri.queryParameters['skip'] == '1', again: s.uri.queryParameters['again'] == '1')),
          // オンボーディングからも、サイドバーの RASQ アカウント FOW からも開く (D-405)。
          GoRoute(path: Routes.onboardingShowcase, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const OnboardingShowcaseScreen()),
          GoRoute(path: Routes.serverSignup, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const ServerSignupScreen()),
          // 前の登録ページ (D-405) は D-419 で外した: オンボーディング v2 の ① のページ(元へ戻る形)へ回す。
          GoRoute(path: Routes.rasqRegister, parentNavigatorKey: appNavigatorKey, redirect: (_, _) => rasqCreateAccountLocation),
          // チャイルドセーフ (D-307)。
          GoRoute(path: Routes.childSafe, parentNavigatorKey: appNavigatorKey, builder: (_, _) => const ChildSafeHubScreen(), routes: [
            GoRoute(path: 'guardian', parentNavigatorKey: appNavigatorKey, builder: (_, _) => const GuardianScreen(), routes: [
              GoRoute(path: ':handle', parentNavigatorKey: appNavigatorKey, builder: (_, s) => GuardianChildScreen(handle: Uri.decodeComponent(s.pathParameters['handle']!))),
            ]),
            // `?code=` = リンク(QR)から開いたとき (D-309)。
            GoRoute(path: 'pair', parentNavigatorKey: appNavigatorKey, builder: (_, s) => ChildPairScreen(initialCode: s.uri.queryParameters['code'])),
            GoRoute(path: 'login', parentNavigatorKey: appNavigatorKey, builder: (_, s) => ChildLoginScreen(initialCode: s.uri.queryParameters['code'])),
            GoRoute(path: 'pending', parentNavigatorKey: appNavigatorKey, builder: (_, _) => const ChildSafePendingScreen()),
          ]),
          GoRoute(
            path: Routes.login,
            parentNavigatorKey: appNavigatorKey,
            builder: (_, _) => const LoginScreen(),
            routes: [
              GoRoute(path: 'misskey', parentNavigatorKey: appNavigatorKey, builder: (_, s) => MisskeyLoginScreen(host: s.uri.queryParameters['host'])),
              GoRoute(path: 'mastodon', parentNavigatorKey: appNavigatorKey, builder: (_, s) => MastodonLoginScreen(host: s.uri.queryParameters['host'])),
              GoRoute(path: 'bluesky', parentNavigatorKey: appNavigatorKey, builder: (_, _) => const BlueskyLoginScreen(), routes: [
                GoRoute(path: 'handle', parentNavigatorKey: appNavigatorKey, builder: (_, s) => BlueskyHandleScreen(host: s.uri.queryParameters['host'] ?? '')),
              ]),
              GoRoute(path: 'mixi2', parentNavigatorKey: appNavigatorKey, builder: (_, _) => const Mixi2LoginScreen()),
            ],
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// 古いブックマークや既存のメニューから来ても、その場から戻れるようにする。
class _UltraLowUnavailable extends StatelessWidget {
  const _UltraLowUnavailable();

  @override
  Widget build(BuildContext context) {
    final japanese = Localizations.localeOf(context).languageCode == 'ja';
    return Scaffold(
      appBar: AppBar(leadingWidth: windowAwareLeadingWidth(context), leading: AvoidWindowControls(child: BackButton(onPressed: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(Routes.home);
        }
      }))),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(japanese ? '極低リソース版ではこの機能を利用できません。' : 'This feature is unavailable in RASQ Lite.'),
        ),
      ),
    );
  }
}
