// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get achievementsTitle => 'Misskey の実績';

  @override
  String get achievementsShow => '実績と獲得通知を表示';

  @override
  String get achievementsEmpty => 'このアカウントの解除済み実績はまだありません';

  @override
  String get achievementsUnlocked => '実績を獲得しました';

  @override
  String get achievementsLogin => 'ログインがありました';

  @override
  String get achievementsToken => 'アクセストークンが作成されました';

  @override
  String get achievementsWeb => 'Web 版で確認';

  @override
  String get achievementsReadError => '実績を読み込めませんでした';

  @override
  String get achievementsClaimError =>
      '実績を同期できませんでした。Misskey のアカウント書き込み権限を確認してください。';

  @override
  String get achievementsOpenError => 'ブラウザーを開けませんでした';

  @override
  String get achievementsDate => '獲得日時';

  @override
  String get achievementsServer => 'サーバー';

  @override
  String get achievementsId => '実績 ID';

  @override
  String achievementsMilestone(String kind, String id, String n) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'notes': 'ノートを$n件投稿',
      'login': '通算$n日ログイン',
      'following': '$n人をフォロー',
      'followers': 'フォロワーが$n人に到達',
      'passedSinceAccountCreated': 'アカウント開設から$n周年',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String achievementsCondition(String kind, String id) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'noteClipped1': '初めてノートをクリップ',
      'noteFavorited1': '初めてお気に入りに追加',
      'myNoteFavorited1': '自分のノートが初めてお気に入りに',
      'profileFilled': 'プロフィールを記入',
      'markedAsCat': 'プロフィールで猫を選択',
      'collectAchievements30': '実績を30個集める',
      'viewAchievements3min': '実績一覧を続けて3分見る',
      'iLoveMisskey': 'Misskey への愛をノートに書く',
      'foundTreasure': '隠された宝を発見',
      'client30min': 'クライアントを30分開く',
      'client60min': 'クライアントを60分開く',
      'noteDeletedWithin1min': '投稿後1分以内にノートを削除',
      'postedAtLateNight': '午前0〜3時台に投稿',
      'postedAt0min0sec': '正時ちょうどに投稿',
      'selfQuote': '自分のノートを引用',
      'htl20npm': 'ホームに1分20件を超えるノートが流れる',
      'viewInstanceChart': 'サーバーのチャートを見る',
      'outputHelloWorldOnScratchpad': 'スクラッチパッドで Hello World を出力',
      'open3windows': 'ウィンドウを3枚開く',
      'driveFolderCircularReference': 'ドライブでフォルダーを自分の下へ移そうとする',
      'reactWithoutRead': '100文字以上のノートに投稿後3秒以内でリアクション',
      'clickedClickHere': '隠しリンクをクリック',
      'justPlainLucky': '抽選で実績を獲得',
      'setNameToSyuilo': '表示名を syuilo にする',
      'loggedInOnBirthday': '誕生日にログイン',
      'loggedInOnNewYearsDay': '元日にログイン',
      'cookieClicked': 'クッキーをクリック',
      'brainDiver': 'Brain Diver のリンクを投稿',
      'smashTestNotificationButton': '短時間に通知テストを繰り返す',
      'tutorialCompleted': 'チュートリアルを最後まで進める',
      'bubbleGameExplodingHead': 'バブルゲームで最大サイズを作る',
      'bubbleGameDoubleExplodingHead': '最大サイズのバブルを同時に2つ作る',
      'other': '$id',
    });
    return '$_temp0';
  }

  @override
  String get admissionBannerText => '審査中です。公開機能のみ制限中です。';

  @override
  String get admissionRejectedMessage => '登録が承認されませんでした。公開機能は使えません';

  @override
  String get admissionBannerClose => '閉じる';

  @override
  String get admissionWaitCapacity => '登録枠が埋まっているため順番待ちです';

  @override
  String admissionWaitCapacityPosition(int position) {
    return '登録枠が埋まっているため順番待ちです(目安: $position 番目)';
  }

  @override
  String get admissionWaitInvite => '招待コードを入れると審査に進みます';

  @override
  String get admissionCodeLabel => '招待コード';

  @override
  String get admissionCodeSubmit => '送る';

  @override
  String get admissionCodeAccepted => '招待コードを受け付けました。審査が通るまでお待ちください';

  @override
  String get admissionCodeUnknown => '招待コードが見つかりません。';

  @override
  String get admissionCodeExpired => 'この招待コードは期限が切れています';

  @override
  String get admissionCodeUsedUp => 'この招待コードは利用上限に達しています';

  @override
  String get admissionCodeRevoked => 'この招待コードは無効です';

  @override
  String admissionCodeFailed(String error) {
    return '招待コードを送れませんでした: $error';
  }

  @override
  String get admissionCodeNotWaitlisted => 'いまは招待コードを入れる必要はありません';

  @override
  String get adsShowLess => '表示頻度を下げる';

  @override
  String get adsShowLessDone => 'この広告の表示頻度を下げました';

  @override
  String get adsLabel => '広告';

  @override
  String adsLabelWithHost(String host) {
    return '広告 · $host';
  }

  @override
  String get adsMenu => '広告のメニュー';

  @override
  String get adsOpen => '広告を開く';

  @override
  String get appNavPostTitle => '投稿';

  @override
  String get appNavReactionsTitle => 'リアクション';

  @override
  String get appNavFollowersTitle => 'フォロワー';

  @override
  String get appNavFollowingTitle => 'フォロー中';

  @override
  String get appNavShortcutSearch => '検索';

  @override
  String get appNavShortcutNewPost => '新しいポスト';

  @override
  String get appNavShortcutNewMessage => 'メッセージを作成';

  @override
  String get appNavShortcutAskRai => 'RAiと探す';

  @override
  String get appNavShortcutGuardianPending => '保護者が設定を決めるまで使えません';

  @override
  String get appNavShortcutLoginHint => 'SNS アカウントにログインすると使えます';

  @override
  String get appNavMenuHideTabs => 'タブを一時的にしまう';

  @override
  String get appNavMenuShowTabs => 'タブを再表示';

  @override
  String appNavMenuLastTrend(String tag) {
    return '最後に開いたトレンド #$tag へ';
  }

  @override
  String get appNavMenuAstellNotifyOff => 'ASTell の通知を切る';

  @override
  String get appNavMenuAstellNotifyOn => 'ASTell の通知を入れる';

  @override
  String get appNavMenuAstellCreate => 'ルームを作成';

  @override
  String get appNavMenuAstellSearch => 'トレンド ASTell を検索';

  @override
  String get atmosThreadCaption => 'プロモーション · このスレッドだけのテーマ';

  @override
  String get atmosPromotion => 'プロモーション';

  @override
  String get avatarFrameLabel => 'フレーム';

  @override
  String get avatarFrameNone => 'アイコンフレームなし';

  @override
  String avatarFrameSome(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'アイコンフレーム $count つ',
    );
    return '$_temp0';
  }

  @override
  String get avatarFrameChange => '選ぶ';

  @override
  String get avatarFrameTitle => 'アイコンフレーム';

  @override
  String get avatarFrameCancel => 'キャンセル';

  @override
  String get avatarFrameSave => '決定';

  @override
  String avatarFrameLoadFailed(String error) {
    return 'フレームを読み込めませんでした: $error';
  }

  @override
  String get avatarFrameEmpty => 'このサーバーには選べるフレームがありません';

  @override
  String get avatarFrameAdjust => '位置と向き';

  @override
  String get avatarFrameAngle => '回転';

  @override
  String get avatarFrameOffsetX => '横';

  @override
  String get avatarFrameOffsetY => '縦';

  @override
  String get avatarFrameFlip => '左右を反転';

  @override
  String get avatarFrameRemove => 'フレームを外す';

  @override
  String avatarFrameCount(int count, int max) {
    return '$count / $max 個(押すと選ぶ・もう一度押すと位置を直す / 外す)';
  }

  @override
  String get backendOauthReturnToApp =>
      'ブラウザで許可したあと、アプリに戻ってきてください(ブラウザの「RASQ を開く」を押すと戻れます)。';

  @override
  String get backendOauthNoToken => 'アクセストークンを取得できませんでした';

  @override
  String backendOauthServerRequired(String service) {
    return '$service のログインには RASQ サーバーが必要です。設定 →「RASQ サーバー」で接続先を設定してください。';
  }

  @override
  String get backendOauthNoUrl => '認証 URL を取得できませんでした';

  @override
  String get backendOauthHint => 'ブラウザで許可したら、アプリに戻って「認証を確認」を押してください。';

  @override
  String backendResponseTooLarge(int maxBytes) {
    return '応答が大きすぎます($maxBytes bytes を超えています)';
  }

  @override
  String get backendSecurityPasswordlessRemoved =>
      'メールコードのみのログインは終了しました。ハンドル(またはメール)とパスワードでログインしてください';

  @override
  String get backendSecuritySecondFactor => 'メールに届いた確認コードを入れてください';

  @override
  String get backendSecurityTooMany => '試行回数が多すぎます。しばらくしてからお試しください';

  @override
  String get backendSecurityNoMail => 'このサーバーは、メールを送れる設定になっていません';

  @override
  String get backendSecurityEmailUsed => 'このメールアドレスは、ほかのアカウントで使われています';

  @override
  String get backendSecurityBadCredentials => 'ハンドル(メール)かパスワードが違います';

  @override
  String get backendSecurityBadCode => 'コードが違うか、期限が切れています';

  @override
  String get backendSecurityShortPassword => 'パスワードは 8 文字以上にしてください';

  @override
  String get backendSecurityBadEmail => 'メールアドレスの形が正しくありません';

  @override
  String get backendSecurityWrongPassword => 'いまのパスワードが違います';

  @override
  String get backendSecurityNoPassword =>
      'パスワード未設定のアカウントです。メールに届く確認コードで認証してください';

  @override
  String get backendSecurityConfirmRequired => '現在のパスワードかメールの確認コードが必要です';

  @override
  String get backendRoomClosed => 'ルームに入れません';

  @override
  String get backendRoomForbidden => 'このアカウントではルームに参加できません';

  @override
  String backendRoomConnectFailed(String error) {
    return 'ルームに接続できませんでした: $error';
  }

  @override
  String get backendPaidFeaturesDisabled => '公開テストでは有料プラグインは使えません';

  @override
  String get backendAgeTeen => '13〜15 歳';

  @override
  String get backendAgeUpperTeen => '16〜17 歳';

  @override
  String get backendAgeAdult => '18 歳以上';

  @override
  String get backendNoToken => 'ORGATE がトークンを返しませんでした';

  @override
  String get backendTileAuto => '自動';

  @override
  String get backendTileShow => '表示';

  @override
  String get backendTileHide => '非表示';

  @override
  String get backendVerifiedKeybase => 'Keybase の証明で確認済み';

  @override
  String get backendVerifiedProfile => 'プロフィールで確認済み';

  @override
  String get backendAudioFileName => '音声';

  @override
  String get backendServerNotConfigured => 'RASQ サーバーの接続先が未設定です';

  @override
  String backendServerError(int status) {
    return 'サーバーエラー ($status)';
  }

  @override
  String get backendCollectionList => 'リスト';

  @override
  String get backendCollectionClip => 'クリップ';

  @override
  String get bookmarksRemoved => 'ブックマークを外しました';

  @override
  String bookmarksRemoveFailed(String error) {
    return '外せませんでした: $error';
  }

  @override
  String get bookmarksTitle => 'ブックマーク';

  @override
  String get bookmarksRetry => '再読み込み';

  @override
  String get bookmarksEmptyTitle => 'ブックマークはありません';

  @override
  String get bookmarksEmptyHint => '投稿の 🔖、クリップに追加、ASTell のしおりで集められます';

  @override
  String get bookmarksEmptyNoSnsHint =>
      'このサービスにブックマークはありません。投稿の 🔖 長押しで RASQ クリップに追加できます';

  @override
  String get bookmarksClips => 'クリップ';

  @override
  String bookmarksClipCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
    );
    return '$_temp0';
  }

  @override
  String get bookmarksClipHost => 'RASQ(SNS 横断)';

  @override
  String get bookmarksClipPrivate => '非公開クリップ';

  @override
  String get bookmarksSeparator => ' ・ ';

  @override
  String get bookmarksFavorites => 'お気に入り';

  @override
  String get bookmarksSwipeRemove => '外す';

  @override
  String get bookmarksRemove => 'ブックマークを外す';

  @override
  String get bookmarksCreateRasqClip => 'RASQ クリップを作成';

  @override
  String bookmarksRasqClipCreated(String name) {
    return '「$name」を作りました';
  }

  @override
  String get bookmarksClipImagesLater =>
      'アイコン(Swing の柄から作った既定)とバナーは、公開してから変えられます';

  @override
  String get bugReportTitle => 'バグレポート';

  @override
  String get bugReportRowSubtitle => '不具合のときに端末に残った例外を見る・書き出す';

  @override
  String get bugReportIntro =>
      '不具合が起きたときに、この端末に残った例外です。スクリーンショットで送るときは、この画面を上から 1〜2 枚撮ってください。';

  @override
  String get bugReportPrivacyNote =>
      '投稿の本文・トークン・ハンドル・URL・端末の名前は入っていません(例外の文に混じったものも伏せています)。';

  @override
  String get bugReportDeviceHeader => '端末';

  @override
  String get bugReportAppVersion => 'アプリの版';

  @override
  String get bugReportOs => 'OS';

  @override
  String get bugReportDevice => '端末の型';

  @override
  String get bugReportScreen => '画面';

  @override
  String get bugReportLocale => '言語';

  @override
  String get bugReportNow => 'いまの時刻';

  @override
  String get bugReportFirstHeader => '最初の例外';

  @override
  String bugReportFirstCaption(String started, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '$started に起動した回の最初の例外(この回で $_temp0)';
  }

  @override
  String get bugReportTime => '時刻';

  @override
  String get bugReportType => '種類';

  @override
  String get bugReportWhere => '場所';

  @override
  String get bugReportWidgetPath => '部品の経路(先頭)';

  @override
  String get bugReportStack => 'スタック(先頭)';

  @override
  String get bugReportRecentHeader => '直近の例外';

  @override
  String bugReportOlderLaunches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ほかに $count 回の起動で例外がありました(全文に入っています)',
    );
    return '$_temp0';
  }

  @override
  String get bugReportEmpty => '記録された例外はありません';

  @override
  String get bugReportCopyButton => '全文をコピー';

  @override
  String get bugReportCopied => 'バグレポートの全文をコピーしました';

  @override
  String get bugReportSaveButton => 'ファイルに保存';

  @override
  String bugReportSaved(String where) {
    return '$where に保存しました';
  }

  @override
  String bugReportSaveFailed(String error) {
    return '保存できませんでした: $error';
  }

  @override
  String get bugReportClearButton => '消去';

  @override
  String get bugReportClearConfirmTitle => '記録した例外を消しますか?';

  @override
  String get bugReportClearConfirmMessage => '消すと元に戻せません。';

  @override
  String get bugReportCancel => 'キャンセル';

  @override
  String get bugReportCleared => '消去しました';

  @override
  String get cacheTitle => 'キャッシュ';

  @override
  String get cacheRowSubtitle => '一時ファイルや画像などのキャッシュを消します';

  @override
  String get cacheCaption =>
      '作り直せるデータだけを消します。消したあとは、画像や絵文字を読み込み直すので少し遅くなることがあります。';

  @override
  String get cacheTempTitle => '一時ファイル';

  @override
  String get cacheTempCaption => '書き出しの途中のファイルなど(10 分以内に使ったものは残します)';

  @override
  String get cacheAppTitle => 'アプリのキャッシュ';

  @override
  String get cacheAppCaption => '端末のキャッシュフォルダー(Swing の写しは残します)';

  @override
  String get cacheEmojiIndexTitle => '絵文字の検索の索引';

  @override
  String get cacheEmojiIndexCaption => '次に絵文字を開いたときに作り直します';

  @override
  String get cacheMemoryTitle => 'メモリのキャッシュ';

  @override
  String get cacheMemoryCaption => '画像・カスタム絵文字・アイコンの読み込み済みの分';

  @override
  String get cacheMeasuring => '大きさを調べています…';

  @override
  String get cacheClear => '消す';

  @override
  String get cacheClearAll => 'すべて消す';

  @override
  String cacheClearAllSize(String size) {
    return 'すべて消す($size)';
  }

  @override
  String cacheCleared(String size) {
    return '$size を消しました';
  }

  @override
  String get cacheKeeps => '下書き・設定・ログイン・入れたモデルやパック・Swing の写しは消えません。';

  @override
  String get catModeLabel => 'Cat';

  @override
  String get catModeSwitchTitle => 'Cat として振る舞う';

  @override
  String get catModeSwitchSubtitle =>
      'アイコンに猫耳が付き、投稿が猫の話し方(な → にゃ)で表示されます。すぐに保存されます';

  @override
  String get catalogTitle => 'コンポーネントカタログ';

  @override
  String get catalogSectionBrand => 'Brand (特殊なコンポーネント置き場)';

  @override
  String get catalogSectionPostTile => 'PostTile — 通常 (アクションバー / 投票 / メディア)';

  @override
  String get catalogSectionPostTileEmbedded =>
      'PostTile — 埋め込み (引用 / リアクション表示 / タイマー通知) & スレッドまとめ';

  @override
  String get catalogSectionCollapsed => 'CollapsedPost (省略表示: 既読 + 長文)';

  @override
  String get catalogSectionPoll => 'PollWidget (未投票 単一 / 複数, 投票済み, 期限切れ)';

  @override
  String get catalogSectionActionBar =>
      'ActionBar (spread / leading = コンポーザーツールバー)';

  @override
  String get catalogSectionRrl => 'RRL レンダラー (post-tile.rrl.json → L1/L2/L3)';

  @override
  String get catalogSheetTitle => 'ボトムシート';

  @override
  String get catalogSheetConfirm => '決定';

  @override
  String get catalogSheetBody => '背面タップ or キャンセルで変更破棄。\nこの上にモーダルは割り込めます。';

  @override
  String get catalogAlertTitle => 'ブロックしますか？';

  @override
  String get catalogAlertMessage => '背面タップは無効(明示的操作必須)';

  @override
  String get catalogAlertConfirm => 'ブロック';

  @override
  String get catalogAlertCancel => 'キャンセル';

  @override
  String get catalogDropdownAsc => '昇順';

  @override
  String get catalogDropdownDesc => '降順';

  @override
  String get catalogDropdownDefault => 'デフォルト';

  @override
  String get catalogDropdownReport => '通報';

  @override
  String get catalogSheetModalTitle => 'シート→モーダル割り込み';

  @override
  String get catalogModalTitle => 'モーダル';

  @override
  String get catalogModalMessage => 'シートは維持されます';

  @override
  String get catalogModalOpen => 'モーダルを出す';

  @override
  String get childSafeLevelStrict => 'きびしめ';

  @override
  String get childSafeLevelStandard => 'ふつう';

  @override
  String get childSafeLevelMild => 'ゆるめ';

  @override
  String get childSafeTopicModeAllow => 'ホワイトリスト';

  @override
  String get childSafeTopicModeDeny => 'ブラックリスト';

  @override
  String get childSafeInstallNone => '入れられない';

  @override
  String get childSafeInstallListed => '選んだものだけ';

  @override
  String get childSafeInstallAny => '自由';

  @override
  String get childSafeInstallExamples => '例に近いもの';

  @override
  String get childSafeEmptyWhitelistError =>
      'ホワイトリストが空です。話題を 1 つ以上入れるか、ブラックリストにしてください';

  @override
  String get childSafeMethodJpki => 'マイナンバーカード (JPKI)';

  @override
  String get childSafeMethodSelfDeclared => '自己申告';

  @override
  String get childSafeErrorCodeInvalid => 'コードが違うか、期限が切れています';

  @override
  String get childSafeErrorHandleTaken => 'そのハンドルは使われています';

  @override
  String get childSafeErrorAlreadyLinked => 'すでに見守られているか、見守り中のアカウントです';

  @override
  String get childSafeErrorCodeGone => 'コードが期限切れか使用済みです。保護者に再発行してもらってください';

  @override
  String get childSafeErrorDevice => 'この端末ではログインできません';

  @override
  String get childSafeErrorTooMany => '試行回数が多すぎます。しばらくしてからお試しください';

  @override
  String get childSafeNoServer => 'RASQ サーバーの接続先が未設定です';

  @override
  String childSafeNoticeMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '(ほか $count 件)',
    );
    return '$_temp0';
  }

  @override
  String get childSafeNoticeRefreshed => 'チャイルドセーフ: 保護者の設定を取り直しました';

  @override
  String get childSafeNoticeView => '見る';

  @override
  String get childSafeBlocked => '保護者が止めています';

  @override
  String childSafeBlockedWith(String label) {
    return '保護者が止めています($label)';
  }

  @override
  String childSafeTimeRange(String start, String end) {
    return '$start〜$end';
  }

  @override
  String get childSafeLockedUntilSetup => '保護者が設定を決めるまで使えません';

  @override
  String childSafeWindowNoDm(String window) {
    return '見守りの時間($window)は DM を使えません';
  }

  @override
  String get childSafeBlockedAstell => '保護者が ASTell を止めています';

  @override
  String childSafeWindowNoAstell(String window) {
    return '見守りの時間($window)は ASTell を使えません';
  }

  @override
  String get childSafeBlockedDm => '保護者が DM を止めています';

  @override
  String childSafeWindowNoNotifications(String window) {
    return '見守りの時間($window)は通知を見られません';
  }

  @override
  String get childSafeBlockedRai => '保護者が RAi を止めています';

  @override
  String get childSafeBlockedStore => '保護者がプラグインストアを止めています';

  @override
  String get childSafeBlockedSearch => '保護者が検索を止めています';

  @override
  String get childSafeBlockedAddAccount => '保護者が SNS アカウントの追加を止めています';

  @override
  String get childSafeBlockedCustomPlugins => '保護者がカスタムプラグインを止めています';

  @override
  String get childSafeBlockedPlugins => '保護者がプラグインを止めています';

  @override
  String childSafeWindowNoPostDetail(String window) {
    return '見守りの時間($window)は投稿の詳細を開けません';
  }

  @override
  String get childSafePostHidden => 'この投稿は表示できません';

  @override
  String get childSafeListSeparator => '・';

  @override
  String childSafeBullet(String text) {
    return '・$text';
  }

  @override
  String childSafeTopicsEtc(String topics) {
    return '$topics など';
  }

  @override
  String get childSafeComposeNoTopicsAllowed => '保護者の設定により、いまは投稿を送れません';

  @override
  String childSafeComposeTopicsOnly(String topics) {
    return '保護者の設定により、許可された話題($topics)のみ投稿できます';
  }

  @override
  String childSafeComposeTopicDenied(String topic) {
    return '保護者の設定により、「$topic」の話題は投稿できません';
  }

  @override
  String childSafeQuoted(String text) {
    return '「$text」';
  }

  @override
  String childSafeComposeStimulus(String level, String word) {
    return '保護者の設定($level)により、この表現$wordは使えません';
  }

  @override
  String get childSafeBlockedThisPlugin => '保護者がこのプラグインを止めています';

  @override
  String get childSafeDevPreviewUnknown =>
      '保護者が許可したプラグインのみ実行できます(この方法では特定できません)';

  @override
  String get childSafeBlockedInstall => '保護者がプラグインのインストールを止めています';

  @override
  String get childSafeNearDenyPlugin => '保護者が止めている例に近いプラグインです';

  @override
  String get childSafeInstallListedOnly => '保護者が選んだプラグインだけ入れられます';

  @override
  String get childSafeInstallExamplesOnly => '保護者が選んだプラグインと、許す例に近いものだけ入れられます';

  @override
  String get childSafeCacheUnverified => '制限の署名を検証できません。オンラインで再取得してください';

  @override
  String get childSafeNewSettingsUnverified => '新しい設定の署名を検証できませんでした(前の設定を維持)';

  @override
  String get childSafeComposeLocked => '保護者が設定を決めるまで送れません';

  @override
  String childSafeComposeDailyLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '今日の投稿上限($count 件)に達しました',
    );
    return '$_temp0';
  }

  @override
  String childSafeComposeAfterTransform(String message) {
    return '$message(送る前の加工のあとの本文)';
  }

  @override
  String get childSafeStatePending => '設定待ち';

  @override
  String get childSafeWatchAsGuardian => '見守る(保護者)';

  @override
  String get childSafeLoginWithCode => '保護者からのコードでログイン';

  @override
  String get childSafeChildMode => 'チャイルドモード';

  @override
  String get childSafeGuardianStateApplied => '見守り中(端末に届いています)';

  @override
  String childSafeGuardianStateNotApplied(int revision) {
    return '見守り中(設定 $revision はまだ端末に届いていません)';
  }

  @override
  String childSafeGuardianPledgeTitle(String version) {
    return '保護者の誓約(版 $version)';
  }

  @override
  String childSafeGuardianPledgeMessage(String pledge) {
    return '$pledge\n\n同意すると、マイナンバーカード(デジタル認証アプリ)での確認に進みます(日本にお住まいの方)。';
  }

  @override
  String get childSafeGuardianPledgeConfirm => '同意して進む';

  @override
  String get childSafeGuardianCancel => 'キャンセル';

  @override
  String get childSafeGuardianLoadError => '読み込めませんでした';

  @override
  String get childSafeGuardianReload => '再読み込み';

  @override
  String get childSafeGuardianVerifySection => '保護者の確認';

  @override
  String get childSafeGuardianVerified => '確認済み';

  @override
  String get childSafeGuardianNotVerified => 'まだ確認していません';

  @override
  String get childSafeGuardianVerifyIntro =>
      '子のアカウントを作る / つなぐ前に、保護者の確認をします(日本はマイナンバーカード)。';

  @override
  String get childSafeGuardianVerifyIntroDetail =>
      '子のアカウントを作る / つなぐ前に、保護者の確認をします(日本はマイナンバーカード (JPKI)、ほかの国は Web コンソールでの自己申告)。';

  @override
  String get childSafeGuardianVerifyJpki => 'マイナンバーカードで確認する';

  @override
  String get childSafeGuardianVerifyJpkiSubtitle =>
      '日本にお住まいの方。誓約に同意してから、外のブラウザで開きます';

  @override
  String get childSafeGuardianVerifyWeb => 'Web コンソールで確認する';

  @override
  String get childSafeGuardianOpensInBrowser => '外のブラウザで開きます';

  @override
  String childSafeGuardianChildrenSection(int count, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '見守っている子($count / $max)',
    );
    return '$_temp0';
  }

  @override
  String get childSafeGuardianNoChildren => 'まだいません。';

  @override
  String get childSafeGuardianCreatedByGuardian => '・保護者が作成';

  @override
  String get childSafeGuardianAddSection => '子を足す';

  @override
  String get childSafeGuardianCreate => '子のアカウントを作る';

  @override
  String get childSafeGuardianCreateSubtitle =>
      'ハンドル / 名前 / 年齢の帯を決めると、子の端末でログインするためのコードが 1 度だけ出ます';

  @override
  String get childSafeGuardianHandleHint => 'ハンドル(英数字)';

  @override
  String get childSafeGuardianNameHint => '表示名';

  @override
  String get childSafeGuardianCreateButton => '作る';

  @override
  String childSafeGuardianNewLoginCodeTitle(String handle) {
    return '@$handle のログインコード(子の端末で入力するか QR を読み取ります)';
  }

  @override
  String get childSafeGuardianPair => 'コードでつなぐ';

  @override
  String get childSafeGuardianPairSubtitle =>
      '既存の RASQ アカウントを子の端末の「チャイルドモード」で連携(10 分・1 回限り)';

  @override
  String get childSafeGuardianPairCodeTitle =>
      '連携コード(子の端末の「チャイルドモード」で入力するか QR を読み取ります)';

  @override
  String childSafeGuardianCodeExpires(String time) {
    return '$time まで有効。閉じると再表示できません(再発行で前のコードは無効)。';
  }

  @override
  String get childSafeGuardianCodeQr => 'コードの QR';

  @override
  String get childSafeGuardianCopy => 'コピー';

  @override
  String get childSafeGuardianCopyLink => 'リンクをコピー';

  @override
  String get childSafeGuardianClose => '閉じる';

  @override
  String get childSafeGuardianPageTimeline => 'TL';

  @override
  String get childSafeGuardianPageComposer => '投稿';

  @override
  String get childSafeGuardianPageAstell => 'ASTell';

  @override
  String get childSafeGuardianPagePlugins => 'プラグイン';

  @override
  String get childSafeGuardianPageSns => 'SNS';

  @override
  String get childSafeGuardianPageScreenTime => 'スクリーンタイム';

  @override
  String get childSafeGuardianPageOther => 'その他';

  @override
  String get childSafeGuardianTimeFormatError => '時刻は HH:MM で入れてください';

  @override
  String get childSafeGuardianConfirmTitle => 'この設定を送る';

  @override
  String get childSafeGuardianConfirmSend => '送る';

  @override
  String childSafeGuardianConfirmIntro(String handle) {
    return '@$handle の端末に、この設定が届きます。';
  }

  @override
  String childSafeGuardianConfirmIntroDetail(String handle) {
    return '@$handle の端末には、Central が署名した設定が届きます(端末で確かめてから当てはめます)。';
  }

  @override
  String childSafeGuardianSaved(int revision) {
    return '保存しました(設定 $revision)。子の端末に届くと「届いています」になります';
  }

  @override
  String childSafeGuardianImportPreset(String band) {
    return '$band の既定を読み込む';
  }

  @override
  String get childSafeGuardianImportCopy => 'ほかの子の設定をコピー';

  @override
  String childSafeGuardianImportedPreset(String band) {
    return '$band の既定を読み込みました';
  }

  @override
  String get childSafeGuardianCopyWhich => 'どの子の設定をコピーしますか';

  @override
  String childSafeGuardianNotSetUp(String handle) {
    return '@$handle は、まだ設定が済んでいません';
  }

  @override
  String childSafeGuardianCopied(String handle) {
    return '@$handle の設定をコピーしました';
  }

  @override
  String childSafeGuardianNotSavedYet(String what) {
    return '$what(まだ保存していません)';
  }

  @override
  String get childSafeGuardianEnd => '見守りを終える';

  @override
  String childSafeGuardianEndMessage(String handle) {
    return '@$handle の制限をすべて解除します(次回接続時に反映)。元に戻すには再連携が必要です。';
  }

  @override
  String childSafeGuardianEndMessageDetail(String handle) {
    return '@$handle の制限をすべて外します。子の端末は、次に Central に届いたときに外れます。元に戻すには、もう一度つなぎます。';
  }

  @override
  String get childSafeGuardianEndConfirm => '終える';

  @override
  String get childSafeGuardianEndSubtitle => '制限をすべて外します';

  @override
  String get childSafeGuardianSummarySection => '最近の発信内容の要約(14 日)';

  @override
  String get childSafeGuardianLoginSection => '子の端末のログイン';

  @override
  String get childSafeGuardianReissue => 'コードを出し直す';

  @override
  String get childSafeGuardianReissueSubtitle =>
      '子の端末で入力するログインコード(10 分・1 回限り。前のコードは無効)';

  @override
  String childSafeGuardianLoginCodeTitle(String handle) {
    return '@$handle のログインのコード';
  }

  @override
  String get childSafeGuardianSaveButton => '保存して子の端末へ送る';

  @override
  String get childSafeGuardianImportTooltip => '設定をインポート';

  @override
  String childSafeGuardianPresetCaption(String band) {
    return '強さを選ぶと TL と投稿の判定レベルがそろいます。右のボタンから $band の既定値やほかの子の設定を読み込めます。';
  }

  @override
  String get childSafeGuardianSummaryEmpty =>
      'まだ報告はありません(子の端末は、終わった日の数を 1 日 1 回送ります)。';

  @override
  String get childSafeGuardianSummaryCaption =>
      '送信数・ブロック数・種別のみ届きます(本文や話題は送信せず、判定も子の端末内で行います)。';

  @override
  String childSafeGuardianSummaryDay(int posts, int blocked, String trips) {
    return '送った $posts・止めた $blocked$trips';
  }

  @override
  String childSafeGuardianSummaryTrips(String list) {
    return '($list)';
  }

  @override
  String get childSafeGuardianSummaryTripsSeparator => '、';

  @override
  String get childSafeGuardianTimelineEnabled => 'タイムラインを絞る';

  @override
  String get childSafeGuardianTimelineEnabledSubtitle => '強い言葉の投稿を見せず、話題で絞ります';

  @override
  String get childSafeGuardianTimelineLevel => 'タイムラインの強さ';

  @override
  String get childSafeGuardianTimelineTopics => 'タイムラインの話題';

  @override
  String get childSafeGuardianTimelineAllowHint => '流す話題(語やタグを「,」で区切る)';

  @override
  String get childSafeGuardianTimelineDenyHint => '見せない話題(語やタグを「,」で区切る)';

  @override
  String get childSafeGuardianTimelineAllowNote =>
      'ホワイトリスト: どれかの話題に当たる投稿だけが、タイムラインに流れます。';

  @override
  String get childSafeGuardianTimelineDenyNote =>
      'ブラックリスト: 当たる投稿を見せません(空 = 話題では絞りません)。';

  @override
  String get childSafeGuardianComposerEnabled => '投稿を判定する';

  @override
  String get childSafeGuardianComposerEnabledSubtitle =>
      '強い言葉と話題で、送る前に止めます(当たった語に印を付けて止める)';

  @override
  String get childSafeGuardianComposerLevel => '投稿の強さ';

  @override
  String get childSafeGuardianPostsPerDayHint => '1 日に送れる投稿の数(空 = 決めない、0〜1000)';

  @override
  String get childSafeGuardianComposerTopics => '投稿の話題';

  @override
  String get childSafeGuardianComposerAllowHint => '送れる話題(語やタグを「,」で区切る)';

  @override
  String get childSafeGuardianComposerDenyHint => '送れない話題(語やタグを「,」で区切る)';

  @override
  String get childSafeGuardianComposerAllowNote =>
      'ホワイトリスト: どれかの話題に当たる投稿だけ送れます(DM には当てません)。';

  @override
  String get childSafeGuardianComposerDenyNote =>
      'ブラックリスト: 当たる投稿は送れません(空 = 話題では止めません。DM には当てません)。';

  @override
  String get childSafeGuardianAstellCaption =>
      'ASTell(ルームの通話・チャット・共有)で、子ができること。';

  @override
  String get childSafeGuardianInstallSection => 'インストール';

  @override
  String get childSafeGuardianInstallCaption =>
      '子が追加できる範囲です。プラグインは増えるため、下の「例」で大まかに指定します。';

  @override
  String get childSafeGuardianNamedSection => '名前で許しているプラグイン';

  @override
  String get childSafeGuardianNamedNone => 'ありません。';

  @override
  String get childSafeGuardianNamedCaption => 'ここにあるものは、止める例に近くても使えます(✕ で外す)。';

  @override
  String get childSafeGuardianRemove => '外す';

  @override
  String get childSafeGuardianAddIdHint => 'id で足す(例: jp.example.quiz)';

  @override
  String get childSafeGuardianAddIdButton => '足す';

  @override
  String get childSafeGuardianIdShapeError =>
      'プラグインの id の形ではありません(英小文字・数字・「.」「_」「-」、例: jp.example.quiz)';

  @override
  String get childSafeGuardianSnsCaption =>
      '子が使える SNS とサーバー(未指定ならその SNS 全般を許可)。保護者のログイン情報は共有しません。';

  @override
  String get childSafeGuardianSnsAdd => '子が SNS アカウントを足せる';

  @override
  String get childSafeGuardianTimeEnabled => '見守りの時間';

  @override
  String get childSafeGuardianTimeEnabledSubtitle =>
      'その間は、1 本のタイムラインになります(子の端末の時計)';

  @override
  String get childSafeGuardianTimeStartHint => '始まり 21:00';

  @override
  String get childSafeGuardianTimeEndHint => '終わり 06:00';

  @override
  String get childSafeGuardianTimeRangeSeparator => '〜';

  @override
  String get childSafeGuardianTimeLegacyNote =>
      '旧設定「その間は何も流さない」のままです。新規保存できないため、許可する話題を入れるかブラックリストに切り替えて保存してください。';

  @override
  String get childSafeGuardianTimeTopics => 'その間の話題';

  @override
  String get childSafeGuardianTimeAllowHint => 'その間に流す話題(語やタグを「,」で区切る)';

  @override
  String get childSafeGuardianTimeDenyHint => 'その間に流さない話題(語やタグを「,」で区切る)';

  @override
  String get childSafeGuardianTimeAllowNote =>
      'ホワイトリスト: その間は、どれかの話題に当たる投稿だけが流れます。';

  @override
  String get childSafeGuardianTimeDenyNote =>
      'ブラックリスト: その間は、当たる投稿を流しません(空 = 話題では絞りません)。';

  @override
  String get childSafeGuardianHideNotifications => '通知を隠す';

  @override
  String get childSafeGuardianHidePostDetail => '投稿の詳細を開かせない';

  @override
  String get childSafeGuardianHideDm => 'DM を隠す';

  @override
  String get childSafeGuardianRaiEnabled => 'RAi を使える';

  @override
  String get childSafeGuardianRaiComingSoon => '準備中(いまは効きません)';

  @override
  String get childSafeGuardianRaiAutomation => '関数での自動化';

  @override
  String get childSafeGuardianRaiAutomationSubtitle => 'オフなら、案内(指差し)だけで進めます';

  @override
  String get childSafeGuardianSearchSection => '検索';

  @override
  String get childSafeGuardianFeaturesSection => '機能';

  @override
  String get childSafeGuardianExamplesTitlePlugins => '例で決める(プラグイン)';

  @override
  String get childSafeGuardianExamplesTitleTl => '例で決める(クリップ / リスト)';

  @override
  String get childSafeGuardianExamplesCaptionPlugins =>
      '許す / 止めるプラグインを例で選びます。名前や説明が例に近いかで判定し、止める例に近いものは「自由」でも使えません。「例に近いもの」では個別許可と許す例に近いものだけ使えます。';

  @override
  String get childSafeGuardianExamplesCaptionTl =>
      '許す / 止める基準を最近のアクション・クリップ・リストから選びます。止める例に近いものは一覧にも TL にも出ません。';

  @override
  String get childSafeGuardianPickPlugins => '例を選ぶ(プラグイン / ストア)';

  @override
  String get childSafeGuardianPickTl => '例を選ぶ(最近のアクション / クリップ / リスト)';

  @override
  String childSafeGuardianPickCounts(int allow, int deny) {
    return '許す例 $allow / 止める例 $deny';
  }

  @override
  String childSafeGuardianPickTitlePlugins(String handle) {
    return 'プラグインの例(@$handle)';
  }

  @override
  String childSafeGuardianPickTitleTl(String handle) {
    return 'TL の例(@$handle)';
  }

  @override
  String get childSafeGuardianAllowLabel => '許す例';

  @override
  String get childSafeGuardianDenyLabel => '止める例';

  @override
  String get childSafeGuardianPickIntroPlugins =>
      '「許す例」「止める例」を選びます(左右スワイプ可)。新しいプラグインは例との近さで判定されます。';

  @override
  String get childSafeGuardianPickIntroTl =>
      '「許す例」「止める例」を選びます(左右スワイプ可)。クリップやリストは例との近さで判定されます。';

  @override
  String get childSafeScreensBadge => '見守り中';

  @override
  String childSafeScreensWindowBanner(String window, String detail) {
    return '見守りの時間($window)です。$detail';
  }

  @override
  String get childSafeScreensWindowNothing => '投稿は流れません';

  @override
  String childSafeScreensWindowAllowOnly(String topics) {
    return '「$topics」の話題だけが流れます';
  }

  @override
  String childSafeScreensWindowDenied(String topics) {
    return '「$topics」の話題は流れません';
  }

  @override
  String get childSafeScreensBlockedHint => '見守りの設定は保護者が決めています';

  @override
  String get childSafeScreensHubTitle => 'チャイルドセーフ';

  @override
  String get childSafeScreensHubIntro =>
      '保護者が、子のアカウントの使い方を決めます。保護者に届くのは数と止めた種類だけで、投稿の本文は送りません。';

  @override
  String get childSafeScreensHubIntroDetail =>
      '保護者の RASQ アカウントが、子の RASQ アカウントの使い方を決めます。投稿の判定はこの端末の中で行い、保護者に届くのは、送った数と止めた数と、送る前に止めた種類だけです(投稿の本文や話題は送りません)。';

  @override
  String get childSafeScreensHubManagedSection => '見守られています';

  @override
  String get childSafeScreensHubParent => '保護者';

  @override
  String get childSafeScreensHubState => '状態';

  @override
  String childSafeScreensHubStateActive(int revision) {
    return '見守り中(設定 $revision)';
  }

  @override
  String get childSafeScreensHubOffline => 'いまはサーバーに届きません。前の設定のまま見守ります。';

  @override
  String get childSafeScreensHubRefresh => '保護者の設定を取り直す';

  @override
  String get childSafeScreensHubAsGuardian => '保護者として';

  @override
  String childSafeScreensHubGuardianVerified(String method) {
    return '確認済み($method)。子のアカウントを作る / つなぐ / 設定';
  }

  @override
  String get childSafeScreensHubGuardianUnverified =>
      '保護者の確認は Web コンソールで(日本はマイナンバーカード、ほかは自己申告)';

  @override
  String get childSafeScreensHubAsChild => '子として';

  @override
  String get childSafeScreensHubChildModeLogin => '保護者からのコードでログインします';

  @override
  String get childSafeScreensHubChildModePair => 'このアカウントを、保護者のコードでつなぎます';

  @override
  String get childSafeScreensHubLoginSubtitle => '保護者が作った子のアカウントに入ります';

  @override
  String get childSafeScreensHubThisDevice => 'この端末';

  @override
  String get childSafeScreensHubSafety => 'プライバシーとセーフモード';

  @override
  String get childSafeScreensHubSafetyManaged =>
      '見守り中は、閲覧注意のメディアを必ず隠します(変えられません)';

  @override
  String get childSafeScreensHubSafetyNormal => '閲覧注意メディアの扱い';

  @override
  String childSafeScreensTopicsNote(String label, String topics) {
    return '($label: $topics)';
  }

  @override
  String get childSafeScreensTopicsNone => 'なし';

  @override
  String get childSafeScreensTopicsShown => '流す話題';

  @override
  String get childSafeScreensTopicsHidden => '見せない話題';

  @override
  String get childSafeScreensTopicsSendable => '送れる話題';

  @override
  String get childSafeScreensTopicsUnsendable => '送れない話題';

  @override
  String get childSafeScreensTopicsNotShown => '流さない話題';

  @override
  String childSafeScreensSummaryTimeline(String level, String note) {
    return 'タイムライン: $level$note';
  }

  @override
  String childSafeScreensSummaryComposer(String level, String note) {
    return '投稿の判定: $level$note';
  }

  @override
  String childSafeScreensSummaryPostsPerDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '1 日に送れる投稿: $count 件',
    );
    return '$_temp0';
  }

  @override
  String childSafeScreensSummaryTime(String window, String note) {
    return '見守りの時間: $window$note';
  }

  @override
  String get childSafeScreensSummaryTimeNothing => '(投稿は流れません)';

  @override
  String childSafeScreensSummarySns(
    String kinds,
    String servers,
    String noAdd,
  ) {
    return '使える SNS: $kinds$servers$noAdd';
  }

  @override
  String get childSafeScreensSummaryAny => 'どれでも';

  @override
  String childSafeScreensSummarySnsServers(String servers) {
    return '($servers)';
  }

  @override
  String get childSafeScreensSummarySnsNoAdd => '、追加はできません';

  @override
  String childSafeScreensSummaryFeaturesOff(String list) {
    return '止めている機能: $list';
  }

  @override
  String childSafeScreensSummarySearchOff(String list) {
    return '止めている検索: $list';
  }

  @override
  String childSafeScreensSummaryPlugins(String scope, String install) {
    return 'プラグイン: $scope・インストールは$install';
  }

  @override
  String childSafeScreensSummaryPluginsExamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '選んだ $count 個と、許す例に近いもの',
    );
    return '$_temp0';
  }

  @override
  String childSafeScreensSummaryPluginsListed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '選んだ $count 個だけ',
    );
    return '$_temp0';
  }

  @override
  String childSafeScreensSummaryExamples(int allow, int deny) {
    return '例: 許す例 $allow / 止める例 $deny(止める例に近いプラグイン / クリップ / リストは出ません)';
  }

  @override
  String childSafeScreensSummaryRai(int count, String noAuto) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'RAi: $count 種類の関数$noAuto',
    );
    return '$_temp0';
  }

  @override
  String get childSafeScreensSummaryRaiNoAuto => '(自動化なし)';

  @override
  String get childSafeScreensSummaryRaiOff => 'RAi: 使えません';

  @override
  String childSafeScreensFromLink(String action) {
    return 'リンク(QR)からコードを読み込みました。保護者からのものか確認して「$action」を押してください(不審なリンクは閉じてください)。';
  }

  @override
  String get childSafeScreensPaired => '保護者とつなぎました。保護者が設定を決めるまで待ってください';

  @override
  String get childSafeScreensPairNotLoggedIn =>
      'RASQ アカウントに未ログインです。保護者作成のアカウントは受け取ったコードでログインしてください。';

  @override
  String get childSafeScreensPairExistingLogin => '既存の RASQ アカウントにログイン';

  @override
  String childSafeScreensPairIntro(String handle) {
    return '@$handle を保護者の見守りに連携します。8 文字コードを入力してください(設定完了まで利用不可)。';
  }

  @override
  String childSafeScreensPairIntroDetail(String handle) {
    return '@$handle を、保護者の見守りにつなぎます。保護者の画面(アプリか Web コンソール)に出ているコード(8 字、例 ABCD-EFGH)を入れてください。つないだら、保護者が設定を決めるまでアプリは使えません。';
  }

  @override
  String get childSafeScreensPairButton => 'つなぐ';

  @override
  String get childSafeScreensPairQrHint =>
      '保護者の画面の QR を、この端末のカメラアプリで読んでもつなげます。';

  @override
  String get childSafeScreensPairQrHintDetail =>
      '保護者の画面の QR は、この端末のカメラアプリで読むと、コードが入った状態でこの画面が開きます。リンク(rasq://child-safe/pair?code=…)を貼り付けても、つなげます。';

  @override
  String get childSafeScreensPairNoQr => 'この端末では QR を読めません。コードを入れてください。';

  @override
  String get childSafeScreensPairNoQrDetail =>
      'この端末では QR を読めません。コードを入れるか、リンク(rasq://child-safe/pair?code=…)を貼り付けてください。';

  @override
  String get childSafeScreensLoginFailed => 'ログインできませんでした';

  @override
  String childSafeScreensLoggedIn(String handle, String device) {
    return '@$handle にログインしました($device)';
  }

  @override
  String get childSafeScreensLoginIntro =>
      '保護者から受け取った 1 回限りのコードでログインできます(この端末の SNS アカウントは引き継ぎません)。';

  @override
  String get childSafeScreensLoginCodeHint => 'ログインのコード';

  @override
  String get childSafeScreensLoginButton => 'ログイン';

  @override
  String get childSafeScreensPendingUnverifiedTitle => '保護者の設定を確かめられません';

  @override
  String get childSafeScreensPendingTitle => '保護者が設定を決めるまで待ってください';

  @override
  String get childSafeScreensPendingSignatureMismatch => '設定の署名が合いません。';

  @override
  String childSafeScreensPendingBody(String parent) {
    return '$parent と見守りでつながっています。$parent が使い方を決めると、使えるようになります。';
  }

  @override
  String get childSafeScreensPendingParent => '保護者';

  @override
  String get childSafeScreensPendingOffline => 'いまはサーバーに届きません。';

  @override
  String get childSafeScreensPendingRefresh => '更新';

  @override
  String get childSafeScreensPendingLogout => 'ログアウト';

  @override
  String get childSafeScreensPendingRasqLogin => 'RASQ アカウントにログイン';

  @override
  String get clipsNoSession => 'セッションがありません';

  @override
  String get clipsChildSafeBlocked => '保護者がこのクリップを止めています';

  @override
  String get clipsRetry => '再読み込み';

  @override
  String get clipsEmptyTitle => 'クリップは空です';

  @override
  String get clipsEmptyHint => '投稿メニューの「クリップに追加」からここへ集められます';

  @override
  String clipsPostCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
    );
    return '$_temp0';
  }

  @override
  String get clipsKindHost => 'RASQ クリップ(SNS 横断)';

  @override
  String get clipsKindPrivate => '非公開クリップ';

  @override
  String get clipsCaptionSeparator => ' ・ ';

  @override
  String get clipsLoading => '読み込み中…';

  @override
  String get clipsLoadMore => 'さらに読み込む';

  @override
  String clipsActionFailed(String error) {
    return 'できませんでした: $error';
  }

  @override
  String get clipsPublishHint => '公開すると、アカウントページと共有リンクから見られます';

  @override
  String clipsPublishHintSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '公開すると、アカウントページと共有リンクから見られます(フォロワー限定などの $count 件は載せません)',
    );
    return '$_temp0';
  }

  @override
  String get clipsPublishNeedsAccount => '公開するには RASQ アカウントが必要です';

  @override
  String get clipsPublish => '公開する';

  @override
  String clipsPublishedPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '公開しました(公開範囲を確かめている投稿が $count 件あります)',
    );
    return '$_temp0';
  }

  @override
  String get clipsPublished => '公開しました';

  @override
  String clipsPublishedStatusSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '公開中(フォロワー限定などの $count 件は載せていません)',
    );
    return '$_temp0';
  }

  @override
  String get clipsPublishedStatus => '公開中';

  @override
  String get clipsLinkCopied => 'リンクをコピーしました';

  @override
  String get clipsCopyLink => 'リンクをコピー';

  @override
  String get clipsUnpublished => '公開をやめました';

  @override
  String get clipsUnpublish => '公開をやめる';

  @override
  String get clipsAddTitle => 'クリップに追加';

  @override
  String get clipsAddAddedHost => '追加済み ・ RASQ クリップ';

  @override
  String get clipsAddAddedHostPublished => '追加済み ・ RASQ クリップ(公開中)';

  @override
  String clipsAddHostRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件 ・ RASQ クリップ(SNS 横断)',
    );
    return '$_temp0';
  }

  @override
  String clipsAddHostRowPublished(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件 ・ RASQ クリップ(SNS 横断) ・ 公開中',
    );
    return '$_temp0';
  }

  @override
  String get clipsAddCreate => '新しいクリップを作成';

  @override
  String clipsAdded(String name) {
    return '「$name」に追加しました';
  }

  @override
  String clipsAddFailed(String error) {
    return 'クリップに追加できませんでした: $error';
  }

  @override
  String get clipsCreateTitle => '新しいクリップ';

  @override
  String get clipsCreateNameHint => 'クリップ名';

  @override
  String get clipsCreateDescriptionHint => '説明(任意)';

  @override
  String get clipsCreateHost => 'RASQ クリップ(SNS 横断)にする';

  @override
  String get clipsCreateHostSubtitle => '端末に保存され、別の SNS の投稿も同じクリップへ入れられます';

  @override
  String get clipsCreateAndAdd => '作成して追加';

  @override
  String get clipsIndexFallback => '話題を特定できない投稿';

  @override
  String get clipsIndexSingles => '単発投稿';

  @override
  String clipsIndexRelated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '関連投稿 $count件',
    );
    return '$_temp0';
  }

  @override
  String get clipsTocTitle => '目次';

  @override
  String clipsTocPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count人',
    );
    return '$_temp0';
  }

  @override
  String get clipsTocFiltering => '絞り込み中';

  @override
  String get clipsNoServer => 'RASQ アカウントのサーバーが設定されていません';

  @override
  String get clipsNotFound => 'クリップがありません';

  @override
  String get collectionsImportToTimeline => 'タイムラインに取り込む';

  @override
  String get collectionsNotFound => '見つかりません';

  @override
  String get collectionsNotFoundHint => '消されたか、非公開になっています';

  @override
  String get collectionsReload => '再読み込み';

  @override
  String get collectionsBlockedList => '保護者がこのリストを止めています';

  @override
  String get collectionsBlockedClip => '保護者がこのクリップを止めています';

  @override
  String get collectionsMenuCopyLink => 'リンクをコピー';

  @override
  String get collectionsMenuRefresh => 'いま取り直す';

  @override
  String get collectionsMenuMakePrivate => '非公開にする';

  @override
  String get collectionsMenuMakePublic => '公開する';

  @override
  String get collectionsMenuRename => '名前と説明を変更';

  @override
  String get collectionsMenuDelete => '削除';

  @override
  String get collectionsMenuUnpublish => '公開をやめる';

  @override
  String get collectionsLinkCopied => 'リンクをコピーしました';

  @override
  String get collectionsRefreshFailed => '取り直せませんでした';

  @override
  String get collectionsRefreshed => '取り直しました';

  @override
  String get collectionsRenameTitle => '名前と説明';

  @override
  String get collectionsSave => '保存';

  @override
  String get collectionsNameHint => '名前';

  @override
  String get collectionsDescriptionHint => '説明(任意)';

  @override
  String collectionsDeleteConfirmTitle(String name) {
    return '「$name」を削除しますか？';
  }

  @override
  String get collectionsDeleteConfirmMessage => 'フォローしている人の一覧からも消えます。';

  @override
  String get collectionsDeleteButton => '削除';

  @override
  String get collectionsCancel => 'キャンセル';

  @override
  String collectionsActionFailed(String error) {
    return 'できませんでした: $error';
  }

  @override
  String get collectionsTabPosts => '投稿';

  @override
  String get collectionsTabTopics => '話題の目次';

  @override
  String get collectionsTabMembers => 'メンバー';

  @override
  String get collectionsTabServers => 'サーバー';

  @override
  String get collectionsStatusRefreshedOnView => '見たときに新しくしました';

  @override
  String get collectionsStatusRefreshFailed => '取り直せませんでした(前の内容です)';

  @override
  String get collectionsStatusFollowingHint =>
      '同じサーバーに所属しているか、入っている人をフォローしていると、見たときに新しくなります';

  @override
  String get collectionsKindList => 'RASQ リスト';

  @override
  String get collectionsKindClip => 'RASQ クリップ';

  @override
  String get collectionsPrivate => '非公開';

  @override
  String get collectionsPublic => '公開';

  @override
  String collectionsMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count人',
    );
    return '$_temp0';
  }

  @override
  String collectionsItemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
    );
    return '$_temp0';
  }

  @override
  String collectionsFollowerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'フォロワー $count',
    );
    return '$_temp0';
  }

  @override
  String collectionsUpdatedAgo(String ago) {
    return '更新 $ago';
  }

  @override
  String get collectionsSeparator => ' ・ ';

  @override
  String get collectionsFollowing => 'フォロー中';

  @override
  String get collectionsFollow => 'フォロー';

  @override
  String get collectionsNoPostsYet => 'まだ投稿がありません';

  @override
  String get collectionsNoPostsHintEmpty =>
      'ユーザーページの … →「RASQ リストに追加」で人を入れられます';

  @override
  String get collectionsNoPostsHintCollecting => '見られる人が開いたときに集まります';

  @override
  String get collectionsClipEmpty => 'クリップは空です';

  @override
  String get collectionsItemGone => 'この投稿は見られなくなりました(消されたか、公開範囲が変わりました)';

  @override
  String get collectionsItemChecking => '公開範囲を確かめています';

  @override
  String get collectionsAddMembers => 'メンバーを追加';

  @override
  String collectionsMembersAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人を追加しました',
    );
    return '$_temp0';
  }

  @override
  String collectionsAddFailed(String error) {
    return '追加できませんでした: $error';
  }

  @override
  String get collectionsNoMembers => 'メンバーはいません';

  @override
  String get collectionsNoMembersHint => '「メンバーを追加」か、ユーザーページの … →「RASQ リストに追加」';

  @override
  String collectionsMemberSubtitle(String handle, String kind) {
    return '@$handle ・ $kind';
  }

  @override
  String get collectionsRemoveFromListTooltip => 'リストから外す';

  @override
  String collectionsRemoveFailed(String error) {
    return '外せませんでした: $error';
  }

  @override
  String get collectionsNotFetchableHint =>
      'リスト内の人の情報を取れるアカウントがありません(入っている人と同じサーバーのアカウントか、入っている人のフォローが要ります)';

  @override
  String get collectionsNoServer => 'RASQ アカウントのサーバーが設定されていません';

  @override
  String collectionsCheckFailed(String error) {
    return '確かめられませんでした: $error';
  }

  @override
  String get collectionsPickerEmpty => 'RASQ リストはまだありません';

  @override
  String get collectionsPickerNoHits => '見つかりません';

  @override
  String get collectionsPickerMine => '自分のリスト';

  @override
  String get collectionsPickerNotFetchable => '取れません';

  @override
  String get collectionsNotLoggedIn => 'ログインしていません';

  @override
  String collectionsImportRejected(String name, String reason) {
    return '「$name」は取り込めません($reason)';
  }

  @override
  String collectionsAlreadyImported(String name) {
    return '「$name」はもうホームのタイムラインに入っています';
  }

  @override
  String collectionsImported(String name) {
    return '「$name」をホームのタイムラインに取り込みました(タブ行の歯車で確認できます)';
  }

  @override
  String get collectionsTileOpen => '見てみる';

  @override
  String get collectionsCreateNeedsAccount => 'RASQ リストを作るには RASQ アカウントが必要です';

  @override
  String get collectionsCreateTitle => '新しい RASQ リスト';

  @override
  String get collectionsListNameHint => 'リスト名';

  @override
  String get collectionsPublishSwitch => '公開する';

  @override
  String get collectionsPublishSwitchSubtitle =>
      'アカウントページと共有リンクから見られます。フォローした人が見たときにも新しくなります';

  @override
  String get collectionsCreateButton => '作成';

  @override
  String collectionsCreateFailed(String error) {
    return '作成できませんでした: $error';
  }

  @override
  String get collectionsUseNeedsAccount => 'RASQ リストを使うには RASQ アカウントが必要です';

  @override
  String collectionsLoadListsFailed(String error) {
    return 'リストを読めませんでした: $error';
  }

  @override
  String get collectionsAddToListTitle => 'RASQ リストに追加';

  @override
  String collectionsAddToListSubtitlePublic(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count人',
    );
    return '$_temp0 ・ 公開';
  }

  @override
  String collectionsAddToListSubtitlePrivate(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count人',
    );
    return '$_temp0 ・ 非公開';
  }

  @override
  String get collectionsCreateNewList => '新しいリストを作成';

  @override
  String collectionsAddedTo(String name) {
    return '「$name」に追加しました';
  }

  @override
  String collectionsAlreadyIn(String name) {
    return 'すでに「$name」に入っています';
  }

  @override
  String collectionsCreatedOn(String date) {
    return '作成 $date';
  }

  @override
  String get collectionsMenuChangeIcon => 'アイコンを変更';

  @override
  String get collectionsMenuRemoveIcon => 'アイコンを外す';

  @override
  String get collectionsMenuChangeBanner => 'バナーを変更';

  @override
  String get collectionsMenuRemoveBanner => 'バナーを外す';

  @override
  String get collectionsEdit => '編集';

  @override
  String get collectionsEditListTitle => 'リストを編集';

  @override
  String get collectionsEditClipTitle => 'クリップを編集';

  @override
  String get collectionsEditNameLabel => '名前';

  @override
  String get collectionsEditDescriptionLabel => '説明';

  @override
  String get collectionsEditPublic => '公開する';

  @override
  String get collectionsEditPublicHint => '公開すると、ほかの人が見つけてフォローできます。';

  @override
  String get collectionsMenuLeaveList => 'このリストから抜ける';

  @override
  String get collectionsMenuLeaveClip => 'このクリップから抜ける';

  @override
  String collectionsLeaveListTitle(String name) {
    return '「$name」から抜けますか?';
  }

  @override
  String collectionsLeaveClipTitle(String name) {
    return '「$name」から抜けますか?';
  }

  @override
  String get collectionsLeaveMessage =>
      'あなた(連携した SNS のアカウントと、あなたの投稿を含む)が外れ、作った人はもう入れ直せなくなります。';

  @override
  String get collectionsLeaveButton => '抜ける';

  @override
  String get collectionsLeft => '抜けました';

  @override
  String collectionsBlockOwnerTitle(String name) {
    return '$name さんをブロックしますか?';
  }

  @override
  String get collectionsBlockOwnerMessage =>
      'ブロックした相手は、あなたを RASQ リスト / クリップに入れられません。すでに入っているものから抜けるには「抜ける」を使ってください。';

  @override
  String get collectionsBlockOwnerButton => 'ブロック';

  @override
  String collectionsBlockedOwner(String name) {
    return '$name さんをブロックしました';
  }

  @override
  String get collectionsNoticeBlockOwner => '作った人をブロック';

  @override
  String get collectionsAddPolicyTitle => 'リスト / クリップへの追加';

  @override
  String get collectionsAddPolicyIntro =>
      'あなた(連携した SNS のアカウントと、あなたの投稿を含む)を RASQ リスト / クリップに入れてよい人を選びます。すでに入っているものには効きません(抜けるには、そのページの … から)。';

  @override
  String get collectionsAddPolicyEveryone => '全員';

  @override
  String get collectionsAddPolicyEveryoneHint => '誰でも入れられます。';

  @override
  String get collectionsAddPolicyRestricted => '制限あり';

  @override
  String get collectionsAddPolicyRestrictedHint =>
      '運営の処置を受けている人は入れられません。のちに、内容の判定(EmoM)も加わります。';

  @override
  String get collectionsAddPolicyFollowees => 'フォロイーのみ';

  @override
  String get collectionsAddPolicyFolloweesHint =>
      'あなたが RASQ でフォローしている人だけが入れられます。';

  @override
  String get collectionsAddPolicyAllowed => '指定のユーザーのみ';

  @override
  String get collectionsAddPolicyAllowedHint => '下で選んだ RASQ アカウントだけが入れられます。';

  @override
  String get collectionsAddPolicyNone => '自分のみ';

  @override
  String get collectionsAddPolicyNoneHint => 'ほかの人は入れられません。';

  @override
  String get collectionsAddPolicyAllowedList => '入れてよい人';

  @override
  String get collectionsAddPolicyHandleHint => '@ハンドル';

  @override
  String get collectionsAddPolicyAdd => '追加';

  @override
  String get communityTagTitle => 'コミュニティのハッシュタグ';

  @override
  String get communityTagRowSubtitle => '自分のコミュニティのタグにテーマを付ける';

  @override
  String get communityTagPageCaption => 'コミュニティのテーマ';

  @override
  String get communityTagIntro =>
      '自分のコミュニティのハッシュタグにテーマを付けられます。タグのページを開いた人に、そのページだけテーマで表示されます。';

  @override
  String get communityTagRequirements => '申請の条件';

  @override
  String get communityTagReqSubscription => 'サブスクに入っている';

  @override
  String get communityTagSubscribed => '加入しています';

  @override
  String communityTagSubscribedPlan(String plan) {
    return '加入しています($plan)';
  }

  @override
  String get communityTagNotSubscribed => '加入していません';

  @override
  String get communityTagSeeSubscription => 'サブスクを見る';

  @override
  String get communityTagReqPromo => 'タグを宣伝した投稿';

  @override
  String get communityTagReqPromoHint => '自分の公開の投稿で、そのタグを含むものを 1 つ選んで添えます';

  @override
  String get communityTagMine => '自分の申請';

  @override
  String get communityTagNone => 'まだ申請していません';

  @override
  String get communityTagApply => '申請する';

  @override
  String get communityTagNeedSubscription => '申請するにはサブスクへの加入が必要です';

  @override
  String communityTagLimitReached(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '同時に申請できるタグは $count つまでです',
    );
    return '$_temp0';
  }

  @override
  String get communityTagStatePending => '審査中';

  @override
  String get communityTagStateApproved => '配信中';

  @override
  String get communityTagStateRejected => '承認されませんでした';

  @override
  String get communityTagStateSuspended => '停止中';

  @override
  String get communityTagStateWithdrawn => '取り下げ済み';

  @override
  String get communityTagReasonPromoMissing => '宣伝の投稿が見つかりません';

  @override
  String get communityTagReasonTagTaken => 'このタグはほかのコミュニティが使っています';

  @override
  String get communityTagReasonSubscription => 'サブスクが有効ではありません';

  @override
  String get communityTagReasonTheme => 'テーマが基準に合いませんでした';

  @override
  String get communityTagReasonPolicy => 'ガイドラインに合いませんでした';

  @override
  String get communityTagWithdraw => '取り下げる';

  @override
  String communityTagWithdrawConfirmTitle(String tag) {
    return '#$tag の申請を取り下げますか?';
  }

  @override
  String get communityTagWithdrawConfirmMessage => '配信中のテーマも止まります';

  @override
  String get communityTagCancel => 'やめる';

  @override
  String get communityTagLoadFailed => '読み込めませんでした';

  @override
  String get communityTagUnavailable => 'この機能はいま使えません';

  @override
  String get communityTagSendFailed => '送れませんでした。時間をおいてもう一度お試しください';

  @override
  String get communityTagSent => '申請しました。結果はこの画面に出ます';

  @override
  String get communityTagApplyTitle => 'ハッシュタグのテーマを申請';

  @override
  String get communityTagStepTag => '1. ハッシュタグ';

  @override
  String get communityTagTagHint => 'コミュニティのタグ';

  @override
  String get communityTagTagInvalid => '空白や記号を含まない 64 字までのタグにしてください';

  @override
  String get communityTagStepTheme => '2. テーマ';

  @override
  String get communityTagPresetNight => '夜空';

  @override
  String get communityTagPresetSakura => '桜';

  @override
  String get communityTagPresetSea => '海';

  @override
  String get communityTagPresetRing => 'シンプル';

  @override
  String get communityTagAccent => '強調色';

  @override
  String get communityTagPreview => 'プレビュー';

  @override
  String get communityTagPreviewBody => 'タグのページの投稿は、このように表示されます。';

  @override
  String communityTagThemeNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '背景の飾りは $count つまで。テーマは審査のあとで配信されます',
    );
    return '$_temp0';
  }

  @override
  String get communityTagStepPromo => '3. 宣伝の投稿';

  @override
  String get communityTagFindPromo => '自分の投稿から探す';

  @override
  String communityTagNoPromo(String tag) {
    return '#$tag を含む公開の投稿が見つかりません。先にタグを宣伝する投稿をしてください';
  }

  @override
  String get communityTagSubmit => '申請する';

  @override
  String get composeTargetNormalTitle => 'ノートの作成';

  @override
  String get composeTargetReplyTitle => '返信';

  @override
  String get composeTargetQuoteTitle => '引用';

  @override
  String get composeEmojiPickerTitle => '絵文字';

  @override
  String get composeEmojiPickerClose => '閉じる';

  @override
  String get composePollRemoveTooltip => '投票を削除';

  @override
  String composePollChoiceHint(int index) {
    return '回答$index';
  }

  @override
  String get composePollChoiceDeleteTooltip => '削除';

  @override
  String get composePollAddChoice => 'その他';

  @override
  String get composePollTimed => '時間指定';

  @override
  String get composePollMultiple => '複数回答';

  @override
  String get composePollUnitDays => '日';

  @override
  String get composePollUnitHours => '時間';

  @override
  String get composePollUnitMinutes => '分';

  @override
  String get composePollUnitSeconds => '秒';

  @override
  String get composeDraftsTitle => '下書き';

  @override
  String get composeDraftsCancel => 'キャンセル';

  @override
  String get composeDraftsDelete => '削除';

  @override
  String get composeDraftsSwipeDelete => '削除';

  @override
  String get composeDraftsSwipeCopy => '内容をコピー';

  @override
  String get composeDraftsCopied => '下書きの内容をコピーしました';

  @override
  String get composePreview => 'プレビュー';

  @override
  String get composePreviewClose => '閉じる';

  @override
  String composePreviewAttachments(int count) {
    return '添付 $count 件(送ると付きます)';
  }

  @override
  String get composeDraftsSaveAndClose => '今の内容を保存して閉じる';

  @override
  String get composeDraftsOverwriteAndClose => '今の内容を上書き保存して閉じる';

  @override
  String get composeDraftsSaveNewAndClose => '今の内容を新しい下書きにして閉じる';

  @override
  String get composeDraftsEmpty => '下書きはありません';

  @override
  String composeDraftsAttachmentCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '添付 $count',
    );
    return '$_temp0';
  }

  @override
  String get composeDraftsOpenNow => '開いている';

  @override
  String get composeDraftsSelectOff => '選択解除';

  @override
  String get composeDraftsSelect => '選択';

  @override
  String composeDraftsSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '$_temp0';
  }

  @override
  String composeDraftTitleAttachments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '(添付 $count 件)',
    );
    return '$_temp0';
  }

  @override
  String get composeDraftTitleEmpty => '(本文なし)';

  @override
  String get composeDraftTargetReply => '返信';

  @override
  String get composeDraftTargetQuote => '引用';

  @override
  String get composeDraftTargetPost => '投稿';

  @override
  String get composeReactionAcceptanceAll => '全て';

  @override
  String get composeReactionAcceptanceLikeOnly => 'いいねのみ';

  @override
  String get composeReactionAcceptanceLikeOnlyForRemote => '外部からはいいね';

  @override
  String get composeReactionAcceptanceNonSensitiveOnly => '非センシティブのみ';

  @override
  String
  get composeReactionAcceptanceNonSensitiveOnlyForLocalLikeOnlyForRemote =>
      '非センシティブ&外部からはいいねのみ';

  @override
  String get composeEmojiResizeHandleSemantics => 'サイズ変更ハンドル';

  @override
  String get composeEmojiSectionHistory => '履歴';

  @override
  String get composeEmojiSectionPrediction => '予測';

  @override
  String get composeEmojiBundleEditTitle => 'バンドル編集';

  @override
  String get composeEmojiBundleEditMessage => 'バンドルの編集は準備中です。';

  @override
  String get composeEmojiSectionDefault => 'デフォルト';

  @override
  String get composeEmojiCustomEmpty => '独自の絵文字はありません';

  @override
  String get composeEmojiSectionServer => 'サーバー';

  @override
  String get composeEmojiGenreOther => 'その他';

  @override
  String composeEmojiGroupHeading(String name) {
    return '・$name';
  }

  @override
  String get composeEmojiSearchHint => '検索';

  @override
  String get composeEmojiStickersEmpty => '使えるアセットパックがありません(ストアからインストールできます)';

  @override
  String get composeEmojiSectionSearchResults => '検索結果';

  @override
  String get composeEmojiSearchNoHit => '見つかりません';

  @override
  String composeEmojiIndexProgress(int done, int total) {
    return '意味検索を準備中 $done / $total';
  }

  @override
  String get composeVisibilityHome => 'ホーム';

  @override
  String get composeVisibilityFollowers => 'フォロワー';

  @override
  String get composeVisibilityPublic => 'パブリック';

  @override
  String composeVisibilityTooltip(String label) {
    return '公開範囲: $label';
  }

  @override
  String get composeLocalOnlyOnTooltip => '連合なし(このサーバーのみ)';

  @override
  String get composeLocalOnlyOffTooltip => '連合あり(タップで連合なしに)';

  @override
  String composeReactionAcceptanceTooltip(String label) {
    return 'リアクションの受け入れ: $label';
  }

  @override
  String get composeOn => 'オン';

  @override
  String get composeOff => 'オフ';

  @override
  String composeTextPluginTooltip(String label, String state) {
    return '$label($state・長押しで設定)';
  }

  @override
  String get composeTextPluginHereTitle => 'このコンポーザーでオン';

  @override
  String get composeTextPluginHereSubtitle => '本文の変化をこのプラグインに渡します';

  @override
  String get composeTextPluginAutoTitle => '次からも自動でオン';

  @override
  String composeTextPluginAutoDefault(String state) {
    return 'プラグインの既定($state)';
  }

  @override
  String composeTextPluginAutoOverridden(String state) {
    return '設定で上書き中(既定は $state)';
  }

  @override
  String get composeTextPluginResetDefault => 'プラグインの既定に戻す';

  @override
  String composeTextPluginCaption(String name) {
    return '$name · テキスト加工';
  }

  @override
  String get composeHeaderPost => '投稿';

  @override
  String get composeHeaderReply => '返信';

  @override
  String get composeHeaderQuote => '引用';

  @override
  String get composeCloseOverwriteTitle => '下書きを上書きしますか';

  @override
  String get composeCloseSaveTitle => '下書きに保存しますか';

  @override
  String get composeCloseOverwriteMessage => '開いている下書きを今の内容で上書きして閉じます。';

  @override
  String get composeCloseSaveMessage => '今の内容を下書きに残して閉じます。';

  @override
  String get composeCloseOverwrite => '上書き';

  @override
  String get composeCloseSaveNew => '新規保存';

  @override
  String get composeCloseSave => '保存';

  @override
  String get composeCloseDiscard => '変更を破棄';

  @override
  String get composeCancel => 'キャンセル';

  @override
  String get composeMultiNormal => '通常投稿';

  @override
  String get composeMultiLinked => 'ノード連動';

  @override
  String get composeRasqTarget => 'RASQ に投稿';

  @override
  String get composeTargetMatchedTooltip => 'ポスト先ノードの条件に一致';

  @override
  String get composeTargetCustomize => '投稿先のカスタマイズ';

  @override
  String get composeMultiSelectOff => '複数選択を解除';

  @override
  String get composeMultiSelectOn => '複数選択モード';

  @override
  String get composeLinkedConfirmTitle => '連動投稿の確認';

  @override
  String get composeLinkedConfirmSame => '同内容で連動投稿';

  @override
  String get composeLinkedConfirmAlt => '代わりのフォーマットで連動投稿';

  @override
  String get composeLinkedConfirmPost => 'この内容で投稿する';

  @override
  String get composeRasqNoServer => 'RASQ のサーバーが設定されていません';

  @override
  String get composeRasqOverLimit => 'RASQ の上限を超えています';

  @override
  String get composeRasqTextOnlyTip => 'RASQ の返信には投票を付けられません';

  @override
  String composePickImageFailed(String error) {
    return '画像を選択できませんでした: $error';
  }

  @override
  String get composePickVideoLibrary => 'ライブラリの動画';

  @override
  String get composePickVideoFile => 'ファイルから(動画 / 音声)';

  @override
  String composePickNotMedia(String name) {
    return '動画 / 音声のファイルではありません: $name';
  }

  @override
  String composePickMediaFailed(String error) {
    return '動画 / 音声を選択できませんでした: $error';
  }

  @override
  String get composeRasqNotLoggedIn => 'RASQ アカウントにログインしていません';

  @override
  String composeRasqMediaTooLarge(int mb) {
    return 'RASQ への投稿では、動画 / 音声は 1 つ $mb MB までです';
  }

  @override
  String get composeRasqReplyTextOnly =>
      'RASQ の返信には投票を付けられません(Swing のスレッドへの返信だけ)';

  @override
  String composeRasqReplyMaxChars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'RASQ の返信は $count 文字までです',
    );
    return '$_temp0';
  }

  @override
  String composeRasqMaxImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'RASQ への投稿は、添付 $count つまでです',
    );
    return '$_temp0';
  }

  @override
  String composeRasqMaxChars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'RASQ への投稿は $count 文字までです',
    );
    return '$_temp0';
  }

  @override
  String composeRasqMaxPollChoices(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'RASQ への投稿は、投票の選択肢 $count 個までです',
    );
    return '$_temp0';
  }

  @override
  String get composeRasqPosted => 'RASQ に投稿しました';

  @override
  String get composeRasqReplyQuota => 'RASQ の返信は 100 件までです。古い返信を消してください';

  @override
  String get composeRasqPostQuota => 'RASQ への投稿は 3 件までです。古い投稿を消してください';

  @override
  String composeRasqPostFailed(String error) {
    return 'RASQ に投稿できませんでした: $error';
  }

  @override
  String get composePolicyConfirmTitle => '送る前の確認';

  @override
  String get composePolicyConfirmSend => 'このまま送る';

  @override
  String get composePolicyConfirmEdit => '書き直す';

  @override
  String get composeSending => '送信中…';

  @override
  String composeModerationDelay(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '検閲による遅延: あと $seconds 秒',
    );
    return '$_temp0';
  }

  @override
  String composeUploading(int index, int total) {
    return 'アップロード中 $index/$total';
  }

  @override
  String composeLinkedFailed(String errors) {
    return '連動投稿に失敗しました: $errors(本体は投稿済みです)';
  }

  @override
  String composeSendFailed(String error) {
    return '送信に失敗しました: $error';
  }

  @override
  String composePostNoticeForAccount(String account, String message) {
    return '$account: $message';
  }

  @override
  String get composeDraftsButton => '下書き';

  @override
  String get composeDirectReplyNote => 'ダイレクト投稿への返信(相手にだけ届きます)';

  @override
  String get composeChooseTargetTooltip => '投稿先を選ぶ';

  @override
  String get composeCwHint => '注釈..';

  @override
  String get composeCwRemoveTooltip => '注釈を外す';

  @override
  String get composeDmHint => 'メッセージを入力..';

  @override
  String get composeTextHint => 'いいことがありますように！';

  @override
  String composeHashtagUsers(String tag, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$tag  $count人',
    );
    return '$_temp0';
  }

  @override
  String get composeToolCamera => 'カメラ';

  @override
  String get composeToolImage => '画像';

  @override
  String get composeToolVideo => '動画 / 音声';

  @override
  String get composeToolCw => '隠す(注釈)';

  @override
  String get composeToolPoll => '投票';

  @override
  String get composeToolEmoji => '絵文字';

  @override
  String get composeToolReorder => '道具の並び替え';

  @override
  String get composeToolReorderHint => '道具を長押しして、並べたい位置の隙間に移動します';

  @override
  String get composeToolReorderReset => '元の並びに戻す';

  @override
  String get composeToolTextPlugins => 'テキスト加工プラグイン';

  @override
  String get composeToolDecoration => 'MFM / Markdown';

  @override
  String get composeToolOptions => '投稿のオプション(公開範囲など)';

  @override
  String get composeSendReply => '返信';

  @override
  String get composeSend => '送信';

  @override
  String get composeAttachmentRemove => '削除';

  @override
  String get composeAttachmentEdit => '加工';

  @override
  String get composeAttachmentUnsensitive => 'センシティブ解除';

  @override
  String get composeAttachmentSensitive => 'センシティブにする';

  @override
  String get composeTargetUnavailable => '投稿先のアカウントは今は使えません(保護者が止めています)';

  @override
  String composeVisibilityPublicOnlyTitle(String sns) {
    return '$sns では公開範囲を選べません';
  }

  @override
  String get composeVisibilityPublicOnlyBody => 'この投稿は公開になり、誰でも見られます。公開で送りますか?';

  @override
  String get composeVisibilityPublicOnlySend => '公開で送る';

  @override
  String composeAttachmentLimit(int max) {
    return 'この投稿先の添付は $max 件までです';
  }

  @override
  String get composeDraftFolderInbox => '受け取った下書き';

  @override
  String composeDraftFolderFrom(String name) {
    return '$name から';
  }

  @override
  String composeDraftFolderViaDevice(String name) {
    return '$name から(この端末のフォルダー)';
  }

  @override
  String get composeDraftFolderDiscard => '受け取らずに消す';

  @override
  String get composeDraftFolderSend => '送る';

  @override
  String composeDraftFolderSendTitle(int count) {
    return '$count 件の下書きを送る';
  }

  @override
  String get composeDraftFolderMediaOnly => '添付のメディアだけ送る';

  @override
  String get composeDraftFolderDevice => 'この端末のフォルダー';

  @override
  String get composeDraftFolderDeviceNote => 'この端末のどのアカウントからも受け取れます';

  @override
  String get composeDraftFolderNote =>
      '送り先はこの端末の自分の RASQ アカウントだけです。サーバーには送りません。受け取ると、その下書きに取り込まれます(送った側の下書きは残ります)。';

  @override
  String composeDraftFolderSent(int count) {
    return '$count 件送りました';
  }

  @override
  String get composeDraftsSwipeShare => '共有';

  @override
  String get composeDraftShareTitle => '下書きを共有';

  @override
  String get composeDraftShareEmptyText => '(文面なし)';

  @override
  String composeDropHint(int count) {
    return '離すと添付します(あと $count 件)';
  }

  @override
  String composeDropFull(int max) {
    return '添付は $max 件までです';
  }

  @override
  String composeDropNotMedia(String names) {
    return 'メディアではないので添付しませんでした: $names';
  }

  @override
  String composeDropOverLimit(int max, int count) {
    return '添付は $max 件までなので、$count 件は入れませんでした';
  }

  @override
  String get composeEmojiSearchUnicodeSection => '絵文字';

  @override
  String get composeMediaPickTypeLabel => '動画 / 音声';

  @override
  String get composeMediaMotionVideoLabel => '動画にする(付いている動画を、タイルの中で再生。音つき)';

  @override
  String get composeMediaMotionAudioLabel => '動画にする(タイルの静止画 + 付いている音声)';

  @override
  String composeMediaMotionAnimatedLabel(int fps, int seconds) {
    return '動画にする(動いている様子を $fps コマ/秒で $seconds 秒)';
  }

  @override
  String get composeMediaMotionVideoNote => 'この投稿には動画が付いています。';

  @override
  String get composeMediaMotionAudioNote => 'この投稿には音声が付いています。';

  @override
  String get composeMediaMotionAnimatedNote => 'この投稿には動く絵(GIF / 動く MFM)があります。';

  @override
  String get composeMediaPostNotOnScreen => '投稿が画面に出ていません';

  @override
  String get composeMediaSourceFetchFailed => '元のファイルを取得できませんでした';

  @override
  String composeMediaFormatUnreadable(String ext) {
    return 'この端末は $ext 形式を読めません(静止画なら貼れます)';
  }

  @override
  String composeMediaSourceOpenFailed(String ext, int bytes) {
    return '元のファイル(.$ext、$bytes バイト)を開けませんでした';
  }

  @override
  String get composeMediaTabMine => '自分の投稿';

  @override
  String get composeMediaTabReacted => 'リアクション';

  @override
  String get composeMediaTabFavorites => 'ブックマーク';

  @override
  String get composeMediaTabSearches => '最近の検索';

  @override
  String get composeMediaStyleThread => 'スレッド';

  @override
  String get composeMediaStyleInline => 'インライン';

  @override
  String get composeMediaPostImageTitle => 'ノート画像の追加';

  @override
  String get composeMediaCancel => 'キャンセル';

  @override
  String get composeMediaConfirm => '決定';

  @override
  String get composeMediaNoAccount => 'アカウントがありません';

  @override
  String get composeMediaSearchUnsupported => 'この SNS では投稿の検索が使えません';

  @override
  String composeMediaTabUnsupported(String tab) {
    return 'この SNS では「$tab」が使えません';
  }

  @override
  String composeMediaFetchFailed(String error) {
    return '取得できませんでした: $error';
  }

  @override
  String get composeMediaCaptureRetry => '選んだ投稿が画面に出ている状態で、もう一度「決定」を押してください';

  @override
  String composeMediaVideoFailed(String error) {
    return '動画にできませんでした: $error';
  }

  @override
  String get composeMediaFilterHistoryHint => '検索の履歴を絞り込む';

  @override
  String get composeMediaFilterListHint => '一覧を絞り込む';

  @override
  String get composeMediaFilterFromHistoryTooltip => '最近の検索から入れる';

  @override
  String get composeMediaStyleHeading => '見た目';

  @override
  String composeMediaSearchResultsTitle(String query) {
    return '「$query」の検索結果';
  }

  @override
  String get composeMediaSearchBack => '最近の検索に戻る';

  @override
  String composeMediaExcludedNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '公開範囲を限った投稿 $count 件は出していません。',
    );
    return '$_temp0';
  }

  @override
  String get composeMediaAsVideoOffNote => 'オフ = その瞬間の静止画';

  @override
  String get composeMediaExporting => '動画にしています…';

  @override
  String get composeMediaExportRunning => '動画を書き出しています(ほかの画面を見られます)';

  @override
  String get composeMediaExportOpen => '開く';

  @override
  String get composeMediaExportDone => '動画の書き出しが終わりました';

  @override
  String composeMediaExportFailed(String error) {
    return '動画を書き出せませんでした: $error';
  }

  @override
  String get composeMediaExportHeader => '書き出し中…';

  @override
  String get composeMediaExportCancelled => '書き出しを取り消しました(添付は元のままです)';

  @override
  String get composeMediaHistoryEmpty => '最近の検索はありません(検索ホームで検索すると、ここに並びます)';

  @override
  String get composeMediaHistoryNoMatch => '当てはまる検索はありません';

  @override
  String get composeMediaPostsEmpty => '投稿はありません';

  @override
  String get composeMediaPostsNoMatch => '当てはまる投稿はありません(「もっと読む」で続きも探せます)';

  @override
  String get composeMediaLoadMore => 'もっと読む';

  @override
  String composeMediaRepostProhibitedNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '使用・転載禁止の表記があるため $count 件を外しました',
    );
    return '$_temp0';
  }

  @override
  String composeMediaRepostUnknownNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '使用・転載禁止の表記を確かめられず $count 件を外しました',
    );
    return '$_temp0';
  }

  @override
  String get composeMediaRepostRecheck => '確かめ直す';

  @override
  String get composeMediaExportDraftUpdated => '書き出しが終わったので、下書きを更新しました';

  @override
  String get composeMfmFnX2 => '2倍に拡大';

  @override
  String get composeMfmFnX3 => '3倍に拡大';

  @override
  String get composeMfmFnX4 => '4倍に拡大';

  @override
  String get composeMfmFnSmall => '小さく表示';

  @override
  String get composeMfmFnCenter => '中央寄せ';

  @override
  String get composeMfmFnBlur => 'ぼかし(ホバー/タップで解除)';

  @override
  String get composeMfmFnRotate => '回転';

  @override
  String get composeMfmPropRotateDeg => '角度(既定 90)';

  @override
  String get composeMfmFnFlip => '反転';

  @override
  String get composeMfmPropFlipH => '左右';

  @override
  String get composeMfmPropFlipV => '上下';

  @override
  String get composeMfmFnFg => '文字色';

  @override
  String get composeMfmPropFgColor => '16進(例: ff0000)';

  @override
  String get composeMfmFnBg => '背景色';

  @override
  String get composeMfmPropBgColor => '16進(例: ffff00)';

  @override
  String get composeMfmFnShake => '振動';

  @override
  String get composeMfmPropShakeSpeed => '例: 0.5s';

  @override
  String get composeMfmFnSpin => '回転アニメ';

  @override
  String get composeMfmPropSpinSpeed => '例: 1.5s';

  @override
  String get composeMfmPropSpinLeft => '逆回転';

  @override
  String get composeMfmPropSpinAlternate => '往復';

  @override
  String get composeMfmPropSpinX => '横軸';

  @override
  String get composeMfmPropSpinY => '縦軸';

  @override
  String get composeMfmFnJump => 'ジャンプ';

  @override
  String get composeMfmPropJumpSpeed => '例: 0.75s';

  @override
  String get composeMfmFnBounce => 'バウンド';

  @override
  String get composeMfmPropBounceSpeed => '例: 0.75s';

  @override
  String get composeMfmFnRainbow => '虹色';

  @override
  String get composeMfmPropRainbowSpeed => '例: 1s';

  @override
  String get composeMfmFnTwitch => 'ぴくぴく';

  @override
  String get composeMfmPropTwitchSpeed => '例: 0.5s';

  @override
  String get composeMfmFnJelly => 'ぷるぷる';

  @override
  String get composeMfmPropJellySpeed => '例: 1s';

  @override
  String get composeMfmFnTada => 'じゃーん';

  @override
  String get composeMfmPropTadaSpeed => '例: 1s';

  @override
  String get composeMfmFnPlain => '装飾を無効化';

  @override
  String get composeMfmSectionFunctions => '関数(\$[…])';

  @override
  String get composeMfmSectionMarkup => '書式(** や <i> など)';

  @override
  String get composeMfmItalicTagDescription => '<i>斜体</i> で表示';

  @override
  String get composeMfmQuoteName => '引用';

  @override
  String get composeMfmQuoteDescription => '行の頭に > を付けて引用';

  @override
  String get composeMfmFnFont => '書体を変える';

  @override
  String get composeMfmPropFontSerif => '明朝体(serif)';

  @override
  String get composeMfmPropFontMonospace => '等幅(monospace)';

  @override
  String get composeMfmPropFontCursive => '筆記体(cursive)';

  @override
  String get composeMfmPropFontFantasy => '装飾体(fantasy)';

  @override
  String get composeMfmFnPosition => '位置をずらす';

  @override
  String get composeMfmPropPositionX => '横(文字の大きさ単位、例: 0.5)';

  @override
  String get composeMfmPropPositionY => '縦(文字の大きさ単位、例: -1)';

  @override
  String get composeMfmFnScale => '拡大・縮小(最大 5 倍)';

  @override
  String get composeMfmPropScaleX => '横の倍率(例: 0.5)';

  @override
  String get composeMfmPropScaleY => '縦の倍率(例: 1.5)';

  @override
  String get composeMfmFnBorder => '枠線';

  @override
  String get composeMfmPropBorderStyle => '線の種類(solid / dashed / dotted など)';

  @override
  String get composeMfmPropBorderWidth => '太さ(px、既定 1)';

  @override
  String get composeMfmPropBorderColor => '16進(既定はアクセント色)';

  @override
  String get composeMfmPropBorderRadius => '角の丸み(px)';

  @override
  String get composeMfmPropBorderNoclip => 'はみ出しを切らない';

  @override
  String get composeMfmFnRuby => 'ルビ(「本文 読み」の形で書く)';

  @override
  String get composeMfmSampleRuby => '漢字 かんじ';

  @override
  String get composeMfmFnUnixtime => 'UNIX 時刻(秒)を日時で表示';

  @override
  String get composeMfmFnSparkle => 'きらきら';

  @override
  String get composeMfmPropDelay => '開始を遅らせる(例: 0.5s)';

  @override
  String get composeMfmSearchButton => '検索';

  @override
  String get composeMfmMarkdownBoldName => '太字';

  @override
  String get composeMfmMarkdownBoldDescription => '**強調** で表示';

  @override
  String get composeMfmMarkdownItalicName => '斜体';

  @override
  String get composeMfmMarkdownItalicDescription => '*斜体* で表示';

  @override
  String get composeMfmMarkdownStrikeName => '取り消し線';

  @override
  String get composeMfmMarkdownStrikeDescription => '~~取り消し~~ で表示';

  @override
  String get composeMfmMarkdownInlineCodeName => 'インラインコード';

  @override
  String get composeMfmMarkdownInlineCodeDescription => '`コード` で表示';

  @override
  String get composeMfmMarkdownCodeBlockName => 'コードブロック';

  @override
  String get composeMfmMarkdownCodeBlockDescription => '複数行のコードを枠で表示';

  @override
  String get composeMfmMarkdownHeadingName => '見出し';

  @override
  String get composeMfmMarkdownHeadingDescription => '行頭に # を付ける';

  @override
  String get composeMfmMarkdownLinkName => 'リンク';

  @override
  String get composeMfmMarkdownLinkDescription => '[表示名](URL) の形';

  @override
  String get composeMfmClose => '閉じる';

  @override
  String get composeMfmSample => 'サンプル';

  @override
  String composeMfmSampleWithEmoji(String emoji) {
    return 'サンプル $emoji';
  }

  @override
  String get composeMfmBackTooltip => '一覧へ戻る';

  @override
  String get composeMfmApply => '決定';

  @override
  String get composeMfmNoProps => 'この関数にプロパティーはありません。';

  @override
  String get composePolicyTypeSexual => '性的な表現';

  @override
  String get composePolicyTypeViolence => '暴力・脅し';

  @override
  String get composePolicyTypeSelfHarm => '自傷・自殺';

  @override
  String get composePolicyTypeHarassment => '暴言・嫌がらせ';

  @override
  String get composePolicyTypePersonalInfo => '個人情報(電話番号・メールアドレス・住所など)';

  @override
  String get composePolicyTypeLink => '外部へのリンク';

  @override
  String get composePolicyTypeMedia => '画像・動画';

  @override
  String get composePolicyTypeStimulus => '強い言葉';

  @override
  String get composePolicyTypeTopic => '決められた話題';

  @override
  String get composePolicyWhoGuardian => '保護者の設定';

  @override
  String get composePolicyWhoSanction => 'アカウントの制限';

  @override
  String composePolicyBlockedMediaUnmeasured(String who) {
    return '$whoにより画像・動画は送れません(添付を確認できません)。添付を外してください';
  }

  @override
  String composePolicyBlockedUnmeasured(String who, String label) {
    return '$whoにより送信できません(「$label」を確認できません)';
  }

  @override
  String composePolicyBlocked(String who, String label) {
    return '$whoにより、「$label」に該当する内容は送れません';
  }

  @override
  String composePolicyWarn(String label, String who) {
    return '「$label」に当たるかもしれません($who)。このまま送りますか?';
  }

  @override
  String customShareAddToRoom(String room) {
    return '「$room」に追加';
  }

  @override
  String customShareProposeToRoom(String room) {
    return '「$room」で提案';
  }

  @override
  String get customSharePlaceOnProfile => 'プロフィールに置く';

  @override
  String get customShareInviteBySwing => 'Swing で招待(みんなで使う)';

  @override
  String get customShareInstallToShare => 'インストールするとプロフィールや招待で共有できます';

  @override
  String customAddedToRoom(String name) {
    return '「$name」をルームに追加しました';
  }

  @override
  String customAddToRoomFailed(String error) {
    return '追加できませんでした: $error';
  }

  @override
  String customShareProposedToRoom(String name) {
    return '「$name」をルームで提案しました';
  }

  @override
  String get customSharePlacedOnProfile => 'プロフィールに置きました';

  @override
  String customPlaceFailed(String error) {
    return '置けませんでした: $error';
  }

  @override
  String customInvitedBySwingNotified(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人',
    );
    return 'Swing で招待しました(RASQ の通知 $_temp0)';
  }

  @override
  String get customInvitedBySwing => 'Swing で招待しました';

  @override
  String get customInviteTitle => 'Swing で招待';

  @override
  String customInviteSendFailed(String error) {
    return '送れませんでした: $error';
  }

  @override
  String customInviteHeading(String title) {
    return '「$title」に招待';
  }

  @override
  String get customInviteIntroOwnPage => 'Swing で届けます。見た人は、あなたのページに一緒に入ります。';

  @override
  String get customInviteIntroCurrentPage =>
      'Swing で届けます。見た人は、いま開いているページに一緒に入ります。';

  @override
  String get customInviteHelp =>
      '届け先: 押す = Swing を届ける ・ 2 回続けて押す = RASQ の通知でも知らせる 🔔';

  @override
  String get customInviteFollowers => 'フォロワー';

  @override
  String get customInviteNoLists => 'RASQ リストを作ると、リストに入れた人も招待できます';

  @override
  String get customInviteTextHint => 'ひとこと(なくてもよい)';

  @override
  String get customInviteTtl => '消えるまで';

  @override
  String customInviteTtlHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours 時間',
    );
    return '$_temp0';
  }

  @override
  String get customInviteSendWithNotify => 'Swing で招待(通知も送る)';

  @override
  String get customInviteErrorVersionNotAvailable =>
      '接続中のストアに審査済みの版がないため、同梱サンプルのままでは共有できません';

  @override
  String get customInviteErrorNotShared => 'みんなで使うプラグインではありません';

  @override
  String get customInviteErrorSessionNotShareable =>
      'このページのセッションは Swing では招待できません';

  @override
  String get customInviteErrorSwingLimit => '同時に出しておける Swing は 20 個までです';

  @override
  String customInviteTargetWithNotify(String label) {
    return '$label(通知も送る)';
  }

  @override
  String get customInviteTargetHint => '押すと選ぶ / 外す。2 回続けて押すと、通知も送る';

  @override
  String get customProfileLimit => 'ページに置けるのは 8 個までです';

  @override
  String get customProfileSideloadReplace => '上げ直す(新しい版)';

  @override
  String get customProfileSideloadRemove => 'ページから外す';

  @override
  String customProfileRemoveFailed(String error) {
    return '外せませんでした: $error';
  }

  @override
  String customLoadFailed(String error) {
    return '読み込めませんでした: $error';
  }

  @override
  String get customProfileEmptyMine =>
      '「+ 追加」で Markdown のページや、カスタムプラグインを置けます。訪れた人がここから開けます。';

  @override
  String get customProfileEmpty => 'ページはまだありません。';

  @override
  String get customProfileSharedNotStarted => 'みんなで使う(まだ始まっていません)';

  @override
  String get customProfileShared => 'みんなで使う';

  @override
  String get customSolo => '1 人で使う';

  @override
  String customProfileHostPage(String title) {
    return '$title のホスト用ページ';
  }

  @override
  String get customProfileHostPageSubtitle => 'あなたにだけ出ます';

  @override
  String get customProfileMdPageWithDraft => 'ページ ・ 書きかけの下書きあり';

  @override
  String get customProfileMdPage => 'ページ';

  @override
  String get customProfileUntitled => '(無題)';

  @override
  String get customProfileDraft => '下書き(この端末だけ)';

  @override
  String customProfileSideloadSubtitle(String version) {
    return '自作プラグイン ・ 制限モード ・ v$version';
  }

  @override
  String get customMenu => 'メニュー';

  @override
  String get customProfileAdd => '追加';

  @override
  String get customProfileLoginToPlace => 'RASQ アカウントにログインすると置けます';

  @override
  String customProfileSideloadPlaced(String name) {
    return '「$name」を置きました(訪れた人の端末では制限モードで動きます)';
  }

  @override
  String get customProfileSideloadErrorNotProfilePage =>
      'RASQ のページに置けるのは、プロフィールの面を持つ 1 人で使うページ型だけです';

  @override
  String get customProfileSideloadErrorLimit => '自作プラグインは 4 つまでです';

  @override
  String get customProfileSideloadErrorInvalidPackage =>
      '配布物を読めませんでした(.rspkg / .rasqpkg)';

  @override
  String get customClose => '閉じる';

  @override
  String get customProfileAddTitle => 'ページを追加';

  @override
  String get customProfileAddMd => 'Markdown のページを書く';

  @override
  String get customProfileAddMdSubtitle =>
      '下書きはこの端末に残し、「公開」で出します。MFM は HTML 風のタグで';

  @override
  String get customProfileAddSideload => '自作プラグインを置く(.rspkg / .rasqpkg)';

  @override
  String get customProfileAddSideloadSubtitle =>
      '審査していないプラグイン。訪れた人の端末では制限モード(通信などなし)で動きます';

  @override
  String get customProfileAddStoreSection => 'ストアのカスタムプラグイン';

  @override
  String get customProfileAddStoreEmpty => 'ページに置けるカスタムプラグインを入れていません';

  @override
  String get customProfileAddStorePlaced => '置いています(押すと外す)';

  @override
  String get customProfileAddStoreTapToPlace => '押すと置く';

  @override
  String get customProfileAddStoreHasHostPage => 'ホスト用ページあり';

  @override
  String get customListSeparator => ' ・ ';

  @override
  String customProfileChangeFailed(String error) {
    return '変えられませんでした: $error';
  }

  @override
  String get customSearchStore => 'ストアで探す';

  @override
  String get customPluginDemoPlay => 'デモを再生';

  @override
  String get customPluginDemoReturnSettings => '設定へ戻る';

  @override
  String get customPluginDemoConnectionFailed =>
      'デモを開始できません。ダミーSNSの接続先を確認してください。';

  @override
  String get customPluginDemoStart => 'デモを開始';

  @override
  String get customPluginDemoNoSns => '利用できるSNSプラグインがありません';

  @override
  String get customPluginsTitle => 'カスタムプラグイン';

  @override
  String get customPluginsJoinByCode => '招待コードで参加';

  @override
  String get customPluginsInviteCode => '招待コード';

  @override
  String get customPluginsJoin => '参加';

  @override
  String get customPluginsInstalled => 'インストール済み';

  @override
  String get customPluginsEmpty => 'まだありません。ストアの「カスタム」から探せます。';

  @override
  String get customPluginsShared => 'みんなで使える';

  @override
  String get customPluginsProfile => 'プロフィール';

  @override
  String get customPluginsSearchStore => 'ストアでカスタムプラグインを探す';

  @override
  String get customPluginsInviteNotFound =>
      'この招待コードのセッションは見つかりません(閉じられたかもしれません)';

  @override
  String get customPluginsInviteTitle => '招待';

  @override
  String get customPluginsJoinFailed => '参加できませんでした';

  @override
  String get customPageLoadFailed => '読み込めませんでした';

  @override
  String customPageNotPagePlugin(String name) {
    return '$name はページ型のプラグインではありません';
  }

  @override
  String customPageSoloPlugin(String name) {
    return '$name は 1 人で使うプラグインです(みんなでは使えません)';
  }

  @override
  String customPageJoinFailed(String error) {
    return 'セッションに入れませんでした: $error';
  }

  @override
  String get customPageNoPage => 'プラグインがページを返しませんでした';

  @override
  String customPageWrongSession(String name) {
    return '$name のセッションではありません';
  }

  @override
  String customPageLeftWrongSession(String name) {
    return '$name のセッションではないため抜けました';
  }

  @override
  String customPageDisconnectedWithError(String error) {
    return '接続が切れました: $error';
  }

  @override
  String get customPageDisconnected => '接続が切れました';

  @override
  String get customPageError => 'エラー';

  @override
  String get customPageBusy => 'サーバーが混み合っています。しばらくしてから開き直してください';

  @override
  String get customPageMenuInvite => '招待(Swing で送る)';

  @override
  String get customPageMenuCopyCode => '招待コードをコピー';

  @override
  String get customPageMenuCopyLink => '招待リンクをコピー';

  @override
  String customPageMenuParticipants(int count) {
    return '参加者($count)';
  }

  @override
  String get customPageMenuCloseSession => 'セッションを閉じる';

  @override
  String get customPageViewInStore => 'ストアで見る';

  @override
  String customPageCodeCopied(String code) {
    return '招待コード $code をコピーしました';
  }

  @override
  String get customPageLinkCopied => '招待リンクをコピーしました';

  @override
  String get customPageParticipants => '参加者';

  @override
  String get customPageCloseConfirmTitle => 'セッションを閉じますか?';

  @override
  String get customPageCloseConfirmMessage => '参加している全員のページで、共有の値が止まります。';

  @override
  String get customCancel => 'キャンセル';

  @override
  String customPageCloseFailed(String error) {
    return '閉じられませんでした: $error';
  }

  @override
  String get customPageClosedBanner => 'このセッションは閉じられました(共有の値はもう変わりません)';

  @override
  String get customPageConsentBody =>
      'このページを開いている間だけ、インストールせずに動かします(閉じると消えます)。';

  @override
  String get customPageConsentPermissions => '使う権限';

  @override
  String get customPageConsentAccept => '使う';

  @override
  String get customPageConsentDecline => 'やめる';

  @override
  String get customPageNotInstalled => 'インストールされていません';

  @override
  String get customPageNotInstalledHint => 'ストアからインストールすると開けます';

  @override
  String get customPageOpenFailed => '開けませんでした';

  @override
  String get customClientHostOnly => 'ホストだけがデプロイできます';

  @override
  String get customClientSessionClosed => 'セッションが閉じています';

  @override
  String get customClientNoToken => 'RASQ アカウントのトークンがありません';

  @override
  String customAstellWaitingApproval(String name) {
    return '「$name」はホストの承認を待っています';
  }

  @override
  String customAstellApproveTitle(String name) {
    return '「$name」をこのルームで使いますか?';
  }

  @override
  String customAstellApproveMessage(String name) {
    return '$name さんからの提案です。承認すると全員が開けます(未導入の人は一時読み込みします)。';
  }

  @override
  String get customAstellApprove => '承認する';

  @override
  String customAstellProposed(String name) {
    return '「$name」を提案しました(ホストが承認すると使えます)';
  }

  @override
  String get customAstellEmptyHost =>
      'このルームで動くプラグインはまだありません。下の「プラグインを追加」から足せます。';

  @override
  String get customAstellEmptyMember =>
      'このルームで動くプラグインはまだありません。「プラグインを提案」でホストに頼めます。';

  @override
  String customAstellInUse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人が使用中',
    );
    return '$_temp0';
  }

  @override
  String customAstellInUseAddedBy(int count, String handle) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人が使用中',
    );
    return '$_temp0 ・ @$handle が追加';
  }

  @override
  String get customAstellOpen => '開く';

  @override
  String get customAstellRemove => 'ルームから外す';

  @override
  String get customAstellAdd => 'プラグインを追加';

  @override
  String get customAstellPropose => 'プラグインを提案';

  @override
  String get customPluginDemoProgress => 'デモの進捗';

  @override
  String get customSnsDiagnostics => 'デバッグとデモ';

  @override
  String get customSnsLogRecord => 'ログを記録する';

  @override
  String get customSnsLogRecordHint => '通信やプラグイン呼び出しの結果と所要時間を、この起動中に記録します。';

  @override
  String get customSnsLogExport => 'ログを書き出す';

  @override
  String get customSnsLogExportFailed => 'ログを書き出せませんでした。';

  @override
  String customSnsPermissionUse(String purpose) {
    return 'この権限でできること：$purpose';
  }

  @override
  String get customSnsPermissionWriteAccount => 'アカウント設定の変更';

  @override
  String get customSnsPermissionWriteVotes => 'アンケートへの投票';

  @override
  String get customSnsPermissionMastodon =>
      'read：投稿やアカウント情報を読みます。\nwrite：投稿やリアクションなどを作成・変更します。\nfollow：フォローやミュート、ブロックを管理します。';

  @override
  String get devGrantDebugAll => 'デバッグビルド: 全権限';

  @override
  String get devUrlInvalid => 'http(s) の URL を入れてください';

  @override
  String devUrlLoadFailed(String error) {
    return 'URL から読めませんでした: $error';
  }

  @override
  String devBoundaryTimelineFailed(String error) {
    return '境界TL: $error';
  }

  @override
  String devAssetLoadFailed(String error) {
    return 'アセットの読み込みに失敗: $error';
  }

  @override
  String devPkgLoaded(
    String rootId,
    String version,
    int children,
    String target,
  ) {
    return '.rasqpkg: $rootId $version(子 $children)→ $target を読み込み。';
  }

  @override
  String devPkgSigned(String fingerprint) {
    return '開発者鍵の署名 OK(指紋 $fingerprint)。ストアの審査は通っていません。';
  }

  @override
  String get devPkgUnsigned => '署名なし(.sig.json がありません)。出どころを確かめられません。';

  @override
  String get devPkgSlotFull => 'スロットに登録するとフル機能(自分の鍵の署名)';

  @override
  String get devPkgSlotRestricted =>
      'スロットに登録すると制限モード(自分の鍵の署名ではないため、通信 / GPU / storage.unsafe / interstitial・system の FOW / 共有・コンポーザー・ミュート・URL を開く関数は閉)';

  @override
  String devPathLoadFailed(String path, String error) {
    return '$path の読み込みに失敗(絶対パスか ~/ 始まりで指定してください): $error';
  }

  @override
  String get devFowClose => '閉じる';

  @override
  String get devFowSemantics => 'プラグインFOW';

  @override
  String get devRegisterNeedsMisskey => '実登録には Misskey アカウントでのログインが必要です';

  @override
  String get devTitle => 'WASMプラグイン試験 (dev)';

  @override
  String get devHostHint => 'インスタンス (例: misskey.io)';

  @override
  String get devFetchTimeline => 'TL取得';

  @override
  String get devBoundaryTimeline => '境界TL';

  @override
  String get devPathHint => '.wasm のパスからインポート (空欄=同梱アセット)';

  @override
  String get devLoad => '読み込み';

  @override
  String get devRegisterReal => '実登録';

  @override
  String get devUrlHint => 'URL から読む(審査の仮インポート用のリンク)';

  @override
  String get devUrlLoad => 'URL から読む';

  @override
  String get devOpenedFromLink =>
      'リンクから開きました。提供元を確認して「URL から読む」を押してください(審査中の版は制限モードで動作)。';

  @override
  String devParentInstalled(String id, String version) {
    return '親(土台)のプラグイン: $id $version(入っています)';
  }

  @override
  String devParentMissing(String id, String version) {
    return '親(土台)のプラグイン: $id $version— 先に入れてください';
  }

  @override
  String get devOpenInStore => 'ストアで開く';

  @override
  String devGrantDebugNote(String grant, String hint) {
    return '$grant(release ビルドでは段で絞ります: $hint)';
  }

  @override
  String devGrantMode(String mode, String hint) {
    return 'この画面: $mode — $hint';
  }

  @override
  String get devModeFull => 'フル機能';

  @override
  String get devModeBundled => 'フル機能(アプリ同梱)';

  @override
  String get devModeRestricted => '制限モード';

  @override
  String get devModeSwing => '制限モード(Swing)';

  @override
  String get devSlotRegister => 'スロットに登録';

  @override
  String devSlotRegistered(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '登録済み: $count',
    );
    return '$_temp0';
  }

  @override
  String devSlotModeHint(String hint) {
    return 'スロットの段: フル / 制限 — $hint';
  }

  @override
  String get devSlotReviewed => '審査済み';

  @override
  String get devSlotUnregister => '解除';

  @override
  String get devBoundaryHeader => '境界セッション: sns.timeline → Post ワイヤ → PostRow';

  @override
  String get devBoundaryClose => '閉じる';

  @override
  String devActionFailed(String action, String error) {
    return 'performAction($action) 失敗: $error';
  }

  @override
  String devReviewImportTooLarge(int maxBytes) {
    return '大きさが不正です($maxBytes bytes を超えています)';
  }

  @override
  String get devReviewImportExpired => 'リンクの期限が切れたか、違うリンクです。審査の画面で作り直してください';

  @override
  String devReviewImportHttpFailed(int status) {
    return '取得に失敗しました(HTTP $status)';
  }

  @override
  String devReviewImportBadSize(int bytes) {
    return '大きさが不正です($bytes bytes)';
  }

  @override
  String get devicePlansTitle => '端末の予定';

  @override
  String get devicePlansEmpty => '登録した予定はありません';

  @override
  String get devicePlansAction => '端末の予定に登録・管理';

  @override
  String get devicePlansAdd => '予定を追加';

  @override
  String get devicePlansManage => '予定を管理';

  @override
  String get devicePlansName => '予定の名前';

  @override
  String get devicePlansPost => '投稿の予定';

  @override
  String get devicePlansAstell => 'ASTell の開催予定';

  @override
  String get devicePlansNotification => '端末の時刻通知';

  @override
  String get devicePlansCalendar => '端末のカレンダー';

  @override
  String get devicePlansCalendarHint => '端末の既定カレンダーに登録します';

  @override
  String get devicePlansCheckDate => '候補の日時を確認してから保存してください';

  @override
  String get devicePlansClose => '閉じる';

  @override
  String get devicePlansSave => '保存';

  @override
  String get devicePlansDelete => '予定を削除';

  @override
  String get devicePlansError => '予定を更新できませんでした';

  @override
  String get devicePlansTitleRequired => '予定の名前を入力してください';

  @override
  String get devicePlansFutureRequired => '時刻通知には未来の日時を選んでください';

  @override
  String get devicePlansCalendarPermission => '端末の設定でカレンダーへのアクセスを許可してください';

  @override
  String get devicePlansCalendarUnavailable =>
      'カレンダーを更新できませんでした。予定を書き込めるカレンダーを確認してください';

  @override
  String get devicePlansNotificationUnavailable =>
      '時刻通知を登録できませんでした。端末の通知設定を確認してください';

  @override
  String get devicePlansToday => '今日';

  @override
  String get devicePlansMonths => '複数月カレンダー';

  @override
  String get devicePlansPreviousWeek => '前の週';

  @override
  String get devicePlansNextWeek => '次の週';

  @override
  String get devicePlansPreviousDay => '前の日';

  @override
  String get devicePlansNextDay => '次の日';

  @override
  String get devicePlansPreviousMonths => '前の6か月';

  @override
  String get devicePlansNextMonths => '次の6か月';

  @override
  String get devicePlansAdjust => '予定を調節';

  @override
  String get devicePlansStart => '開始';

  @override
  String get devicePlansEnd => '終了';

  @override
  String get devicePlansBody => '本文';

  @override
  String get devicePlansEndAfterStart => '終了は開始より後の日時を選んでください';

  @override
  String get devicePlansWeekAndDay => '週と日';

  @override
  String get devicePlansDayOnly => '日だけ';

  @override
  String get devicePlansPreview => '本文をプレビュー';

  @override
  String get devicePlansMarkdownHint =>
      'URL または [タイトル](https://example.com) を1行に書くとプレビューを埋め込めます';

  @override
  String get devicePlansSavedLocally => 'RASQ には保存しました。端末との同期は保存ボタンで再試行できます。';

  @override
  String get devicePlansSaved => 'RASQ に予定を保存しました。';

  @override
  String get dmRoomSettings => 'このDMの設定';

  @override
  String get dmRetry => '再読み込み';

  @override
  String get dmRoomEmpty => 'まだメッセージはありません';

  @override
  String get dmTabAll => '全て';

  @override
  String get dmTabFollowing => 'フォロー中';

  @override
  String get dmSettings => 'DM設定';

  @override
  String get dmSearchHint => 'DM を検索';

  @override
  String get dmSearchEmpty => '見つかりませんでした';

  @override
  String get dmFollowingEmpty => 'フォロー中のDMはありません';

  @override
  String get dmNewMessage => '新規メッセージ';

  @override
  String get dmUserSearchHint => 'ユーザー名で検索..';

  @override
  String get dmUserSearchIntro => 'DM を送る相手を検索します。';

  @override
  String get dmUserNotFound => '見つかりませんでした';

  @override
  String get dmEmptyTitle => 'DMはありません';

  @override
  String get dmEmptyHint => 'ダイレクト投稿(限定公開)がここに並びます';

  @override
  String get dmYouPrefix => 'あなた: ';

  @override
  String get dmMediaPlaceholder => '[メディア]';

  @override
  String get dmLastMessageHidden => 'このメッセージは表示できません';

  @override
  String get dmViewOptions => '表示';

  @override
  String get dmViewNewestBottom => '新しいメッセージを下に';

  @override
  String get dmViewLegacy => '前の表示(投稿の形)';

  @override
  String get dmBranchUntitled => '(本文なし)';

  @override
  String dmBranchCount(int count) {
    return '$count 件';
  }

  @override
  String dmBranchShowEarlier(int count) {
    return '前の $count 件を表示';
  }

  @override
  String dmThreadsUnread(int count) {
    return '新着: $count件';
  }

  @override
  String get dmJumpLatest => 'いちばん新しい DM へ';

  @override
  String get dmNewThread => '新しいスレッドで始める';

  @override
  String get dmThreadsShowAll => 'すべてのスレッドを並べて見る';

  @override
  String get emailLinkTitle => 'メールの確認';

  @override
  String get emailLinkInvalid => 'このリンクは正しくありません。メールに書いてあるコードを、コードの欄に入力してください。';

  @override
  String get emailLinkVerifying => 'メールを確認しています…';

  @override
  String get emailLinkVerified => 'メールを確認しました。';

  @override
  String get emailLinkSignedOut =>
      'RASQ アカウントにログインしてから、もう一度リンクを開いてください。下のコードを、設定 → アカウントとセキュリティのコードの欄に貼り付けても確認できます。';

  @override
  String get emailLinkFailed => '確認できませんでした。コードの期限が切れていたら、アプリからコードを送り直してください。';

  @override
  String get emailLinkRetry => 'もう一度試す';

  @override
  String get emailLinkToSecurity => 'アカウントとセキュリティへ';

  @override
  String get emailLinkResetLead => 'パスワードの再設定のコードです。再設定の画面に、メールとコードを入れて開きます。';

  @override
  String get emailLinkToReset => 'パスワードの再設定へ';

  @override
  String get emailLinkOtherLead => 'このコードを、開いている画面のコードの欄に貼り付けてください。';

  @override
  String get emailLinkCodeLabel => 'コード(メールの短いコードの代わりに使えます)';

  @override
  String get emailLinkCopy => 'コードをコピー';

  @override
  String get emailLinkCopied => 'コードをコピーしました';

  @override
  String get guestBundleTitle => 'この端末のバンドル';

  @override
  String get guestBundleDefaultName => 'この端末のバンドル';

  @override
  String get guestBundleLocalBadge => 'この端末のみ';

  @override
  String get guestBundleIntro => 'RASQ アカウントにログインせずに、この端末で SNS アカウントをまとめています。';

  @override
  String get guestBundleNoAccounts => 'まだ SNS アカウントがありません。';

  @override
  String get guestBundleTabMemos => 'メモ';

  @override
  String get guestBundleMemosEmpty =>
      'まだメモはありません。+ から書けます。メモはこの端末にだけ保存され、どこにも送られません。';

  @override
  String get guestBundleMemoCompose => 'メモを書く';

  @override
  String get guestBundleMemoTarget => 'メモ(この端末にだけ保存。どこにも送りません)';

  @override
  String get guestBundleMemoSaved => 'メモを保存しました';

  @override
  String get guestBundleMemoTextOnly => 'メモには本文と注釈だけを残せます(添付と投票は外してください)';

  @override
  String get guestBundleMemoEmpty => '本文を入れてください';

  @override
  String guestBundleMemoTooLong(int max) {
    return 'メモは $max 文字までです';
  }

  @override
  String guestBundleMemoFull(int max) {
    return 'メモは $max 件までです。古いメモを消してから書いてください';
  }

  @override
  String get guestBundleMemoCwShow => '表示';

  @override
  String get guestBundleMemoCwHide => '隠す';

  @override
  String get guestBundleMemoDeleteTooltip => 'メモを削除';

  @override
  String get guestBundleMemoDeleteTitle => 'メモを削除しますか?';

  @override
  String get guestBundleMemoDeleteMessage => 'この端末にしか無いので、元に戻せません。';

  @override
  String get guestBundleMemoDeleteConfirm => '削除';

  @override
  String get guestBundleMemoDeleteCancel => 'キャンセル';

  @override
  String get guestBundleSignInTitle => 'RASQ アカウント';

  @override
  String get guestBundleSignInText =>
      'ログインすると、このバンドルの SNS アカウントを RASQ アカウントへ引き継げます。メモはこの端末に残ります。';

  @override
  String get guestBundleSignInLogin => 'ログイン';

  @override
  String get guestBundleSignInCreate => '作る';

  @override
  String get guestBundleCarryTitle => 'RASQ アカウントへ引き継ぐ';

  @override
  String guestBundleCarryText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return 'このバンドルの SNS アカウント $_temp0を、ログインしている RASQ アカウントへ移せます。メモはこの端末に残ります。';
  }

  @override
  String guestBundleCarryTo(String handle) {
    return '@$handle へ引き継ぐ';
  }

  @override
  String guestBundleCarried(int count, String handle) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '$_temp0の SNS アカウントを @$handle へ引き継ぎました';
  }

  @override
  String guestBundleCarryMemosStay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return 'この端末のメモ($_temp0)は引き継がず、この端末に残ります。';
  }

  @override
  String get guestBundleShareTooltip => '共有';

  @override
  String get guestBundleShareTitle => 'バンドルを共有';

  @override
  String get guestBundleShareEmbedQr => '画像に複数アカウントの QR を埋め込む';

  @override
  String get guestBundleShareEmbedQrHint =>
      '左上の QR を RASQ で読むと全部のアカウントを、ほかの QR はそれぞれのプロフィールを開けます';

  @override
  String guestBundleShareEmbedQrOver(int max) {
    return '画像に載せるのは $max 件までです';
  }

  @override
  String get guestBundleShareRendering => '画像を作っています…';

  @override
  String get guestBundleShareButton => '共有する';

  @override
  String get guestBundleQrTitle => 'QR のアカウント';

  @override
  String guestBundleQrIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return 'QR から $_temp0のアカウントを読みました。タップで開きます。';
  }

  @override
  String get guestBundleQrNone => '読めるアカウントがありませんでした';

  @override
  String get guestBundleNodeTitle => 'タイムラインバンドル';

  @override
  String get guestBundleNodeDescription => 'バンドルの全部の SNS アカウントの TL をまとめて取得します';

  @override
  String get guestBundleNodeDetail => 'アカウントを足す / 外すと、アカウントごとの取得ノードを自動で並べ直します。';

  @override
  String guestBundleNodeSummary(String tl, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count アカウント',
    );
    return '$tl・$_temp0';
  }

  @override
  String get guestBundleEditTooltip => '名前とアイコンを変える';

  @override
  String get guestBundleLookTitle => '名前とアイコン';

  @override
  String get guestBundleLookNameLabel => '名前';

  @override
  String get guestBundleLookNameHint => '空にすると、最初の SNS アカウントの名前';

  @override
  String get guestBundleLookIconChange => 'アイコンを選ぶ';

  @override
  String get guestBundleLookIconRemove => 'アイコンを外す';

  @override
  String get guestBundleLookCaption =>
      'この端末にだけ保存します(サーバーには送りません)。RASQ アカウントを作ると、そちらの名前とアイコンになります。';

  @override
  String get guestBundleLookIconFailed => '画像を読めませんでした。';

  @override
  String get headerHintFromHeader => 'ヘッダーから';

  @override
  String get headerHintUnlinkedTitle => '見ていた SNS アカウントとつながっていません';

  @override
  String headerHintUnlinkedText(String account) {
    return '$account のヘッダーにこの RASQ アカウントが書かれていましたが、このアカウントは $account をつないでいません。ヘッダーにはだれでもハンドルを書けるので、本人のものとは限りません。';
  }

  @override
  String get headerHintLabel => 'RASQ';

  @override
  String get headerHintSwitchTitle => 'ヘッダーに RASQ アカウントの手がかりを入れる';

  @override
  String headerHintSwitchSubtitle(String handle) {
    return '上の縁に細い帯で @$handle を書きます。保存するとき、ヘッダーは 3:1 に切りそろえます';
  }

  @override
  String get headerHintSwitchDetail =>
      'ほかの人が SNS 上でこのプロフィールを見たとき、アプリがヘッダーを読んで RASQ アカウントへの入口を出します。サーバーに「誰のページを見たか」を問い合わせずに済みます。RASQ のプロフィールで「アカウントを表示」をオンにしていて、この SNS アカウントをつないで出しているときだけ書けます。';

  @override
  String headerHintPresent(String handle) {
    return 'いまのヘッダーには @$handle の手がかりが入っています';
  }

  @override
  String get headerHintApplyCurrent => 'いまのヘッダーに入れる';

  @override
  String get headerHintErase => 'ヘッダーの手がかりを消す';

  @override
  String get headerHintWriteFailed => 'ヘッダーの手がかりを書けませんでした(画像を読めませんでした)';

  @override
  String get headerHintRasqNoteOn =>
      'SNS のヘッダーにも手がかりを入れられます(各 SNS のプロフィール編集でヘッダーを保存し直す)。入れておくと、ほかの人のアプリはサーバーに問い合わせずにこのアカウントへ案内できます。';

  @override
  String get headerHintRasqNoteOff =>
      'オフにしても、上げ済みの SNS のヘッダーに入れた手がかりは残ります。消すには、各 SNS のプロフィール編集で「ヘッダーの手がかりを消す」を使ってください。';

  @override
  String get homeCreateMissingAccount => '(いないアカウント)';

  @override
  String get homeCreatePost => '投稿';

  @override
  String get homeCreateNone => 'なし';

  @override
  String homeCreateNeedsRasqAccount(String label) {
    return '$labelには RASQ アカウントが要ります';
  }

  @override
  String get homeCreateAstellBlocked => '見守りの設定で ASTell が止められています';

  @override
  String get homeCreateAccountGone => 'このアカウントはもうありません';

  @override
  String get homeCreate => '作成';

  @override
  String get homeClose => '閉じる';

  @override
  String get homeFabEditorTitle => '＋ のボタン';

  @override
  String homeFabEditorHelp(int count, int max) {
    return '下のボタンを枠へドラッグで配置(枠内は入替、下へ戻すと解除)。内側 3 つ・外側 4 つまで ・ $count / $max';
  }

  @override
  String get homeHeaderCollapse => 'ヘッダーをしまう';

  @override
  String get homeTimelineTemp => 'タイムラインを一時変更';

  @override
  String get homeTimelineSettings => 'タイムライン設定';

  @override
  String get homeTabRecommended => 'おすすめ';

  @override
  String get homeEmpty => '投稿はありません';

  @override
  String get homePullToRefresh => '下に引っ張って更新';

  @override
  String get homeLoadNewer => '新しい投稿を読み込む';

  @override
  String get homeNewPostsPill => '新しい投稿';

  @override
  String get homeNewPostsPillSemantics => '新しい投稿を見る';

  @override
  String get homeLoadingNewer => '更新しています…';

  @override
  String get homeLoadMoreFailed => '読み込みに失敗しました。再試行';

  @override
  String get homeLoadMore => '続きを読み込む';

  @override
  String get homeLoadingMore => '読み込んでいます…';

  @override
  String get homeReload => '再読み込み';

  @override
  String homeSwingOf(String name) {
    return '$name の Swing';
  }

  @override
  String homeSwingOfSeen(String name) {
    return '$name の Swing(見終えました)';
  }

  @override
  String homeMySwingCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個',
    );
    return '自分の Swing($_temp0)';
  }

  @override
  String get homeMySwing => '自分の Swing';

  @override
  String get homeLiveNoToken => 'RASQ アカウントのトークンがありません';

  @override
  String homePostAttachmentFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件の添付ファイル',
    );
    return '$_temp0';
  }

  @override
  String get homePostAttachmentLink => '1件の添付リンク';

  @override
  String get homePostShare => '共有';

  @override
  String get homePostSelectAccount => 'アカウント選択';

  @override
  String get homePostLike => 'いいね';

  @override
  String get homePostReaction => 'リアクション';

  @override
  String homePostRepostVia(String handle, String instance) {
    return '(@$handle@$instance で)';
  }

  @override
  String get homePostUndoRepost => 'リノートを取り消す';

  @override
  String homePostCw(String cw) {
    return '【CW: $cw】';
  }

  @override
  String homePostAttachments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件の添付',
    );
    return '$_temp0';
  }

  @override
  String get homeActionReply => '返信';

  @override
  String get homeActionRebroad => 'リブロード';

  @override
  String get homeActionQueue => 'キュー';

  @override
  String get homeEditorCropRotate => 'クロップ / 回転';

  @override
  String get homeEditorPaint => 'ペイント';

  @override
  String get homeEditorText => 'テキスト';

  @override
  String get homeEditorPost => 'ノート';

  @override
  String get homeEditorMedia => 'メディア';

  @override
  String get homeEditorSticker => 'ステッカー';

  @override
  String get homeEditorEmoji => '絵文字';

  @override
  String get homeEditorFilter => 'フィルター';

  @override
  String get homeEditorBlur => 'ぼかし';

  @override
  String get homeEditorTune => '調整';

  @override
  String get homeActionAutoOn => '次からも自動でオン';

  @override
  String get homeActionAutoOff => '次からも自動でオフ';

  @override
  String get homeActionAutoReset => 'プラグインの既定に戻す';

  @override
  String get homeChildSafeWindowTab => '見守りの時間';

  @override
  String get homeCancel => 'キャンセル';

  @override
  String get homeBarPost => '投稿アクションバー';

  @override
  String get homeBarViewer => '全画面アクションバー';

  @override
  String get homeBarEditorImage => '加工画面のバー(画像)';

  @override
  String get homeBarEditorVideo => '加工画面のバー(動画 / 音声)';

  @override
  String get homeBarEditorSvg => '加工画面のバー(SVG)';

  @override
  String get homeBarRasqViewer => '全画面アクションバー(Swing)';

  @override
  String get homeBarAstell => 'ASTell のルームの下段';

  @override
  String get homeBarEditAstellTitle => 'ルームのボタンの編集';

  @override
  String get homeBarEditTitle => 'アクションバーの編集';

  @override
  String get homeBarSearchPlugins => 'プラグインを検索';

  @override
  String get homeBarSearchPluginButtons => 'プラグインボタンを検索';

  @override
  String homeBarSearchSubtitle(String source, String detail) {
    return '$source · $detail';
  }

  @override
  String get homeBarBuiltinEditor => '内蔵の編集';

  @override
  String get homeBarRasqActions => 'RASQ のアクション';

  @override
  String get homeBarAstellButtons => 'ASTell のボタン';

  @override
  String get homeBarSnsActions => 'SNS のアクション';

  @override
  String get homeBarViewerTogglePlugin => '全画面表示プラグイン(ON / OFF のボタン)';

  @override
  String get homeBarAstellPlugin => 'ASTell プラグイン(押すとそのプラグインを開く)';

  @override
  String homeBarPluginTags(String tags) {
    return 'タグ: $tags';
  }

  @override
  String get homeBarManualPlacement => ' · 手動配置';

  @override
  String get homeBarAllGenres => 'すべて';

  @override
  String get homeBarSearchHint => 'ボタン名 / プラグイン名 / タグ';

  @override
  String get homeBarSearchEmptyAstell => '追加できるボタンがありません。プラグインはストアから追加できます';

  @override
  String get homeBarSearchEmpty => 'ここに置けるプラグインがありません。ストアから追加できます';

  @override
  String get homeBarSearchEmptyEditorDetail =>
      'composer.media を宣言したプラグインがありません(ストアから追加)';

  @override
  String get homeBarSearchEmptyAstellDetail =>
      '非表示にしたボタン / ASTell のプラグイン(astell.action)がありません(プラグインはストアから追加)';

  @override
  String get homeBarSearchEmptyViewerDetail =>
      '全画面表示プラグイン / post.action を宣言したプラグインがありません(ストアから追加)';

  @override
  String get homeBarSearchEmptyPostDetail =>
      'post.action を宣言したプラグインがありません(ストアから追加)';

  @override
  String get homeBarSearchNoHits => '見つかりません';

  @override
  String get homeBarDetailTitle => 'アクションの詳細';

  @override
  String get homeBarDetailUnknownDeveloper => '提供元不明';

  @override
  String homeBarDetailStats(String rating, int downloads) {
    return '★$rating ・ $downloads DL';
  }

  @override
  String get homeBarDetailAction => 'アクション';

  @override
  String get homeBarDetailSlot => 'スロット(ジャンル)';

  @override
  String get homeBarDetailConfirm => '確認';

  @override
  String get homeBarDetailAutomation => '自動化';

  @override
  String get homeBarDetailTags => 'タグ';

  @override
  String get homeBarIconSearchHint => 'アイコン名で検索(例: star, bolt)';

  @override
  String get homeBarBundleTitle => 'バンドルの設定';

  @override
  String get homeBarBundleDissolved => '解除しました';

  @override
  String get homeBarPlugin => 'プラグイン';

  @override
  String homeBarBundleAstellMember(String label) {
    return 'ルームの下段のボタン($label)';
  }

  @override
  String homeBarBundleSnsMember(String genre) {
    return 'SNS プラグインが提供するアクション($genre)';
  }

  @override
  String get homeBarBundleName => 'リスト名';

  @override
  String get homeBarBundleIcon => 'アイコン';

  @override
  String get homeBarBundlePhoto => '写真';

  @override
  String get homeBarBundlePhotoFailed => '写真を使えません';

  @override
  String get homeBarBundleMembers => 'メンバー';

  @override
  String get homeBarMenuDetail => '詳細';

  @override
  String get homeBarBundleRemoveMember => 'バンドルから外す';

  @override
  String get homeBarDissolveList => 'リストの解除';

  @override
  String get homeBarMemberMenu => 'メンバーの操作';

  @override
  String get homeBarRasqAccount => 'RASQ アカウント';

  @override
  String get homeBarHelpAstell =>
      '(…) か右クリックでメニュー。長押しで並び替え、ほかのアイコンに重ねるとまとめます。(+) でボタンを追加。';

  @override
  String get homeBarHelp => '(…) か右クリックでメニュー。長押しで並び替え、ほかのアイコンに重ねるとまとめます。';

  @override
  String get homeBarHelpAstellDetail =>
      '(…) / shift + クリック / 右クリックでメニュー(非表示 / バンドル)。長押しして動かすと並び替え、別のアイコンの上で離すとバンドル。(+) で非表示にしたボタンや ASTell のプラグインを足す。幅に収まらないときは、先頭から入るだけと最後の 1 つ(入力欄の隣)を出し、残りはルームの歯車のメニューへ。';

  @override
  String get homeBarHelpDetail =>
      '(…) / shift + クリック / 右クリックでメニュー。長押しして動かすと並び替え、別のアイコンの上で離すとバンドル。宣言されたプラグインボタンと束ねる閾値は 設定 → SNSプラグイン →「プラグインボタン」。';

  @override
  String get homeBarRasqBuiltinEditor => 'RASQ(内蔵の編集)';

  @override
  String get homeBarNewBundleName => 'マイリスト';

  @override
  String get homeBarMenuMakeList => 'アクションリスト化';

  @override
  String get homeBarMenuHide => '非表示にする';

  @override
  String get homeBarMenuDelete => '削除';

  @override
  String get homeBarMenuRemoveFromBar => 'バーから外す';

  @override
  String get homeBarMenuUninstall => 'アンインストール';

  @override
  String get homeBarCategoryInstalled => '入っているプラグイン';

  @override
  String get homeBarCategoryStore => 'ストア';

  @override
  String get homeBarStoreUnavailable => 'ストアにつながりません';

  @override
  String homeBarStoreInstall(String rating) {
    return '★$rating · 選ぶとインストール(権限を確認します)';
  }

  @override
  String homeBarStoreInstallPaid(String rating, String price) {
    return '★$rating · ¥$price · 選ぶと購入してインストール';
  }

  @override
  String homeBarStoreInstalledPlaced(String name, int count) {
    return '$name を入れて、ボタンを $count 個置きました';
  }

  @override
  String homeBarStoreInstalledNoButton(String name) {
    return '$name を入れました。このバーに置けるボタンはありません';
  }

  @override
  String homeBarUninstallTitle(String name) {
    return '$name をアンインストールしますか？';
  }

  @override
  String homeBarUninstallMessage(String name) {
    return '$name を端末から削除します。このプラグインのボタンや機能は、ほかのバー・アカウントでも使えなくなります。';
  }

  @override
  String homeBarUninstallOthers(String names) {
    return '一緒に消えるボタン: $names';
  }

  @override
  String get homeBarUninstallConfirm => 'アンインストール';

  @override
  String homeBarUninstalled(String name) {
    return '$name をアンインストールしました';
  }

  @override
  String get homeBarMenuListSettings => 'アクションリストの設定';

  @override
  String get homeBarMenuPinList => '固定リストにする';

  @override
  String get homeBarAddButton => 'ボタンを追加';

  @override
  String get homeBarNoHidden => '非表示のボタンはありません';

  @override
  String get homeBarHiddenLabel => '非表示(押すと表示):';

  @override
  String homeBarShowHidden(String label) {
    return '$label を表示';
  }

  @override
  String get homeBarResetOrder => '既定の並びに戻す';

  @override
  String get homeMediaLimitOffTooltip => '添付を 4 枚までにする(いまは全部を横に送る。長押しでメニュー)';

  @override
  String get homeMediaLimitOnTooltip => '添付を全部見せる(いまは 4 枚まで。長押しでメニュー)';

  @override
  String get homeMediaLimitMenuLimit => '添付を 4 枚までにする';

  @override
  String get homeMediaLimitMenuAll => '添付を全部横に送る';

  @override
  String get homeMediaLimitMenuEditBar => 'アクションバーを編集';

  @override
  String get homeCreatePluginGone => '(使えないプラグインのボタン)';

  @override
  String get homePollVoteFailed => '投票できませんでした';

  @override
  String get homePollUnsupported => 'この SNS プラグインは投票に対応していません';

  @override
  String get homeBarExtra => '増設アクションバー(… の左)';

  @override
  String get iconThemeEditorTitle => 'アイコンにテーマを埋め込む';

  @override
  String get iconThemeEditorIntro =>
      'アイコンの四隅に色のブロックでテーマを書き込みます。SNS で縮められたり圧縮し直されたりしても RASQ で読み戻し、あなたのユーザーページと、あなたが始めたスレッドの背景・文字色・パーティクルになります。';

  @override
  String get iconThemeStepPick => 'アイコンを選ぶ';

  @override
  String get iconThemeStepPickHint => '真ん中で正方形に切り抜いて 400px にします。';

  @override
  String get iconThemePickImage => '画像を選ぶ';

  @override
  String get iconThemeUseSample => '見本に戻す';

  @override
  String get iconThemeLoadFailed => '画像を読み込めませんでした';

  @override
  String get iconThemeStepEncode => '変換する';

  @override
  String get iconThemeShapeRaw => 'そのまま';

  @override
  String get iconThemeShapeRound => '角丸';

  @override
  String get iconThemeShapeCircle => '円形';

  @override
  String get iconThemeShowZones => '境界線を表示(桃: 円形で表示したときの縁、青: 角丸で表示したときの縁)';

  @override
  String get iconThemeBackground => '背景';

  @override
  String get iconThemeBgSolid => '単色';

  @override
  String get iconThemeBgGradient => 'グラデ';

  @override
  String get iconThemeGradientKind => 'グラデの種類';

  @override
  String get iconThemeGradient0 => '縦に沈む';

  @override
  String get iconThemeGradient1 => '斜めに色相';

  @override
  String get iconThemeGradient2 => '中心から放射';

  @override
  String get iconThemeGradient3 => 'オーロラ';

  @override
  String get iconThemeBgColor => '背景色';

  @override
  String get iconThemeTextColor => '文字色';

  @override
  String get iconThemeAccentColor => '強調色';

  @override
  String get iconThemeParticle => '基本パーティクル';

  @override
  String get iconThemeParticle0 => 'なし';

  @override
  String get iconThemeParticle1 => '雪';

  @override
  String get iconThemeParticle2 => '桜';

  @override
  String get iconThemeParticle3 => '星';

  @override
  String get iconThemeParticle4 => 'ハート';

  @override
  String get iconThemeParticle5 => '泡';

  @override
  String get iconThemeAmount => '量';

  @override
  String get iconThemeSpeed => '速度';

  @override
  String get iconThemeUseExt =>
      '拡張領域も使う(角丸で表示したとき飾り枠として見えます。スロットの割り当てを入れ、基本パーティクルより優先します)';

  @override
  String get iconThemeExtMode => '拡張領域の中身';

  @override
  String get iconThemeExtModeSlots => '形とスロット';

  @override
  String get iconThemeExtModeUrl => '配信 URL';

  @override
  String get iconThemePluginUrl => 'プラグインの配信 URL(https:// は省いて入れます)';

  @override
  String get iconThemeMask => '飾り枠の色';

  @override
  String get iconThemeMaskAccent => '強調色の濃淡';

  @override
  String get iconThemeMaskBg => '背景色の濃淡';

  @override
  String get iconThemeMaskMono => 'モノクロ';

  @override
  String get iconThemeAngle => 'グラデの角度';

  @override
  String get iconThemeAnim => '背景のアニメ';

  @override
  String get iconThemeAnim0 => 'なし';

  @override
  String get iconThemeAnim1 => '角度が回る';

  @override
  String get iconThemeAnim2 => '色相がゆらぐ';

  @override
  String get iconThemeAnim3 => '明るさが脈打つ';

  @override
  String get iconThemeAnimSpeed => 'アニメの速さ';

  @override
  String iconThemeSlotTitle(int n) {
    return 'スロット $n';
  }

  @override
  String get iconThemeSlotRemove => '削除';

  @override
  String get iconThemeSlotAdd => 'スロットを追加';

  @override
  String iconThemeSlotShare(int shapes, int paths, int slots) {
    return '形 $shapes 種・軌道 $paths 種を $slots スロットで使い回し';
  }

  @override
  String get iconThemeTriggerLabel => 'きっかけ';

  @override
  String get iconThemeTriggerAlways => '常時';

  @override
  String get iconThemeTriggerTap => 'クリック';

  @override
  String get iconThemeTriggerSlide => 'スライド';

  @override
  String get iconThemeShapeLabel => '形';

  @override
  String get iconThemeOrbitLabel => '軌道';

  @override
  String get iconThemeOrbitFall => 'まっすぐ落下';

  @override
  String get iconThemeOrbitDrift => '斜めに舞う';

  @override
  String get iconThemeOrbitRise => '上昇';

  @override
  String get iconThemeOrbitFlow => '横に流れる';

  @override
  String get iconThemeRand => '出現のばらつき';

  @override
  String get iconThemeAngleRand => '角度のばらつき';

  @override
  String get iconThemeEaseA => '動き A';

  @override
  String get iconThemeEaseB => '動き B';

  @override
  String get iconThemeMix => 'B の割合';

  @override
  String get iconThemeEase0 => '直線';

  @override
  String get iconThemeEase1 => 'イーズ';

  @override
  String get iconThemeEase2 => 'バネ';

  @override
  String get iconThemeEase3 => 'ガム';

  @override
  String get iconThemeUseHint => 'メディアの推奨形式を指定';

  @override
  String get iconThemeUseHintCaption =>
      'アイコンのフレーム・添付メディアの並び・隙間を、RASQ 用の予約 3 ビットに入れます';

  @override
  String get iconThemeAdoptedExisting => 'このアイコンに入っていたテーマを読み込みました。ここから編集できます';

  @override
  String iconThemeColorPickerOpen(String label) {
    return '$labelを選ぶ';
  }

  @override
  String get iconThemeColorPickerCancel => 'キャンセル';

  @override
  String get iconThemeColorPickerDone => '決定';

  @override
  String get iconThemeColorPickerNote => 'アイコンに書けるのは 1 色あたり 16 段階です';

  @override
  String get iconThemeHintFrame => 'アイコンのフレーム';

  @override
  String get iconThemeHintFrameRound => '角丸';

  @override
  String get iconThemeHintFrameCircle => '丸';

  @override
  String get iconThemeHintDir => '添付メディアの並び';

  @override
  String get iconThemeHintDirHorizontal => '横';

  @override
  String get iconThemeHintDirVertical => '縦';

  @override
  String get iconThemeHintFill => '隙間';

  @override
  String get iconThemeHintFillAsIs => 'そのまま';

  @override
  String get iconThemeHintFillPack => '詰める';

  @override
  String iconThemeHintSummary(
    String bits,
    String frame,
    String dir,
    String fill,
  ) {
    return '$bits = $frame・$dir並び・$fill';
  }

  @override
  String iconThemePalStat(int blocks) {
    return '外周のパレット: $blocks ブロック(基準色 17 + 5 ビット × 31、うち訂正用 10)';
  }

  @override
  String iconThemeExtStat(int blocks, int used, int capacity) {
    return '拡張領域: $blocks ブロック、$used / $capacity バイト使用(訂正用の 30 バイトは別枠)';
  }

  @override
  String get iconThemeExtUnused => '拡張領域: 使わない(元の絵のまま)';

  @override
  String iconThemeOverCapacity(int used, int capacity) {
    return '容量オーバー: $used / $capacity バイト。スロットを減らすか、同じ形・軌道を使い回してください。アイコンは直前のままです。';
  }

  @override
  String iconThemeOverCapacityUrl(int used, int capacity) {
    return '容量オーバー: $used / $capacity バイト。URL を短くしてください。アイコンは直前のままです。';
  }

  @override
  String get iconThemeStepUpload => 'アップロード(見本)';

  @override
  String get iconThemeRecompress => 'サーバーの再圧縮';

  @override
  String iconThemeQuality(int quality) {
    return 'JPEG 品質 $quality';
  }

  @override
  String get iconThemeResize => 'サーバーのリサイズ';

  @override
  String iconThemeResizePx(int px) {
    return '${px}px';
  }

  @override
  String iconThemeServed(int size, String kb) {
    return '返ってきた画像: $size×${size}px、${kb}KB';
  }

  @override
  String iconThemeDummyRoute(int size, int quality) {
    return '${size}px にして JPEG 品質 $quality で再圧縮';
  }

  @override
  String get iconThemeExternalRoute => '読み込んだ画像をそのまま使っています';

  @override
  String get iconThemeTryExternal => '実際の SNS から保存した画像で試す';

  @override
  String get iconThemeBackToDummy => '見本の再圧縮に戻す';

  @override
  String get iconThemeStepView => '閲覧する';

  @override
  String get iconThemeSamplePostName => 'サンプル ユーザー';

  @override
  String get iconThemeSamplePostBody => 'アイコンにテーマを仕込んでみた。拡大すると背景と文字色が変わるはず。';

  @override
  String get iconThemeOpenPreview => '拡大してテーマを見る';

  @override
  String get iconThemeResultBasic => '基本テーマ';

  @override
  String get iconThemeResultExt => '拡張(スロット)';

  @override
  String get iconThemeResultHint => '予約 3 ビット';

  @override
  String get iconThemeResultMatch => '送る前との比較';

  @override
  String get iconThemeRestored => '復元できた';

  @override
  String get iconThemeNotRestored => '復元できない';

  @override
  String iconThemeCorrected(int total, int n) {
    return '$total 個中 $n 個を訂正';
  }

  @override
  String get iconThemeNotUsed => '使っていない';

  @override
  String get iconThemeNotFound => '見つからない';

  @override
  String iconThemeExtUrlNote(String url) {
    return '配信 URL: https://$url';
  }

  @override
  String iconThemeExtSlotsNote(String triggers) {
    return 'スロット: $triggers';
  }

  @override
  String get iconThemeListSeparator => '、';

  @override
  String get iconThemeHintRead => '読めた';

  @override
  String get iconThemeHintNone => 'フラグなし(既定の並び)';

  @override
  String get iconThemeDslMatch => 'DSL が一致';

  @override
  String get iconThemeDslMismatch => '一致しない';

  @override
  String get iconThemeExternalNoCompare => '外の画像なので比べない';

  @override
  String get iconThemeDslUnreadable => '(読み戻せませんでした)';

  @override
  String get iconThemeUseIcon => 'このアイコンを使う';

  @override
  String get iconThemePreviewBio =>
      'この背景・文字色・ボタンの色・パーティクルは、アイコンの四隅から読み戻した値だけで描いています。押したり、なぞったりしてみてください。';

  @override
  String get iconThemePreviewFollow => 'フォロー';

  @override
  String iconThemePluginUrlNote(String url) {
    return 'プラグインは https://$url から取る形です。まだ取得しないので、基本のテーマで表示しています。';
  }

  @override
  String get iconThemeEmbedTooltip => 'アイコンにテーマを埋め込む';

  @override
  String get iconThemeSettingsRead => 'アイコンのテーマを読む';

  @override
  String get iconThemeSettingsReadSubtitle =>
      'アイコンに埋め込まれたテーマで、アイコンの枠・添付の並び・ユーザーページとスレッドの見た目を変えます(アイコンの画像を取り直します)';

  @override
  String get iconThemeSettingsEditorSubtitle =>
      'いまのアイコンや好きな画像に、背景・文字色・パーティクルのテーマを書き込みます';

  @override
  String get iconThemeTargetIcon => '変換先のアイコン';

  @override
  String get iconThemeChangeImage => '画像を変更';

  @override
  String get langPackHeader => '言語パック';

  @override
  String get langPackCaption =>
      '文言を差し替える言語パック(.rasqlang)を読み込めます。パックに無い文言は公式の文言のままです。';

  @override
  String get langPackCaptionDetail =>
      '言語パック(.rasqlang)を読み込むと、アプリの文言・RAi の指示の文・プラグインの文をパックの文に差し替えます。パックに無い文言や、形が合わない文言(プレースホルダの違いなど)は公式の文言のままです。アプリに入っていない言語を足すパックもあります(足りない文言はパックが決めた言語になります)。規約などの文書は差し替えません。ファイルから読み込んだパックは審査を通っていません。同時に使えるパックは 1 つです(D-592)。';

  @override
  String get langPackOfficial => '公式(アプリに入っている文言)';

  @override
  String get langPackOfficialSubtitle => '言語パックを読み込んでいません';

  @override
  String get langPackUnreviewed => '未審査';

  @override
  String langPackSubtitle(String version, String authors) {
    return '版 $version・$authors';
  }

  @override
  String get langPackImport => 'ファイルから読み込む';

  @override
  String get langPackRemove => '外して公式の文言に戻す';

  @override
  String get langPackPickerLabel => '言語パック';

  @override
  String langPackApplied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の文言を差し替えています',
    );
    return '$_temp0';
  }

  @override
  String langPackRejected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件は形が合わないので公式の文言のままです',
    );
    return '$_temp0';
  }

  @override
  String langPackUnknown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件はこのアプリに無い文言なので使いません',
    );
    return '$_temp0';
  }

  @override
  String langPackNeedsNewerApp(String version) {
    return 'このパックはアプリ $version 以降向けです。足りない文言は公式の文言になります。';
  }

  @override
  String get langPackShowIssues => '合わなかった文言を見る';

  @override
  String get langPackHideIssues => '閉じる';

  @override
  String langPackLoaded(String name) {
    return '「$name」を読み込みました';
  }

  @override
  String get langPackAddedLocale => '言語パック';

  @override
  String get langPackErrorTooLarge => 'ファイルが大きすぎます(16 MB まで)';

  @override
  String get langPackErrorNotPack => '言語パック(.rasqlang)ではありません';

  @override
  String get langPackErrorUnsupportedVersion =>
      'このアプリより新しい形式の言語パックです。アプリを更新してください';

  @override
  String langPackErrorManifest(String field) {
    return '言語パックの $field が足りないか、形が違います';
  }

  @override
  String get langPackErrorNoLocales =>
      '使える言語がありません(アプリに無い言語は、足りない文言を引く言語を書く必要があります)';

  @override
  String langPackErrorFailed(String error) {
    return '読み込めませんでした: $error';
  }

  @override
  String get languageSelfName => '日本語';

  @override
  String get languageSettingsTitle => '言語';

  @override
  String get languageSettingsRowSubtitle => 'アプリの表示の言語';

  @override
  String get languageSettingsCaption =>
      'アプリの文字の言語を選びます。端末の言語に対応していないときは日本語で表示します。';

  @override
  String get languageSettingsCaptionDetail =>
      'アプリの文字の言語を選びます。「システムに合わせる」は端末の言語の設定に従い、対応していない言語なら日本語にします。選んだ言語はこの端末に保存し、RASQ アカウントにログインしていれば ORGATE にも伝えます(メールや通知の言語、D-484)。';

  @override
  String get languageSettingsSystem => 'システムに合わせる';

  @override
  String languageSettingsSystemCurrent(String language) {
    return 'いまは $language';
  }

  @override
  String get languageSettingsListHeader => '表示の言語';

  @override
  String get listsTitle => 'リスト';

  @override
  String get listsTabAllLabel => 'すべて';

  @override
  String get listsSearchHint => 'リスト・クリップを検索';

  @override
  String get listsShowPrivateClips => '非公開クリップを表示';

  @override
  String get listsImportTitle => 'リストのインポート';

  @override
  String get listsCreateTitle => 'リストを作成';

  @override
  String listsCreateAccountList(String account) {
    return '$account のリスト';
  }

  @override
  String get listsRasqCrossSns => 'RASQ リスト(SNS 横断)';

  @override
  String get listsCreateConfirm => '作成';

  @override
  String get listsNameHint => 'リスト名';

  @override
  String listsCreated(String name) {
    return '「$name」を作りました';
  }

  @override
  String listsCreateUnsupported(String sns) {
    return '$sns ではリストを作れません';
  }

  @override
  String listsCreateFailed(String error) {
    return 'リストを作れませんでした: $error';
  }

  @override
  String get listsEmpty => 'リストはありません';

  @override
  String get listsNoHits => '見つかりません';

  @override
  String get listsEmptyHint => '＋でリストを作成できます';

  @override
  String get listsRasqCreateTitle => '新しい RASQ リスト';

  @override
  String get listsRasqCreateSubtitle =>
      'Misskey / Mastodon / Bluesky の人を 1 つのリストに';

  @override
  String listsSwitchedAccount(String account) {
    return '$account に切り替えました';
  }

  @override
  String get listsSectionClips => 'クリップ';

  @override
  String get listsSectionLists => 'リスト';

  @override
  String get listsSectionFeeds => 'カスタムフィード';

  @override
  String listsMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ユーザー',
    );
    return '$_temp0';
  }

  @override
  String listsClipNotesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
    );
    return '$_temp0';
  }

  @override
  String get listsClipKindHost => 'RASQ(SNS 横断)';

  @override
  String get listsClipKindPrivate => '非公開クリップ';

  @override
  String get listsClipKindPublic => 'クリップ';

  @override
  String get listsSeparator => ' ・ ';

  @override
  String get listsFeedUnsave => '保存を外す';

  @override
  String get listsFeedSave => 'フィードを保存';

  @override
  String get listsFeedUnsaveFailed => '保存を外せませんでした';

  @override
  String get listsFeedSaveFailed => '保存できませんでした';

  @override
  String get listsFeedSaveUnsupported => 'この SNS はフィードの保存に対応していません';

  @override
  String get listsNotLoggedIn => 'ログインしていません';

  @override
  String listsFeedAlreadyImported(String name) {
    return '「$name」はもうホームのタイムラインに入っています';
  }

  @override
  String listsFeedImported(String name) {
    return '「$name」をホームのタイムラインに取り込みました(タブ行の歯車で確認できます)';
  }

  @override
  String get listsTabUsers => 'ユーザー';

  @override
  String get listsTabPosts => '投稿';

  @override
  String get listsTabTopics => '話題の目次';

  @override
  String get listsBlockedByGuardian => '保護者がこのリストを止めています';

  @override
  String get listsTimelineSettingsTooltip => 'リストTL設定';

  @override
  String get listsAddMembers => 'メンバーを追加';

  @override
  String listsMembersAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人を追加しました',
    );
    return '$_temp0';
  }

  @override
  String get listsNoUsers => 'ユーザーはいません';

  @override
  String get listsRemoveMember => '外す';

  @override
  String get listsReload => '再読み込み';

  @override
  String get listsNoPosts => '投稿はありません';

  @override
  String get listsFeedDefaultTitle => 'フィード';

  @override
  String get listsImportToTimeline => 'タイムラインに取り込む';

  @override
  String get listsFeedTimelineSettingsTooltip => 'フィードTL設定';

  @override
  String get listsImportSearchHintFeeds => 'カスタムフィードを検索、または共有リンク / URL を入力';

  @override
  String get listsImportSearchHintRasq => 'RASQ リストを検索、または共有リンク / URL を入力';

  @override
  String get listsImportSearchHintBoth =>
      'カスタムフィード / RASQ リストを検索、または共有リンク / URL を入力';

  @override
  String get listsImportSearchPlain => '検索';

  @override
  String get listsImportFeedsHelp =>
      'フィードを検索するか URL を貼ると、リストタイルで表示します。タップでそのフィードのタイムラインへ。';

  @override
  String get listsImportRasqHelp =>
      'RASQ リストは「取り込む」でホームのタイムラインへ(リストをフォローします)。取り込めるのは、リスト内の人の情報を取れるリストだけです。';

  @override
  String get listsImportGenericHelp => 'リストを検索して一括操作できます。';

  @override
  String get listsImportLocal => 'ローカルからインポート';

  @override
  String get listsImportLocalMessage => 'ファイルからのインポートは準備中です。';

  @override
  String get listsImportLocalDetail =>
      'CSV/JSON からのインポートはリスト機能(サーバー側)と合わせて実装します。';

  @override
  String get listsImportPopularFeeds => '人気のフィード';

  @override
  String get listsImportFeedResults => 'フィードの検索結果';

  @override
  String get listsImportEnterQuery => '検索語か URL を入れてください';

  @override
  String get listsImportRasqMine => 'RASQ リスト(自分 / フォロー中)';

  @override
  String get listsImportRasqResults => 'RASQ リストの検索結果';

  @override
  String get listsImportButton => '取り込む';

  @override
  String get listsImportHistory => '履歴';

  @override
  String get listsImportHistoryEmpty => '履歴はありません';

  @override
  String get listsTopicsEmpty => '話題はまだありません';

  @override
  String get listsTopicsEmptyHint => '投稿が集まると、話題ごとに区切ります';

  @override
  String get listsTopicsCaption => '話題ごとの区切りです。タップすると、その話題の投稿だけを表示します。';

  @override
  String get listsTopicsCaptionDetail =>
      '会話イベント(2 投稿以上、リレーショナル TL と同じエンジン)を章にし、単発投稿は 1 つにまとめる(indexForListTimeline)。見出しは投稿の中にある語(タグ / 特徴語 / ドメイン)。';

  @override
  String listsTopicTimeRange(String start, String end) {
    return '$start〜$end';
  }

  @override
  String listsTopicSubtitle(String time, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '$time ・ $_temp0';
  }

  @override
  String listsTopicSubtitleWithPeople(String time, int count, int people) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    String _temp1 = intl.Intl.pluralLogic(
      people,
      locale: localeName,
      other: '$people 人',
    );
    return '$time ・ $_temp0 ・ $_temp1';
  }

  @override
  String listsTopicSnippet(String name, String body) {
    return '$name「$body」';
  }

  @override
  String listsTopicFilterChip(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '話題: $label($_temp0)';
  }

  @override
  String get listsTopicFilterClear => '絞り込みをやめる';

  @override
  String listsMemberCandidateSubtitle(String handle, String instance) {
    return '@$handle ・ $instance';
  }

  @override
  String listsMemberNotPublished(String name) {
    return '$name さんは、この SNS のアカウントを公開していません';
  }

  @override
  String listsMemberSnsNotFound(String name) {
    return '$name さんの SNS アカウントが見つかりません';
  }

  @override
  String get listsPickerConfirm => '追加';

  @override
  String get listsPickerNoServer => 'RASQ サーバーに繋がっていません';

  @override
  String get listsPickerLookupFailed => '調べられませんでした';

  @override
  String get listsPickerUnavailable => '選べません';

  @override
  String get listsPickerNone => 'いません';

  @override
  String get listsPickerSearchHint => 'ユーザーを検索(SNS / RASQ)';

  @override
  String get listsPickerSnsUsers => 'SNS のユーザー';

  @override
  String get listsPickerRasqUsers => 'RASQ のユーザー';

  @override
  String get listsPickerSnsFollowing => 'SNS のフォロー中';

  @override
  String get listsPickerRasqFollowing => 'RASQ のフォロー中';

  @override
  String get listsPickerRasqNotice =>
      'RASQ のユーザーは、その人が公開している同じ SNS のアカウントで追加します。';

  @override
  String listsPickerRasqNoticeDetail(String path) {
    return 'Central の公開ページ($path)の snsAccounts から、このセッションと同じ SNS(同じサーバーを優先、確認済みを優先)を選び、userByHandle で引いた id を足す。';
  }

  @override
  String listsPickerSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人を選んでいます',
    );
    return '$_temp0';
  }

  @override
  String get listsPickerRasqBadgeSemantics => 'RASQ のユーザー';

  @override
  String get listsPickerRasqDirectNotice =>
      'RASQ アカウントはそのまま入ります。リストはその人の RASQ の投稿を取り込みます。入れた人には通知が届き、その人の設定によっては入れられません。';

  @override
  String listsKindSnsList(String sns) {
    return '$sns リスト';
  }

  @override
  String get loginBack => '戻る';

  @override
  String get loginTitle => 'SNSにログイン';

  @override
  String get loginPluginLoadNote => '初回ログイン前にプラグインを読み込みます。通信環境の良い場所で行ってください。';

  @override
  String get loginChildSafeBlocked => '保護者が SNS アカウントの追加を止めています';

  @override
  String get loginShareDeviceOnly =>
      'メールでこの端末を承認しました。SNS アカウントには、下のボタンからこの端末でログインしてください';

  @override
  String get loginWithBluesky => 'Blueskyでログイン';

  @override
  String get loginWithMisskey => 'Misskeyでログイン';

  @override
  String get loginWithMixi2 => 'mixi2でログイン';

  @override
  String get loginWithMastodon => 'Mastodonでログイン';

  @override
  String get loginDiscover => 'サービスを探してログイン';

  @override
  String get loginRaiInstruction => 'RAi に聞く';

  @override
  String get loginShareMailUnavailable => 'いまは送れません';

  @override
  String loginShareMailSent(String to) {
    return '$to に承認リンクを送りました(30 分有効)。ブラウザで開き、RASQ アカウントでログインして承認してください';
  }

  @override
  String get loginShareMailSentVerified =>
      '確認済みのメールアドレスに承認リンクを送りました(30 分有効)。ブラウザで開き、RASQ アカウントでログインして承認してください';

  @override
  String get loginShareMailNoVerified =>
      '確認済みのメールアドレスがありません。元の端末で承認するか、SNS アカウントにこの端末でログインしてください';

  @override
  String get loginShareMailTooMany => '送りすぎです。しばらく待ってから、もう一度送ってください';

  @override
  String get loginShareMailNotSupported => 'このサーバーでは、メールでの承認を使えません';

  @override
  String loginShareMailFailed(String code) {
    return '送れませんでした($code)';
  }

  @override
  String get loginShareWaiting =>
      '元の端末で共有を承認すると SNS に一斉ログインします。確認済みメールのリンクからも承認できます';

  @override
  String get loginShareMailButton => 'メールで承認する(リンクを送る)';

  @override
  String get loginBundleTitleThis => 'この RASQ アカウントの SNS アカウント';

  @override
  String loginBundleTitle(String handle) {
    return '@$handle の SNS アカウント';
  }

  @override
  String get loginBundleHint => 'この端末では、まだログインしていません。押すとログインできます。';

  @override
  String get loginBundleUse => '使う';

  @override
  String get loginBundleLogin => 'ログイン';

  @override
  String get loginTermsTitle => 'プラグインの規約';

  @override
  String loginTermsBullet(String text) {
    return '・$text';
  }

  @override
  String loginSignupDivider(String service) {
    return '$service のアカウントを持っていない';
  }

  @override
  String get loginSignupButton => '新規登録';

  @override
  String get loginSignupReopen => '登録ページをもう一度開く';

  @override
  String loginBrowserOpenFailed(String url) {
    return 'ブラウザを開けませんでした。URL: $url';
  }

  @override
  String get loginPluginMissingMixi2 => 'mixi2 プラグインが見つかりません';

  @override
  String loginMixi2BrowserPending(String url) {
    return 'ブラウザで許可してからアプリに戻ってください: $url';
  }

  @override
  String loginFailed(String error) {
    return 'ログインできませんでした: $error';
  }

  @override
  String get loginMixi2HostHint => 'ホスト (例: mixi.social)';

  @override
  String get loginMixi2Note =>
      'mixi2 の公式 API は申請制で、ログインは RASQ のサーバーを経由します。準備が整うまで「ブラウザで認証」は使えません。';

  @override
  String get loginMixi2Browser => 'ブラウザで認証';

  @override
  String get loginMixi2Dummy => 'ダミーアカウントで試す';

  @override
  String get loginMixi2DummyNote =>
      'ダミーはネットワークを使わず、プラグインの中の投稿で TL / いいね / リポスト / 投稿 / 通知の流れを確かめられます。';

  @override
  String get loginMixi2SignupHint =>
      'ブラウザか公式アプリで mixi2 のアカウントを作成し、「ブラウザで認証」からログインしてください。';

  @override
  String get loginPluginMissingBluesky => 'Bluesky プラグインが見つかりません';

  @override
  String get loginBlueskyHostHint => 'PDS (例: bsky.social)';

  @override
  String get loginBlueskyIdHint => 'ハンドル (例: you.bsky.social) またはメール';

  @override
  String get loginBlueskyPasswordHint => 'アプリパスワード';

  @override
  String get loginPasswordHide => '隠す';

  @override
  String get loginPasswordShow => '表示';

  @override
  String get loginBlueskyPasswordNote =>
      'Bluesky の「設定 → プライバシーとセキュリティ → アプリパスワード」で作成したパスワードを入力してください(本パスワード不可)。';

  @override
  String get loginButton => 'ログイン';

  @override
  String get loginBlueskySignupHint =>
      'Bluesky で登録後、「設定 → プライバシーとセキュリティ → アプリパスワード」で発行したパスワードとハンドルでログインしてください。';

  @override
  String get loginServerUnreachable => 'サーバーに接続できませんでした';

  @override
  String loginServerUnreachableWithError(String error) {
    return 'サーバーに接続できませんでした: $error';
  }

  @override
  String loginAuthStartFailed(String error) {
    return '認証を開始できませんでした: $error';
  }

  @override
  String loginAuthCheckFailed(String error) {
    return '認証の確認に失敗しました: $error';
  }

  @override
  String get loginSnsTitle => 'ログイン';

  @override
  String loginSnsHostHint(String example) {
    return '移行先のURLを入力 (例: $example)';
  }

  @override
  String get loginSnsSearch => 'サーバーを検索';

  @override
  String get loginSnsServerSection => 'サーバーの検索';

  @override
  String loginSnsMaintainer(String name) {
    return '管理人:$name';
  }

  @override
  String get loginSnsRegistrationClosed => '登録停止中';

  @override
  String get loginSnsAuthCheck => '認証を確認';

  @override
  String get loginSnsReopenBrowser => 'ブラウザをもう一度開く';

  @override
  String get loginMisskeyAuthButton => 'ブラウザで認証する (MiAuth)';

  @override
  String get loginMastodonAuthButton => 'ブラウザで認証する (OAuth)';

  @override
  String get loginMastodonHostHint => 'インスタンスのURLを入力 (例: mastodon.social)';

  @override
  String get loginServerSearchHint => '名前かホストで絞り込む';

  @override
  String get loginServerSearchEmpty => '一覧に見つかりません。上の欄にサーバーの URL を入れてください';

  @override
  String get loginServerMore => 'このサーバーのメニュー';

  @override
  String get loginServerOpenInBrowser => 'サーバーをブラウザで開く';

  @override
  String get loginBlueskyNext => 'この PDS で次へ';

  @override
  String loginBlueskyHandleCompleteNote(String host) {
    return '名前だけ入れると、ログインのときに「.$host」を補います';
  }

  @override
  String get loginTermsAgreeLogin => '同意してログイン';

  @override
  String get loginTermsAgreeSignup => '同意して新規登録';

  @override
  String get loginTermsCancel => 'キャンセル';

  @override
  String get loginTermsClose => '閉じる';

  @override
  String get mediaVizStyleMirror => '上下対称のバー';

  @override
  String get mediaVizStyleBars => '下から伸びるバー';

  @override
  String get mediaVizStyleLine => '折れ線';

  @override
  String get mediaVizLeftAvatar => 'アカウントのアイコン';

  @override
  String get mediaVizLeftFile => '選んだ画像';

  @override
  String get mediaVizLeftGlyph => '音符のアイコン';

  @override
  String get mediaVizLeftNone => 'なし(波形を横いっぱいに)';

  @override
  String get mediaVizTextBelow => '絵の下';

  @override
  String get mediaVizTextAbove => '絵の上';

  @override
  String get mediaVizQualityFast => '速い(960×540)';

  @override
  String get mediaVizQualityStandard => '標準(1280×720)';

  @override
  String get mediaVizQualityFine => '細かい(2560×1440、約 4 倍かかる)';

  @override
  String get mediaWavInvalid => 'WAV ではありません';

  @override
  String get mediaWavMissingChunks => 'WAV の fmt / data がありません';

  @override
  String mediaWavUnsupported(int format, int bits) {
    return '未対応の WAV(format $format、$bits bit)';
  }

  @override
  String mediaSeconds(String seconds) {
    return '$seconds 秒';
  }

  @override
  String mediaVizTimings(
    String total,
    int frameCount,
    String frames,
    String encode,
    String mux,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      frameCount,
      locale: localeName,
      other:
          '合計 $total($frameCount フレーム: 描画 $frames / エンコード $encode / 仕上げ $mux)',
    );
    return '$_temp0';
  }

  @override
  String get mediaAudioVideoUnsupported =>
      'この端末では音声を動画にできません(Android / iOS / macOS だけ)';

  @override
  String get mediaViewerSemantics => '投稿';

  @override
  String get mediaViewerBack => '戻る';

  @override
  String get mediaViewerPip => 'PiP で再生';

  @override
  String get mediaViewerMenu => 'メニュー';

  @override
  String get mediaViewerShare => '共有';

  @override
  String get mediaPluginAsking => '画像を見ています…';

  @override
  String get mediaPluginFound => '検出あり';

  @override
  String get mediaPluginNotFound => '検出なし';

  @override
  String mediaPluginFailed(String reason) {
    return '失敗: $reason(オフ → オンでやり直す)';
  }

  @override
  String get mediaPluginFetchFailed => '画像を取得できませんでした';

  @override
  String mediaPluginFetchFailedWithError(String error) {
    return '画像を取得できませんでした($error)';
  }

  @override
  String get mediaPluginDecodeFailed => '画像を読めませんでした';

  @override
  String mediaVideoCannotPlay(String error) {
    return '再生できません: $error';
  }

  @override
  String get mediaVideoBack5 => '5 秒戻す';

  @override
  String get mediaVideoPause => '一時停止';

  @override
  String get mediaVideoPlay => '再生';

  @override
  String get mediaVideoForward5 => '5 秒送る';

  @override
  String get mediaVideoSpeed => '再生速度';

  @override
  String get mediaVideoFowTitle => '動画';

  @override
  String get mediaVideoFowClose => '閉じる';

  @override
  String get mediaSaveAsk => '保存するたびに選ぶ';

  @override
  String get mediaSavePhotos => '写真(カメラロール)';

  @override
  String get mediaSaveFiles => 'ファイル';

  @override
  String get mediaSaveBadFileName => '保存するファイル名が正しくありません';

  @override
  String get mediaSaveOutsideFolder => '保存先のフォルダーの外には書きません';

  @override
  String get mediaSaveTooManySameName => '同じ名前のファイルが多すぎます';

  @override
  String get mediaSavePhotosDenied => '写真への保存が許可されていません(設定 App で許可してください)';

  @override
  String get mediaSavedToPhotos => '写真(アルバム「RASQ」)に保存しました';

  @override
  String mediaSavedToFilesApp(String folder, String fileName) {
    return '「ファイル」App の RASQ › $folder に保存しました($fileName)';
  }

  @override
  String mediaSavedToPath(String path) {
    return '保存しました: $path';
  }

  @override
  String get mediaColorBlack => '黒';

  @override
  String get mediaColorNavy => '濃紺';

  @override
  String get mediaColorInk => '墨';

  @override
  String get mediaColorDeepGreen => '深緑';

  @override
  String get mediaColorCrimson => 'えんじ';

  @override
  String get mediaColorWhite => '白';

  @override
  String get mediaColorLightGray => '薄い灰';

  @override
  String get mediaColorYellow => '黄';

  @override
  String get mediaColorSkyBlue => '水色';

  @override
  String get mediaColorPink => '桃';

  @override
  String get mediaColorBlue => '青';

  @override
  String get mediaColorGreen => '緑';

  @override
  String get mediaColorOrange => '橙';

  @override
  String get mediaColorPurple => '紫';

  @override
  String get mediaVizCancel => 'キャンセル';

  @override
  String get mediaVizConfirm => '決定';

  @override
  String get mediaVizSemantics => 'Visualizer の設定';

  @override
  String get mediaVizRebuildWarning => '決定すると動画を作り直します。ここまでの編集は消えます';

  @override
  String mediaVizRebuildDetail(int frames) {
    String _temp0 = intl.Intl.pluralLogic(
      frames,
      locale: localeName,
      other: '決定で動画を書き出し直します($frames フレーム)。ここまでの編集は消えます。',
    );
    return '$_temp0';
  }

  @override
  String mediaVizRebuildDetailReducedFps(int frames, String fps) {
    String _temp0 = intl.Intl.pluralLogic(
      frames,
      locale: localeName,
      other: '決定で動画を書き出し直します($frames フレーム、${fps}fps に調整)。ここまでの編集は消えます。',
    );
    return '$_temp0';
  }

  @override
  String get mediaVizWaveform => '波形';

  @override
  String get mediaVizBands => '帯域の数(低音 → 高音)';

  @override
  String get mediaVizFrameRate => 'フレームレート';

  @override
  String get mediaVizBarColor => 'バーの色';

  @override
  String get mediaVizBackgroundColor => '背景色';

  @override
  String get mediaVizLeftImage => '左の絵';

  @override
  String get mediaVizPickImage => '画像を選ぶ';

  @override
  String get mediaVizRepickImage => '画像を選び直す';

  @override
  String get mediaVizPickImageHint => '選ぶまでは音符のアイコン';

  @override
  String get mediaVizTitleSection => 'タイトル / 説明';

  @override
  String get mediaVizShowTitle => 'タイトル / 説明を出す';

  @override
  String get mediaVizTitleHint => 'タイトル(空ならファイル名)';

  @override
  String get mediaVizDescriptionHint => '説明(無くてもよい)';

  @override
  String get mediaVizTextScale => '文字の大きさ';

  @override
  String get mediaVizTextColorAuto => '文字の色: 自動';

  @override
  String get mediaVizBackgroundVideo => '背景の動画';

  @override
  String get mediaVizPickVideo => '動画を選ぶ';

  @override
  String get mediaVizRepickVideo => '動画を選び直す';

  @override
  String get mediaVizPickVideoHint => '背景色の代わりに動画を流します(音は使いません)';

  @override
  String mediaVizVideoSelected(String fileName) {
    return '$fileName — 音声より短ければループします';
  }

  @override
  String get mediaVizRemoveVideo => '背景の動画を外す';

  @override
  String get mediaVizDim => '動画の上に掛ける暗さ';

  @override
  String get mediaVizDimHint => '波形と文字を読みやすくします';

  @override
  String get mediaVizFade => 'フェード(絵)';

  @override
  String get mediaVizFadeIn => 'フェードイン';

  @override
  String get mediaVizFadeOut => 'フェードアウト';

  @override
  String get mediaVizFadeNone => 'なし';

  @override
  String get mediaVizExport => '書き出し';

  @override
  String get mediaVizExportCaption => '細かくするほど、書き出しに時間がかかります';

  @override
  String get mediaVizExportDetail =>
      '波形を描く大きさ(出力はいつも 2560×1440)。左の絵と文字は別の 1 枚で、いつも細かく描きます。書き出しの時間はほぼ フレーム数 × 描く大きさ で決まります(fps を下げるのも効きます)。背景の動画を使うと遅くなります。';

  @override
  String mediaVizExportDetailWithLast(String timings) {
    return '前回の書き出し: $timings。\n波形を描く大きさ(出力はいつも 2560×1440)。左の絵と文字は別の 1 枚で、いつも細かく描きます。書き出しの時間はほぼ フレーム数 × 描く大きさ で決まります(fps を下げるのも効きます)。背景の動画を使うと遅くなります。';
  }

  @override
  String get mediaAudioFowTitle => '音声';

  @override
  String get mediaAudioOpenPost => '投稿を開く';

  @override
  String mediaFileLoadFailed(String error) {
    return '読み込めませんでした: $error';
  }

  @override
  String get mediaFileRetry => 'もう一度読み込む';

  @override
  String get mediaFileEmpty => '中身がありません';

  @override
  String get mediaCsvDelimiterComma => 'カンマ区切り';

  @override
  String get mediaCsvDelimiterTab => 'タブ区切り';

  @override
  String mediaCsvRows(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 行',
    );
    return '$_temp0';
  }

  @override
  String mediaCsvTruncated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '先頭の $count 行だけを表示しています',
    );
    return '$_temp0';
  }

  @override
  String get mediaPdfPrev => '前のページ';

  @override
  String get mediaPdfNext => '次のページ';

  @override
  String get mediaPdfPassword => 'パスワードのかかった PDF は表示できません';

  @override
  String get mediaVizCapRound => '丸';

  @override
  String get mediaVizCapSquare => '角';

  @override
  String get mediaVizCapButt => '切りっぱなし';

  @override
  String get mediaVizLineWidth => '線の幅';

  @override
  String get mediaVizLineCap => '線の端';

  @override
  String get mediaVizFont => '書体';

  @override
  String get mediaVizFontStandard => '標準';

  @override
  String get mediaVizFontSerif => '明朝';

  @override
  String get mediaVizFontRounded => '丸ゴシック';

  @override
  String get mediaVizFontMono => '等幅';

  @override
  String get mediaVizFontFile => 'ファイルから';

  @override
  String get mediaVizPickFont => '書体のファイルを選ぶ(.ttf / .otf)';

  @override
  String get mediaVizFontHint => '書体は端末にあるもの(無ければ近い書体)で描きます';

  @override
  String get mediaVizBackgroundImage => '背景の画像';

  @override
  String get mediaVizPickBackgroundImage => '画像を選ぶ';

  @override
  String get mediaVizBackgroundImageHint => '背景の動画があるときは動画が先です';

  @override
  String get mediaVizRemoveBackgroundImage => '画像を外す';

  @override
  String get mediaVizEffect => '背景の効果';

  @override
  String get mediaVizEffectNone => 'なし';

  @override
  String get mediaVizEffectShake => '揺らす';

  @override
  String get mediaVizEffectGlitch => '3 色グリッチ';

  @override
  String get mediaVizEffectBlocks => 'ブロックノイズ';

  @override
  String get mediaVizBlocksColor => '3 色';

  @override
  String get mediaVizBlocksMono => 'モノクロ';

  @override
  String get mediaVizEffectStrength => '効果の強さ';

  @override
  String get mediaVizEffectHint => '音の振れ幅に合わせて強くなります(ブロックノイズは大きい音ほど大きなブロック)';

  @override
  String get mediaVizCustomColor => 'ほかの色';

  @override
  String get nodeprogCatalogGenreGenerate => '生成';

  @override
  String get nodeprogCatalogGenreConvert => '変換';

  @override
  String get nodeprogCatalogGenreInput => '入力';

  @override
  String get nodeprogCatalogGenreTimeline => 'タイムライン';

  @override
  String get nodeprogCatalogGenreProcess => '加工';

  @override
  String get nodeprogCatalogGenreCondition => '条件';

  @override
  String get nodeprogCatalogGenreFunction => '関数';

  @override
  String get nodeprogCatalogGenreFetch => '取得';

  @override
  String get nodeprogCatalogGenreComposer => 'コンポーザー';

  @override
  String get nodeprogCatalogGenreStorage => '保存';

  @override
  String get nodeprogCatalogClockTitle => 'クロックメーカー';

  @override
  String get nodeprogCatalogClockDescription =>
      '一定間隔でクロックを出します。TL の自動更新などのトリガーに使います。';

  @override
  String get nodeprogCatalogTextConstTitle => 'テキスト';

  @override
  String get nodeprogCatalogTextConstDescription =>
      '書いた文をテキストとして出します。類似性 / キーワードの基準や、分割の入力に繋げます。';

  @override
  String get nodeprogCatalogConvertSplitTitle => '分割';

  @override
  String get nodeprogCatalogConvertSplitDescription =>
      'テキストを区切り(改行 / カンマ / 空白)でテキスト配列にします。キーワードリストや保存の入力に繋げます。';

  @override
  String get nodeprogCatalogConvertJoinTitle => '結合';

  @override
  String get nodeprogCatalogConvertJoinDescription =>
      'テキスト配列を区切り(改行 / カンマ / 空白)で 1 つのテキストにします。';

  @override
  String get nodeprogCatalogListFirstTitle => '投稿を取り出す';

  @override
  String get nodeprogCatalogListFirstDescription =>
      '投稿リストの何番目かの投稿を 1 件取り出します(1 = 先頭)。本文をテキストにして基準や設定に繋げます。';

  @override
  String get nodeprogCatalogPostTextTitle => '投稿の本文';

  @override
  String get nodeprogCatalogPostTextDescription => '投稿 1 件の本文をテキストにします。';

  @override
  String get nodeprogCatalogRandomTitle => 'ランダム';

  @override
  String get nodeprogCatalogRandomDescription =>
      '投稿ごとに乱数を出します。範囲は「1-7」のように指定し、小数点を入れると小数点以下もカウントします。シードで再現できます。';

  @override
  String get nodeprogCatalogFileTitle => 'ファイルリーダー';

  @override
  String get nodeprogCatalogFileDescription => 'ローカルファイルを読み込んでテキストとして出します。';

  @override
  String get nodeprogCatalogTimelineTitle => 'タイムライン';

  @override
  String get nodeprogCatalogTimelineDescription =>
      '最終出力。投稿リストを繋ぐと、この画面のタイムラインに流れます。';

  @override
  String get nodeprogCatalogTlSourceTitle => 'タイムライン取得';

  @override
  String get nodeprogCatalogTlSourceDescription =>
      '選んだタイムラインを取得して、投稿リストとして渡します。';

  @override
  String get nodeprogCatalogTlSourceDetail =>
      '選んだタイムラインを取得して、投稿リスト(RRLタグ付き)として渡します。';

  @override
  String get nodeprogCatalogSortTitle => '並べ替え';

  @override
  String get nodeprogCatalogSortDescription =>
      '下に繋いだ条件に合う投稿を先頭に並べ替えます(元の順序は保たれます)。';

  @override
  String get nodeprogCatalogRemoveTitle => '消去';

  @override
  String get nodeprogCatalogRemoveDescription => '下に繋いだ条件に合う投稿を取り除きます。';

  @override
  String get nodeprogCatalogCondTitle => '条件';

  @override
  String get nodeprogCatalogCondDescription =>
      '指定したタグの内容を見て True/False を返します。下に数珠繋ぎで「かつ」、同じ接続部から並列で「または」。';

  @override
  String get nodeprogCatalogNotDescription => '下に繋いだ条件の否定を返します。';

  @override
  String get nodeprogCatalogFnInputTitle => '関数入力';

  @override
  String get nodeprogCatalogFnInputDescription =>
      '関数の中身の入口。呼び出し元から渡された投稿リストがここから出ます(関数の中身の編集画面専用)。';

  @override
  String get nodeprogCatalogFnOutputTitle => '関数出力';

  @override
  String get nodeprogCatalogFnOutputDescription =>
      '関数の中身の出口。ここに繋いだ投稿リストが関数ノードの出力になります(未接続なら素通し)。';

  @override
  String get nodeprogCatalogFilterQueryTitle => '検索絞り込み';

  @override
  String get nodeprogCatalogFilterQueryDescription =>
      '検索ワードに合う投稿だけ通します(「除外」で逆に落とします)。';

  @override
  String get nodeprogCatalogFilterQueryDetail =>
      '検索ワードに合う投稿だけ通します。ワードが空のときは、このページの検索ワード/タグを使います。「除外」を true にすると、合う投稿を落とします(ワードミュート)。';

  @override
  String get nodeprogCatalogMergeTitle => 'マージ';

  @override
  String get nodeprogCatalogMergeDescription => '繋いだ投稿リストを時刻順に 1 本にまとめます。';

  @override
  String get nodeprogCatalogMergeDetail =>
      '繋いだ投稿リストを時刻順に 1 本へ合流します。別アカウントに流れてきた同じ投稿は 1 枚に畳み、タイルの ↓ でアカウントを選べます。';

  @override
  String get nodeprogCatalogTimelineRelationalTitle => '関連タイムライン';

  @override
  String get nodeprogCatalogTimelineRelationalDescription =>
      '関連タイムラインの絞り込みの出口です。';

  @override
  String get nodeprogCatalogTimelineRelationalDetail =>
      '関連TLの前段絞り込みの最終出力。繋いだ投稿リストが会話イベント構築の入力になります(処理系は変わりません)。';

  @override
  String get nodeprogCatalogTlListTitle => 'リストTL取得';

  @override
  String get nodeprogCatalogTlListDescription =>
      'Misskey のリストのタイムラインを取得します(リスト名で指定)。';

  @override
  String get nodeprogCatalogTlSearchTitle => '検索TL取得';

  @override
  String get nodeprogCatalogTlSearchDescription => '検索ワードにヒットする投稿を取得します。';

  @override
  String get nodeprogCatalogTlDmTitle => 'DM取得';

  @override
  String get nodeprogCatalogTlDmDescription => '相手(ハンドル)との DM を取得します。';

  @override
  String get nodeprogCatalogTrendTagsTitle => 'トレンド取得';

  @override
  String get nodeprogCatalogTrendTagsDescription =>
      'いまのトレンドタグを文字列の配列として出します(類似度/キーワードの入力に)。';

  @override
  String get nodeprogCatalogTlFeedTitle => 'カスタムフィード取得';

  @override
  String get nodeprogCatalogTlFeedDescription => 'Bluesky のカスタムフィードを取得します。';

  @override
  String get nodeprogCatalogTlFeedDetail =>
      'Bluesky のカスタムフィード(フィードジェネレーター)のタイムラインを取得します(at:// の URI で指定。TL カスタマイズでは検索して選べます)。';

  @override
  String get nodeprogCatalogTlRasqlistTitle => 'RASQ リスト取得';

  @override
  String get nodeprogCatalogTlRasqlistDescription =>
      'いくつもの SNS の人をまとめた RASQ リストの投稿を取得します。';

  @override
  String get nodeprogCatalogTlRasqlistDetail =>
      'RASQ リスト(Misskey / Mastodon / Bluesky の人を 1 つにまとめたリスト)の投稿を取得します。選べるのは、リスト内の人の情報を取れる(同じサーバーのアカウントがある / 入っている人をフォローしている)リストだけです。';

  @override
  String get nodeprogCatalogTrendPostsTitle => 'トレンド検索結果取得';

  @override
  String get nodeprogCatalogTrendPostsDescription =>
      'いまのトレンド上位タグを検索して、その投稿を 1 本に合流して出します。';

  @override
  String get nodeprogCatalogComposerTargetTitle => 'ポスト先';

  @override
  String get nodeprogCatalogComposerTargetDescription =>
      '投稿先アカウントの候補です。下の条件に合うと投稿先になります。';

  @override
  String get nodeprogCatalogComposerTargetDetail =>
      '投稿先アカウントの候補。下に条件をぶら下げると、投稿内容がその条件に合うときこのアカウントが投稿先になります(上に置いたものほど優先。手動で選び直せます)。';

  @override
  String get nodeprogCatalogComposerFallbackTitle => '代わりのフォーマットで投稿';

  @override
  String get nodeprogCatalogComposerFallbackDescription =>
      '絞り込みで外れたとき、別の形でこのアカウントに投稿します。';

  @override
  String get nodeprogCatalogComposerFallbackDetail =>
      '絞り込みで投稿先から外れた場合のバイパス。下の条件(通常は直前の比較の Not)が成立したとき、代わりのフォーマットでこのアカウントに投稿します。';

  @override
  String get nodeprogCatalogComposerLinkgateTitle => '連動の絞り込み';

  @override
  String get nodeprogCatalogComposerLinkgateDescription =>
      '一緒に送る投稿だけに効く絞り込みです。';

  @override
  String get nodeprogCatalogComposerLinkgateDetail =>
      '連動投稿だけに掛かる絞り込みです。下の条件が成立しないと、このアカウントへの連動投稿は送られません(通常のポスト先判定には影響しません)。';

  @override
  String get nodeprogCatalogComposerRegexTitle => '投稿加工(正規表現)';

  @override
  String get nodeprogCatalogComposerRegexDescription => '送信するときに本文の一部を置き換えます。';

  @override
  String get nodeprogCatalogComposerRegexDetail =>
      '送信時に本文へ正規表現の置換をかけます(パターンに一致した部分を置換)。アカウントが空のときは全ての投稿先に適用します。';

  @override
  String get nodeprogCatalogTlMyreactionsTitle => 'リアクション済み取得';

  @override
  String get nodeprogCatalogTlMyreactionsDescription =>
      'TL で自分がリアクションした投稿を取得します(好みのプロファイル作りに)。';

  @override
  String get nodeprogCatalogTrendFrameTitle => 'トレンド枠';

  @override
  String get nodeprogCatalogTrendFrameDescription =>
      'トレンドホームの「トレンド」一覧の最終出力。タグ(テキスト配列)を繋ぐとそのまま一覧に出ます。';

  @override
  String get nodeprogCatalogMlSimilarTitle => '類似度 (SigLIP)';

  @override
  String get nodeprogCatalogMlSimilarDescription =>
      '基準と各投稿の似ている度合いを 0〜1 で出します。';

  @override
  String get nodeprogCatalogMlSimilarDetail =>
      '基準(テキスト/配列/ベクトル)と各投稿の類似度を、この TL 内での相対値 0〜1 で出します(0.8 ≒ 上位 2 割相当)。ML 不達時は n-gram 類似度に縮退します。';

  @override
  String get nodeprogCatalogMlGlinerTitle => 'GLiNER抽出';

  @override
  String get nodeprogCatalogMlGlinerDescription =>
      '投稿リストから特徴語(頻出順)を抽出して文字列の配列で出します。';

  @override
  String get nodeprogCatalogMlSiglipTitle => 'SigLIP埋め込み';

  @override
  String get nodeprogCatalogMlSiglipDescription => '投稿リストの傾向をまとめて出します。';

  @override
  String get nodeprogCatalogMlSiglipDetail =>
      '投稿リストの平均埋め込み(プロファイル)をベクトルで出します。ML 不達時は n-gram プロファイルに縮退します。';

  @override
  String get nodeprogCatalogStorageSaveTitle => '保存 (storage.safe)';

  @override
  String get nodeprogCatalogStorageSaveDescription => '繋いだデータを保存します。';

  @override
  String get nodeprogCatalogStorageSaveDetail =>
      '繋いだデータをスロットに保存します。storage.safe は依存関係の子プラグインにも渡せる安全な置き場(プラグイン側の受け渡しは初回起動時に確認)。';

  @override
  String get nodeprogCatalogStorageLoadTitle => '読み出し (storage.safe)';

  @override
  String get nodeprogCatalogStorageLoadDescription => 'スロットに保存したデータを読み出します。';

  @override
  String get nodeprogCatalogMlKeywordTitle => 'キーワード一致 (GLiNER)';

  @override
  String get nodeprogCatalogMlKeywordDescription =>
      'キーワード(または配列)と各投稿の特徴語の一致数を出します。';

  @override
  String get nodeprogCatalogMlTendencyTitle => '指向性/刺激性 (プロファイル)';

  @override
  String get nodeprogCatalogMlTendencyDescription =>
      '好みの設定への合い具合(0〜1)を各投稿に出します。';

  @override
  String get nodeprogCatalogMlTendencyDetail =>
      'storage.safe のトレンドプロファイル(好きなジャンル/方向性・指向性のしきい値・刺激性の上限)への適合度(0〜1)を各投稿に出します。プロファイルは検索ホームのトレンド ⚙ で編集し、他のノードからも同じスロットを読めます。';

  @override
  String get nodeprogCatalogCompareTitle => '比較';

  @override
  String get nodeprogCatalogCompareDescription =>
      '数値としきい値を比べて True/False を返します。';

  @override
  String get nodeprogCatalogCompareDetail =>
      '数値(類似度・乱数など)としきい値を比べて True/False を返す演算子条件です。値元が未接続・値が取れないとき(スロットが空など)は False になります。';

  @override
  String nodeprogCatalogTypeWithFormat(String type, String format) {
    return '$type($format)';
  }

  @override
  String nodeprogCatalogPortWithType(String label, String type) {
    return '$label($type)';
  }

  @override
  String get nodeprogCatalogIoCond => '条件';

  @override
  String get nodeprogCatalogIoNone => 'なし';

  @override
  String get nodeprogCatalogListSeparator => '・';

  @override
  String nodeprogCatalogIoSummary(String inputs, String outputs) {
    return '入力: $inputs → 出力: $outputs';
  }

  @override
  String get nodeprogCatalogCustomFunctionAuthor => 'カスタム関数';

  @override
  String nodeprogCatalogCustomFunctionCondDescription(String tags) {
    return '条件 $tags を受ける、自分で作った関数です。';
  }

  @override
  String nodeprogCatalogCustomFunctionCondDetail(String tags) {
    return '条件タグ $tags を受けるカスタム関数です(中身の配線はプラグイン/RAi で)。';
  }

  @override
  String get nodeprogCatalogCustomFunctionDataDescription => '自分で作った関数です。';

  @override
  String get nodeprogCatalogCustomFunctionDataDetail =>
      'カスタム関数です(中身の配線はプラグイン/RAi で)。';

  @override
  String get nodeprogCatalogGenreSortDictionary => 'ソート/辞書';

  @override
  String get nodeprogCatalogCustomFunctionDefaultName => '関数';

  @override
  String get nodeprogComponentsTrendFormTilesLabel => 'トレンドを取得';

  @override
  String get nodeprogComponentsTrendFormChipsLabel => 'カスタム(候補のチップ)';

  @override
  String get nodeprogComponentsTrendFormChipsHeading => '検索の候補';

  @override
  String get nodeprogComponentsTrendFormTilesDescription =>
      '候補のワードを、トレンドのタイルの形で出します(タップでそのワードのトレンド)。';

  @override
  String get nodeprogComponentsTrendFormTodayDescription =>
      '候補の上位のワードの投稿を、Today のようにまとめて出します。';

  @override
  String get nodeprogComponentsTrendFormChipsDescription =>
      '候補のワードを、検索の候補のチップで出します。';

  @override
  String nodeprogComponentsSuggestTitle(String what, String from) {
    return '$whatを$fromからサジェスト';
  }

  @override
  String nodeprogComponentsFilterTitle(String what, String from) {
    return '$whatを$fromから絞り込み';
  }

  @override
  String get nodeprogComponentsQueryFilterExcludeTitle => '検索絞り込み(除外)';

  @override
  String get nodeprogComponentsTendencyTitle => '指向性/刺激性(プロファイル)';

  @override
  String get nodeprogComponentsPluginTitle => 'カスタム(TLプラグイン)';

  @override
  String get nodeprogComponentsDisplayTimeline => '通常 TL';

  @override
  String get nodeprogComponentsDisplayRelational => '関連 TL';

  @override
  String get nodeprogComponentsDeliveryConfirm => '確認して投稿 (confirm)';

  @override
  String get nodeprogComponentsDeliveryDraft => '下書きだけ作る (draft)';

  @override
  String get nodeprogComponentsDeliveryAuto => 'そのまま投稿 (auto)';

  @override
  String get nodeprogComponentsSelfDm => 'この DM のメッセージ';

  @override
  String get nodeprogComponentsSelfSearch => 'このワードの検索結果';

  @override
  String get nodeprogComponentsSelfToday => 'Today の投稿';

  @override
  String get nodeprogComponentsSelfTrendWords => 'トレンドのワード';

  @override
  String get nodeprogComponentsSelfList => 'このリストの投稿';

  @override
  String get nodeprogComponentsSelfFeed => 'このフィードの投稿';

  @override
  String get nodeprogComponentsSelfBundle => '総合タブの投稿';

  @override
  String get nodeprogComponentsSelfHome => 'フォロー中タブの投稿';

  @override
  String get nodeprogComponentsSelfSocial => 'おすすめタブの投稿';

  @override
  String get nodeprogComponentsSelfLocal => 'ローカルタブの投稿';

  @override
  String get nodeprogComponentsSelfGlobal => 'グローバルタブの投稿';

  @override
  String get nodeprogComponentsSelfRelational => '関連タブの投稿';

  @override
  String get nodeprogComponentsSelfTab => 'このタブの投稿';

  @override
  String get nodeprogComponentsTrendTilesNoMl => 'ML モデルを使うので、トレンドタイルでは使えません';

  @override
  String get nodeprogComponentsTrendTilesNoPlugin =>
      '投稿の並べ替え(GPU を使うことも)なので、トレンドタイルでは使えません';

  @override
  String get nodeprogComposerResetConfig => 'この構成をリセット';

  @override
  String get nodeprogComposerLearnNone => 'まだ学習していません(投稿すると学習します)';

  @override
  String get nodeprogComposerLearnNoneDetail =>
      '学習プロファイル: まだ確定投稿がありません(投稿すると自動で学習します)';

  @override
  String nodeprogComposerLearnCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'これまでの投稿 $count 件から学習しています',
    );
    return '$_temp0';
  }

  @override
  String nodeprogComposerLearnCountDetail(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '学習プロファイル: 確定投稿 $count 件(手動で切り替えた投稿は強く学習・半減期 90 日)',
    );
    return '$_temp0';
  }

  @override
  String nodeprogComposerRelationStats(int pos, int neg) {
    return '実績: 連動 $pos 回 / 確認で解除 $neg 回';
  }

  @override
  String get nodeprogComposerNoAccounts => 'アカウントがありません';

  @override
  String get nodeprogComposerNoAccountsHint => 'ログインすると投稿先の条件を組めます';

  @override
  String get nodeprogComposerBanner => '下書きの内容に合うアカウントが、投稿先の候補になります';

  @override
  String get nodeprogComposerBannerDetail =>
      'アカウントごとに絞り込みを組むと、下書きの内容(と内部のフォーマット)が合うアカウントが投稿先の候補になります。';

  @override
  String get nodeprogComposerHandEdited =>
      'ポスト先はノードエディタで編集されています。ここで変えると上書きされます';

  @override
  String get nodeprogComposerHandEditedDetail =>
      'ポスト先はノードエディタで編集されています。ここで変更すると簡易構成で置き換えます。';

  @override
  String get nodeprogComposerFiltersHeader => 'ポスト先の絞り込み';

  @override
  String get nodeprogComposerFormatHeader => 'フォーマット';

  @override
  String get nodeprogComposerFormatCaption => '絞り込みに合わなかったときも、別の形で候補に残せます';

  @override
  String get nodeprogComposerFormatCaptionDetail =>
      '絞り込みに合わなかったとき、代わりのフォーマットで候補に残します(無くなる直前の比較からバイパス)。';

  @override
  String get nodeprogComposerDeliveryHeader => '連動投稿の届け方';

  @override
  String get nodeprogComposerDeliveryCaption => 'ほかのアカウントと一緒に送るときの設定です';

  @override
  String get nodeprogComposerDeliveryCaptionDetail =>
      '複数選択モードの「ノード連動」でこのアカウントへ送るときの届け方と、連動できる連動元です。';

  @override
  String nodeprogComposerDeliveryTitle(String delivery) {
    return '届け方: $delivery';
  }

  @override
  String get nodeprogComposerLinkSourcesLabel => '連動元のアカウント(主投稿先がここにあるときだけ連動)';

  @override
  String get nodeprogComposerLinkFiltersCaption => '連動の絞り込み(一緒に送るときだけ効きます)';

  @override
  String get nodeprogComposerLinkFiltersCaptionDetail =>
      '連動の絞り込み(連動投稿だけに掛かる関門。ポスト先判定には影響しません)';

  @override
  String nodeprogComposerFilterDescription(String basis, String what) {
    return 'このアカウントの$basisを基準に、下書きが$whatで合うとき投稿先候補になります。';
  }

  @override
  String get nodeprogComposerFilterBasisPosts => '投稿';

  @override
  String get nodeprogComposerFilterBasisReplies => '返信';

  @override
  String get nodeprogComposerFilterDisabled => '無効化中: このアカウントはポスト先の候補になりません。';

  @override
  String nodeprogComposerLinkOnlySubtitle(String account) {
    return '$account ・ 連動のみ';
  }

  @override
  String nodeprogComposerAndSubtitle(String account) {
    return '$account ・ かつ';
  }

  @override
  String get nodeprogComposerLinkFilterDescription =>
      '連動投稿がこの条件に合わないとき、このアカウントへは送られません。';

  @override
  String get nodeprogComposerAndDescription => '前の絞り込みと「かつ」で連結されます。';

  @override
  String get nodeprogComposerDeleteNode => 'ノードを削除';

  @override
  String nodeprogComposerRegexDescription(String pattern, String replace) {
    return 'このアカウントへ送る本文の「$pattern」を「$replace」に置換します。';
  }

  @override
  String get nodeprogComposerRegexDescriptionEmpty =>
      '送信時に本文へ正規表現の置換をかけます(例: タグの付け替え・伏せ字)。';

  @override
  String get nodeprogComposerRegexUnset => '投稿加工(未設定)';

  @override
  String nodeprogComposerRegexRule(String pattern, String replace) {
    return '「$pattern」→「$replace」';
  }

  @override
  String nodeprogComposerExtraNodeSubtitle(String account) {
    return '$account ・ 追加ノード';
  }

  @override
  String get nodeprogComposerExtraRegexDescription => '上の加工に続けて適用されます。';

  @override
  String get nodeprogComposerCwLabel => '注釈';

  @override
  String get nodeprogComposerNoOtherAccounts => '他のアカウントがありません';

  @override
  String get nodeprogComposerRegexMenuTooltip => '投稿加工の操作';

  @override
  String get nodeprogComposerFilterMenuTooltip => 'ポスト先の操作';

  @override
  String get nodeprogComposerParamsRegexEnabled => '投稿加工を有効にする';

  @override
  String get nodeprogComposerParamsRegexEnabledSubtitle =>
      'このアカウントへ送る本文にパターン置換をかけます';

  @override
  String get nodeprogComposerParamsExtraRegex => '上の加工に続けて適用される追加ノードです。';

  @override
  String get nodeprogComposerParamsFilterEnabled => '絞り込みを有効にする';

  @override
  String get nodeprogComposerParamsFilterEnabledSubtitle =>
      '無効のときこのアカウントはポスト先の候補になりません';

  @override
  String get nodeprogComposerParamsWhat => 'なにを見る?';

  @override
  String get nodeprogComposerParamsRegexDescription => '送信時に本文へ正規表現の置換をかけます。';

  @override
  String get nodeprogComposerParamsLinkFilterDescription => '一緒に送るときだけ効く条件です。';

  @override
  String get nodeprogComposerParamsLinkFilterDetail =>
      '連動投稿だけに掛かる関門です(ポスト先判定には影響しません)。';

  @override
  String get nodeprogComposerParamsFilterDescription =>
      '下書きがこの条件に合うとき、このアカウントが投稿先候補になります。';

  @override
  String get nodeprogComposerParamsPatternLabel => 'パターン(正規表現)';

  @override
  String get nodeprogComposerParamsPatternHint => '例: #ネタバレ\\s*';

  @override
  String get nodeprogComposerParamsReplaceLabel => '置換(空 = 削除)';

  @override
  String get nodeprogEditorCanvasInputs => '入力';

  @override
  String get nodeprogEditorCanvasOutputs => '出力';

  @override
  String get nodeprogEditorBadgeDefaultOwner => '既定';

  @override
  String get nodeprogEditorBadgeNotRegistered => '未登録';

  @override
  String get nodeprogEditorBadgeSeparator => ' ・ ';

  @override
  String get nodeprogEditorNodeTabDefaultLabel => 'ノードTL';

  @override
  String get nodeprogEditorInlineEmpty => 'ノードがありません';

  @override
  String get nodeprogEditorInlineExpandTooltip => '全画面で編集';

  @override
  String get nodeprogEditorParamsMissing =>
      'このプラグインは登録されていません(ストアから入れ直してください)。';

  @override
  String get nodeprogEditorParamsLoading => 'パラメーターを読み込んでいます…';

  @override
  String get nodeprogEditorParamsNone => 'このプラグインにパラメーターはありません。';

  @override
  String get nodeprogEditorCancelButton => 'キャンセル';

  @override
  String get nodeprogEditorConfirmButton => '決定';

  @override
  String get nodeprogEditorParamsTitle => 'ノードを設定';

  @override
  String get nodeprogEditorPluginSortAuthor => 'TLプラグイン';

  @override
  String get nodeprogEditorPluginSortDescription => 'プラグインの並べ方で投稿を並べ替えます。';

  @override
  String get nodeprogEditorParamsPluginDetail =>
      '投稿リストをプラグインのソート(tl.sort)で並べ替えます。パラメーターはノードの「パラメーター」ポートに入ります。';

  @override
  String nodeprogEditorPluginSortTitle(String name) {
    return '$nameでソート';
  }

  @override
  String get nodeprogEditorPluginSortDetail =>
      '投稿リストをプラグインのソート(tl.sort)で並べ替えます。';

  @override
  String get nodeprogEditorTitleFunctionBody => '関数の中身';

  @override
  String nodeprogEditorTitleFunctionBodyNamed(String name) {
    return '関数の中身 — $name';
  }

  @override
  String get nodeprogEditorTitleComposer => '投稿先のカスタマイズ';

  @override
  String get nodeprogEditorTitleTrend => 'トレンドをカスタマイズ';

  @override
  String get nodeprogEditorTitleTimeline => 'タイムラインをカスタマイズ';

  @override
  String get nodeprogEditorTabTrendNotes => 'ノート';

  @override
  String get nodeprogEditorTabFollowing => 'フォロー中';

  @override
  String get nodeprogEditorTabTrendUsers => 'ユーザー';

  @override
  String get nodeprogEditorTabBundle => '総合';

  @override
  String get nodeprogEditorTabSocial => 'おすすめ';

  @override
  String get nodeprogEditorTabRelational => '関連';

  @override
  String get nodeprogEditorTabLocal => 'ローカル';

  @override
  String get nodeprogEditorTabGlobal => 'グローバル';

  @override
  String get nodeprogEditorAddTabTooltip => 'タブを追加';

  @override
  String get nodeprogEditorNewTabTitle => '新しいタブ';

  @override
  String get nodeprogEditorTabNameHint => 'タブ名';

  @override
  String get nodeprogEditorRenameTab => 'タブ名を変更';

  @override
  String get nodeprogEditorDeleteTab => 'タブを削除';

  @override
  String get nodeprogEditorClearGraph => 'グラフをクリア';

  @override
  String get nodeprogEditorBundleTabsToggle => 'バンドルでノードTLを集合表示';

  @override
  String get nodeprogEditorPaletteSearchHint => 'プラグインノードを検索';

  @override
  String nodeprogEditorConnectTypeMismatch(String from, String to) {
    return '接続できません: $from → $to(形式が合いません)';
  }

  @override
  String get nodeprogEditorCreateFunction => 'カスタム関数を作成';

  @override
  String get nodeprogEditorFunctionNameHint => '関数名';

  @override
  String get nodeprogEditorFunctionSourceLabel => '入力元';

  @override
  String get nodeprogEditorFunctionSourceCond => '条件';

  @override
  String get nodeprogEditorFunctionSourceData => 'データ';

  @override
  String get nodeprogEditorFunctionCondTagsLabel => '条件タグ(複数選ぶと下側の分岐が増えます)';

  @override
  String get nodeprogEditorFunctionInputsLabel => '入力(データ形式)';

  @override
  String get nodeprogEditorFunctionOutputsLabel => '出力(データ形式)';

  @override
  String get nodeprogEditorCreateButton => '作成';

  @override
  String get nodeprogEditorMenuInfo => 'ノード情報';

  @override
  String get nodeprogEditorMenuEditFunctionBody => '関数の中身を編集';

  @override
  String get nodeprogEditorMenuStore => 'プラグインストアに移動';

  @override
  String get nodeprogEditorMenuCopy => 'コピー';

  @override
  String get nodeprogEditorMenuPaste => 'ペースト';

  @override
  String get nodeprogEditorMenuDelete => '削除';

  @override
  String get nodeprogEditorMoreTooltip => 'その他';

  @override
  String get nodeprogEditorSearchNodesTooltip => 'ノードを検索';

  @override
  String get nodeprogEditorEmptyHint => '下の検索から追加(タップで詳細、長押しでドラッグ)';

  @override
  String get nodeprogEditorToolbarSelect => '範囲選択';

  @override
  String get nodeprogEditorToolbarSelectStop => '範囲選択をやめる';

  @override
  String get nodeprogEditorToolbarDeleteSelected => '選んだノードを削除';

  @override
  String get nodeprogEditorToolbarTidy => '整理整頓';

  @override
  String get nodeprogEditorToolbarZoomOut => '縮小';

  @override
  String get nodeprogEditorToolbarZoomIn => '拡大';

  @override
  String get nodeprogEditorToolbarFit => '全体表示';

  @override
  String get nodeprogEditorPaletteSortChip => '並び替え: 関連順';

  @override
  String get nodeprogEditorPaletteSortRelevance => '関連順';

  @override
  String nodeprogEditorPaletteGenreChip(String genre) {
    return 'ジャンル: $genre';
  }

  @override
  String get nodeprogEditorPaletteGenreAll => 'すべて';

  @override
  String get nodeprogEditorPaletteSettingsTooltip => '検索設定(準備中)';

  @override
  String get nodeprogEditorPaletteEmptyTitle => 'ノードが見つかりません';

  @override
  String get nodeprogEditorPaletteEmptyHint => '検索ワードやジャンルを変えてみてください';

  @override
  String get nodeprogEditorCreateFunctionDescription =>
      '条件タグまたは入出力(データ形式)を選んで、自分の関数ノードを作ります。データ関数は中身をノードで組めます。';

  @override
  String nodeprogEditorTileSubtitle(String author, String genre) {
    return '$author · $genre';
  }

  @override
  String get nodeprogEditorBuiltinAuthor => '組み込みノード';

  @override
  String get nodeprogEditorAddToCanvas => 'キャンバスに追加';

  @override
  String get nodeprogEditorEditFunctionBody => '中身を編集';

  @override
  String get nodeprogEditorDeleteFunction => '関数を削除';

  @override
  String nodeprogEditorInfoGenre(String genre) {
    return 'ジャンル: $genre';
  }

  @override
  String get nodeprogEditorInfoCondIn => '条件(上辺)';

  @override
  String get nodeprogEditorInfoCondOut => '条件(下辺)';

  @override
  String get nodeprogTimelineTabDmCommon => 'DM(共通)';

  @override
  String get nodeprogTimelineTabThisDm => 'このDM';

  @override
  String get nodeprogTimelineTabTrendPage => 'トレンドページ';

  @override
  String get nodeprogTimelineTabTrendTl => 'トレンド TL';

  @override
  String get nodeprogTimelineTabThisList => 'このリスト';

  @override
  String get nodeprogTimelineReorderTabs => 'タブの並べ替え';

  @override
  String get nodeprogTimelineShareTab => 'すべてのアカウントで共有';

  @override
  String get nodeprogTimelineResetConfig => 'このTLの構成をリセット';

  @override
  String get nodeprogTimelineEditAsGraph => 'グラフで編集';

  @override
  String nodeprogTimelinePluginWithVersion(String version) {
    return 'TLプラグイン ・ v$version';
  }

  @override
  String get nodeprogTimelineAlgoChronoDescription => '取得したままの時刻順に整えます。';

  @override
  String get nodeprogTimelineAlgoTendencyDescription =>
      '好みの設定に合わない投稿を除き、合う順に並べます。';

  @override
  String get nodeprogTimelineAlgoTendencyDetail =>
      'トレンドプロファイル(指向性/刺激性・好きなジャンル)に合わない投稿を除外し、適合度順に並べます。';

  @override
  String nodeprogTimelineAlgoSuggestDescription(
    String from,
    String kind,
    String what,
  ) {
    return '$from($kind)を基準に、$whatで合う投稿を先頭へ並べ替えます。';
  }

  @override
  String get nodeprogTimelineSuggestFromMyPosts => '自分の投稿';

  @override
  String get nodeprogTimelineSuggestFromMyReplies => '自分の返信';

  @override
  String get nodeprogTimelineSuggestFromReacted => 'リアクションした投稿';

  @override
  String get nodeprogTimelineSourceHomeLabel => 'フォロー中 (home)';

  @override
  String get nodeprogTimelineSourceRasqTitle => 'RASQ の投稿を取得';

  @override
  String get nodeprogTimelineSourceRasqDescription =>
      'TL: 自分とフォロー中の RASQ アカウントの投稿';

  @override
  String get nodeprogTimelineSourceRasqSearchTitle => 'RASQ 検索';

  @override
  String get nodeprogTimelineSourceRasqSearchPageQuery =>
      '検索: このページの検索ワード / タグ(フォローしていない人の投稿も)';

  @override
  String nodeprogTimelineSourceRasqSearchWord(String word) {
    return '検索: $word(フォローしていない人の投稿も)';
  }

  @override
  String get nodeprogTimelineSourceRasqListTitle => 'RASQ リストを取得';

  @override
  String nodeprogTimelineSourceRasqListDescription(String name) {
    return 'RASQ リスト: $name';
  }

  @override
  String get nodeprogTimelineNotSelected => '未選択';

  @override
  String get nodeprogTimelineSectionTitle => 'セクション';

  @override
  String nodeprogTimelineSectionDescription(int max) {
    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: 'ノードを $max つまで包む枠(画面では入れた順に角丸の枠で出す)',
    );
    return '$_temp0';
  }

  @override
  String get nodeprogTimelineSourceAstellTitle => 'ASTell のタイル';

  @override
  String nodeprogTimelineSourceAstellDescription(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'いま開いている ASTell のルーム($count 件まで)',
    );
    return '$_temp0';
  }

  @override
  String nodeprogTimelineSourceSwingDescription(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Swing を出している人($count 件まで)',
    );
    return '$_temp0';
  }

  @override
  String get nodeprogTimelineSourceTrendFollowingTitle => 'フォロー中の反応';

  @override
  String get nodeprogTimelineSourceTrendFollowingDescription =>
      'フォロー中の人の、このページのワード / タグの投稿';

  @override
  String get nodeprogTimelineTrendPluginAll => '入れているトレンドプラグイン全部';

  @override
  String nodeprogTimelineTrendPluginMissing(String id) {
    return '$id(入っていません)';
  }

  @override
  String get nodeprogTimelineTrendPluginAuthor => 'トレンドプラグイン';

  @override
  String nodeprogTimelineTrendPluginDescription(String name, String form) {
    return '$name ・ $form';
  }

  @override
  String get nodeprogTimelineCurrentAccount => '(現在のアカウント)';

  @override
  String get nodeprogTimelineAllAccounts => 'すべてのアカウント';

  @override
  String get nodeprogTimelineSourceTrendTitle => 'トレンドを取得';

  @override
  String get nodeprogTimelineSourceTrendTagsAllDescription =>
      '種別: トレンドタイル(RASQ アカウントの SNS アカウント全部のトレンドのワード)';

  @override
  String get nodeprogTimelineSourceTrendTagsDescription =>
      '種別: トレンドタイル(このアカウントのサーバーのトレンドのワード)';

  @override
  String get nodeprogTimelineSourceSearchTitle => '検索結果を取得';

  @override
  String get nodeprogTimelineSourceSearchPageQuery => '検索: このページの検索ワード / タグ';

  @override
  String nodeprogTimelineSourceSearchWord(String word) {
    return '検索: $word';
  }

  @override
  String get nodeprogTimelineSourceTodayTitle => 'Today を取得';

  @override
  String get nodeprogTimelineSourceTodayDescription => 'TL: Today(注目の投稿)';

  @override
  String nodeprogTimelineSourceSelfTitle(String name) {
    return '$nameを取得';
  }

  @override
  String get nodeprogTimelineSourceDmTitle => 'DM取得';

  @override
  String get nodeprogTimelineSourceFeedTitle => 'カスタムフィードを取得';

  @override
  String get nodeprogTimelineSourceListTitle => 'リストTLを取得';

  @override
  String get nodeprogTimelineSourceTimelineTitle => 'タイムラインを取得';

  @override
  String nodeprogTimelineSourceTlDescription(String tl) {
    return 'TL: $tl';
  }

  @override
  String nodeprogTimelineSourceDmPeer(String peer) {
    return 'DM: @$peer';
  }

  @override
  String get nodeprogTimelineSourceTrendTlKind => '種別: トレンド TL(トレンド上位タグの検索結果)';

  @override
  String nodeprogTimelineSourceFeedName(String name) {
    return 'フィード: $name';
  }

  @override
  String nodeprogTimelineSourceListName(String name) {
    return 'リスト: $name';
  }

  @override
  String get nodeprogTimelineMenuInfo => '詳細';

  @override
  String get nodeprogTimelineMenuEditParams => 'パラメーターを編集';

  @override
  String get nodeprogTimelineMenuDisable => '一時的な無効化';

  @override
  String get nodeprogTimelineMenuEnable => '無効化の解除';

  @override
  String get nodeprogTimelineMenuStore => 'プラグインのストアページへ移動';

  @override
  String get nodeprogTimelineMenuKindToTiles => '種別をトレンドタイルに';

  @override
  String get nodeprogTimelineMenuKindToTl => '種別をトレンド TL に';

  @override
  String nodeprogTimelineMenuLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '件数: $count',
    );
    return '$_temp0';
  }

  @override
  String nodeprogTimelineMenuForm(String form) {
    return '形式: $form';
  }

  @override
  String nodeprogTimelineMenuDisplay(String mode) {
    return '表示モード: $mode';
  }

  @override
  String nodeprogTimelineLimitItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '$_temp0';
  }

  @override
  String nodeprogTimelineInfoProvider(String provider) {
    return '提供: $provider';
  }

  @override
  String nodeprogTimelineInfoSupported(String sns) {
    return '対応: $sns';
  }

  @override
  String get nodeprogTimelineReorderAlgorithms => 'アルゴリズムの並べ替え';

  @override
  String get nodeprogTimelineReorderSources => 'タイムラインの並べ替え';

  @override
  String get nodeprogTimelineBannerDmCommon => 'すべての DM ページに使う設定です';

  @override
  String get nodeprogTimelineBannerDmPage => 'この DM ページだけの設定です';

  @override
  String get nodeprogTimelineBanner => 'タイムラインの中身と並び方を決められます';

  @override
  String get nodeprogTimelineBannerDmCommonDetail =>
      'DM のメイン設定です。個別設定のない全ての DM ページに適用されます。アルゴリズムは上から順に適用されます。';

  @override
  String get nodeprogTimelineBannerDmPageDetail =>
      'この DM ページだけの設定です(保存すると DM 共通設定より優先されます)。アルゴリズムは上から順に適用されます。';

  @override
  String get nodeprogTimelineBannerDetail =>
      'タイムラインのアルゴリズムや取り込み、表示するタイムラインなどを指定できます。アルゴリズムは上から順に適用されます。';

  @override
  String get nodeprogTimelineCreateNameLabel => 'タイムラインの名前';

  @override
  String get nodeprogTimelineCreateNameHint => '例: 友だち / 写真';

  @override
  String get nodeprogTimelineTempSearchOnly => 'プラグインが並べるタイムラインです。ここでは探すだけできます';

  @override
  String get nodeprogTimelineTempChanged => 'このタイムラインを一時的に変えています(保存していません)。';

  @override
  String get nodeprogTimelineTempRevert => '元に戻す';

  @override
  String get nodeprogTimelineTempSave => 'この内容で保存';

  @override
  String get nodeprogTimelineTempNotice => 'ここでの変更は一時的です。保存するまで元の設定は変わりません';

  @override
  String get nodeprogTimelineTempNoticeDetail =>
      'ここでの変更はこのタイムラインに一時的に効きます。保存するまで、元の設定は変わりません。';

  @override
  String get nodeprogTimelineCreateCaption => '取り込むタイムラインとアルゴリズムを選んで「決定」';

  @override
  String get nodeprogTimelineHandEdited =>
      'この TL はノードエディタで編集されています。ここで変えると上書きされます';

  @override
  String get nodeprogTimelineHandEditedDetail =>
      'この TL はノードエディタで編集されています。ここで変更すると簡易構成で置き換えます。';

  @override
  String get nodeprogTimelineAlgorithmsHeader => 'アルゴリズム';

  @override
  String get nodeprogTimelineAddAlgorithm => 'アルゴリズムを追加';

  @override
  String nodeprogTimelineSectionSubtitle(int count, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'セクション ・ $count / $max',
    );
    return '$_temp0';
  }

  @override
  String get nodeprogTimelineDisabledSuffix => ' ・ 無効化中';

  @override
  String get nodeprogTimelineDisabled => '無効化中';

  @override
  String get nodeprogTimelineMetaSeparator => ' ・ ';

  @override
  String get nodeprogTimelineSectionMenuTooltip => 'セクションの操作';

  @override
  String get nodeprogTimelineAddNode => 'ノードを追加';

  @override
  String get nodeprogTimelineNodeMenuTooltip => 'ノードの操作';

  @override
  String get nodeprogTimelineSectionRename => '見出しを変更';

  @override
  String get nodeprogTimelineSectionRenameTitle => 'セクションの見出し';

  @override
  String get nodeprogTimelineMenuTakeOut => 'セクションから出す';

  @override
  String get nodeprogTimelineDisplayHeader => '表示モード';

  @override
  String nodeprogTimelineDisplayTitle(String mode) {
    return '表示: $mode';
  }

  @override
  String get nodeprogTimelineDisplaySubtitle =>
      '同じ投稿を、通常の TL / 会話のまとまり(関連 TL)/ 投稿した人の並びで見せます';

  @override
  String get nodeprogTimelineSourcesHeader => 'SNSタイムライン';

  @override
  String get nodeprogTimelineReorderDone => '並べ替えを終える';

  @override
  String get nodeprogTimelineTrendPageCaption =>
      '検索ホームに上から順に出します。セクションでトレンドと Today の区間を分けます';

  @override
  String get nodeprogTimelineTrendPageCaptionDetail =>
      '検索ホームに上から順に出します。既定は「トレンド」(全部のアカウントのトレンドのタイル)と「Today」のセクションです。アルゴリズムはトレンドのタイルに掛かります(重いものは使えません)。';

  @override
  String get nodeprogTimelineSourcesCaption =>
      '複数を重ねると 1 本にまとまり、同じ投稿は 1 つになります';

  @override
  String get nodeprogTimelineSourcesCaptionDetail =>
      '複数を重ねると 1 本に合流し、同じ投稿は 1 枚に畳まれます(タイルの ↓ でアカウント切替)。投稿加工プラグインは各タイムライン提供元(SNSプラグイン)側で適用されます。';

  @override
  String get nodeprogTimelineReorderHint =>
      '長押しでつかんで動かします。セクションの中(3 つまで)へも出し入れできます';

  @override
  String get nodeprogTimelineAddSource => 'タイムラインを追加';

  @override
  String get nodeprogTimelineClockHeader => '自動更新';

  @override
  String nodeprogTimelineClockInterval(String interval) {
    return '間隔: $interval';
  }

  @override
  String get nodeprogTimelineAlgorithmMenuTooltip => 'アルゴリズムの操作';

  @override
  String get nodeprogTimelineSourceMenuTooltip => 'タイムラインの操作';

  @override
  String nodeprogTimelineTendencyGenres(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '好きなジャンル $count',
    );
    return '$_temp0';
  }

  @override
  String nodeprogTimelineTendencyDisliked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '好きではない $count',
    );
    return '$_temp0';
  }

  @override
  String nodeprogTimelineTendencyExamples(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '例 $count',
    );
    return '$_temp0';
  }

  @override
  String nodeprogTimelineTendencyStimulus(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '刺激性の上限 $count',
    );
    return '$_temp0';
  }

  @override
  String get nodeprogTimelineTendencyPinnedTitle => '指向性/刺激性(傾向)';

  @override
  String get nodeprogTimelineTendencyPinnedSubtitle => 'いつも最後';

  @override
  String get nodeprogTimelineTendencyPinnedEmpty => '傾向 FOW の設定';

  @override
  String get nodeprogTimelineTendencyPinnedInfo =>
      '傾向 FOW で設定した指向性/刺激性を、アルゴリズムの一番最後に掛けます。ここでは外せません(変える / 止めるときは傾向 FOW で)';

  @override
  String get nodeprogTimelineParamsSuggestWhat => 'なにをサジェストする?';

  @override
  String get nodeprogTimelineParamsSuggestFrom => 'なにから読み取る?';

  @override
  String get nodeprogTimelineParamsPluginPending => 'このプラグインの設定は準備中です。';

  @override
  String get nodeprogTimelineParamsQueryFilter =>
      'ワードが空のときは、このページの検索ワード/タグで絞り込みます。ワードは下の欄で指定できます。';

  @override
  String get nodeprogTimelineParamsTendency => '好みの設定を使います。下から変えられます。';

  @override
  String get nodeprogTimelineParamsChrono => '時系列順にパラメーターはありません。';

  @override
  String get nodeprogTimelineParamsPluginPendingDetail =>
      'このプラグインのパラメーター(RRL 設定ページ)は、ノード定義の配布(ストア統合)でここに表示されます。';

  @override
  String get nodeprogTimelineParamsTendencyDetail =>
      'storage.safe のトレンドプロファイルを使います。下のオプションから指向性/刺激性・好きなジャンル・アクションからのジャンル選択を編集できます(検索ホームのトレンド ⚙ と同じもの)。';

  @override
  String get nodeprogTimelineParamsTrendPlugin =>
      'トレンドプラグインが出した候補のワードを、選んだ形式で出します。';

  @override
  String get nodeprogTimelineParamsTrendPluginDetail =>
      'スロット trend.suggest の答え(候補のワード)を、トレンドを取得 = トレンドのタイル / Today = 上位の語の投稿のダイジェスト / カスタム = 候補のチップ で出します。件数は … から。';

  @override
  String get nodeprogTimelineParamsForm => '形式';

  @override
  String get nodeprogTimelineParamsRasq =>
      '自分とフォロー中の人の RASQ の投稿を取り込みます。RASQ にログインしているときだけ流れます。';

  @override
  String get nodeprogTimelineParamsRasqDetail =>
      '自分とフォロー中の RASQ アカウントの投稿 / リブロードを取り込みます。RASQ アカウントにログインしているときだけ流れます。パラメーターはありません。';

  @override
  String get nodeprogTimelineParamsRasqSearch =>
      'RASQ の公開の投稿を検索して取り込みます。フォローしていない人の投稿も入ります。';

  @override
  String get nodeprogTimelineParamsRasqSearchDetail =>
      'RASQ の公開の投稿(フォロー中かどうかに関係なく)を、下のワードで検索して取り込みます。空にすると、このページの検索ワード / タグで探します。表示モードを「ユーザー」にすると、投稿した人のタイルで並びます。';

  @override
  String get nodeprogTimelineParamsRasqList =>
      'RASQ リストの投稿を取り込みます。下で選ぶと、そのリストをフォローします。';

  @override
  String get nodeprogTimelineParamsRasqListDetail =>
      'RASQ リストの投稿を取り込みます(Central が、見たときにリスト内の人の投稿を集めます)。下の欄で、自分のリスト・フォロー中のリストから選ぶか、公開リストを検索して選びます。選ぶと、そのリストをフォローします。';

  @override
  String nodeprogTimelineParamsSelfDetail(String name) {
    return '$nameをそのまま取り込みます。パラメーターはありません。';
  }

  @override
  String get nodeprogTimelineParamsAccount => 'アカウント';

  @override
  String get nodeprogTimelineParamsTlKind => 'TL 種別(この SNS が出せるもの)';

  @override
  String get nodeprogTimelineParamsList => 'リスト(このアカウントのもの)';

  @override
  String get nodeprogTimelineParamsNoLists => 'このアカウントにはリストがありません(または取得できません)。';

  @override
  String get nodeprogTimelineParamsFeed => 'カスタムフィード(下の欄で検索して選ぶ)';

  @override
  String get nodeprogTimelineParamsTendencyEdit => 'トレンドの指向性/刺激性';

  @override
  String get nodeprogTimelineParamsGenresEdit => '好きなジャンル/方向性';

  @override
  String get nodeprogTimelineParamsPickGenresSubtitle =>
      '類似した話題でまとめて、話題性の強いものから';

  @override
  String get nodeprogTimelineParamsRasqSearchWordLabel =>
      '検索ワード(空 = このページのワード / タグ)';

  @override
  String get nodeprogTimelineParamsRasqListSearchLabel =>
      'RASQ リストを検索(名前 / @作った人 / 共有リンク)';

  @override
  String get nodeprogTimelineParamsFeedSearchLabel => 'フィードを検索';

  @override
  String get nodeprogTimelineParamsFeedNotFound => '見つかりません';

  @override
  String get nodeprogTimelineParamsQueryLabel => '検索ワード(空 = このページの検索ワード)';

  @override
  String get nodeprogTimelineParamsExcludeTitle => 'このワードを含む投稿を除外する';

  @override
  String get nodeprogTimelineParamsExcludeSubtitle => 'オフなら含む投稿だけ通します';

  @override
  String get nodeprogTimelineCreateTitle => 'タイムラインを作成';

  @override
  String nodeprogTimelineCreateDefaultName(int number) {
    return 'タイムライン $number';
  }

  @override
  String get nodeprogTimelineCreateShareTitle => '他のアカウントにも適用しますか';

  @override
  String get nodeprogTimelineCreateShareMessage =>
      '「すべてのアカウントに適用」にすると、どのアカウントでもこのタイムラインが並び、中身の変更も全部に効きます(あとで … メニューから変えられます)。';

  @override
  String get nodeprogTimelineCreateShareConfirm => 'すべてのアカウントに適用';

  @override
  String get nodeprogTimelineCreateShareCancel => 'このアカウントだけ';

  @override
  String get nodeprogTimelineLoadFailed => '読み込めませんでした';

  @override
  String get nodeprogTimelineNodeTrend => 'トレンド';

  @override
  String get nodeprogTimelineNodeTabFallback => 'ノード TL';

  @override
  String get nodeprogTimelineReload => '読み直す';

  @override
  String get nodeprogTimelineAstellEmpty => 'いま開いている ASTell はありません';

  @override
  String nodeprogTimelineAstellEmptyQuery(String query) {
    return '「$query」の ASTell はありません';
  }

  @override
  String get nodeprogTimelineSwingEmpty => 'いま Swing はありません';

  @override
  String nodeprogTimelineSwingEmptyQuery(String query) {
    return '「$query」の Swing はありません';
  }

  @override
  String get nodeprogTimelineTrendEmpty => 'トレンドはまだありません';

  @override
  String get nodeprogTimelineTrendFollowingNoQuery => 'トレンド TL で出ます';

  @override
  String get nodeprogTimelineTrendFollowingEmpty => 'フォロー中の人の反応はまだありません';

  @override
  String get nodeprogTimelinePostsEmpty => 'まだありません';

  @override
  String get nodeprogTimelineEventsEmpty => '会話のまとまりはまだありません';

  @override
  String get nodeprogTimelineUsersEmpty => 'まだいません';

  @override
  String nodeprogTimelineUserPostCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の投稿',
    );
    return '$_temp0';
  }

  @override
  String get nodeprogTimelineTempSemantics => 'タイムラインを一時的に変える';

  @override
  String get nodeprogTimelineSearchPrev => '前の該当投稿';

  @override
  String get nodeprogTimelineSearchNext => '次の該当投稿';

  @override
  String get nodeprogTimelineSearchHint => 'このタイムラインから探す';

  @override
  String get nodeprogTimelineSearchFuzzy => '近似検索';

  @override
  String get nodeprogTimelineTempClose => '閉じる';

  @override
  String get nodeprogTimelineTempTitle => 'タイムラインを一時変更';

  @override
  String get nodeprogTimelinePaletteSuggestTitle => 'サジェスト';

  @override
  String get nodeprogTimelinePaletteSuggestDescription =>
      'あなたの投稿や反応に近い投稿を先頭に並べます。';

  @override
  String get nodeprogTimelinePaletteSuggestDetail =>
      '[キーワード/類似性] を [投稿内容/リアクション/会話内容] から読み取り、合う投稿を先頭へ並べ替えます。';

  @override
  String get nodeprogTimelinePaletteFilterTitle => '絞り込み';

  @override
  String get nodeprogTimelinePaletteFilterDescription =>
      'あなたの投稿や反応に合わない投稿を除きます。';

  @override
  String get nodeprogTimelinePaletteFilterDetail =>
      '[キーワード/類似性] を [投稿内容/リアクション/会話内容] から読み取り、合わない投稿を除外します(サジェストと同じパラメーター)。';

  @override
  String get nodeprogTimelinePaletteQueryFilterTitle => '検索絞り込み';

  @override
  String get nodeprogTimelinePaletteQueryFilterDescription =>
      'このページの検索ワード/タグ(または指定ワード)に合う投稿だけ通します。';

  @override
  String get nodeprogTimelinePaletteTendencyTitle => '指向性/刺激性';

  @override
  String get nodeprogTimelinePaletteTendencyDescription =>
      '好みの設定に合わない投稿を除き、合う順に並べます。';

  @override
  String get nodeprogTimelinePaletteTendencyDetail =>
      'トレンドプロファイル(好きなジャンル/方向性・指向性のしきい値・刺激性の上限)に合わない投稿を除外し、適合度順に並べます。プロファイルは検索ホームのトレンド ⚙ で編集します。';

  @override
  String get nodeprogTimelinePalettePickGenresTitle => 'アクションからジャンルを選択';

  @override
  String get nodeprogTimelinePalettePickGenresDescription =>
      '反応した投稿の話題から、好きなジャンルを選びます。';

  @override
  String get nodeprogTimelinePalettePickGenresDetail =>
      'リアクションした投稿を類似した話題でまとめ、話題性の強いものから「好き / 好きではない」で好きなジャンルを決めます(指向性/刺激性の部品がこのプロファイルを使います)。';

  @override
  String get nodeprogTimelinePaletteChronoTitle => '時系列順';

  @override
  String get nodeprogTimelinePaletteChronoDescription => '取得したままの時刻順に整えます。';

  @override
  String get nodeprogTimelinePaletteThisDmDescription =>
      'この DM ページのメッセージをそのまま取り込みます。';

  @override
  String get nodeprogTimelinePaletteThisDmDetail =>
      'この DM ページのメッセージをそのまま取り込みます(共通設定ではそれぞれのページの DM)。';

  @override
  String get nodeprogTimelinePaletteSearchResultsDescription =>
      'このアカウントで、このページの検索ワード / タグを検索した結果を取り込みます。';

  @override
  String get nodeprogTimelinePaletteRasqPostsTitle => 'RASQ の投稿';

  @override
  String get nodeprogTimelinePaletteRasqPostsDescription =>
      '自分とフォロー中の人の RASQ の投稿を取り込みます。';

  @override
  String get nodeprogTimelinePaletteRasqPostsDetail =>
      '自分とフォロー中の RASQ アカウントの投稿 / リブロードを取り込みます。SNS の投稿と同じタイムラインに混ぜられます。';

  @override
  String get nodeprogTimelinePaletteTimelineTitle => 'タイムライン';

  @override
  String get nodeprogTimelinePaletteTimelineDescription =>
      'アカウントのタイムラインを取り込みます。種類は追加後に選べます。';

  @override
  String get nodeprogTimelinePaletteTimelineDetail =>
      'アカウントの基本タイムラインを取り込みます。種類はその SNS が出せるもの(フォロー中 / ローカル / グローバル / Discover …)から、アカウントと合わせて追加後のタイルで選べます。';

  @override
  String get nodeprogTimelinePaletteListTlTitle => 'リストTL';

  @override
  String get nodeprogTimelinePaletteListTlDescription =>
      'アカウントのリストを取り込みます。リストは追加後に選べます。';

  @override
  String get nodeprogTimelinePaletteListTlDetail =>
      'アカウントと、そのアカウントに含まれるリストのタイムラインを取り込みます(追加後のタイルで選択)。';

  @override
  String get nodeprogTimelinePaletteFeedTitle => 'カスタムフィード(Bluesky)';

  @override
  String get nodeprogTimelinePaletteFeedDescription =>
      'Bluesky のカスタムフィードを探して取り込みます。';

  @override
  String get nodeprogTimelinePaletteFeedDetail =>
      'Bluesky のカスタムフィードを検索して取り込みます(SNS を跨いだリストは「RASQ リスト」)。';

  @override
  String get nodeprogTimelinePaletteRasqListTitle => 'RASQ リスト';

  @override
  String get nodeprogTimelinePaletteRasqListDescription =>
      'いくつもの SNS の人をまとめたリストの投稿を取り込みます。';

  @override
  String get nodeprogTimelinePaletteRasqListDetail =>
      'RASQ リスト(Misskey / Mastodon / Bluesky の人を 1 つにまとめたリスト)の投稿を取り込みます。自分のリスト・フォロー中のリストから選ぶか、公開リストを検索します。選べるのは、リスト内の人の情報を取れる(同じサーバーのアカウントがある / 入っている人をフォローしている)リストだけです。';

  @override
  String get nodeprogTimelinePaletteTrendDescription =>
      'いまのトレンドを取り込みます。種別(トレンドタイル / トレンド TL)は追加後に切り替えます。';

  @override
  String get nodeprogTimelinePaletteTrendDetail =>
      'トレンドタイル = サーバーのトレンドのワードのタイル、トレンド TL = いまのトレンド上位タグの検索結果を 1 本に合流した投稿。';

  @override
  String get nodeprogTimelinePaletteTrendFollowingDescription =>
      'フォロー中の人の、このページのワード / タグの投稿を出します。';

  @override
  String nodeprogTimelinePaletteDmPeerDescription(String peer) {
    return '@$peer との DM を取り込みます。';
  }

  @override
  String get nodeprogTimelinePaletteSectionDescription =>
      'ノードを 3 つまで包む枠です。画面では見出しの下に、入れた順で出します。';

  @override
  String get nodeprogTimelinePaletteAstellDescription =>
      'いま開いている ASTell のルームをタイルで出します。';

  @override
  String get nodeprogTimelinePaletteSwingDescription => 'Swing を出している人を並べます。';

  @override
  String nodeprogTimelinePaletteTrendPluginTitle(String form, String name) {
    return '$form: $name';
  }

  @override
  String nodeprogTimelinePaletteTrendPluginDetail(String form) {
    return '$form(スロット trend.suggest の答えを、この形式のノードで出します)';
  }

  @override
  String nodeprogTimelinePaletteTodayTitle(String account) {
    return 'Today: $account';
  }

  @override
  String get nodeprogTimelinePaletteSnsPluginAuthor => 'SNSプラグイン';

  @override
  String get nodeprogTimelinePaletteListsAuthor => 'リスト系';

  @override
  String get nodeprogTimelinePaletteTodayDescription =>
      'このアカウントの Today(注目の投稿)を取り込みます。';

  @override
  String nodeprogTimelinePaletteTrendTagsTitle(String account) {
    return 'トレンド: $account';
  }

  @override
  String get nodeprogTimelinePaletteTrendTagsAllDescription =>
      'RASQ アカウントの SNS アカウント全部のトレンドのワードを、タイルで出します。';

  @override
  String get nodeprogTimelinePaletteTrendTagsDescription =>
      'このアカウントのサーバーのトレンドのワードを、タイルで出します。';

  @override
  String nodeprogTimelinePaletteSearchResultsTitle(String account) {
    return '検索結果: $account';
  }

  @override
  String nodeprogTimelinePaletteSelfDescription(String name) {
    return '$nameをそのまま取り込みます。';
  }

  @override
  String get nodeprogTimelinePaletteRasqSearchDescription =>
      'フォローしていない人も含めて、RASQ の投稿を検索して取り込みます。表示モード「ユーザー」で人のタイルに。';

  @override
  String get nodeprogTimelinePaletteEmptyTitle => 'コンポーネントが見つかりません';

  @override
  String get nodeprogTimelinePaletteEmptyHint => '検索ワードを変えてみてください';

  @override
  String nodeprogTimelineBundleExcluded(String tl) {
    return 'この SNS には近い TL がありません(「$tl」)。入れません';
  }

  @override
  String get nodeprogTimelineBundleNoAccounts => 'アカウントがありません';

  @override
  String get notificationsPrefReaction => 'リアクションを通知する';

  @override
  String get notificationsPrefRepost => 'リノートを通知する';

  @override
  String get notificationsPrefQuote => '引用を通知する';

  @override
  String get notificationsPrefAstell => 'ASTellを通知する';

  @override
  String get notificationsPrefTimer => 'タイマー付きブックマークを通知する';

  @override
  String get notificationsPrefPollEnded => '投票の完了を通知する';

  @override
  String get notificationsPrefFollow => 'フォローを通知する';

  @override
  String get notificationsPrefSystem => 'システム通知を表示する';

  @override
  String get notificationsPrefOther => 'その他の通知を配信する';

  @override
  String get notificationsTabAll => 'すべて';

  @override
  String get notificationsTabFollowing => 'フォロー中';

  @override
  String get notificationsPrefsTitle => '通知プロファイル設定';

  @override
  String get notificationsEmptyFollowing => 'フォロー中の通知はありません';

  @override
  String get notificationsClose => '閉じる';

  @override
  String get notificationsPrefEnabled => '通知オン';

  @override
  String get notificationsPushTitle => 'プッシュ通知の受け取り';

  @override
  String get notificationsPushDetail => '通知専用のアクセストークン';

  @override
  String get notificationsQuickReadAll => '全ての通知を既読';

  @override
  String get notificationsQuickReadFollowing => 'フォロー中の通知を既読';

  @override
  String get notificationsQuickOff => '通知オフ';

  @override
  String get notificationsEmpty => '通知はありません';

  @override
  String get notificationsRetry => '再読み込み';

  @override
  String get notificationsRemindersHeader => '開始通知を登録した ASTell';

  @override
  String notificationsReminderSchedule(String when) {
    return '開催予定 $when';
  }

  @override
  String get notificationsReminderCancel => '解除';

  @override
  String get notificationsSystemFallbackTitle => 'システム通知';

  @override
  String notificationsActorsOne(String name) {
    return '$nameさん';
  }

  @override
  String notificationsActorsTwo(String first, String second) {
    return '$firstさん、$secondさん';
  }

  @override
  String notificationsActorsMore(String first, String second, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$firstさん、$secondさんと他$count人',
    );
    return '$_temp0';
  }

  @override
  String notificationsActionReacted(String names) {
    return '$namesがあなたの投稿にリアクションしました';
  }

  @override
  String notificationsActionReposted(String names) {
    return '$namesがあなたの投稿をリノートしました';
  }

  @override
  String notificationsActionPollEnded(String names) {
    return '$namesの投票が終了しました';
  }

  @override
  String notificationsActionOther(String names) {
    return '$namesが通知';
  }

  @override
  String get notificationsMenuTooltip => 'メニュー';

  @override
  String notificationsMuteUser(String name) {
    return '$name の通知をミュート';
  }

  @override
  String notificationsMuteUserOff(String name) {
    return '$name の通知のミュートをやめる';
  }

  @override
  String notificationsMuteUserDone(String name) {
    return '$name の通知をミュートしました';
  }

  @override
  String get notificationsMuteUndo => '元に戻す';

  @override
  String get notificationsMuteManage => '通知のミュートを管理';

  @override
  String notificationsFollowFollowed(String name) {
    return '$nameにフォローされました';
  }

  @override
  String notificationsFollowRequested(String name) {
    return '$nameからフォロー申請が届きました';
  }

  @override
  String notificationsFollowAccepted(String name) {
    return '$nameがフォローを承認しました';
  }

  @override
  String notificationsFollowListAdded(String name) {
    return '$nameがリストに追加しました';
  }

  @override
  String get notificationsFollowButton => 'フォロー';

  @override
  String get notificationsFollowingButton => 'フォロー中';

  @override
  String get notificationsPostReply => '返信';

  @override
  String get notificationsPostQuote => '引用';

  @override
  String get notificationsPostMention => 'メンション';

  @override
  String get notificationsTimerAstell => 'ブックマークした ASTell が始まります！';

  @override
  String get notificationsTimerBookmark => 'タイマー付きブックマーク';

  @override
  String get notificationsRasqLoadError => '読み込めませんでした';

  @override
  String get notificationsRasqEmpty => 'RASQ の通知はありません';

  @override
  String get notificationsRasqEmptyHint =>
      'メンション / 返信 / 引用 / Swing の招待が届くと、ここに出ます';

  @override
  String get notificationsTabMentions => 'メンション';

  @override
  String get notificationsTabCustomFallback => '通知のタブ';

  @override
  String get notificationsAddTab => '通知のタブを足す';

  @override
  String get notificationsNewPill => '新しい通知';

  @override
  String get notificationsNewPillSemantics => '新しい通知へ移る';

  @override
  String get notificationsCustomizeTab => 'このタブをカスタマイズ';

  @override
  String get notificationsTemplateAccount => 'アカウントごとのタブ';

  @override
  String get notificationsTemplateKind => '種類ごとのタブ';

  @override
  String get notificationsTemplateEmpty => '空のタブ';

  @override
  String get notificationsTabNoNodes => 'このタブにはノードがありません';

  @override
  String get notificationsTabNoNodesHint => '「このタブをカスタマイズ」から、通知のノードを置いてください';

  @override
  String notificationsToAccount(String account) {
    return '$account への通知';
  }

  @override
  String get notificationsGroupMentions => 'メンション・返信・引用';

  @override
  String get notificationsGroupReactions => 'リアクション';

  @override
  String get notificationsGroupReposts => 'リノート・リポスト';

  @override
  String get notificationsGroupFollows => 'フォロー';

  @override
  String get notificationsGroupEvents => '投票・タイマー・ASTell';

  @override
  String get notificationsGroupSystem => 'システム・その他';

  @override
  String get notificationsNodeTitle => '通知';

  @override
  String get notificationsNodeAllKinds => 'すべての種類';

  @override
  String notificationsNodeDescription(String kinds) {
    return '$kinds の通知';
  }

  @override
  String notificationsNodeDescriptionFollowing(String kinds) {
    return '$kinds の通知(フォロー中の人だけ)';
  }

  @override
  String get notificationsNodeFollowingOnly => 'フォロー中の人からの通知だけ';

  @override
  String get notificationsNodeRasqTitle => 'RASQ の通知';

  @override
  String get notificationsNodeRasqDescription =>
      'RASQ のメンション / 返信 / 引用 / Swing の招待(RASQ アカウントにログインしているとき)';

  @override
  String get notificationsNodeRemindersDescription => '登録した ASTell の開始通知の予定';

  @override
  String notificationsPaletteNodeTitle(String account) {
    return '通知($account)';
  }

  @override
  String get notificationsPaletteNodeDescription =>
      '受け取った通知を新しい順に。種類やフォロー中の人だけに絞れます';

  @override
  String get notificationsPaletteQueryFilterDescription =>
      '語を含む通知だけ(または含む通知を除く)。人の名前・投稿の本文・リアクションを見ます';

  @override
  String get notificationsPaletteChronoDescription => '新しい通知を上に';

  @override
  String get notificationsParamsNode => '受け取った通知を出します';

  @override
  String get notificationsParamsNodeDetail =>
      '通知の画面の表示だけが変わります。端末に届く push 通知は、ここでは変わりません(通知トークンの設定で決めます)';

  @override
  String get notificationsParamsKinds => '種類';

  @override
  String get notificationsParamsKindsHint => 'どれもオフなら、すべての種類を出します';

  @override
  String get notificationsParamsWho => 'だれからの通知';

  @override
  String get notificationsConfigBanner => '通知のタブの中身を、ノードで組みます(上から順に)';

  @override
  String get notificationsConfigBannerDetail =>
      'ここで変わるのは通知の画面の表示だけです。端末に届く push 通知の受け取り・出す / 出さないは、ノードでは変えられません(重くならないように、ノードの外で決めています)';

  @override
  String get notificationsConfigSourcesHeader => '通知のノード';

  @override
  String get notificationsAnnouncementPageTitle => 'お知らせ';

  @override
  String get notificationsAnnouncementFromRasq => 'RASQ からのお知らせ';

  @override
  String get notificationsAnnouncementFromSample => '見本(開発者モードだけ)';

  @override
  String notificationsAnnouncementFromSns(String host) {
    return '$host からのお知らせ';
  }

  @override
  String get notificationsAnnouncementUntitled => 'お知らせ';

  @override
  String get notificationsAnnouncementMarkRead => '既読にする';

  @override
  String get notificationsAnnouncementAlreadyRead => '既読';

  @override
  String get notificationsAnnouncementReadFailed => '既読にできませんでした';

  @override
  String get notificationsAnnouncementBroken => 'このお知らせは表示できません';

  @override
  String get notificationsAnnouncementSampleTitle =>
      '関連タイムラインのアルゴリズム改善を目的としたモデル訓練の開始';

  @override
  String get notificationsAnnouncementSampleSummary =>
      '仕組みと成果の利用範囲、項目ごとに断る方法のお知らせです。';

  @override
  String get notificationsAnnouncementSampleHowHead => '関連タイムラインの仕組み';

  @override
  String get notificationsAnnouncementSampleHow =>
      '返信のつながりと、近い時刻に書かれた同じ話題の投稿(空リプ)を、1 つの会話としてまとめて表示します。どの投稿が同じ会話かは、端末の中のアルゴリズムが決めます。訓練では、この判定の精度を上げます。';

  @override
  String get notificationsAnnouncementSampleDataHead => '使うもの';

  @override
  String get notificationsAnnouncementSampleData =>
      'タイムラインのアルゴリズム改良のためにデータ提供に同意した人が書いた公開の投稿と、その投稿どうしが同じ会話かどうかのラベルです。DM・限定公開の投稿・ASTell の会話は使いません。本文の @メンションと URL は伏せて送ります。';

  @override
  String get notificationsAnnouncementSampleScopeHead => '成果の利用範囲';

  @override
  String get notificationsAnnouncementSampleScope =>
      '関連タイムラインの関連の判定・分類・並べ方の改善だけに使います。感情や人物の評価には使いません。できたモデルは端末へ配りますが、元の投稿は配りません。';

  @override
  String get notificationsAnnouncementSampleRefuseHead => '断るには';

  @override
  String get notificationsAnnouncementSampleRefuse =>
      'SNS のプロフィールに書かなくても、下のスイッチで項目ごとに断れます。';

  @override
  String get notificationsTabAdmin => '運営';

  @override
  String get notificationsAdminEmpty => 'サーバーの運営からのお知らせはありません';

  @override
  String get notifyPushChannelName => 'RASQ の通知';

  @override
  String get notifyPushChannelDescription => 'メンション / 返信 / Swing などの知らせ';

  @override
  String get notifyOpenAction => '開く';

  @override
  String get notifyGlimpseChannelName => '画面の読み取り';

  @override
  String get notifyGlimpseChannelDescription => 'タップすると、いま見ている画面を少しだけ読み取ります';

  @override
  String get notifyAstellChannelName => 'ASTell の開始';

  @override
  String get notifyAstellChannelDescription => 'ブックマークした ASTell の開始通知';

  @override
  String get onboardingBack => '戻る';

  @override
  String get onboardingHandleTooShort => '3 文字以上にしてください';

  @override
  String get onboardingHandleTooLong => '32 文字までです';

  @override
  String get onboardingHandleInvalid => '半角の英小文字・数字・_ だけ使えます';

  @override
  String get onboardingAccountTitleNew => '新しい RASQ アカウントを作る';

  @override
  String get onboardingAccountTitle => 'RASQ アカウントを作る';

  @override
  String get onboardingAccountDescription =>
      'RASQ アカウントは複数の SNS を束ねる本体です。プラグインや設定を他の端末でも引き継げます。';

  @override
  String get onboardingHandleLabel => 'ユーザー名(@ のあとの名前)';

  @override
  String get onboardingHandleHelper => '半角の英小文字・数字・_ で 3〜32 文字';

  @override
  String onboardingPasswordLabel(int min) {
    return 'パスワード($min 文字以上)';
  }

  @override
  String get onboardingPasswordHide => '隠す';

  @override
  String get onboardingPasswordShow => '表示';

  @override
  String get onboardingPasswordConfirmLabel => 'パスワード(確認)';

  @override
  String get onboardingPasswordMismatch => '一致しません';

  @override
  String get onboardingPasswordCaption =>
      'ほかの端末や Web 版から、このアカウントにログインするときに使います。';

  @override
  String get onboardingAgeHeading => '年齢';

  @override
  String get onboardingAgeCaption =>
      'RASQ は 13 歳以上で使えます。18 歳未満の人は、次のページで保護者の同意を確かめます。';

  @override
  String get onboardingNoCentral => 'RASQ Central の接続先が未設定です';

  @override
  String get onboardingSetCentral => '接続先を設定';

  @override
  String get onboardingNext => '次へ';

  @override
  String onboardingCreateFailed(String error) {
    return 'RASQ アカウントを作成できませんでした: $error';
  }

  @override
  String get onboardingTermsTitle => '利用規約とプライバシーポリシー';

  @override
  String get onboardingTermsNoDraft => '先に ① のページでユーザー名などを入れてください';

  @override
  String get onboardingTermsRead => '利用規約を読む';

  @override
  String get onboardingPrivacyRead => 'プライバシーポリシーを読む';

  @override
  String get onboardingAgree => '利用規約とプライバシーポリシーに同意する';

  @override
  String get onboardingChildSafeHeading => 'チャイルドセーフ(18 歳未満)';

  @override
  String onboardingChildSafeNote(String age) {
    return '$ageは保護者の同意が必要です。連携すると保護者が利用範囲を設定できます(設定 → チャイルドセーフ → チャイルドモード)。';
  }

  @override
  String get onboardingGuardianConsent => '保護者の同意を得ています';

  @override
  String get onboardingChildLogin => '保護者からのコードでログインする';

  @override
  String get onboardingChildLoginCaption =>
      '保護者があなたのアカウントを作ってくれた場合は、ここで登録せず、受け取ったコードでログインしてください。';

  @override
  String get onboardingBundleHeading => 'アカウントバンドル';

  @override
  String get onboardingBundleReplace => 'この端末の SNS アカウントで置き換える';

  @override
  String onboardingBundleReplaceSubtitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ログイン中の $count 件を、この RASQ アカウントにまとめます',
    );
    return '$_temp0';
  }

  @override
  String get onboardingBundleKeep => '置き換えない';

  @override
  String get onboardingBundleKeepSubtitle => 'SNS アカウントはこの端末だけに残します';

  @override
  String get onboardingTermsContributionNote =>
      '「タイムラインのアルゴリズム改良」は、この登録には含まれません(別の任意の同意で、既定は「提供しない」です)。RASQ アカウントはいつでも削除できます。';

  @override
  String get onboardingRegister => '同意して登録する';

  @override
  String get onboardingSnsTitle => 'SNS アカウントでログイン';

  @override
  String get onboardingSnsDescription =>
      'RASQ アカウントを作成しました。お使いの SNS にログインしてください。未登録なら「SNS サービスを探す」から探せます。';

  @override
  String onboardingSnsLoginWith(String service) {
    return '$serviceでログイン';
  }

  @override
  String get onboardingSnsPluginLoadNote =>
      '初回ログイン前にプラグインを読み込みます。通信環境の良い場所で行ってください。';

  @override
  String onboardingSignupGuideClosed(String name) {
    return '$name はいま新しい登録を受け付けていないか、招待制です。招待のリンクを持っていなければ、別のサーバーを選んでください。';
  }

  @override
  String onboardingSignupGuideMastodonOpened(String name) {
    return '$name の登録ページを開きました。サーバーのルールが出たら読んで、「同意する」を押してください。';
  }

  @override
  String get onboardingSignupGuideMastodonForm =>
      '表示名・ユーザー名・メール・パスワードを入力します。ユーザー名は後から変更できません。';

  @override
  String get onboardingSignupGuideMastodonMail =>
      '登録を押すと、確認のメールが届きます。メールのリンクを開いて、メールアドレスを確かめてください。';

  @override
  String onboardingSignupGuideOpened(String name) {
    return '$name のページを開きました。ページの「新規登録」を押してください。';
  }

  @override
  String get onboardingSignupGuideForm => 'ユーザー名とパスワードを決めます。ユーザー名は後から変更できません。';

  @override
  String get onboardingSignupGuideChecks =>
      'サーバーによっては、メールアドレス・招待コード・ロボットでないことの確認を聞かれます。画面の案内のとおりに入れてください。';

  @override
  String get onboardingSignupGuideRules =>
      'サーバーのルール(利用規約)を読んで同意します。メールの確認を求められたら、届いたメールのリンクを開いてください。';

  @override
  String get onboardingSignupGuideDone => '登録後、下の「登録できた」を押すとログインします。';

  @override
  String get onboardingSignupGuideThenPost => 'ログインできたら、さっきの投稿を開きます。';

  @override
  String onboardingSignupGuideThenList(String name) {
    return 'ログインできたら、RASQ リスト「$name」を開きます。';
  }

  @override
  String get onboardingSignupGuideRasqLater =>
      'RASQ アカウントは、あとからサイドバーの … で作れます。';

  @override
  String get onboardingSignupTitleFallback => 'サーバーに登録';

  @override
  String get onboardingSignupNoTarget => '登録するサーバーが選ばれていません';

  @override
  String get onboardingSignupDone => '登録できた(ログインへ)';

  @override
  String onboardingSignupTitle(String name) {
    return '$name に登録';
  }

  @override
  String get onboardingSignupGuideHeading => 'RAi の案内';

  @override
  String get onboardingSignupGuidePrev => '前へ';

  @override
  String get onboardingSignupNoWebView =>
      'アプリ内で登録ページを開けません。ブラウザで登録してから戻ってください。';

  @override
  String get onboardingSignupOpenBrowser => 'ブラウザで登録ページを開く';

  @override
  String onboardingSignupPostNotFound(String account) {
    return '$account では、さっきの投稿を見つけられませんでした';
  }

  @override
  String get onboardingEntryCreateNew => '新しく RASQ アカウントを作成';

  @override
  String get onboardingEntryCreate => 'RASQ アカウントを作成';

  @override
  String get onboardingEntryLogin => 'RASQ アカウントにログイン';

  @override
  String get onboardingEntryDiscover => 'SNS サービスを探す(画像・人・RAi から)';

  @override
  String onboardingEntryResume(String name) {
    return '$nameで続ける';
  }

  @override
  String onboardingEntryResumeWithHandle(String name, String handle) {
    return '$name(@$handle)で続ける';
  }

  @override
  String get onboardingEntryResumeFallbackName => 'RASQ アカウント';

  @override
  String get onboardingEntrySnsOnly => 'SNS アカウントだけで使う';

  @override
  String get onboardingEntrySkip => 'スキップしてこの端末だけで使う';

  @override
  String get onboardingEntryHaveAccount => 'RASQ アカウントを持っている';

  @override
  String get onboardingEntryLoginQuestion => 'RASQ アカウントにログインしますか?';

  @override
  String get onboardingEntryCreateQuestion => 'RASQ アカウントを作成しますか?';

  @override
  String get onboardingEntryLoginBody =>
      'RASQ アカウントに入ると、束ねた SNS アカウント・導入したプラグイン・設定が、この端末に戻ります。';

  @override
  String get onboardingEntryCreateBody =>
      'RASQ アカウントは複数の SNS を束ねる本体です。プラグイン・設定・アカウント構成を RASQ Central に保存し、他端末でも同じ状態で使えます。';

  @override
  String get onboardingEntryWebNote =>
      'Web 版では SNS のログイン情報を RASQ サーバーに暗号化保存します(サーバー側で復号可)。SNS のみでも使えますが、タブを閉じるとログインが消えます。';

  @override
  String get onboardingEntrySnsOnlyNote =>
      'SNS アカウントだけで使うこともできます。その場合、導入したプラグインや設定はこの端末の中にだけ保存されます。';

  @override
  String get onboardingEntrySkipNote =>
      'スキップしても RASQ は使えます。その場合、導入したプラグインや設定はこの端末の中にだけ保存されます(あとからサイドバーの … で作成できます)。';

  @override
  String get onboardingShowcaseTitle => 'サーバーとリストを見てみる';

  @override
  String get onboardingShowcaseServersHint => 'タップすると、そのサーバーに登録できます';

  @override
  String get onboardingShowcaseOpenServer => 'サーバーを開く';

  @override
  String get onboardingShowcaseSignupServer => 'このサーバーに登録';

  @override
  String get onboardingShowcaseListsHint =>
      'SNS をまたいだ人のリストです。タップすると、リストの人がいるサーバーに登録できます';

  @override
  String get onboardingShowcaseListCannotSignup => 'このリストのサーバーには、アプリから登録できません';

  @override
  String get onboardingShowcasePickServer => 'どのサーバーに登録しますか?';

  @override
  String onboardingShowcasePickServerSubtitle(String host, String kind) {
    return '$host ・ $kind';
  }

  @override
  String onboardingShowcasePostImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '画像 $count 枚',
    );
    return '$_temp0';
  }

  @override
  String get onboardingGenreGame => 'ゲーム';

  @override
  String get onboardingGenreAnime => 'アニメ・マンガ';

  @override
  String get onboardingGenreMusic => '音楽';

  @override
  String get onboardingGenreArt => 'イラスト・創作';

  @override
  String get onboardingGenrePhoto => '写真';

  @override
  String get onboardingGenreFood => '食べ物';

  @override
  String get onboardingGenreTech => 'IT・プログラミング';

  @override
  String get onboardingGenreAnimal => '動物・ペット';

  @override
  String get onboardingGenreSports => 'スポーツ';

  @override
  String get onboardingGenreTravel => '旅行・おでかけ';

  @override
  String get onboardingGenreBooks => '本・読書';

  @override
  String get onboardingGenreMovie => '映画・ドラマ';

  @override
  String get onboardingGenreNature => '季節・自然';

  @override
  String onboardingPasswordTooShort(int min) {
    return '$min 文字以上にしてください';
  }

  @override
  String get onboardingPasswordTooLong => '256 文字までです';

  @override
  String get onboardingTermsOutdated =>
      '利用規約が新しくなっています。アプリを更新してから、もう一度登録してください';

  @override
  String get onboardingNoServer => 'RASQ サーバーの接続先が設定されていません';

  @override
  String get onboardingHandleTaken => 'このユーザー名はもう使われています';

  @override
  String onboardingHandleUnusable(String error) {
    return 'このユーザー名は使えません($error)';
  }

  @override
  String onboardingHandleKept(String reason, String handle) {
    return '$reason。ユーザー名は @$handle のままです(プロフィールの編集で変えられます)';
  }

  @override
  String onboardingPasswordSetFailed(String error) {
    return 'アカウントは作成しましたが、パスワードを設定できませんでした($error)。設定 →「アカウントの保護」から設定してください';
  }

  @override
  String get onboardingRestored => 'この端末の RASQ アカウントへ戻りました';

  @override
  String get onboardingNudgeTitle => 'RASQ アカウントを作りますか?';

  @override
  String get onboardingNudgeMessage =>
      'RASQ アカウントがあると、プラグイン・設定・SNS のまとまりを他端末でも使え、Swing や RASQ リストも利用できます(サイドバーの … からも作成可)。';

  @override
  String get onboardingNudgeCreate => '作る';

  @override
  String get onboardingNudgeLogin => 'ログイン(持っている人)';

  @override
  String get onboardingNudgeLater => 'あとで';

  @override
  String onboardingNudgeCreated(String handle) {
    return 'RASQ アカウント @$handle を作成しました';
  }

  @override
  String get onboardingFeedTitle => '公開 RASQ リストから';

  @override
  String get onboardingFeedCaption => 'SNS をまたいだ人のリストで、よく読まれている投稿です';

  @override
  String get onboardingFeedEmpty => 'いまは表示できる投稿がありません';

  @override
  String onboardingFeedListName(String name) {
    return 'リスト「$name」';
  }

  @override
  String get onboardingInviteHeading => '招待コード(任意)';

  @override
  String get onboardingInviteCaption =>
      '招待コードがあれば入力してください(なくても作成可)。審査中は公開機能のみ制限されます。';

  @override
  String get onboardingInviteLabel => '招待コード';

  @override
  String get onboardingDiscoverDropHint => '画像・文字・URL をここに落として探す';

  @override
  String get onboardingQrDropHint => 'QR の画像(または URL)をここに落とす';

  @override
  String get onboardingExportDropHint => '書き出しのファイルをここに落とす';

  @override
  String get onboardingDiscoverTitle => 'SNS サービスを探す';

  @override
  String get onboardingDiscoverIntro =>
      '好きなものから、合いそうな SNS のサーバーと RASQ リスト(SNS をまたいだ人のリスト)を探します。';

  @override
  String get onboardingDiscoverContentTitle => '好きな画像やコンテンツから探す';

  @override
  String get onboardingDiscoverContentSubtitle => '画像を選んで、探したい部分を囲んで';

  @override
  String get onboardingDiscoverPeopleTitle => '有力なユーザー / インフルエンサーから探す';

  @override
  String get onboardingDiscoverPeopleSubtitle => '好きな人の名前や分野から';

  @override
  String get onboardingDiscoverExportTitle => '外部 SNS のエクスポートデータから探す';

  @override
  String get onboardingDiscoverExportSubtitle =>
      'フォロー / フォロワーの書き出しから、RASQ にいる人を探します';

  @override
  String get onboardingDiscoverAskTitle => 'RAi に聞く';

  @override
  String get onboardingDiscoverAskSubtitle => 'どんな SNS が合うか、話しながら探します';

  @override
  String get onboardingDiscoverRaiBlocked => '保護者が RAi を止めています';

  @override
  String onboardingDiscoverCannotLogin(String host) {
    return '$host には、アプリからログインできません';
  }

  @override
  String onboardingDiscoverCannotSignup(String host) {
    return '$host には、アプリから登録できません';
  }

  @override
  String get onboardingDiscoverAddAccountBlocked => '保護者が SNS アカウントの追加を止めています';

  @override
  String get onboardingDiscoverDummyResult => '見本の結果です(サーバーの外部サービスが未設定)';

  @override
  String get onboardingDiscoverPeopleWebHeading => 'SNS の人(Web 検索)';

  @override
  String get onboardingDiscoverListsHeading => 'RASQ リスト';

  @override
  String get onboardingDiscoverServersHeading => 'サーバー';

  @override
  String onboardingDiscoverListMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人',
    );
    return '$_temp0';
  }

  @override
  String onboardingDiscoverListOwner(String handle) {
    return '@$handle のリスト';
  }

  @override
  String onboardingDiscoverListHosts(String hosts) {
    return 'サーバー: $hosts';
  }

  @override
  String get onboardingDiscoverListSeparator => '、';

  @override
  String get onboardingDiscoverListOpenImport => 'リストを開いて取り込む';

  @override
  String get onboardingDiscoverListSignup => 'リストの人のサーバーに登録';

  @override
  String get onboardingDiscoverLoginButton => 'ログイン';

  @override
  String get onboardingDiscoverSignupButton => '登録する';

  @override
  String get onboardingDiscoverSearchFailed => 'うまく探せませんでした。時間をおいて、もう一度試してください';

  @override
  String get onboardingDiscoverGlimpseStoppedSystem =>
      '画面の読み取りが中断されました。「いつものブラウザで見て探す」からやり直してください';

  @override
  String get onboardingDiscoverGlimpseStoppedShort =>
      '配信がすぐに止まったので、読み取れませんでした。ブラウザで探したい画面を開いてから止めてください';

  @override
  String get onboardingDiscoverGlimpseStoppedTimeout =>
      '10 分たったので、画面の読み取りの準備を止めました';

  @override
  String get onboardingDiscoverGlimpseStoppedKilled =>
      '画面の読み取りが端末に止められました。もう一度始めてください';

  @override
  String get onboardingDiscoverGlimpseStoppedEmpty =>
      '画面を読み取れませんでした(写しが取れませんでした)';

  @override
  String get onboardingDiscoverGlimpseFailed => '画面を読み取れませんでした';

  @override
  String get onboardingDiscoverShareChooserTitle => '画面の共有を始めました';

  @override
  String get onboardingDiscoverShareChooserMessage => '何に使いますか？';

  @override
  String get onboardingDiscoverShareChooserAstell => 'ASTell を作って画面を配信';

  @override
  String get onboardingDiscoverShareChooserRecord => '録画して「写真」に保存し、投稿に添付';

  @override
  String get onboardingDiscoverRecordingFailed =>
      '録画できませんでした。「写真」のアクセス許可と空き容量を確認してください。';

  @override
  String get onboardingDiscoverAttachmentFailed =>
      '録画は「写真」に保存されています。動画を投稿に添付できませんでした。';

  @override
  String get onboardingDiscoverShareFailed => '画面を共有できませんでした。';

  @override
  String get onboardingDiscoverShareChooserFind => 'サーバーを探す(画面を読み取る)';

  @override
  String get onboardingDiscoverShareChooserStop => 'やめる';

  @override
  String get onboardingDiscoverGlimpseBroadcastDenied =>
      '画面配信を開始できませんでした。もう一度押し「ブロードキャストを開始」を選んでください(停止直前の 3 秒のみ読み取ります)';

  @override
  String get onboardingDiscoverGlimpseDenied =>
      '画面の読み取りが許可されませんでした。もう一度押し「開始」を選んでください(押下後の 3 秒のみ読み取ります)';

  @override
  String get onboardingDiscoverGlimpseNotificationsDenied =>
      '通知を出せませんでした。端末の設定で RASQ の通知を許可してください';

  @override
  String get onboardingDiscoverGlimpseUnavailable =>
      'この端末では画面を読み取れません。画像を選ぶか、アプリの中のブラウザで探してください';

  @override
  String get onboardingDiscoverNotificationFailed =>
      '通知を出せませんでした。端末の設定で RASQ の通知を許可してください';

  @override
  String get onboardingDiscoverGlimpseResultMissing =>
      '読み取った画面が見つかりませんでした(時間がたって消えたか、もう送りました)';

  @override
  String onboardingDiscoverPicksFull(int max) {
    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: '画像は $max 枚までです。外してから追加してください',
    );
    return '$_temp0';
  }

  @override
  String get onboardingDiscoverPickFailed => '画像を読み込めませんでした';

  @override
  String onboardingDiscoverPicksOver(int over, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      over,
      locale: localeName,
      other: '画像は $max 枚までです。$over 枚は追加しませんでした',
    );
    return '$_temp0';
  }

  @override
  String onboardingDiscoverPicksUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '読み込めない画像が $count 枚ありました',
    );
    return '$_temp0';
  }

  @override
  String get onboardingDiscoverNoticeSeparator => '。';

  @override
  String onboardingDiscoverPicksSkipped(int count, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '送れる大きさ(1 枚 10 MiB・合計 24 MiB・$max 枚まで)に収まらない画像を $count 枚外しました',
    );
    return '$_temp0';
  }

  @override
  String get onboardingDiscoverImageFormat => 'JPEG / PNG / WebP の画像を選んでください';

  @override
  String get onboardingDiscoverImageFormatSize =>
      'JPEG / PNG / WebP の 10 MiB までの画像を選んでください';

  @override
  String get onboardingDiscoverNoCentral => 'RASQ Central の接続先が未設定です';

  @override
  String get onboardingDiscoverContentIntro =>
      '画像を選んで探したい部分を囲むと、RAi が検索語を作ります。画像はサーバーに保存しません(探し終えたら破棄します)。';

  @override
  String onboardingDiscoverPicksCount(int count, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count / $max 枚。タップで囲み直し、長押しで並べ替えます',
    );
    return '$_temp0';
  }

  @override
  String get onboardingDiscoverPickImages => '画像を選ぶ';

  @override
  String get onboardingDiscoverAddImages => '画像を追加';

  @override
  String get onboardingDiscoverTakePhoto => '写真を撮る';

  @override
  String get onboardingDiscoverSearchOne => 'この画像で探す';

  @override
  String onboardingDiscoverSearchMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'この $count 枚で探す',
    );
    return '$_temp0';
  }

  @override
  String get onboardingDiscoverOtherWays => 'ほかの方法';

  @override
  String get onboardingDiscoverGlimpseButton => 'いつものブラウザで見て探す';

  @override
  String get onboardingDiscoverBrowseButton => 'アプリの中のブラウザで探す';

  @override
  String get onboardingDiscoverGlimpseCancel => 'やめる';

  @override
  String onboardingDiscoverGlimpseCapturing(int elapsed, int total) {
    return '画面を読み取っています($elapsed / $total 秒)';
  }

  @override
  String onboardingDiscoverGlimpseDone(int seconds, int frames) {
    String _temp0 = intl.Intl.pluralLogic(
      frames,
      locale: localeName,
      other: '画面を $seconds 秒読み取りました($frames コマ)',
    );
    return '$_temp0';
  }

  @override
  String onboardingDiscoverGlimpseDoneDummy(int seconds, int frames) {
    String _temp0 = intl.Intl.pluralLogic(
      frames,
      locale: localeName,
      other: '画面を $seconds 秒読み取りました($frames コマ)。いまは試作のため、ダミーの写しです',
    );
    return '$_temp0';
  }

  @override
  String onboardingDiscoverPictureIndex(int index) {
    return '$index 枚目';
  }

  @override
  String onboardingDiscoverFrameIndex(int index) {
    return '$index コマ目';
  }

  @override
  String get onboardingDiscoverQueryHeading => '探す言葉';

  @override
  String get onboardingDiscoverNoResults => '合うリストやサーバーは見つかりませんでした';

  @override
  String get onboardingDiscoverPickWhole => '全体';

  @override
  String get onboardingDiscoverPickRect => '四角';

  @override
  String get onboardingDiscoverPickLasso => 'なぞり';

  @override
  String get onboardingDiscoverPickRemove => '外す';

  @override
  String get onboardingDiscoverGlimpseDummyNote =>
      'いまは試作のため、画面は読まずにダミーの写しを送ります';

  @override
  String get onboardingDiscoverCaptureFailed => 'この画面を読み取れませんでした';

  @override
  String get onboardingDiscoverBrowseAddressHint => '調べたい言葉 / URL';

  @override
  String get onboardingDiscoverBrowseCapture => 'スクリーンショットで検索';

  @override
  String get onboardingDiscoverManualIntro =>
      'この端末では、アプリの中でブラウザを開けません。いつものブラウザで見て、ページの URL と気になった文を貼り付けてください。';

  @override
  String get onboardingDiscoverManualOpenBrowser => 'ブラウザを開く';

  @override
  String get onboardingDiscoverManualUrl => 'ページの URL';

  @override
  String get onboardingDiscoverManualText => '気になった文(任意)';

  @override
  String get onboardingDiscoverManualSubmit => 'この内容で探す';

  @override
  String get onboardingDiscoverPeopleIntro =>
      '好きな人の名前や、気になる分野を入れてください。まず公開の RASQ リストの中から探します。';

  @override
  String get onboardingDiscoverPeopleQueryLabel => '人の名前 / 分野';

  @override
  String get onboardingDiscoverPeopleQueryHint => '例: 鉄道写真、イラストレーター';

  @override
  String get onboardingDiscoverPeopleSearch => '探す';

  @override
  String get onboardingDiscoverPeopleNotFound => 'RASQ リストでは見つかりませんでした';

  @override
  String get onboardingDiscoverPeopleNotFoundHint =>
      '好きな画像やページから探すか、RAi に聞いてみてください。';

  @override
  String get onboardingDiscoverPeopleTryContent => '画像やコンテンツから探す';

  @override
  String get onboardingDiscoverPeopleBrave =>
      'RASQ リストに無かったので、Web 検索から見つけた候補です';

  @override
  String get onboardingDiscoverPersonOpenProfile => 'プロフィールをブラウザで開く';

  @override
  String get onboardingDiscoverPersonLists => 'この人が入っている RASQ リスト';

  @override
  String get onboardingDiscoverAskFailed => 'うまく答えられませんでした。時間をおいて、もう一度聞いてください';

  @override
  String get onboardingDiscoverAskEmptyTitle => '合う SNS、一緒に探します！';

  @override
  String get onboardingDiscoverAskEmptyBody =>
      '好きなこと・見たいもの・どんな人とつながりたいかを教えてください。合いそうな SNS のサーバーと RASQ リストを探します。';

  @override
  String get onboardingDiscoverAskEmptyCloud =>
      '会話は RASQ のサーバーの RAi(クラウド)に送ります。';

  @override
  String get onboardingDiscoverAskModelLabel => 'クラウド版 RAi';

  @override
  String get onboardingDiscoverAskHint => 'どんなことが好きですか?';

  @override
  String get onboardingDiscoverEditorTitle => '囲って検索';

  @override
  String onboardingDiscoverEditorTitleStep(String step) {
    return '囲って検索($step)';
  }

  @override
  String get onboardingDiscoverEditorHint =>
      '探したい部分を囲んでください。囲まずに決定すると、画像全体で探します。2 本の指で拡大・移動できます。';

  @override
  String get onboardingDiscoverEditorHintSelected =>
      '囲んだ部分だけを切り抜いて探します。描き直すと囲みを置き換えます。';

  @override
  String get onboardingDiscoverEditorToolRect => '四角';

  @override
  String get onboardingDiscoverEditorToolLasso => 'なぞる';

  @override
  String get onboardingDiscoverEditorResetView => '元の大きさに戻す';

  @override
  String get onboardingDiscoverEditorClear => '囲みを消す';

  @override
  String get onboardingDiscoverEditorDoneWhole => '決定(画像全体)';

  @override
  String get onboardingDiscoverEditorDone => '決定';

  @override
  String get onboardingDiscoverGlimpseArmedBroadcast =>
      '画面配信を開始しました。ブラウザで対象を開いたあと、画面上部の赤い表示などから配信を止めてください。直前 3 秒を読み取り、RASQ に戻ると結果が出ます。';

  @override
  String get onboardingDiscoverGlimpseArmedNotification =>
      '通知を出しました。ブラウザで対象を開いて通知をタップすると、その画面を 3 秒だけ読み取ります。';

  @override
  String get onboardingDiscoverGlimpseNotificationTitle => 'RASQ で探す';

  @override
  String get onboardingDiscoverGlimpseNotificationBody =>
      'タップすると、いま見ている画面を 3 秒だけ読み取ります';

  @override
  String get onboardingDiscoverApiImageFormat => 'jpeg / png / webp の画像だけ送れます';

  @override
  String get onboardingDiscoverApiImageSize => '画像は 10 MiB までです';

  @override
  String get onboardingDiscoverApiImageAndFrames => '画像とコマは一緒に送れません';

  @override
  String onboardingDiscoverApiFramesCount(int max) {
    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: 'コマは $max 枚までです',
    );
    return '$_temp0';
  }

  @override
  String get onboardingDiscoverApiFrameFormat => 'jpeg / png / webp のコマだけ送れます';

  @override
  String get onboardingDiscoverApiFrameSize => 'コマは 1 枚 10 MiB までです';

  @override
  String get onboardingDiscoverApiFramesTotal => 'コマは合計 24 MiB までです';

  @override
  String get onboardingDiscoverApiEmpty => '画像・本文・URL のどれかが要ります';

  @override
  String get onboardingDiscoverInputOptions => '検索するものを追加';

  @override
  String get onboardingDiscoverChooseFile => 'ファイルを選ぶ';

  @override
  String get onboardingDiscoverSearchWeb => 'Webで検索';

  @override
  String get onboardingDiscoverFileUnsupported => 'このファイル形式は検索に使えません';

  @override
  String get onboardingDiscoverImageRegionTitle => '画像を囲って検索';

  @override
  String get onboardingDiscoverImageRegionWhole => '決定(画像全体)';

  @override
  String onboardingDiscoverImageRegionCount(int count) {
    return '$count か所';
  }

  @override
  String get onboardingDiscoverListTimeline => 'RASQリストのタイムライン';

  @override
  String get onboardingDiscoverCdnTimeline => '検索CDNの投稿';

  @override
  String get onboardingExportFileTypeLabel => 'SNS の書き出し';

  @override
  String get onboardingExportIntro =>
      'ほかの SNS から書き出した(エクスポートした)データを読み、そこに出てくるフォロー / フォロワーの中から、RASQ にいる人を探します。書き出しはこの端末の中で読み、サーバーへは送りません。';

  @override
  String get onboardingExportFormats =>
      '読める形: X(Twitter)の zip / Mastodon・Misskey のフォローの CSV / Instagram・Threads の zip / Bluesky の repo.car。zip の中のファイルだけを選んでもかまいません。';

  @override
  String get onboardingExportPick => '書き出しのファイルを選ぶ';

  @override
  String get onboardingExportPickAgain => 'ほかのファイルを選ぶ';

  @override
  String get onboardingExportPickFailed => 'ファイルを選べませんでした';

  @override
  String get onboardingExportReadFailed => 'ファイルを読めませんでした';

  @override
  String get onboardingExportNothingFound =>
      'このファイルからは、フォロー / フォロワーを読み取れませんでした。対応している書き出しか確かめてください。';

  @override
  String get onboardingExportFoundHeading => '読み取ったアカウント';

  @override
  String onboardingExportFoundLine(
    String service,
    int following,
    int followers,
    int mentions,
  ) {
    return '$service: フォロー $following / フォロワー $followers / やりとり $mentions';
  }

  @override
  String onboardingExportXIdNote(int count) {
    return 'X の書き出しのフォロー / フォロワーは内部 ID だけです。ID で照合し、ツイートのメンションからハンドルも分かった $count 人はハンドルでも照合します。';
  }

  @override
  String onboardingExportSkipped(int count) {
    return '大きすぎるファイルを $count 個読みませんでした';
  }

  @override
  String get onboardingExportXAuthTitle => 'X の書き出しを使うには、X で認証します';

  @override
  String get onboardingExportXAuthDone => 'X で認証しました(試作)';

  @override
  String get onboardingExportXAuthDummyNote =>
      'いまは試作のため、X には確かめに行きません(ボタンを押すだけで通ります)。';

  @override
  String get onboardingExportXAuthButton => 'X で認証(試作)';

  @override
  String onboardingExportXSelfTitle(String handle) {
    return '自分の X(@$handle)をプロフィールに登録する';
  }

  @override
  String get onboardingExportXSelfBody =>
      '登録すると、あなたをフォローしている人が、自分の X の書き出しからあなたを見つけられます。X には確かめに行かないので、確認済みの印は付きません(試作)。';

  @override
  String get onboardingExportXSelfRegister => '登録する';

  @override
  String get onboardingExportXSelfDone => '登録しました';

  @override
  String get onboardingExportXRegisterFailed => 'X のアカウントを登録できませんでした';

  @override
  String onboardingExportSearch(int count) {
    return 'この $count 人から RASQ のユーザーを探す';
  }

  @override
  String get onboardingExportHashNote =>
      'サーバーへ送るのは、アカウントごとのハッシュとサービス名だけです。サーバーは保存しません。';

  @override
  String onboardingExportProgress(int done, int total) {
    return '照合しています($done / $total)';
  }

  @override
  String get onboardingExportBusy => '混み合っています。少し待ってからもう一度お試しください';

  @override
  String get onboardingExportMatchFailed => '照合できませんでした';

  @override
  String get onboardingExportNoMatches =>
      'RASQ にいる人は見つかりませんでした。相手がプロフィールにその SNS のリンクを載せているか、SNS アカウントをつないでいると見つかります。';

  @override
  String onboardingExportMatchesHeading(int count) {
    return 'RASQ にいる人($count)';
  }

  @override
  String get onboardingExportRelationFollowing => 'フォロー';

  @override
  String get onboardingExportRelationFollower => 'フォロワー';

  @override
  String get onboardingExportRelationMention => 'やりとり';

  @override
  String onboardingExportVia(String service, String relation, String name) {
    return '$service の$relation: $name';
  }

  @override
  String get onboardingExportUnverified => '本人の確認はまだ(プロフィールでそう名乗っています)';

  @override
  String get onboardingExportXIdentityTitle => 'X アカウント(X で認証・試作)';

  @override
  String get onboardingExportXIdentityBody =>
      'X のハンドルを登録すると、ほかの人が X の書き出しからあなたを見つけられます。いまは試作のため X には確かめに行かず、確認済みの印は付きません。';

  @override
  String get onboardingExportXIdentityNone => '未登録';

  @override
  String onboardingExportXIdentityCurrent(String handle) {
    return '@$handle(試作・未確認)';
  }

  @override
  String get onboardingExportXIdentityHandleLabel => 'X のハンドル(@ の後ろ)';

  @override
  String get onboardingExportXIdentityIdLabel => 'X の内部 ID(数字、任意)';

  @override
  String get onboardingExportXIdentityIdHelp =>
      'X の書き出しの account.js にある accountId。入れると、ハンドルの分からないフォロワーの書き出しからも見つかります。';

  @override
  String get onboardingExportXIdentitySave => 'X で認証(試作)';

  @override
  String get onboardingExportXIdentityRemove => '登録を消す';

  @override
  String get onboardingExportXIdentityInvalid =>
      'ハンドルは英数字と _ の 15 文字まで、ID は数字で入れてください';

  @override
  String get onboardingExportXIdentityFailed => 'X のアカウントを保存できませんでした';

  @override
  String get onboardingHistoryTitle => '検索履歴を統合して探す';

  @override
  String get onboardingHistorySubtitle => 'これまでに探した言葉をまとめて、RASQ の人とリストを探します';

  @override
  String get onboardingHistoryIntro =>
      '「SNS サービスを探す」でこれまでに探した言葉です。選んだ言葉をまとめて、RASQ のユーザーと RASQ リストを探します。履歴はこの端末の中だけに残ります。';

  @override
  String get onboardingHistoryEmpty =>
      'まだ履歴がありません。「好きな画像やコンテンツから探す」や「有力なユーザーから探す」で探すと、ここに言葉が並びます。';

  @override
  String get onboardingHistoryRemove => 'この言葉を消す';

  @override
  String get onboardingHistoryClear => '履歴をすべて消す';

  @override
  String onboardingHistorySearch(int count) {
    return '選んだ $count 個の言葉で探す';
  }

  @override
  String onboardingHistoryTooMany(int max) {
    return '一度に選べるのは $max 個までです';
  }

  @override
  String get onboardingPageSearchBrowseButton => '画面を囲って検索';

  @override
  String get onboardingPageSearchCaptureFailed => 'このページを写せませんでした';

  @override
  String get onboardingPageSearchTitle => '画面を囲って検索';

  @override
  String get onboardingPageSearchLengthLabel => '長さ';

  @override
  String get onboardingPageSearchModeDraw => '囲む';

  @override
  String get onboardingPageSearchModeScroll => 'スクロール';

  @override
  String get onboardingPageSearchHint =>
      '探したい部分をドラッグで囲みます(いくつでも)。囲みをタップすると、検索文字列を直したり、画像で探すようにできます。';

  @override
  String get onboardingPageSearchSketchNote =>
      'この端末ではページの写しを撮れないため、文字の位置だけを出しています。囲んで文字で探せます(画像では探せません)。';

  @override
  String onboardingPageSearchButton(int count) {
    return '$count か所を探す';
  }

  @override
  String onboardingPageSearchRegionsFull(int max) {
    return '囲めるのは $max か所までです';
  }

  @override
  String onboardingPageSearchTooManyImages(int max) {
    return '画像で探せるのは、1 回に $max か所までです';
  }

  @override
  String onboardingPageSearchRegionTitle(int index) {
    return '囲み $index';
  }

  @override
  String get onboardingPageSearchRegionCancel => 'キャンセル';

  @override
  String get onboardingPageSearchRegionConfirm => '決定';

  @override
  String get onboardingPageSearchByText => '文字で探す';

  @override
  String get onboardingPageSearchByImage => '画像で探す';

  @override
  String get onboardingPageSearchQueryLabel => '検索文字列';

  @override
  String get onboardingPageSearchQueryHint => '名前、@ハンドル、言葉など';

  @override
  String get onboardingPageSearchOpenEditor => '画像エディターで開く';

  @override
  String get onboardingPageSearchEdited => '画像エディターで直した画像で探します';

  @override
  String get onboardingPageSearchDelete => 'この囲みを消す';

  @override
  String get onboardingPageSearchResultsTitle => '見つかったもの';

  @override
  String get onboardingPageSearchTermsHeading => '探した言葉';

  @override
  String get onboardingPageSearchUsersHeading => 'RASQ のユーザー';

  @override
  String get onboardingPageSearchPostsHeading => 'RASQ の投稿';

  @override
  String onboardingPageSearchImagesFailed(int count) {
    return '画像 $count 枚は、言葉にできませんでした(混み合っているか、読み取れませんでした)';
  }

  @override
  String get onboardingPersonalizeAntiCarryTitle => 'Anti-Carry Mode を有効にしますか?';

  @override
  String get onboardingPersonalizeAntiCarryDescription =>
      'ログインした SNS アカウントごとに選べます';

  @override
  String get onboardingPersonalizeAntiCarryExplain =>
      'Misskey の大きなサーバーに特有の定型の大喜利や、初心者を持ち上げる bot の投稿を、タイムライン・検索・通知から外します。慣れてきたら少しずつ弱くなります。';

  @override
  String get onboardingPersonalizeAntiCarryAccounts => 'アカウント';

  @override
  String get onboardingPersonalizeAntiCarryOnServer =>
      'この文化が多いサーバーです(おすすめ: 有効)';

  @override
  String get onboardingPersonalizeAntiCarryOtherServer =>
      '対象のサーバーではありません(有効にすると同じ決まりで外します)';

  @override
  String get onboardingPersonalizeAntiCarryLevel => '強さ';

  @override
  String get onboardingPersonalizeAntiCarryLevelWeak => '弱';

  @override
  String get onboardingPersonalizeAntiCarryLevelMedium => '中';

  @override
  String get onboardingPersonalizeAntiCarryLevelStrong => '強';

  @override
  String get onboardingPersonalizeAntiCarryLater =>
      'あとから 設定 → SNSプラグイン → AntiCarryMode で変えられます(段階はアカウントをまたいで 1 つ)。';

  @override
  String get onboardingPersonalizeGenresTitle => '好きなジャンルを選択';

  @override
  String get onboardingPersonalizeGenresDescription =>
      '選んだジャンルを、おすすめと「SNS サービスを探す」に生かします。この端末の中だけに残ります。';

  @override
  String get onboardingPersonalizeCommunitiesTitle => 'おすすめのコミュニティ';

  @override
  String get onboardingPersonalizeCommunitiesDescription =>
      'ログインしたサーバーでいま話題のハッシュタグです(検索の CDN から)。押すとタグのページを開きます。';

  @override
  String get onboardingPersonalizeCommunitiesEmpty =>
      'いまはおすすめのコミュニティが見つかりませんでした。';

  @override
  String onboardingPersonalizeCommunitiesPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人が話題に',
    );
    return '$_temp0';
  }

  @override
  String onboardingPersonalizeCommunitiesGenre(String genre) {
    return '好きなジャンル: $genre';
  }

  @override
  String get onboardingPersonalizeSkip => 'スキップ';

  @override
  String get onboardingPersonalizeNext => '次へ';

  @override
  String get onboardingPersonalizeDone => 'はじめる';

  @override
  String get onboardingPersonalizeDiscoverByGenre => '好きなジャンルから探す';

  @override
  String get onboardingPersonalizeDiscoverGenresCaption =>
      'まだ探した履歴がありません。好きなジャンルを選ぶと、その名前で人を探せます。';

  @override
  String get onboardingPersonalizeDiscoverGenresSearch => '選んだジャンルで人を探す';

  @override
  String get onboardingPersonalizeTourDemoName => 'さくら';

  @override
  String get onboardingPersonalizeTourDemoBody => '代々木公園の桜が満開でした 🌸';

  @override
  String get onboardingQrTitle => '友だちの QR から探す';

  @override
  String get onboardingQrSubtitle => 'RASQ アカウントの QR を撮るか、画像から読みます';

  @override
  String get onboardingQrIntro =>
      '友だちの RASQ アカウントの QR を読んで、その人を探します。QR はこの端末の中で読み、画像はどこにも送りません。';

  @override
  String get onboardingQrReadHeading => '友だちの QR を読む';

  @override
  String get onboardingQrCamera => 'QR を撮る';

  @override
  String get onboardingQrImage => '画像から読む';

  @override
  String get onboardingQrNotFound =>
      '画像の中に QR が見つかりませんでした。QR が大きく写るように撮り直してください';

  @override
  String get onboardingQrNotRasq => 'RASQ アカウントの QR ではありません';

  @override
  String onboardingQrNoAccount(String handle) {
    return '@$handle は見つかりませんでした';
  }

  @override
  String get onboardingQrReadFailed => 'QR を読めませんでした';

  @override
  String get onboardingQrMineHeading => '自分の QR';

  @override
  String get onboardingQrMineNone => 'RASQ アカウントにログインすると、自分の QR を出せます';

  @override
  String get onboardingQrMineHint => '友だちにこの QR を読んでもらうと、あなたのページが開きます';

  @override
  String get onboardingTourPageSnsTitle => 'いくつもの SNS を、ひとつの場所で';

  @override
  String get onboardingTourPageSnsBody =>
      'Misskey・Mastodon・Bluesky などのアカウントを、まとめて使えます。RASQ アカウントがあれば、設定やアカウントのまとまりを、ほかの端末でも使えます。';

  @override
  String get onboardingTourPageSnsPicture =>
      'Bluesky・Misskey・mixi2・Mastodon が RASQ にまとまる絵';

  @override
  String get onboardingTourPageTimelineTitle => 'タイムラインは、ノードで組み立てる';

  @override
  String get onboardingTourPageTimelineBody =>
      'ホームの TL は、ノードを並べて自分好みに組み立てられます。トレンドや Today も、ノードとして TL に置けます。';

  @override
  String get onboardingTourPageTimelineNote => 'TL の歯車から変えられます。';

  @override
  String get onboardingTourPageTimelinePicture =>
      '「SNS タイムライン」「トレンドを取得」「Today」のノードが縦に並んだ絵';

  @override
  String get onboardingTourPageTrendTitle => 'トレンドと Today';

  @override
  String get onboardingTourPageTrendBody =>
      '話題の言葉と投稿をトレンドや Today で見られます。初期設定では恐れ・嫌悪・怒りを 45% 以下に抑え、刺激の強い投稿を控えめに表示します。';

  @override
  String get onboardingTourPageTrendNoteSupervised =>
      'この上限はいつでも変えられます。見守り中は、保護者の設定でさらに抑えます。';

  @override
  String get onboardingTourPageTrendNote => 'この上限はいつでも変えられます。';

  @override
  String get onboardingTourPageTrendPicture => '刺激性のレーダー';

  @override
  String get onboardingTourPageAstellTitle => 'ASTell で、声でつながる';

  @override
  String get onboardingTourPageAstellBody =>
      'ASTell は、声で話せるルームです。聞くだけの参加もでき、下の ASTell のタブから入れます。';

  @override
  String get onboardingTourPageAstellPicture => 'ASTell のアンテナと、話している印の波形';

  @override
  String get onboardingTourPageSwingTitle => 'Swing で、気軽に流す';

  @override
  String get onboardingTourPageSwingBody =>
      'Swing は、時間がたつと消える投稿です。フォロワーや RASQ リストの人に届き、1〜24 時間で消えます。';

  @override
  String get onboardingTourPageSwingNote => 'RASQ アカウントで使えます。';

  @override
  String get onboardingTourPageSwingPicture => 'Swing の丸いアイコンが並んだ絵';

  @override
  String get onboardingTourPageRaiTitle => '迷ったら RAi に';

  @override
  String get onboardingTourPageRaiBody =>
      'RAi は RASQ のアシスタントです。やりたいことを聞くと、ボタンの場所まで案内したり、代わりに操作したりします。';

  @override
  String get onboardingTourPageRaiPicture => 'RAi と吹き出し';

  @override
  String get onboardingTourPagePluginsTitle => 'プラグインで、広げる';

  @override
  String get onboardingTourPagePluginsBody =>
      'SNS も、表示も、機能も、プラグインで足せます。プラグインストアで探して入れられます。';

  @override
  String get onboardingTourPagePluginsPicture => 'プラグインのタイルが並んだ絵';

  @override
  String get onboardingTourTitle => 'RASQ の使い方';

  @override
  String get onboardingTourSkip => 'スキップ';

  @override
  String get onboardingTourBack => '戻る';

  @override
  String onboardingTourPageSemantics(int number, int total) {
    return '$number / $total ページ';
  }

  @override
  String get onboardingTourStart => 'はじめる';

  @override
  String get onboardingTourNext => '次へ';

  @override
  String get onboardingTourOpenTendency => 'いま設定を見る';

  @override
  String get onboardingTourNodeSnsTimeline => 'SNS タイムライン';

  @override
  String get onboardingTourNodeTrend => 'トレンドを取得';

  @override
  String get onboardingTourRaiBubble => 'TL にリストを足したい';

  @override
  String get passwordStrengthWeakTitle => '脆弱なパスワードです';

  @override
  String get passwordStrengthCommon => 'よく使われるもの';

  @override
  String get passwordStrengthRepeated => '同じ字の繰り返し';

  @override
  String get passwordStrengthSameAsIdentity => 'ハンドルやメールと同じ';

  @override
  String passwordStrengthWeakWith(String reasons) {
    return '脆弱なパスワードです($reasons)';
  }

  @override
  String get platformWebRuntimeLoadFailed =>
      '実行に要るファイルを読み込めませんでした(ネットワーク / CDN)';

  @override
  String get platformWebServerNotConfigured => 'RASQ サーバーの接続先が未設定です';

  @override
  String platformWebDownloadFailed(String error) {
    return 'ダウンロードに失敗しました: $error';
  }

  @override
  String platformWebModelLoadFailed(String error) {
    return 'モデルを読み込めません: $error';
  }

  @override
  String get pluginsCancel => 'キャンセル';

  @override
  String get pluginsClose => '閉じる';

  @override
  String get pluginsSwingNotPackage => 'Swing のプラグインは .rasqpkg か .wasm です';

  @override
  String get pluginsSwingNoRequires => 'Swing では、ほかのプラグインを土台にする子プラグインは配れません';

  @override
  String get pluginsSwingSingleOnly => 'Swing で配れるのは、プラグイン 1 つだけの入れ物です';

  @override
  String get pluginsPageNotPage => 'ページ型のプラグインではありません';

  @override
  String pluginsPageSwingRequires(String ids) {
    return 'ほかのプラグイン($ids)を土台にしているため、Swing では配れません';
  }

  @override
  String get pluginsPageSwingChild =>
      'ほかのプラグインの入れ物に入っている子プラグインのため、Swing では配れません';

  @override
  String pluginsPageSwingSiblings(String names) {
    return '子プラグイン($names)と一緒の入れ物のため、Swing では配れません';
  }

  @override
  String pluginsArtifactMismatch(String pluginId) {
    return '$pluginId: 取り直した配布物がインストール時と違うため読み込みません(ストアで入れ直してください)';
  }

  @override
  String pluginsIsSnsPlugin(String id) {
    return '$id は SNS プラグインです(スロットには登録できません)';
  }

  @override
  String get pluginsManifestMissing => 'plugin.manifest がありません';

  @override
  String get pluginsManifestIdEmpty => 'plugin.manifest.id が空です';

  @override
  String get pluginsSwingSurfaceOnly =>
      'Swing で配れるのは、Swing の面(surfaces: swing、solo)のページ型だけです';

  @override
  String get pluginsRasqPageSurfaceOnly =>
      'RASQ のページに置けるのは、プロフィールの面(surfaces: profile、solo)のページ型だけです';

  @override
  String pluginsIdMismatch(String expected, String actual) {
    return '配布物の目次は $expected なのに、wasm は $actual を名乗っています';
  }

  @override
  String pluginsRegistered(String name, String slots) {
    return '$name を登録しました($slots)';
  }

  @override
  String pluginsRegisterFailed(String error) {
    return '登録できませんでした: $error';
  }

  @override
  String pluginsImageReceiveFailed(String name, String error) {
    return '$name: 画像を受け取れませんでした($error)';
  }

  @override
  String pluginsSharedNoSession(String name) {
    return '$name: 共有セッションに入っていないため、みんなの値は変えられません';
  }

  @override
  String get pluginsMuteAddTitle => 'ミュート語に追加';

  @override
  String pluginsMuteAddMessage(String name, String word) {
    return '$name が「$word」をミュート語に追加しようとしています。';
  }

  @override
  String get pluginsMuteAddConfirm => '追加';

  @override
  String pluginsMuteAdded(String word) {
    return '「$word」をミュート語に追加しました';
  }

  @override
  String pluginsEffectSendFailed(String name, String error) {
    return '$name: 効果映像を送れませんでした($error)';
  }

  @override
  String pluginsImageScaled(String name) {
    return '$name: 編集のため画像を小さくしました';
  }

  @override
  String get pluginsErrorReturned => 'プラグインがエラーを返しました';

  @override
  String get pluginsGenreTone => '色調';

  @override
  String get pluginsGenreProcess => '加工';

  @override
  String get pluginsGenreTransform => '変形';

  @override
  String get pluginsGenreAdd => '追加';

  @override
  String get pluginsGenreDraw => '描画';

  @override
  String get pluginsTrustFull => 'フル';

  @override
  String get pluginsTrustBundled => 'フル(同梱)';

  @override
  String get pluginsTrustRestricted => '制限';

  @override
  String get pluginsTrustSwing => '制限(Swing)';

  @override
  String get pluginsTrustHint =>
      '自分の開発者鍵で署名した .rspkg / .rasqpkg はフル機能。rasq build が署名します';

  @override
  String get pluginsEditorCancel => 'キャンセル';

  @override
  String get pluginsEditorUndo => 'ひとつ戻す';

  @override
  String get pluginsEditorRedo => 'やり直す';

  @override
  String get pluginsEditorDone => '完了';

  @override
  String get pluginsEditorRemove => '削除';

  @override
  String get pluginsEditorBack => '戻る';

  @override
  String get pluginsEditorMore => 'その他';

  @override
  String get pluginsEditorApplying => '変更を適用しています';

  @override
  String get pluginsEditorPreparing => 'エディターを準備しています';

  @override
  String get pluginsEditorPleaseWait => 'お待ちください…';

  @override
  String get pluginsEditorCloseWarningTitle => '加工をやめますか？';

  @override
  String get pluginsEditorCloseWarningMessage => '変更は保存されません。';

  @override
  String get pluginsEditorCloseWarningConfirm => 'やめる';

  @override
  String get pluginsEditorCloseWarningCancel => '続ける';

  @override
  String get pluginsEditorLayerEdit => '編集';

  @override
  String get pluginsEditorLayerRotateScale => '回転と拡縮';

  @override
  String get pluginsEditorPaint => 'ペイント';

  @override
  String get pluginsEditorZoom => 'ズーム';

  @override
  String get pluginsEditorFreehand => 'フリーハンド';

  @override
  String get pluginsEditorArrow => '矢印';

  @override
  String get pluginsEditorLine => '直線';

  @override
  String get pluginsEditorRectangle => '四角';

  @override
  String get pluginsEditorCircle => '丸';

  @override
  String get pluginsEditorDashLine => '点線';

  @override
  String get pluginsEditorBlur => 'ぼかし';

  @override
  String get pluginsEditorPixelate => 'モザイク';

  @override
  String get pluginsEditorLineWidth => '線の太さ';

  @override
  String get pluginsEditorEraser => '消しゴム';

  @override
  String get pluginsEditorFill => '塗り';

  @override
  String get pluginsEditorOpacity => '不透明度';

  @override
  String get pluginsEditorColor => '色';

  @override
  String get pluginsEditorTextHint => 'テキストを入力';

  @override
  String get pluginsEditorText => 'テキスト';

  @override
  String get pluginsEditorTextAlign => '揃え';

  @override
  String get pluginsEditorFontScale => '文字の大きさ';

  @override
  String get pluginsEditorTextBackground => '背景';

  @override
  String get pluginsEditorCropRotate => 'クロップ / 回転';

  @override
  String get pluginsEditorRotate => '回転';

  @override
  String get pluginsEditorFlip => '反転';

  @override
  String get pluginsEditorTilt => '傾き';

  @override
  String get pluginsEditorTiltHorizontal => '水平';

  @override
  String get pluginsEditorTiltVertical => '垂直';

  @override
  String get pluginsEditorRatio => '比率';

  @override
  String get pluginsEditorReset => 'リセット';

  @override
  String get pluginsEditorTune => '調整';

  @override
  String get pluginsEditorBrightness => '明るさ';

  @override
  String get pluginsEditorContrast => 'コントラスト';

  @override
  String get pluginsEditorSaturation => '彩度';

  @override
  String get pluginsEditorExposure => '露出';

  @override
  String get pluginsEditorHue => '色相';

  @override
  String get pluginsEditorTemperature => '色温度';

  @override
  String get pluginsEditorFade => 'フェード';

  @override
  String get pluginsEditorTint => 'ティント';

  @override
  String get pluginsEditorFilter => 'フィルター';

  @override
  String get pluginsEditorSticker => 'ステッカー';

  @override
  String get pluginsEditorEmoji => '絵文字';

  @override
  String get pluginsEditorEmojiSearch => '検索';

  @override
  String get pluginsEditorEmojiRecent => '最近';

  @override
  String get pluginsEditorEmojiSmileys => '顔と人';

  @override
  String get pluginsEditorEmojiAnimals => '動物と自然';

  @override
  String get pluginsEditorEmojiFood => '食べ物';

  @override
  String get pluginsEditorEmojiActivities => 'アクティビティ';

  @override
  String get pluginsEditorEmojiTravel => '旅行と場所';

  @override
  String get pluginsEditorEmojiObjects => 'もの';

  @override
  String get pluginsEditorEmojiSymbols => '記号';

  @override
  String get pluginsEditorEmojiFlags => '旗';

  @override
  String get pluginsMediaExportSettings => '書き出し設定';

  @override
  String get pluginsMediaExportFormat => '書き出し形式';

  @override
  String get pluginsMediaExportCompression => '圧縮率';

  @override
  String get pluginsMediaExportGifSilent => '動画をGIFにすると音声は含まれません。';

  @override
  String get pluginsMediaCancel => 'キャンセル';

  @override
  String get pluginsMediaClose => '閉じる';

  @override
  String get pluginsMediaApply => '適用';

  @override
  String pluginsMediaNotSvg(String name) {
    return '$name が SVG を返さなかったので、使いませんでした';
  }

  @override
  String get pluginsMediaPaperDoneMissing => 'いまは使えません(紙の「完了」が見つかりません)';

  @override
  String get pluginsMediaBarEdit => 'バーの編集';

  @override
  String get pluginsMediaAudioUnsupported =>
      'この端末では音声を動画にできません(Android / iOS / macOS だけ)。音声のまま添付できます';

  @override
  String pluginsMediaOpenAudioFailed(String error) {
    return '音声を開けませんでした: $error';
  }

  @override
  String pluginsMediaOpenVideoFailed(String error) {
    return '動画を開けませんでした: $error';
  }

  @override
  String pluginsMediaReexportFailed(String error) {
    return '動画を書き出し直せませんでした: $error';
  }

  @override
  String get pluginsMediaCropWithMovingObject =>
      'クロップ / 回転と、動くオブジェクトは一緒に使えません。静止画で入れました';

  @override
  String get pluginsMediaLayers => 'レイヤー';

  @override
  String get pluginsMediaLayersHint =>
      '押すといちばん前にして見せます(もう一度押すか閉じると戻ります)。目のボタンで一時的に隠し、つまんで動かすと重なりの順が変わります';

  @override
  String get pluginsMediaLayersEmpty => 'まだ何も置いていません';

  @override
  String get pluginsMediaLayerText => 'テキスト';

  @override
  String get pluginsMediaLayerEmoji => '絵文字';

  @override
  String get pluginsMediaLayerPaint => 'ペイント';

  @override
  String get pluginsMediaLayerNote => 'ノート';

  @override
  String get pluginsMediaLayerSticker => 'ステッカー・画像';

  @override
  String get pluginsMediaLayerFilter => 'フィルター';

  @override
  String get pluginsMediaLayerOverlay => 'PlusEdit の重ね';

  @override
  String get pluginsMediaLayerHidden => '隠しています(書き出しには入りません)';

  @override
  String get pluginsMediaLayerHide => '隠す';

  @override
  String get pluginsMediaLayerShow => '見せる';

  @override
  String get pluginsMediaQr => 'QR';

  @override
  String get pluginsMediaQrTitle => 'QR コードを置く';

  @override
  String get pluginsMediaQrHint => 'URL や文字(最初は自分のプロフィール)';

  @override
  String get pluginsMediaPlace => '置く';

  @override
  String get pluginsMediaWatermark => '透かし';

  @override
  String get pluginsMediaWatermarkName => '名前を入れる';

  @override
  String get pluginsMediaWatermarkShared => 'Shared by RASQ を入れる';

  @override
  String get pluginsMediaWatermarkMask => 'マスク';

  @override
  String get pluginsMediaWatermarkMaskNone => 'なし';

  @override
  String get pluginsMediaWatermarkMaskText => '文字';

  @override
  String get pluginsMediaWatermarkMaskSymbols => '記号のくり返し';

  @override
  String get pluginsMediaWatermarkMaskNoise => 'ノイズ';

  @override
  String get pluginsMediaWatermarkText => '敷き詰める文字';

  @override
  String get pluginsMediaWatermarkSymbols => 'くり返す記号(サインなど)';

  @override
  String get pluginsMediaWatermarkOpacity => '濃さ';

  @override
  String pluginsMediaImageExportFailed(String error) {
    return '画像を書き出せませんでした: $error';
  }

  @override
  String pluginsMediaExportFailed(String error) {
    return '動画を書き出せませんでした: $error';
  }

  @override
  String pluginsMediaOverlayFailed(String error) {
    return '動くオブジェクトを重ねられなかったので、静止画で入れました: $error';
  }

  @override
  String pluginsMediaFilterNotReceived(String label) {
    return '$label: フィルターを受け取れませんでした';
  }

  @override
  String pluginsMediaFilterDropped(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個',
    );
    return '$label: 描画が多すぎるので $_temp0を省きました';
  }

  @override
  String pluginsMediaFiltersFailed(String names) {
    return '適用できなかったフィルター: $names(この加工は入っていません)';
  }

  @override
  String get pluginsMediaCropWithMovingPost =>
      'クロップ / 回転と、動く投稿は一緒に使えません。投稿は静止画で入れました';

  @override
  String get pluginsMediaVideoImageUnreadable =>
      '動画にできなかったので、静止画で入れました(画像を読めませんでした)';

  @override
  String pluginsMediaVideoPostFailed(String error) {
    return '動画にできなかったので、投稿は静止画で入れました: $error';
  }

  @override
  String get pluginsMediaToVideoTitle => '動画に変換しますか?';

  @override
  String pluginsMediaToVideoMessage(String note) {
    return '$note\n「動画にする」と、置いた場所で動く動画として書き出します。「静止画で貼る」は今の画像だけを貼ります。';
  }

  @override
  String get pluginsMediaToVideoConfirm => '動画にする';

  @override
  String get pluginsMediaToVideoStill => '静止画で貼る';

  @override
  String get pluginsMediaImageUnreadable => '画像を読めませんでした';

  @override
  String get pluginsMediaExportOnDone => '完了すると、動画として書き出します';

  @override
  String get pluginsMediaObjectNote => 'ノート';

  @override
  String get pluginsMediaObjectVideo => '動画';

  @override
  String get pluginsMediaObjectImage => '画像';

  @override
  String get pluginsMediaAddImage => '画像を追加';

  @override
  String get pluginsMediaAddVideo => '動画を追加';

  @override
  String get pluginsMediaVideoLoadFailed => '動画を読み込めませんでした';

  @override
  String pluginsMediaVideoLoadFailedDetail(
    String ext,
    int bytes,
    String error,
  ) {
    return '動画(.$ext、$bytes バイト)の最初のコマを取れませんでした: $error';
  }

  @override
  String get pluginsMediaFirstFrameFailed => '動画の最初のコマを取れませんでした';

  @override
  String get pluginsMediaVideoAsObject => '動画をオブジェクトとして置きます。';

  @override
  String pluginsMediaAddFailed(String error) {
    return 'メディアを追加できませんでした: $error';
  }

  @override
  String get pluginsMediaAudioConverting => '音声を動画に変換しています…';

  @override
  String get pluginsMediaAudioHandOff => '待たずに戻る(ほかの画面を見られます)';

  @override
  String pluginsMediaPanelNotEditable(String name) {
    return '$name はここでは編集できません(プラグインのパネルで操作してください)';
  }

  @override
  String get pluginsMediaSnapDragUnset => 'この上にドラッグ(解除)';

  @override
  String get pluginsMediaSnapDragSet => 'この上にドラッグ(合わせる先にする)';

  @override
  String get pluginsMediaSnapPick => '合わせる先を選ぶ…';

  @override
  String get pluginsMediaSnapClearAll => '合わせる先をすべて解除';

  @override
  String get pluginsMediaSnapTitle => '合わせる先';

  @override
  String get pluginsMediaSnapEmpty => '名前の付いた枠がありません';

  @override
  String pluginsMediaSnapSize(int width, int height) {
    return '$width × $height';
  }

  @override
  String pluginsMediaSnapSizeAngle(int width, int height, int angle) {
    return '$width × $height、$angle°';
  }

  @override
  String get pluginsMediaPanelNoResult => '適用できませんでした(プラグインが結果を返しませんでした)';

  @override
  String get pluginsMediaPanelNoEdits => 'このプラグインに編集はありません';

  @override
  String pluginsMediaObjectEditSemantics(String title) {
    return '$title の編集';
  }

  @override
  String get pluginsMediaObjectLoop => '繰り返し再生';

  @override
  String get pluginsMediaObjectLoopSubtitle => 'オフ = 終わったら最後のコマで止まる';

  @override
  String get pluginsMediaObjectSpeed => '再生の速さ';

  @override
  String get pluginsMediaObjectVolume => '音';

  @override
  String get pluginsMediaObjectMuted => '消音';

  @override
  String get pluginsMediaObjectOpacity => '不透明度';

  @override
  String get pluginsMediaObjectRemove => 'このオブジェクトを削除';

  @override
  String pluginsMediaFilterAdjustSemantics(String title) {
    return '$title の調整';
  }

  @override
  String get pluginsMediaFilterObjectHint => '絵の上で、ドラッグで移動、つまんで拡縮 / 回転できます。';

  @override
  String get pluginsMediaFilterRemove => 'このフィルターを外す';

  @override
  String get pluginsMediaStickerEmpty => 'ステッカーがありません。ストアで入れると、ここに並びます';

  @override
  String get pluginsMediaStickerEmptyDetail =>
      'ステッカーがありません。ストアでアセットパック(カテゴリ「assets」)を入れると、ここに並びます。';

  @override
  String get pluginsMediaStickerGenerate => 'プラグインで作る';

  @override
  String get pluginsMediaPlay => '再生';

  @override
  String get pluginsMediaPause => '一時停止';

  @override
  String get pluginsMediaMute => 'ミュート';

  @override
  String get pluginsMediaUnmute => 'ミュートを解除';

  @override
  String get pluginsPaintTitle => '落書き';

  @override
  String get pluginsPaintCancel => 'キャンセル';

  @override
  String get pluginsPaintDone => '完了';

  @override
  String get pluginsPaintCanvasSemantics => '落書きの紙';

  @override
  String get pluginsPaintFillLeak => '線で閉じた形の中をタップしてください';

  @override
  String get pluginsPaintFillOnLine => '線の内側をタップしてください';

  @override
  String get pluginsPaintFillEmpty => '塗れる形がありませんでした';

  @override
  String get pluginsPaintToolPen => 'ペン';

  @override
  String get pluginsPaintToolEraser => '消しゴム';

  @override
  String get pluginsPaintToolLasso => '投げ輪';

  @override
  String get pluginsPaintToolFill => '塗る';

  @override
  String get pluginsPaintUndo => '取り消し';

  @override
  String get pluginsPaintRedo => 'やり直し';

  @override
  String get pluginsPaintClear => '全部消す';

  @override
  String get pluginsPaintStabilizer => '手ぶれ補正';

  @override
  String get pluginsPaintStabilizerOff => '切';

  @override
  String get pluginsPaintEraserCut => '切る';

  @override
  String get pluginsPaintEraserWhole => '線ごと';

  @override
  String get pluginsPaintLassoHint => '囲んで選ぶ(線の半分以上が入ったもの)';

  @override
  String get pluginsPaintSelectionDelete => '削除';

  @override
  String get pluginsPaintSelectionDuplicate => '複製';

  @override
  String get pluginsPaintSelectionRecolor => '色を変える';

  @override
  String get pluginsPaintSelectionDeselect => '解除';

  @override
  String get pluginsPaintFillHint => '線で閉じた形の中をタップすると、線の下に塗ります';

  @override
  String pluginsPaintWidthSemantics(String width) {
    return '太さ $width';
  }

  @override
  String pluginsPaintColorSemantics(String color) {
    return '色 $color';
  }

  @override
  String get pluginsPaintNibMili => 'ミリペン';

  @override
  String get pluginsPaintNibKabura => 'カブラペン';

  @override
  String get pluginsPaintNibBrush => 'ブラシニブ';

  @override
  String get pluginsPaintColorPicker => '色を選ぶ(HSV / RGB)';

  @override
  String get plusEditTitle => 'PlusEdit';

  @override
  String get plusEditExport => '書き出す';

  @override
  String get plusEditOpenFailed => '動画を開けませんでした';

  @override
  String get plusEditNeedVideo => '動画のオブジェクトが 1 つ以上要ります';

  @override
  String plusEditExportFailed(String error) {
    return '書き出せませんでした: $error';
  }

  @override
  String get plusEditPlay => '再生 / 一時停止';

  @override
  String get plusEditAddVideo => '動画を追加';

  @override
  String get plusEditAddAudio => '音声を追加';

  @override
  String get plusEditAddFilter => 'フィルタを追加';

  @override
  String get plusEditFilter => '色の補正';

  @override
  String get plusEditSceneBlur => 'シーン全体のぼかし';

  @override
  String get plusEditBlurOff => 'なし';

  @override
  String get plusEditZoomIn => 'タイムラインを広げる';

  @override
  String get plusEditZoomOut => 'タイムラインを縮める';

  @override
  String plusEditLayer(int n) {
    return 'レイヤー$n';
  }

  @override
  String get plusEditSplitAudio => '音声を分離';

  @override
  String get plusEditDelete => 'オブジェクトを消す';

  @override
  String get plusEditLength => '長さ(秒)';

  @override
  String get plusEditSourceIn => '素材の開始(秒)';

  @override
  String get plusEditOpacity => '透明度';

  @override
  String get plusEditScale => '拡大率';

  @override
  String get plusEditX => 'X 座標';

  @override
  String get plusEditY => 'Y 座標';

  @override
  String get plusEditChromaKey => 'クロマキー(緑を抜く)';

  @override
  String get plusEditVolume => '音量';

  @override
  String get plusEditBrightness => '明るさ';

  @override
  String get plusEditContrast => 'コントラスト';

  @override
  String get plusEditSaturation => '彩度';

  @override
  String get plusEditSpeed => '再生速度';

  @override
  String get plusEditAddShape => '図形を追加';

  @override
  String get plusEditAddGroup => 'グループ制御を追加';

  @override
  String get plusEditShape => '図形';

  @override
  String get plusEditGroup => 'グループ制御';

  @override
  String get plusEditGroupLayers => 'かけるレイヤーの数';

  @override
  String get plusEditEffects => '効果';

  @override
  String get plusEditAddEffect => '効果を追加';

  @override
  String get plusEditAnimate => '変化させる(始め → 終わり)';

  @override
  String get plusEditEnd => '終わり';

  @override
  String get plusEditCurve => '変化のしかた';

  @override
  String get plusEditCurveLinear => '直線移動';

  @override
  String get plusEditCurveAccel => '加速度移動';

  @override
  String get plusEditCurveDecel => '減速移動';

  @override
  String get plusEditCurveEaseIn => 'イーズイン';

  @override
  String get plusEditCurveEaseOut => 'イーズアウト';

  @override
  String get plusEditCurveEaseInOut => 'イーズインアウト';

  @override
  String get plusEditFps => '書き出しの fps';

  @override
  String get plusEditTooLong => '効果つきで書き出せるのは 5 分までです';

  @override
  String get plusEditOpenFromEditor => 'PlusEdit で編集';

  @override
  String get plusEditObjectPanel => 'オブジェクト';

  @override
  String get plusEditCancel => 'キャンセル';

  @override
  String get plusEditOk => 'OK';

  @override
  String get plusEditEffectsOrder => '上から順にかかります';

  @override
  String get plusEditMoveUp => '上へ';

  @override
  String get plusEditMoveDown => '下へ';

  @override
  String get plusEditGenreMedia => '素材';

  @override
  String get plusEditGenreObject => 'オブジェクト';

  @override
  String get plusEditGenreScene => '画面';

  @override
  String get plusEditGenreView => '表示';

  @override
  String get plusEditEffectSearchHint => '効果を探す';

  @override
  String get plusEditEffectAll => 'すべて';

  @override
  String get plusEditEffectKindTransform => '変形';

  @override
  String get plusEditEffectKindPixel => '画面効果';

  @override
  String get plusEditEffectKindShape => '図形';

  @override
  String get plusEditEffectKindPlugin => 'プラグイン';

  @override
  String get plusEditEffectNone => '見つかりません';

  @override
  String get plusEditValue => '値';

  @override
  String get plusEditStart => '始め';

  @override
  String plusEditSegmentShort(int n) {
    return '区間 $n';
  }

  @override
  String plusEditSegment(int n, int count, int from, int to) {
    return '区間 $n / $count($from% 〜 $to%)';
  }

  @override
  String get plusEditFrom => '始まりの値';

  @override
  String get plusEditTo => '終わりの値';

  @override
  String get plusEditBoundary => '区切りの位置(%)';

  @override
  String get plusEditAddMid => '中間点を追加';

  @override
  String get plusEditSplitSegment => 'この区間を半分に分ける';

  @override
  String get plusEditRemoveMid => '区間の終わりの中間点を削除';

  @override
  String get plusEditCurveSearchHint => '変化のしかたを探す';

  @override
  String get plusEditPointAdd => '制御点を追加(再生位置)';

  @override
  String get plusEditPointRemove => '制御点を削除(再生位置)';

  @override
  String get plusEditCopy => 'コピー';

  @override
  String get plusEditDuplicate => '複製';

  @override
  String get plusEditPaste => '貼り付け';

  @override
  String get plusEditKindVideo => '動画';

  @override
  String get plusEditKindAudio => '音声';

  @override
  String get plusEditKindFilter => 'フィルタ';

  @override
  String get plusEditKindShape => '図形';

  @override
  String get plusEditKindImage => '絵';

  @override
  String get plusEditKindSequence => '通常の編集の重ね';

  @override
  String get plusEditRotation => '向き(度)';

  @override
  String get plusEditKindPaint => 'ペイント';

  @override
  String get plusEditKindText => 'テキスト';

  @override
  String get plusEditBackToEditor => '通常の編集に戻る';

  @override
  String get plusEditAddPreset => 'テキスト・ステッカー';

  @override
  String get plusEditPresetPlace => 'PlusEdit に置く';

  @override
  String get plusEditKindGroup => 'グループ制御';

  @override
  String plusEditObjectTitle(String name, String kind) {
    return '$name($kind)';
  }

  @override
  String plusEditRegion(int n, int count) {
    return '区間 $n/$count';
  }

  @override
  String get plusEditRegionPrev => '前の区間';

  @override
  String get plusEditRegionNext => '次の区間';

  @override
  String get plusEditTransition => 'トランジション';

  @override
  String get plusEditTransitionPick => 'トランジションを選択';

  @override
  String get plusEditNoTransition => '変化なし';

  @override
  String get plusEditNoTransitionDesc => 'ずっと同じ値です';

  @override
  String get plusEditCurveDescLinear => '一定の速さで変わります';

  @override
  String get plusEditCurveDescAccel => 'だんだん速く変わります';

  @override
  String get plusEditCurveDescDecel => 'だんだんゆっくり変わります';

  @override
  String get plusEditCurveDescEaseIn => 'ゆっくり始まり、最後に速く';

  @override
  String get plusEditCurveDescEaseOut => '速く始まり、ゆっくり止まります';

  @override
  String get plusEditCurveDescEaseInOut => 'ゆっくり始まり、ゆっくり止まります';

  @override
  String get plusEditMore => 'その他';

  @override
  String get plusEditRemove => '削除';

  @override
  String get plusEditSpeedAnimatedNoAudio => '速さを変化させている間、このオブジェクトの音は書き出しません';

  @override
  String plusEditTypedRange(String limit) {
    return '手で打つと ±$limit まで';
  }

  @override
  String get plusEditAudioObject => '音声オブジェクト';

  @override
  String get plusEditAudioAutoLayout => '音声の自動配置';

  @override
  String get plusEditAudioAutoLayoutAlready => '音声のオブジェクトはもう置いてあります';

  @override
  String get pollMediaAddTooltip => 'この選択肢にメディアを付ける';

  @override
  String get pollMediaPickImage => '画像';

  @override
  String get pollMediaPickVideo => '動画';

  @override
  String get pollMediaPickFile => 'ファイル';

  @override
  String get pollMediaReplace => '差し替える';

  @override
  String get pollMediaRemove => '外す';

  @override
  String get pollMediaNeedsText => 'メディアを付けた選択肢に文を入れてください';

  @override
  String pollMediaThumbSemantics(int index) {
    return '選択肢 $index のメディア';
  }

  @override
  String pollMediaVoteSemantics(String choice) {
    return '「$choice」に投票';
  }

  @override
  String postShareExtUses(String name, String service) {
    return '$name さんは$serviceを利用しています。';
  }

  @override
  String postShareExtQuote(String body) {
    return '「$body」';
  }

  @override
  String get postShareExtTitle => '他のアプリで共有';

  @override
  String get postShareExtBand => '画像の下に「Share by RASQ」の帯を付ける';

  @override
  String get postShareExtBandNoQr => 'RASQ サーバーが未設定なので、QR は付きません';

  @override
  String get postShareExtTextOnly => '文字だけ';

  @override
  String get postShareExtShare => '共有する';

  @override
  String get postShareExternal => '他のアプリ';

  @override
  String get postThreadSortRelevance => '関連順';

  @override
  String get postThreadSortReactions => 'リアクション数';

  @override
  String get postThreadSortKeyword => 'キーワード順';

  @override
  String get postThreadSortDefault => 'デフォルト';

  @override
  String get postThreadModeRenotes => '引用(リノート)';

  @override
  String get postThreadModeRenotesShort => '引用';

  @override
  String get postThreadModeReplies => '返信';

  @override
  String get postThreadModeRepliesShort => '返信';

  @override
  String get postThreadModeReactions => 'リアクション';

  @override
  String get postThreadModeReactionsShort => 'リアクション';

  @override
  String get postThreadModeQuotes => '共有(引用ノート)';

  @override
  String get postThreadModeQuotesShort => '共有';

  @override
  String get postBookmarkClipTooltip => 'クリップに追加(長押し)';

  @override
  String get postBookmarkRemoveTooltip => 'ブックマークを外す(長押しでクリップへ)';

  @override
  String get postBookmarkAddTooltip => 'ブックマーク(長押しでクリップへ)';

  @override
  String get postBookmarkUnsupported => 'このサービスにはブックマークがありません。長押しでクリップに追加できます';

  @override
  String get postBookmarkRemoved => 'ブックマークを外しました';

  @override
  String get postBookmarkAdded => 'ブックマークしました';

  @override
  String postBookmarkError(String error) {
    return 'ブックマークできませんでした: $error';
  }

  @override
  String get postReactionsTitle => 'リアクション';

  @override
  String get postReactionsTabReplies => '返信';

  @override
  String get postReactionsTabQuotes => '引用';

  @override
  String get postReactionsTabReactions => 'リアクション';

  @override
  String get postReactionsTabShares => '共有';

  @override
  String get postReactionsBookmarkTooltip => 'ブックマーク';

  @override
  String get postRepliesEmpty => '返信はありません';

  @override
  String get postQuotesEmpty => '引用ノートはありません';

  @override
  String get postRepostersEmpty => 'リノート・引用はありません';

  @override
  String get postReactionsEmpty => 'リアクションはありません';

  @override
  String get postReactionsMine => 'あなた';

  @override
  String postDetailNotFoundOnAccount(String account) {
    return '$account ではこの投稿を見つけられませんでした';
  }

  @override
  String get postDetailTitle => '投稿';

  @override
  String get postDetailOpenedAccount => '開いたアカウント';

  @override
  String get postDetailNotFound => '投稿はありません';

  @override
  String get postReload => '再読み込み';

  @override
  String get postDetailShowReactions => 'リアクションを表示';

  @override
  String postDetailReadOnOrigin(String host) {
    return '元のサーバー($host)で読む';
  }

  @override
  String get postSelectionSearch => '検索';

  @override
  String get postSelectionShare => '共有';

  @override
  String get postSelectionSearchTimeline => '検索のタイムライン';

  @override
  String get postSelectionDiscoverContent => 'SNSサービスを探す: 投稿・画像から';

  @override
  String get postSelectionDiscoverPeople => 'SNSサービスを探す: 人から';

  @override
  String get postSelectionDiscoverAsk => 'SNSサービスを探す: RAiに聞く';

  @override
  String get postSelectionMuteWord => '単語ミュート';

  @override
  String get postSelectionMuteWordNotif => '単語通知ミュート';

  @override
  String postSelectionMutedWord(String word) {
    return '「$word」をミュートしました';
  }

  @override
  String postSelectionMutedWordNotif(String word) {
    return '「$word」を通知でミュートしました';
  }

  @override
  String get postDetailShowMore => 'さらに表示';

  @override
  String get postRenotesEmpty => 'リノートはありません';

  @override
  String get postShareAccountTooltip => '共有に使うアカウント';

  @override
  String get postShareAccountFixedTooltip => '受け取ったアカウントだけで共有できます';

  @override
  String get postShareSemantics => '共有';

  @override
  String get postShareContentCopied => '内容をコピーしました';

  @override
  String get postShareLinkCopied => 'リンクをコピーしました';

  @override
  String get postShareDmTitle => 'DM へ共有';

  @override
  String get postShareClose => '閉じる';

  @override
  String get postShareCancel => 'キャンセル';

  @override
  String get postShareDmNoRooms => 'DM の相手がいません';

  @override
  String postShareAstellShared(String room) {
    return '「$room」に共有しました';
  }

  @override
  String get postShareCopyContent => '内容をコピー';

  @override
  String get postShareCopyLink => 'リンクをコピー';

  @override
  String get postShareOtherAccount => '他のアカウントで共有';

  @override
  String get postSharePluginsHeader => 'プラグインに共有';

  @override
  String get postShareAstellTitle => 'ASTell に共有';

  @override
  String postShareAstellSubtitle(String room) {
    return '参加中のルーム「$room」へ投稿を流す';
  }

  @override
  String get postSharePluginsEmpty => '共有に対応したプラグインがここに並びます';

  @override
  String get postSharePluginsEmptyDetail =>
      'post.share を宣言したプラグイン(と参加中の ASTell)がここに並びます';

  @override
  String get postShareOtherHeader => 'その他';

  @override
  String get postShareDmSubtitle => '選んだアカウントの DM にリンクを送る';

  @override
  String get postShareAddCalendar => 'カレンダーに追加';

  @override
  String get postShareOpenBrowser => '外部ブラウザー';

  @override
  String get postMenuCopyLink => 'リンクをコピー';

  @override
  String get postMenuUnpin => '固定を外す';

  @override
  String get postMenuPin => '固定する';

  @override
  String get postMenuDetail => '詳細';

  @override
  String get postMenuShare => '共有';

  @override
  String get postMenuSelectText => 'テキストを選択';

  @override
  String get postSelectTextTitle => 'テキストを選択';

  @override
  String get postMenuEditActionBar => 'アクションバーを編集';

  @override
  String get postMenuUnfavorite => 'お気に入り解除';

  @override
  String get postMenuFavorite => 'お気に入り';

  @override
  String get postMenuAddToClip => 'クリップに追加';

  @override
  String get postMenuUnfollow => 'フォロー解除';

  @override
  String get postMenuFollow => 'フォロー';

  @override
  String get postMenuUnmute => 'ミュート解除';

  @override
  String get postMenuMute => 'ミュート';

  @override
  String get postMenuUnblock => 'ブロック解除';

  @override
  String get postMenuBlock => 'ブロック';

  @override
  String get postMenuReport => '報告';

  @override
  String get postMenuDelete => '削除';

  @override
  String postBlockConfirmTitle(String name) {
    return '$name をブロックしますか？';
  }

  @override
  String get postCancel => 'キャンセル';

  @override
  String get postReportConfirmTitle => 'この投稿を報告しますか？';

  @override
  String get postReportConfirmMessage => 'サーバー管理者に報告します。';

  @override
  String get postDeleteConfirmTitle => '投稿を削除しますか？';

  @override
  String get postDeleteConfirmMessage => 'この操作は取り消せません。';

  @override
  String postSaveMediaLabel(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'video': '動画を保存',
      'other': '画像を保存',
    });
    return '$_temp0';
  }

  @override
  String postSaveDestinationTitle(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'video': '動画の保存先',
      'other': '画像の保存先',
    });
    return '$_temp0';
  }

  @override
  String get postSaveToPhotosSubtitle => 'アルバム「RASQ」に入ります';

  @override
  String get postSaveToFilesIosSubtitle =>
      '「ファイル」App の このiPad(このiPhone)› RASQ › 保存';

  @override
  String get postSaveToFilesSubtitle => '保存する場所を選びます';

  @override
  String get postSaveRememberTitle => '次からもこの保存先にする';

  @override
  String get postSaveRememberSubtitle => '設定 → アプリの外観 →「画像・動画の保存先」で変えられます';

  @override
  String postSaveFailed(String kind, String error) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'video': '動画を保存できませんでした: $error',
      'other': '画像を保存できませんでした: $error',
    });
    return '$_temp0';
  }

  @override
  String get postShareExtChecking => '使用・転載禁止の表記が無いか確かめています…';

  @override
  String get postShareExtProhibited =>
      'プロフィールか固定投稿に使用・転載禁止の表記があるため、画像付きでは共有できません。文字だけなら共有できます。';

  @override
  String get postShareExtUnknown =>
      '使用・転載禁止の表記を確かめられなかったため、画像付きでは共有できません。文字だけなら共有できます。';

  @override
  String get postShareExtRecheck => 'もう一度確かめる';

  @override
  String postShareExtTextOnlyLink(String url) {
    return '文字だけのときのリンク: $url';
  }

  @override
  String get postOpenLinkTitle => '共有されたリンク';

  @override
  String get postOpenLinkLoading => 'RASQ で開いています…';

  @override
  String get postOpenLinkNoAccount =>
      'このリンクを RASQ で開けませんでした(対応するアカウントが無いか、投稿が見つかりません)。';

  @override
  String get postOpenLinkInvalid => 'このリンクは正しい形ではありません。';

  @override
  String get postOpenLinkApp => 'アプリで開く';

  @override
  String postOpenLinkOriginal(String host) {
    return '$host で開く';
  }

  @override
  String get postOpenLinkAuto => '次からも自動でアプリで開く';

  @override
  String postRenoteMenuProfile(String name) {
    return '$name さんのページ';
  }

  @override
  String get postRenoteMenuReport => 'このリノートを報告';

  @override
  String postRenoteReportTitle(String name) {
    return '$name さんのリノートを報告しますか?';
  }

  @override
  String get postRenoteReported => '報告しました';

  @override
  String get postContentMenuTitleEmoji => '絵文字';

  @override
  String get postContentMenuTitleCode => 'コード';

  @override
  String get postContentMenuQuote => '引用(Markdown で投稿へ)';

  @override
  String get postContentMenuCopy => '内容をコピー';

  @override
  String get postContentMenuCopied => 'コピーしました';

  @override
  String get postContentMenuAddPreset => '既定の絵文字に追加';

  @override
  String postContentMenuAddedPreset(String emoji) {
    return '$emoji を既定の絵文字に追加しました';
  }

  @override
  String get postContentMenuEmojiDetail => '絵文字の詳細を表示';

  @override
  String postContentMenuEmojiServer(String host) {
    return '$host の絵文字';
  }

  @override
  String get postContentMenuEmojiUnicode => 'Unicode の絵文字';

  @override
  String get postContentMenuShare => '共有';

  @override
  String get postShareExtPromo => '宣伝文を帯に入れる';

  @override
  String get postShareExtPromoCaption =>
      '対応している SNS のアイコンと「ばらばらのSNSを、ひとつの広場に。」を画像の帯に足します';

  @override
  String get postShareExtPromoText => 'ばらばらのSNSを、ひとつの広場に。';

  @override
  String get profileEditTitle => 'プロフィールの更新';

  @override
  String get profileEditSave => '決定';

  @override
  String get profileEditNotLoggedIn => 'RASQ アカウントにログインしていません。';

  @override
  String get profileEditBannerRemove => 'バナーを外す';

  @override
  String get profileEditBannerPick => 'バナーを選ぶ';

  @override
  String get profileEditAvatarPick => 'アイコンを選ぶ';

  @override
  String get profileEditAvatarRemove => 'アイコンを外す';

  @override
  String get profileEditPickImage => '画像を選択';

  @override
  String get profileEditNameHint => '名前を入力..';

  @override
  String get profileEditBirthdayHint => '誕生日 (YYYY-MM-DD / MM-DD)';

  @override
  String get profileEditBirthdayHintSns => '誕生日 (YYYY-MM-DD)';

  @override
  String get profileEditHandleLabel => 'ハンドル(@ なし、a-z 0-9 _、3〜32 文字)';

  @override
  String get profileEditBioLabel => '自己紹介';

  @override
  String get profileEditBioHint => '自己紹介(500 文字まで)';

  @override
  String get profileEditLocationLabel => '場所';

  @override
  String get profileEditLinksLabel => 'リンク';

  @override
  String get profileEditLinkRemove => '削除';

  @override
  String get profileEditLinkCaptionHint => 'キャプション';

  @override
  String get profileEditLinkAdd => '追加';

  @override
  String get profileEditReload => '再読み込み';

  @override
  String get profileEditSnsTilesLabel => 'アカウントページに出す SNS アカウント';

  @override
  String get profileEditSnsTilesCaption =>
      '「自動」では、鍵アカウントなどは出しません。薄いタイルは、いま出ていないものです。';

  @override
  String get profileEditSnsTilesCaptionDetail =>
      '「自動」は、鍵アカウントと、直近の投稿の公開範囲がフォロワーのみに寄っているアカウントを出しません。薄いタイルは、いまは出ていないものです。変更はすぐ反映されます。';

  @override
  String profileEditSnsTileAuto(String state) {
    return '自動($state)';
  }

  @override
  String get profileEditSnsTileShown => '表示';

  @override
  String get profileEditSnsTileHidden => '非表示';

  @override
  String profileEditVerified(String method) {
    return '持ち主を確認済み($method)';
  }

  @override
  String get profileEditVerify => '持ち主を確認';

  @override
  String get profileEditShowOnSnsLabel => 'SNS のプロフィール';

  @override
  String get profileEditShowOnSnsTitle => 'SNS のプロフィールにも、つないだアカウントを出す';

  @override
  String get profileEditShowOnSnsSubtitle =>
      'RASQ で誰かがあなたの SNS のプロフィールを見たとき、つないだアカウントを出します。';

  @override
  String get profileEditShowOnSnsDetail =>
      'アプリで誰かがあなたの SNS のプロフィールを見たとき、この RASQ アカウントと、アカウントページに出しているほかのアカウントを出します。自己紹介に書いてあるものは重ねて出しません。変更はすぐ反映されます。';

  @override
  String get profileEditKeybaseConnect => 'Keybase をつなぐ';

  @override
  String get profileEditKeybaseConnectSubtitle =>
      'Keybase で本人確認して、アカウントページに出します';

  @override
  String get profileEditKeybaseLinkedSubtitle => '確認済み。アカウントページに出ます';

  @override
  String get profileEditNotice =>
      'プロフィールは、公開ページとストアのレビューに出ます。メールとパスワードは「セキュリティ」から。';

  @override
  String get profileEditNoticeDetail =>
      'プロフィールは、RASQ の公開ページとストアのレビューに出ます。画像はサーバーで縮めて保存し直します(位置情報などは残りません)。メールアドレスとパスワードは「セキュリティ」から。';

  @override
  String get profileEditErrorHandleTaken => 'そのハンドルは使われています';

  @override
  String get profileEditErrorHandle => 'ハンドルは 3〜32 文字の a-z 0-9 _ にしてください';

  @override
  String get profileEditErrorBirthday => '誕生日は YYYY-MM-DD か MM-DD の形で入れてください';

  @override
  String get profileEditErrorLink =>
      'リンクは、キャプション(40 文字まで)と http(s) の URL の組にしてください(8 組まで)';

  @override
  String get profileEditErrorImage =>
      'その画像は使えません(PNG / JPEG / WebP / GIF、8 MiB まで)';

  @override
  String get profileEditErrorBio => '自己紹介は 500 文字までです';

  @override
  String get profileEditErrorLocation => '場所は 60 文字までです';

  @override
  String profileEditErrorFailed(String message) {
    return '更新に失敗しました: $message';
  }

  @override
  String get profileEditSnsPostsWithdrawn => '預けた鍵と、取ってきた投稿を消しました';

  @override
  String profileEditSnsPostsWithdrawFailed(String message) {
    return '消せませんでした: $message';
  }

  @override
  String get profileEditSnsPostsNoLogin => 'この端末に、そのアカウントのログインがありません';

  @override
  String get profileEditSnsPostsNoDid => 'このアカウントの DID が分かりません。ログインし直してください';

  @override
  String get profileEditSnsPostsBlueskyConsentTitle =>
      'Bluesky の投稿をアカウントページに出します';

  @override
  String profileEditSnsPostsBlueskyConsentMessage(String account) {
    return '$account の投稿を Bluesky の公開 API から取得し、**RASQ のアカウントページで誰でも見られる状態**にします。\n\n・返信とリポストは取り込みません。\n・**ログインの鍵(アプリパスワード等)は預けません**。サーバーに渡すのは DID とハンドルのみです。\n・持ち主確認済みのアカウントのみ利用できます。\n・スイッチを切ると、取得した投稿はすぐ削除されます。';
  }

  @override
  String get profileEditSnsPostsAgreeShow => '同意して出す';

  @override
  String get profileEditCancel => 'やめる';

  @override
  String get profileEditSnsPostsTokenConsentTitle => 'ログインの鍵を RASQ に預けます';

  @override
  String profileEditSnsPostsTokenConsentMessage(String account) {
    return '$account の投稿を表示するため、この SNS の**アクセストークンを RASQ サーバーに預けます**。\n\n・「公開」と「ホーム(未収載)」の投稿が **RASQ のアカウントページで誰でも見られる状態**になります(「ホーム」もフォロワー限定ではありません。フォロワー限定・DM・ローカルのみ等は対象外)。\n・トークンは投稿の取得にのみ使い、投稿やフォロー等の操作には使いません。\n・トークンはサーバー側で暗号化して保存します(RASQ サーバーは復号できます)。外部へは返しません。\n・スイッチを切ると、トークンと取得済み投稿はすぐ削除されます。\n\n※アカウント操作権限が含まれるため、必要に応じて SNS 側の設定からいつでも無効化できます。';
  }

  @override
  String get profileEditSnsPostsAgreeDeposit => '同意して預ける';

  @override
  String profileEditSnsPostsFetched(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の投稿を取ってきました',
    );
    return '$_temp0';
  }

  @override
  String profileEditSnsPostsFetchFailed(String error) {
    return '預けましたが、投稿を取れませんでした($error)';
  }

  @override
  String get profileEditSnsPostsUnsupported => 'このサーバーでは、まだ使えません';

  @override
  String get profileEditSnsPostsVerifyFirst => '先に、このアカウントの「持ち主の確認」を済ませてください';

  @override
  String profileEditSnsPostsDepositFailed(String message) {
    return '預けられませんでした: $message';
  }

  @override
  String get profileEditSnsPostsSwitchTitle => '投稿もアカウントページに出す';

  @override
  String profileEditSnsPostsFetchError(String error) {
    return '取得に失敗しています: $error';
  }

  @override
  String profileEditSnsPostsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件(公開 / ホームの投稿。30 分ごとに更新)',
    );
    return '$_temp0';
  }

  @override
  String get profileEditSnsPostsBlueskySubtitle =>
      'RASQ のサーバーが Bluesky の公開の投稿を読みます(鍵は預けません)';

  @override
  String get profileEditSnsPostsTokenSubtitle =>
      'SNS のログインの鍵を RASQ に預けます(入れるときに確認が出ます)';

  @override
  String get profileEditSnsPostsCollectionsTitle => 'この鍵を RASQ リストにも使う';

  @override
  String get profileEditSnsPostsCollectionsSubtitle =>
      '開いた RASQ リストの取得と、見られるかの確認に使います';

  @override
  String get profileEditSnsPostsCollectionsDetail =>
      'RASQ リスト・クリップを開いたとき、この鍵で SNS に「リストの人をフォローしているか」を問い合わせ、中の人の公開の投稿を取りに行く。投稿の表示のために預けた鍵とは別の目的なので、別に選ぶ(既定はオフ、選ぶ / やめるは同意の記録に残る)。';

  @override
  String get profileEditSnsPostsCollectionsConsentTitle =>
      '預けた鍵を RASQ リストにも使います';

  @override
  String get profileEditSnsPostsCollectionsConsentMessage =>
      '預けたアクセストークンを、以下の用途にも使います。\n\n・RASQ リストやクリップを開いた際のフォロー状況の確認\n・リスト内の人の公開・ホーム投稿の取得\n\n投稿やフォロー等の操作には使いません。スイッチを切るとすぐ停止します。';

  @override
  String get profileEditSnsPostsCollectionsAgree => '同意して使う';

  @override
  String get profileEditSnsKeyTitle => 'この SNS の鍵を RASQ で使う';

  @override
  String get profileEditSnsKeySubtitle =>
      'アカウントページの投稿と RASQ リストに使います(入れるときに確認が出ます)';

  @override
  String get profileEditSnsKeyConsentTitle => 'ログインの鍵を RASQ で使います';

  @override
  String profileEditSnsKeyConsentMessage(String account) {
    return '$account のログインの鍵を RASQ サーバーに預け、次の 2 つに使います。\n\n・公開とホームの投稿を、RASQ のアカウントページで誰でも見られるようにする\n・RASQ リスト / クリップを開いたとき、フォローの確認と公開の投稿の取得\n\nサーバーは鍵を復号して使います。スイッチを切ると、預けた鍵と取った投稿を消します。';
  }

  @override
  String profileEditSnsPostsCollectionsFailed(String message) {
    return '変えられませんでした: $message';
  }

  @override
  String get profileEditAvatarChange => 'アイコンの変更';

  @override
  String get profileEditAvatarEmbedTheme => 'アイコンにテーマを埋め込む';

  @override
  String get profileEditBannerChange => 'ヘッダーを変更';

  @override
  String get profileOwnershipWhereMisskey =>
      '自己紹介か、プロフィールの「追加情報」のどれかに貼って、保存してください。';

  @override
  String get profileOwnershipWhereMastodon =>
      '自己紹介か、プロフィールの「補足情報」のどれかに貼って、保存してください。';

  @override
  String get profileOwnershipWhereBluesky => '自己紹介(プロフィールの説明)に貼って、保存してください。';

  @override
  String get profileOwnershipWhereFields => '自己紹介か、プロフィールの項目のどれかに貼って、保存してください。';

  @override
  String get profileOwnershipWhereBio => '自己紹介に貼って、保存してください。';

  @override
  String get profileOwnershipErrorNotLinked =>
      'この SNS アカウントは、RASQ アカウントにつながっていません';

  @override
  String get profileOwnershipErrorUnsupported => 'この SNS は、まだ持ち主の確認に対応していません';

  @override
  String get profileOwnershipErrorTooMany => '試行回数が多すぎます。しばらくしてからお試しください';

  @override
  String get profileOwnershipErrorNotStarted =>
      '確認用の文が未作成か期限切れです。「確認の文を作る」からやり直してください';

  @override
  String get profileOwnershipErrorCodeNotFound =>
      'プロフィールに確認用の文が見つかりません。保存済みか公開設定を確かめてください(反映に少し時間がかかる場合があります)';

  @override
  String get profileOwnershipErrorProfileNotFound =>
      'その SNS アカウントの公開のプロフィールが見つかりませんでした';

  @override
  String get profileOwnershipErrorReadFailed =>
      'プロフィールを読めませんでした。しばらくしてからお試しください';

  @override
  String profileOwnershipErrorFailed(String message) {
    return '確認できませんでした: $message';
  }

  @override
  String get profileOwnershipKeybaseErrorUsername =>
      'Keybase のユーザー名(英小文字・数字・_、2〜16 文字)を入れてください';

  @override
  String get profileOwnershipKeybaseErrorSignature =>
      '署名を読めませんでした。BEGIN KEYBASE SALTPACK SIGNED MESSAGE から END KEYBASE SALTPACK SIGNED MESSAGE. までをそのまま貼り付けてください';

  @override
  String get profileOwnershipKeybaseErrorStatement =>
      '署名した文が違います。上のコマンドを、そのまま使ってください';

  @override
  String get profileOwnershipKeybaseErrorKey => 'その Keybase のユーザーの鍵で署名されていません';

  @override
  String get profileOwnershipKeybaseErrorNoUser =>
      'その Keybase のユーザーは見つかりませんでした';

  @override
  String get profileOwnershipKeybaseErrorOtherAccount =>
      'その Keybase は、別の RASQ アカウントにつながっています';

  @override
  String get profileOwnershipKeybaseErrorExpired =>
      '文の期限切れか未作成です。「署名する文を作る」からやり直してください';

  @override
  String get profileOwnershipKeybaseErrorUnreachable =>
      'Keybase に接続できませんでした。しばらくしてからお試しください';

  @override
  String profileOwnershipKeybaseErrorFailed(String message) {
    return '確かめられませんでした: $message';
  }

  @override
  String get profileOwnershipVerifyTitle => '持ち主を確認';

  @override
  String get profileOwnershipNotLinked => 'この SNS アカウントは、RASQ アカウントにつながっていません。';

  @override
  String profileOwnershipVerified(String method) {
    return '確認済み($method)';
  }

  @override
  String get profileOwnershipJustVerified =>
      '確認できました。プロフィールに貼った文は、もう消してかまいません。';

  @override
  String get profileOwnershipVerifiedCaption =>
      'アカウントページと SNS のプロフィールに、確認済みの印が付きます。';

  @override
  String get profileOwnershipVerifiedCaptionDetail =>
      'アカウントページと、SNS のプロフィールに出る RASQ アカウントの欄に、確認済みの印が付きます。この SNS アカウントを外すまで続きます。';

  @override
  String get profileOwnershipUnsupportedKind =>
      'この SNS は、まだ本人確認に対応していません(Misskey / Mastodon / Bluesky のみ)。';

  @override
  String get profileOwnershipIntro =>
      'この SNS アカウントがあなたのものか確かめます。プロフィールに確認の文を一時的に貼ってください。';

  @override
  String get profileOwnershipIntroDetail =>
      'この SNS アカウントが、あなたのものかを確かめます。確認の文をその SNS のプロフィールに一時的に貼ってもらい、RASQ がその公開のプロフィールを読んで確かめます。';

  @override
  String get profileOwnershipEffect => '確かめると、確認済みの印が付きます。';

  @override
  String get profileOwnershipEffectDetail =>
      '確かめると、アカウントページと SNS のプロフィールの RASQ アカウントの欄に、確認済みの印が付きます。同じ SNS アカウントをほかの人がつないでいても、確認した人が優先されます。';

  @override
  String get profileOwnershipStart => '確認の文を作る';

  @override
  String get profileOwnershipStep1 => '1. この文をコピーする';

  @override
  String get profileOwnershipCopied => '確認の文をコピーしました';

  @override
  String get profileOwnershipCopy => 'コピー';

  @override
  String profileOwnershipValidUntil(String time) {
    return '$time まで有効';
  }

  @override
  String get profileOwnershipStep2 => '2. その SNS のプロフィールに貼る';

  @override
  String get profileOwnershipNoRewrite =>
      'RASQ からプロフィールを書き換えることはしません。その SNS で、ご自分で貼ってください。';

  @override
  String get profileOwnershipStep3 => '3. 貼ったら「確認する」';

  @override
  String get profileOwnershipCheck => '確認する';

  @override
  String get profileOwnershipRestart => '文を作り直す';

  @override
  String get profileOwnershipKeybaseNoLinks =>
      'Keybase の証明に、つないでいる SNS アカウントはありませんでした。';

  @override
  String profileOwnershipKeybaseLinksVerified(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Keybase の証明で、つないでいる SNS アカウント $count 件も確認済みになりました。',
    );
    return '$_temp0';
  }

  @override
  String profileOwnershipKeybaseLinked(String username, String links) {
    return '@$username をつなぎました。$links';
  }

  @override
  String get profileOwnershipKeybaseUnlinked =>
      'Keybase を外しました。Keybase の証明で確認していた SNS アカウントは、未確認に戻ります。';

  @override
  String profileOwnershipKeybaseVerifiedAt(String time) {
    return '$time に確認';
  }

  @override
  String profileOwnershipKeybaseCaption(String username) {
    return 'アカウントページに「Keybase: @$username」が出ます。';
  }

  @override
  String profileOwnershipKeybaseCaptionDetail(String username) {
    return 'アカウントページに「Keybase: @$username」が出ます。Keybase で Mastodon などの証明を足したら、「証明を読み直す」で、つないでいる SNS アカウントも確認済みになります。';
  }

  @override
  String get profileOwnershipKeybaseRefresh => '証明を読み直す';

  @override
  String get profileOwnershipKeybaseUnlink => 'Keybase を外す';

  @override
  String get profileOwnershipKeybaseIntro =>
      'Keybase で署名して、この RASQ アカウントとつなぎます。つないだ Keybase は公開されます。';

  @override
  String get profileOwnershipKeybaseIntroDetail =>
      'Keybase のアカウントで署名して、この RASQ アカウントとつなぎます。つないだ Keybase は、アカウントページに出ます(Keybase のプロフィールと同じく公開です)。';

  @override
  String get profileOwnershipKeybaseUsername => 'Keybase のユーザー名';

  @override
  String get profileOwnershipKeybaseStart => '署名する文を作る';

  @override
  String get profileOwnershipKeybaseStep1 => '1. Keybase が入っている端末で、このコマンドを実行する';

  @override
  String get profileOwnershipKeybaseCopied => 'コマンドをコピーしました';

  @override
  String profileOwnershipKeybaseStatement(String statement) {
    return '署名する文: $statement';
  }

  @override
  String get profileOwnershipKeybaseStep2 =>
      '2. 出てきた署名を、BEGIN から END … MESSAGE. まで貼る';

  @override
  String get profileOwnershipKeybaseVerify => '確かめる';

  @override
  String profilePagePostLimit(int limit) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other: '投稿は $limit 件までです。古い投稿を消してから投稿してください',
    );
    return '$_temp0';
  }

  @override
  String get profilePageEdit => '編集';

  @override
  String get profilePageCompose => 'RASQ に投稿';

  @override
  String profilePageNotFound(String handle) {
    return '@$handle という RASQ アカウントはありません';
  }

  @override
  String profilePageLoadFailed(String message) {
    return '読み込めませんでした: $message';
  }

  @override
  String get profilePageLoadFailedShort => '読み込めませんでした。';

  @override
  String get profilePageTabPosts => '投稿';

  @override
  String get profilePageTabMedia => 'メディア';

  @override
  String get profilePageTabPages => 'ページ';

  @override
  String get profilePageTabLists => 'リスト';

  @override
  String get profilePageTabClips => 'クリップ';

  @override
  String get profilePageTabPlugins => 'プラグイン';

  @override
  String get profilePageTabReviews => 'レビュー';

  @override
  String get profilePageTileNoDestination => 'このアカウントの行き先が分かりません';

  @override
  String profilePageOpenFailed(String url) {
    return '開けませんでした: $url';
  }

  @override
  String get profilePageListsEmptyMine => '公開した RASQ リストがここに出ます(リストの画面から作れます)。';

  @override
  String get profilePageClipsEmptyMine =>
      '公開した RASQ クリップがここに出ます(クリップのページの「公開する」)。';

  @override
  String get profilePageListsEmpty => '公開しているリストはありません。';

  @override
  String get profilePageClipsEmpty => '公開しているクリップはありません。';

  @override
  String profilePageSince(String date) {
    return '$dateから';
  }

  @override
  String profilePagePinLimit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '固定できるのは $count 件までです',
    );
    return '$_temp0';
  }

  @override
  String profilePagePinFailed(String message) {
    return '固定できませんでした: $message';
  }

  @override
  String get profilePagePinned => '固定された投稿';

  @override
  String profilePagePostsNote(int limit, int used) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other:
          'RASQ の投稿は $limit 件までです($used / $limit)。SNS の投稿は、ログインの鍵を預けると一緒に出ます。',
    );
    return '$_temp0';
  }

  @override
  String profilePagePostsNoteDetail(int limit, int used) {
    String _temp0 = intl.Intl.pluralLogic(
      limit,
      locale: localeName,
      other:
          'RASQ アカウントとしての投稿は、いまは $limit 件までです($used / $limit)。SNS アカウントの投稿は、そのアカウントのアクセストークンを RASQ に預けると、ここに一緒に出ます。',
    );
    return '$_temp0';
  }

  @override
  String get profilePageSnsHintTitle => 'つないだ SNS アカウントの投稿は、まだここに出ていません。';

  @override
  String get profilePageSnsHint => 'プロフィール編集で「投稿もアカウントページに出す」を入れると、ここに出ます。';

  @override
  String get profilePageSnsHintDetail =>
      'プロフィール編集の「アカウントページに出す SNS アカウント」で、アカウントごとに「投稿もアカウントページに出す」を入れると(その SNS のアクセストークンを RASQ に預けます)、公開 / ホームの投稿がここに出ます。';

  @override
  String get profilePageSnsHintOpen => 'SNS の投稿を出す設定へ';

  @override
  String get profilePageNoPostsYet => '投稿はまだありません。';

  @override
  String get profilePageNoMediaYet => 'メディアはまだありません。';

  @override
  String get profilePageNoReviewsYet => 'レビューはまだありません。';

  @override
  String get profilePageNoPluginsPublished => '公開したプラグインはありません。';

  @override
  String get profilePageImageUrlMissing => '画像の URL が返りませんでした';

  @override
  String get profilePageNotConnected => 'RASQ のサーバーにつないでいません';

  @override
  String get profilePagePackageTypeLabel => 'プラグイン(.rspkg / .rasqpkg)';

  @override
  String get profilePageImage => '画像';

  @override
  String profilePageImageAlt(String alt) {
    return '(画像: $alt)';
  }

  @override
  String get profilePageMdFallbackTitle => 'ページ';

  @override
  String get profilePageMdLoadFailed => 'ページを読めませんでした';

  @override
  String get profilePageMdToolBold => '太字';

  @override
  String get profilePageMdToolHeading => '見出し';

  @override
  String get profilePageMdToolBullet => '箇条書き';

  @override
  String get profilePageMdToolLink => 'リンク';

  @override
  String get profilePageMdToolCenter => '中央';

  @override
  String get profilePageMdToolBig => '大きく';

  @override
  String get profilePageMdToolSmall => '小さく';

  @override
  String get profilePageMdToolSpin => '回転';

  @override
  String get profilePageMdToolJump => '跳ねる';

  @override
  String get profilePageMdToolColor => '色';

  @override
  String get profilePageMdToolRainbow => '虹';

  @override
  String get profilePageMdToolRuby => 'ルビ';

  @override
  String get profilePageMdToolRubyReading => 'よみ';

  @override
  String profilePageImageUploadFailed(String error) {
    return '画像を上げられませんでした: $error';
  }

  @override
  String get profilePageMdTitleRequired => 'タイトルを入れてください';

  @override
  String get profilePageMdLoginToPublish => 'RASQ アカウントにログインすると公開できます';

  @override
  String get profilePageMdPublished => '公開しました';

  @override
  String profilePageMdPublishFailed(String error) {
    return '公開できませんでした: $error';
  }

  @override
  String get profilePageMdDeleteTitle => 'ページを削除';

  @override
  String get profilePageMdDeleteDraft => '下書きを削除します。';

  @override
  String get profilePageMdDeletePublished => '公開したページと下書きを削除します。元に戻せません。';

  @override
  String get profilePageDeleteConfirm => '削除する';

  @override
  String get profilePageCancel => 'キャンセル';

  @override
  String profilePageMdDeleteFailed(String error) {
    return '削除できませんでした: $error';
  }

  @override
  String get profilePageMdEditTitle => 'ページを編集';

  @override
  String get profilePageMdDelete => '削除';

  @override
  String get profilePageMdWrite => '書く';

  @override
  String get profilePageMdPreview => 'プレビュー';

  @override
  String get profilePageMdPublish => '公開';

  @override
  String get profilePageMdTitleHint => 'タイトル';

  @override
  String get profilePageMdBodyHint =>
      'Markdown で書きます。@メンション / #ハッシュタグ / :絵文字: / <center> などの MFM のタグも使えます';

  @override
  String get profilePageMdDraftCaption => '下書きはこの端末に残ります。「公開」で RASQ のページに出します';

  @override
  String get profilePageRasqAccount => 'RASQ アカウント';

  @override
  String get profilePageAccounts => 'アカウント';

  @override
  String profilePageAccountPreview(String name) {
    return '$name のアカウント';
  }

  @override
  String get profilePageAccountPreviewEmpty => 'ほかのアカウントは見つかりませんでした';

  @override
  String profilePageViewingVerified(String method) {
    return 'このアカウントの持ち主を確認済み($method)';
  }

  @override
  String get profilePageVerifiedSemantics => '持ち主を確認済み';

  @override
  String get profilePageLinkDestination => 'リンクの開き方';

  @override
  String get profilePageLinkInAppBrowser => 'アプリ内ブラウザで開く';

  @override
  String get profilePageLinkAccounts => 'アカウントを選んでアクセス';

  @override
  String get profilePageLinkUnavailable => 'この方法では開けません';

  @override
  String get profilePageLinkExternalBrowser => 'Webブラウザで開く';

  @override
  String get profilePageHiddenFollowing => 'このユーザーは、フォローを非公開にしています';

  @override
  String get profilePageHiddenFollowers => 'このユーザーは、フォロワーを非公開にしています';

  @override
  String get profilePageHiddenFollowingFollowersOnly =>
      'このユーザーは、フォローをフォロワーにだけ公開しています';

  @override
  String get profilePageHiddenFollowersFollowersOnly =>
      'このユーザーは、フォロワーをフォロワーにだけ公開しています';

  @override
  String get profilePageHiddenFollowingMisskey =>
      'Misskey ではフォローリストを非公開にすることができます。';

  @override
  String get profilePageHiddenFollowersMisskey =>
      'Misskey ではフォロワーリストを非公開にすることができます。';

  @override
  String get profilePageHiddenFollowSettings => '設定へ移動';

  @override
  String get profilePageMenuSendLink => 'リンクを送る';

  @override
  String get profilePageMenuSendDm => 'DM で送る';

  @override
  String get profilePageMenuSendCompose => '投稿に貼る';

  @override
  String get profilePageMenuLinkCopied => 'リンクをコピーしました';

  @override
  String get profilePageReload => '再読み込み';

  @override
  String get profilePageFollow => 'フォロー';

  @override
  String get profilePageFollowing => 'フォロー中';

  @override
  String profilePageFollowFailed(String message) {
    return 'フォローを変えられませんでした: $message';
  }

  @override
  String profilePageMenuServerInfoOf(String server) {
    return 'サーバー情報($server)';
  }

  @override
  String get profilePageBroad => 'ブロードする';

  @override
  String get profilePostLoginToUse => 'RASQ アカウントにログインすると使えます';

  @override
  String get profilePostLoginToReply => 'RASQ アカウントにログインすると返信できます';

  @override
  String get profilePostLoginToRebroad => 'RASQ アカウントにログインするとリブロードできます';

  @override
  String get profilePostLoginToQueue => 'RASQ アカウントにログインするとキューできます';

  @override
  String get profilePostErrorInstallPack => 'このパックをストアからインストールすると、この絵でキューできます';

  @override
  String get profilePostErrorForbidden => 'この投稿には操作できません';

  @override
  String get profilePostErrorRebroadLimit => 'この投稿は、これ以上リブロードできません';

  @override
  String get profilePostErrorReplyLimit => '返信は 100 件までです。古い返信を消してください';

  @override
  String get profilePostErrorGone => 'この投稿 / 絵は、もうありません';

  @override
  String profilePostErrorFailed(String message) {
    return '失敗しました: $message';
  }

  @override
  String get profilePostMenuReactions => 'リアクションを表示';

  @override
  String get profilePostMenuCopyLink => 'リンクをコピー';

  @override
  String get profilePostMenuOpenBrowser => 'ブラウザで開く';

  @override
  String get profilePostMenuEditActions => 'アクションバーを編集';

  @override
  String get profilePostMenuUnpin => '固定を外す';

  @override
  String get profilePostMenuPin => '固定する';

  @override
  String get profilePostMenuDelete => '削除';

  @override
  String get profilePostLinkCopied => 'リンクをコピーしました';

  @override
  String get profilePostDeleteTitle => '投稿を削除';

  @override
  String get profilePostDeleteMessage => 'この投稿と、付いている画像を削除します。元に戻せません。';

  @override
  String get profilePostDeleteConfirm => '削除する';

  @override
  String get profilePostCancel => 'キャンセル';

  @override
  String get profilePostQuoteUnavailable => '引用元の投稿は見られません';

  @override
  String get profilePostReply => '返信';

  @override
  String get profilePostRebroad => 'リブロード';

  @override
  String get profilePostRebroadUndo => 'リブロードを取り消す';

  @override
  String get profilePostQuote => '引用';

  @override
  String get profilePostQueue => 'キュー';

  @override
  String get profilePostLike => 'いいね';

  @override
  String get profilePostQuoteFollowersOnly => 'フォロワー限定の投稿は引用できません';

  @override
  String profilePostRebroadedBy(String name) {
    return '$name がリブロード';
  }

  @override
  String get profilePostReplyToDeleted => '削除された投稿への返信';

  @override
  String get profilePostShare => '共有';

  @override
  String get profilePostCwHide => '隠す';

  @override
  String get profilePostCwShow => 'もっと見る';

  @override
  String get profilePostNoPacksTitle => 'アセットパックがありません';

  @override
  String get profilePostNoPacksMessage => 'キューは、ストアで入れたアセットパックの絵でするリアクションです。';

  @override
  String get profilePostNoPacksStore => 'ストアで探す';

  @override
  String get profilePostClose => '閉じる';

  @override
  String profilePostOverlayQueueTooltip(String label) {
    return '$label(長押しで絵を選ぶ)';
  }

  @override
  String get profilePostMenu => 'メニュー';

  @override
  String get profilePostTitle => '投稿';

  @override
  String get profilePostGone => 'この投稿は、もうありません';

  @override
  String profilePostLoadFailed(String message) {
    return '読み込めませんでした: $message';
  }

  @override
  String get profilePostParentDeleted => '元の投稿は削除されています。';

  @override
  String profilePostRepliesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '返信 $count',
    );
    return '$_temp0';
  }

  @override
  String get profilePostNoRepliesYet => '返信はまだありません。';

  @override
  String get profilePostNoReplies => '返信はありません';

  @override
  String get profilePostNoRebroads => 'リブロードはありません';

  @override
  String get profilePostNoQuotes => '引用はありません';

  @override
  String get profilePostNoQueues => 'キューはありません';

  @override
  String get profilePostReactionsTitle => 'リアクション';

  @override
  String get profilePostYou => 'あなた';

  @override
  String get profilePostErrorVoted => 'すでに投票しています';

  @override
  String get profilePostArchiveTitle => '過去の投稿のアーカイブ';

  @override
  String get profilePostArchiveMenu => '過去の投稿のアーカイブ';

  @override
  String get profilePostArchiveExport => '書き出して保存';

  @override
  String get profilePostArchiveExporting => '書き出しています…';

  @override
  String get profilePostArchiveExportHint =>
      'RASQ の自分の投稿をぜんぶ(返信・アーカイブしたものも)、画像と一緒に 1 つの zip にまとめます。posts.html はブラウザでそのまま読めます。';

  @override
  String profilePostArchiveExportFailed(String error) {
    return '書き出せませんでした: $error';
  }

  @override
  String get profilePostArchiveBefore => '古い投稿を非表示にして取っておく…';

  @override
  String get profilePostArchiveHideHint =>
      'アーカイブした投稿は、自分だけが見られます(消えません・いつでも戻せます)。1 件ずつは投稿の「…」からも。';

  @override
  String profilePostArchiveBeforeDays(int days) {
    return '$days 日より前の投稿をアーカイブ';
  }

  @override
  String get profilePostArchiveBeforeMessage =>
      'ほかの人からは見えなくなります(返信も含む)。消えはせず、ここからいつでも戻せます。';

  @override
  String get profilePostArchiveConfirm => 'アーカイブ';

  @override
  String profilePostArchiveDone(int count) {
    return '$count 件をアーカイブしました';
  }

  @override
  String get profilePostArchiveListTitle => 'アーカイブした投稿';

  @override
  String get profilePostArchiveEmpty => 'アーカイブした投稿はありません';

  @override
  String get profilePostArchiveMore => 'もっと見る';

  @override
  String get profilePostMenuArchive => 'アーカイブ(自分だけに見える)';

  @override
  String get profilePostMenuUnarchive => 'アーカイブから戻す';

  @override
  String get quickPickEmojiTitle => 'すぐ選べる絵文字';

  @override
  String get quickPickEmojiMore => 'その他の絵文字';

  @override
  String get quickPickSettingsCaption =>
      'リアクションや絵文字ボタンを長押しすると、登録済みと最近使った絵文字が並びます。そのまま指を滑らせて離すと選択でき、動かさずに離すとパネルが開いたままタップで選べます。';

  @override
  String get quickPickSettingsAdd => '絵文字を追加';

  @override
  String get quickPickSettingsReset => '既定に戻す';

  @override
  String quickPickSettingsRemove(String name) {
    return '$name を外す';
  }

  @override
  String get quickPickSettingsEmpty => '絵文字がありません。パネルには最近使った絵文字だけが並びます';

  @override
  String get raiModeInstruction => 'インストラクション';

  @override
  String get raiModeAssistant => 'アシスタント';

  @override
  String get raiGuideDefaultTitle => '案内';

  @override
  String raiHeldDeclined(String calls) {
    return '実行しませんでした($calls)';
  }

  @override
  String raiAutoDeclined(String title) {
    return 'わかりました。「$title」は案内で進めるときに「この手順で案内」を押してください';
  }

  @override
  String raiAutoProgress(int step, int total, String text) {
    return '自動で進めています($step / $total): $text';
  }

  @override
  String raiAutoAskingDetail(String label) {
    return '$label を選ぶ';
  }

  @override
  String raiAutoAskDestination(String title) {
    return '「$title」の取り込み先はどれにしますか？';
  }

  @override
  String raiAutoAskWhich(String label) {
    return '$label はどれにしますか？';
  }

  @override
  String get raiAutoAskHint => '候補から選ぶか、ほかの語を入れてください';

  @override
  String raiAutoNotFoundDetail(String label) {
    return '$label が見つからない';
  }

  @override
  String raiAutoNotFoundAsk(String label) {
    return '$label が見つかりません。別の $label で探しますか？';
  }

  @override
  String raiAutoAskWhichCount(String label, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$label はどれにしますか？($count 件)',
    );
    return '$_temp0';
  }

  @override
  String raiAutoCancelled(String title) {
    return '「$title」の自動化をやめました';
  }

  @override
  String raiAutoFailedAt(String title, int step, String detail) {
    return '「$title」の $step 手順目で止まりました: $detail';
  }

  @override
  String raiAutoPartlyDone(int done, int step, String text) {
    String _temp0 = intl.Intl.pluralLogic(
      done,
      locale: localeName,
      other: '$done 手順を関数で進めました。$step 手順目「$text」からは押す部品があるので案内します',
    );
    return '$_temp0';
  }

  @override
  String raiAutoDone(String title) {
    return '「$title」を関数で進めました';
  }

  @override
  String get raiInstructionUnknown =>
      'まだ覚えていない操作です。「投稿」「ログイン」「共有」などで聞いてみてください。';

  @override
  String get raiAskChoice => 'どれのことですか？ 上の選択肢から選んでください';

  @override
  String get raiNoReply => '返事がありませんでした';

  @override
  String raiFailureDevice(String message) {
    return '端末内モデル: $message';
  }

  @override
  String raiFailureFallUp(String message) {
    return 'フォールアップ: $message';
  }

  @override
  String raiProposalReady(String title) {
    return '案内「$title」を用意しました(下のタイルから始められます)';
  }

  @override
  String raiProposalReadyStopAt(String title, int step) {
    return '案内「$title」を $step 手順目まで進める用意をしました(下のタイルから)';
  }

  @override
  String raiHeldNote(String calls) {
    return '(取得した情報をもとにした操作は、確かめてから実行します: $calls)';
  }

  @override
  String get raiNoReplyParen => '(返事がありませんでした)';

  @override
  String raiRestartInjecting(String keys) {
    return '取得した情報($keys)を注入してモデルを再始動します';
  }

  @override
  String get raiAutoDetailReplaced => '関数で代替';

  @override
  String get raiAutoDetailNoFunction => '関数の対応が無い';

  @override
  String get raiAutoDetailGuideParts => '押す部品は案内で';

  @override
  String get raiAutoDetailExplanationOnly => '説明だけ';

  @override
  String raiAutoDescribeNoBound(String title) {
    return '「$title」は関数で代わりにできる手順が無いので、案内(指差し)で進めます。';
  }

  @override
  String raiAutoDescribeHead(String title) {
    return '「$title」は案内を出さずに私が関数でやります:';
  }

  @override
  String raiAutoDescribeGuideMark(String detail) {
    return '(ここからは案内: $detail)';
  }

  @override
  String get raiListSeparator => '、';

  @override
  String raiAutoDescribeFromQuestion(String inputs) {
    return '質問から: $inputs';
  }

  @override
  String raiAutoDescribeEntrusted(String labels) {
    return '$labels は候補の先頭で進めます(任されているので)';
  }

  @override
  String raiAutoDescribeAskLater(String labels) {
    return '$labels は実行の途中で選んでもらいます';
  }

  @override
  String get raiAutoDescribeConfirm => 'よければ「実行する」を押してください。';

  @override
  String raiProposalHead(String title, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$title」なら、この順で進めます($count 手順)',
    );
    return '$_temp0';
  }

  @override
  String raiProposalFunction(String function) {
    return '〔$function〕';
  }

  @override
  String raiProposalInputs(String inputs) {
    return ' 入力: $inputs';
  }

  @override
  String raiProposalPresets(String presets) {
    return ' 固定: $presets';
  }

  @override
  String get raiModeSemantics => 'RAi モード';

  @override
  String get raiAskButton => '質問する';

  @override
  String get raiInputHint => '困ったとき、お手伝いします！';

  @override
  String get raiDropHint => '離すと文字のファイルの中身を入力欄に入れます';

  @override
  String raiDropNotText(String names) {
    return 'RAi は文字のファイルだけ読めます: $names';
  }

  @override
  String raiInputPredicted(String prediction) {
    return '$prediction(スペースで入力)';
  }

  @override
  String get raiCollapse => '畳む';

  @override
  String get raiExpand => '広げる';

  @override
  String get raiAskMore => 'さらに尋ねる';

  @override
  String get raiHistoryClose => '履歴を閉じる';

  @override
  String get raiHistory => '発言の履歴';

  @override
  String get raiFeedback => 'フィードバックを送る';

  @override
  String get raiFeedbackTitle => 'RAi へのフィードバック';

  @override
  String get raiFeedbackSend => '送信';

  @override
  String get raiFeedbackCancel => 'キャンセル';

  @override
  String get raiFeedbackQuestion => 'RAi への質問';

  @override
  String get raiFeedbackAnswer => 'RAi の結果';

  @override
  String get raiFeedbackNone => '(まだありません)';

  @override
  String get raiFeedbackDesiredHint => '望ましい動作(どうなってほしかったか)';

  @override
  String raiFeedbackNote(String address) {
    return '送信を押すと、宛先と本文を入れたメールアプリが開きます(ベータ版の間の窓口: $address)。送る前に本文を確かめてください。質問に個人的なことが入っていれば消してください。';
  }

  @override
  String raiFeedbackNoMailApp(String address) {
    return 'メールアプリを開けなかったので、本文をコピーしました。$address 宛てに貼り付けて送ってください。';
  }

  @override
  String get raiClose => 'RAi を閉じる';

  @override
  String get raiNext => '次へ';

  @override
  String get raiDone => '了解(閉じる)';

  @override
  String get raiSpeechClose => '閉じる';

  @override
  String get raiHistoryEmpty => 'まだ発言はありません';

  @override
  String get raiCopy => 'コピー';

  @override
  String get raiCopied => 'コピーしました';

  @override
  String raiChatSuspended(int step, int total) {
    return '案内を一時停止中($step / $total 手順目)。戻ると続きます。';
  }

  @override
  String get raiChatResume => '続きへ';

  @override
  String get raiChatHeadline => 'マクロとか、お任せください！';

  @override
  String get raiChatIntro => '操作を聞くと、RAi がボタンを指差して教えます。';

  @override
  String get raiChatIntroDetail =>
      'インストラクション: 操作を聞くと RAi がボタンまで移動して指差します。\nアシスタント: 端末内モデルで答えます。モデルはバーのチップから選べます(マクロは第二期)。';

  @override
  String get raiChatRecent => '最近の質問';

  @override
  String get raiChatRejectCandidates => 'これじゃない(候補を外して答え直す)';

  @override
  String raiChatProposalTitle(String title, int steps) {
    String _temp0 = intl.Intl.pluralLogic(
      steps,
      locale: localeName,
      other: '$title · $steps 手順',
    );
    return '$_temp0';
  }

  @override
  String get raiChatSkip => 'スキップ';

  @override
  String get raiChatGuide => 'この手順で案内';

  @override
  String raiChatGuideTitle(String title) {
    return '案内「$title」';
  }

  @override
  String get raiChatTrace => '工程';

  @override
  String get raiChatShowGraph => 'グラフビューで表示';

  @override
  String get raiChatApproveHeld => 'この操作を実行しますか？(取得した情報から出た操作です)';

  @override
  String get raiChatApprove => 'RAi に任せますか？';

  @override
  String get raiChatDecline => 'やめる';

  @override
  String get raiChatRun => '実行する';

  @override
  String get raiHomeSidebarSemantics => 'RAi サイドバー';

  @override
  String get raiHomeClose => '閉じる';

  @override
  String get raiHomeNewConversation => '新しい会話';

  @override
  String get raiHomeHistory => '会話の履歴';

  @override
  String raiHomeCurrentConversation(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'いまの会話 · $count 件',
    );
    return '$_temp0';
  }

  @override
  String raiHomeConversationSubtitle(String when, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$when · $count 件',
    );
    return '$_temp0';
  }

  @override
  String get raiHomeDelete => '削除';

  @override
  String get raiHomeHistoryEmpty => 'まだありません。質問すると、ここに会話が残ります。';

  @override
  String get raiHomeOther => 'その他';

  @override
  String get raiAchievementsTitle => 'アチーブメント';

  @override
  String raiAchievementsProgress(int unlocked, int total) {
    return '$unlocked / $total 達成';
  }

  @override
  String get raiHomeMacro => 'マクロ';

  @override
  String get raiHomeMacroSoon => '準備中';

  @override
  String get raiBarSemantics => 'RAi バー';

  @override
  String get raiAskCancel => 'やめる';

  @override
  String raiAskInputHint(String label) {
    return '$labelを入れる';
  }

  @override
  String raiAskInputOtherHint(String label) {
    return 'ほかの$labelを入れる';
  }

  @override
  String get raiAskDone => '決定';

  @override
  String raiAchievementsStats(
    int instructions,
    int assistant,
    int app,
    int completed,
    int repeated,
  ) {
    return 'インストラクション $instructions 回 · アシスタント $assistant 回(アプリの話 $app 回)· 完走 $completed 回 · 聞き直し $repeated 回';
  }

  @override
  String get raiAchievementAsk1Title => 'はじめての質問';

  @override
  String get raiAchievementAsk1Description => 'インストラクションを 1 回聞いた';

  @override
  String get raiAchievementAsk10Title => '聞き上手';

  @override
  String get raiAchievementAsk10Description => 'インストラクションを 10 回聞いた';

  @override
  String get raiAchievementAsk50Title => 'RAi の常連';

  @override
  String get raiAchievementAsk50Description => 'インストラクションを 50 回聞いた';

  @override
  String get raiAchievementApp5Title => 'アプリ通';

  @override
  String get raiAchievementApp5Description => 'アシスタントとアプリについて 5 回話した';

  @override
  String get raiAchievementChat20Title => 'おしゃべり';

  @override
  String get raiAchievementChat20Description => 'アシスタントに 20 回話しかけた';

  @override
  String get raiAchievementDone1Title => '一発で完走';

  @override
  String get raiAchievementDone1Description => '案内を最後の手順まで進めた';

  @override
  String get raiAchievementDone10Title => '完走マスター';

  @override
  String get raiAchievementDone10Description => '案内を 10 回最後まで進めた';

  @override
  String get raiAchievementAgain3Title => '復習中';

  @override
  String get raiAchievementAgain3Description => '同じ操作を 3 回聞き直した';

  @override
  String get raiAchievementAuto1Title => 'おまかせ';

  @override
  String get raiAchievementAuto1Description => '「スキップ」で RAi に任せた';

  @override
  String get raiTracePortPrev => '前';

  @override
  String get raiTracePortState => '状態';

  @override
  String get raiTracePortFunction => '関数';

  @override
  String get raiTracePortResult => '結果';

  @override
  String get raiTracePortNext => '次';

  @override
  String get raiTraceStatusDone => '関数で済';

  @override
  String get raiTraceStatusSkipped => '畳んだ';

  @override
  String get raiTraceStatusGuide => '案内へ';

  @override
  String get raiTraceStatusFailed => '失敗';

  @override
  String get raiTraceStatusAsking => '選択待ち';

  @override
  String get raiTraceStatusRunning => '実行中';

  @override
  String get raiTraceStatusPending => '未実行';

  @override
  String raiTraceCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '工程 $count 手順',
    );
    return '$_temp0';
  }

  @override
  String get raiDiagTitle => '診断(開発者モード)';

  @override
  String get raiDiag3dOn => '3D の RAi: 使う';

  @override
  String get raiDiag3dOff => '3D の RAi: 使わない(2D で表示)';

  @override
  String raiDiag3dFailed(String reason) {
    return '3D の RAi: 失敗したので 2D に切り替えました($reason)';
  }

  @override
  String raiDiagLlm(String phase, String message) {
    return '端末内 LLM: $phase($message)';
  }

  @override
  String raiDiagEmbedding(String phase, String message) {
    return '埋め込みモデル: $phase($message)';
  }

  @override
  String get raiDiagEmpty => '記録された失敗はありません';

  @override
  String get raiDiagRetry3d => '3D をもう一度試す';

  @override
  String get raiModelsChatgptTitle => 'ChatGPT';

  @override
  String get raiModelsChatgptCaption =>
      'ChatGPT のアカウントでサインインすると、RAi が ChatGPT のモデルで答えます。';

  @override
  String get raiModelsChatgptSignIn => 'Sign in with ChatGPT';

  @override
  String get raiModelsChatgptPending => 'まだ使えません(提供元への申請の前です)';

  @override
  String get raiPackTitle => '3D の RAi のパック';

  @override
  String get raiPackSidebarHint => 'モデル・動き・音・まわりの物を差し替える';

  @override
  String get raiPackIntro =>
      '3D で出ている RAi に効きます(2D の RAi は変わりません)。パックは rai-pack.json を入れた zip(.raipack)です。';

  @override
  String get raiPackDefault => 'いつもの RAi';

  @override
  String get raiPackImport => 'ファイルから読み込む';

  @override
  String get raiPackDelete => '消す';

  @override
  String get raiPackPickerLabel => 'RAi のパック';

  @override
  String raiPackImported(String name) {
    return '「$name」を読み込みました';
  }

  @override
  String get raiPackSound => 'パックの音を鳴らす';

  @override
  String get raiPackSoundHint => '返事や移動のときにパックが決めた音を鳴らします';

  @override
  String get raiPackErrorTooLarge => '大きすぎます(zip 64MB・展開後 128MB・256 ファイルまで)';

  @override
  String get raiPackErrorNotZip => 'zip として読めません';

  @override
  String get raiPackErrorNoManifest => 'rai-pack.json がありません';

  @override
  String raiPackErrorFormat(String format) {
    return 'この版のアプリが読めない形式です(format: $format)';
  }

  @override
  String raiPackErrorManifest(String detail) {
    return 'rai-pack.json の書き方が違います: $detail';
  }

  @override
  String raiPackErrorMissing(String path) {
    return '書いてあるファイルがありません: $path';
  }

  @override
  String raiPackErrorBadFile(String path) {
    return '使えないファイルです(モデルは .glb、音は mp3 / m4a / aac / wav / ogg): $path';
  }

  @override
  String get raiCandidatesSemantics => '案内の候補(長押しで詳しく)';

  @override
  String get raiCandidatesStart => '案内を始める';

  @override
  String get raiCandidatesClose => '閉じる';

  @override
  String get raiCandidatesPreview => 'プレビュー';

  @override
  String get raiCandidatesDescription => '説明';

  @override
  String raiCandidatesSteps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 手順',
    );
    return '$_temp0';
  }

  @override
  String raiCandidatesScreen(String route) {
    return '開く画面: $route';
  }

  @override
  String raiCandidatesPoints(String label) {
    return '指す部品: $label';
  }

  @override
  String get raiCandidatesTags => '関連する語';

  @override
  String raiFunctionsSettingMissing(String area, String key, String keys) {
    return '「$area」に「$key」という設定はありません(ある: $keys)';
  }

  @override
  String raiFunctionsSettingNotWritable(String key) {
    return '「$key」は画面から書ける設定ではありません';
  }

  @override
  String raiFunctionsSettingNeedsPassword(String key) {
    return '「$key」はパスワードが要るので RAi からは書きません';
  }

  @override
  String raiFunctionsSettingLocked(String key) {
    return '「$key」は操作禁止タグが付いているので RAi からは書きません';
  }

  @override
  String raiFunctionsFoldEmpty(String head) {
    return '$head: 該当なし';
  }

  @override
  String raiFunctionsFoldHead(String head, int total, int shown) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$head $total 件中 $shown 件:',
    );
    return '$_temp0';
  }

  @override
  String raiFunctionsUnsupported(String name) {
    return 'この SNS では使えません($name)';
  }

  @override
  String raiFunctionsNotAutomatable(String name, String alt, String result) {
    return '$name は自動化不可です(送信はユーザーが押します)。代わりに $alt: $result';
  }

  @override
  String raiFunctionsUnknown(String name) {
    return '知らない関数です: $name';
  }

  @override
  String raiFunctionsFailed(String name, String error) {
    return '$name に失敗: $error';
  }

  @override
  String get raiFunctionsNotLoggedInSns => 'SNS にログインしていません';

  @override
  String raiFunctionsLineReactions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '(反応 $count)',
    );
    return '$_temp0';
  }

  @override
  String get raiFunctionsPostsNone => '該当する投稿はありませんでした';

  @override
  String raiFunctionsPostsHead(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '投稿 $count 件($total 件中):',
    );
    return '$_temp0';
  }

  @override
  String raiFunctionsReferenceOperation(String title, String id, String steps) {
    return '操作「$title」($id): $steps';
  }

  @override
  String raiFunctionsReferenceFunction(String id, String does) {
    return '関数 $id: $does';
  }

  @override
  String raiFunctionsReferenceParams(String params) {
    return ' 引数: $params';
  }

  @override
  String get raiFunctionsReferenceParamInput => '入力';

  @override
  String raiFunctionsReferenceParamFixed(String value) {
    return '固定=$value';
  }

  @override
  String raiFunctionsReferenceMissing(String id) {
    return 'リファレンスに $id はありません';
  }

  @override
  String raiFunctionsActionMissing(String id) {
    return 'アクション $id はありません';
  }

  @override
  String raiFunctionsActionNotAllowed(String label) {
    return '「$label」は自動化できないため RAi からは実行しません。「この手順で案内」を使うか、手動で操作してください';
  }

  @override
  String raiFunctionsActionDone(String label, String state) {
    return '$label を実行しました($state)';
  }

  @override
  String get raiFunctionsActionDoneYes => '済';

  @override
  String get raiFunctionsActionDoneNo => '未';

  @override
  String get raiFunctionsAstellNoRooms => 'ASTell のルームはありません';

  @override
  String raiFunctionsAstellRooms(String rooms) {
    return 'ASTell のルーム: $rooms';
  }

  @override
  String get raiFunctionsAstellNoTitle => '題名がありません';

  @override
  String raiFunctionsAstellCreated(String title, String id) {
    return 'ASTell「$title」を作りました [$id]';
  }

  @override
  String raiFunctionsNotifReaction(String who, String reaction) {
    return '$who がリアクション$reaction';
  }

  @override
  String raiFunctionsNotifRepost(String who) {
    return '$who がリノート';
  }

  @override
  String raiFunctionsNotifQuote(String who) {
    return '$who が引用';
  }

  @override
  String raiFunctionsNotifReply(String who) {
    return '$who が返信';
  }

  @override
  String raiFunctionsNotifMention(String who) {
    return '$who がメンション';
  }

  @override
  String raiFunctionsNotifFollow(String who) {
    return '$who がフォロー';
  }

  @override
  String raiFunctionsNotifFollowRequest(String who) {
    return '$who がフォロー申請';
  }

  @override
  String raiFunctionsNotifFollowAccepted(String who) {
    return '$who がフォロー承認';
  }

  @override
  String raiFunctionsNotifListAdded(String who) {
    return '$who がリストに追加';
  }

  @override
  String get raiFunctionsNotifPollEnded => 'アンケート終了';

  @override
  String get raiFunctionsNotifTimer => 'タイマー通知';

  @override
  String get raiFunctionsNotifVc => 'ASTell 通知';

  @override
  String get raiFunctionsNotifSystem => 'システム通知';

  @override
  String get raiFunctionsNotifOther => 'その他の通知';

  @override
  String get raiFunctionsUnreadMark => '(未読)';

  @override
  String get raiFunctionsMissingPostId => '投稿 id (id=) がありません';

  @override
  String get raiFunctionsMissingPostArg => '投稿 id (post=) がありません';

  @override
  String raiFunctionsThreadReply(String line) {
    return '返信: $line';
  }

  @override
  String get raiFunctionsHeadThread => 'スレッド';

  @override
  String get raiFunctionsHeadReactions => '反応';

  @override
  String get raiFunctionsHeadReposters => 'リノートした人';

  @override
  String get raiFunctionsHeadQuotes => '引用';

  @override
  String get raiFunctionsHeadFavorites => 'お気に入り';

  @override
  String get raiFunctionsHeadReacted => 'リアクション済み';

  @override
  String raiFunctionsMe(String user, String plugin) {
    return '自分: $user プラグイン=$plugin';
  }

  @override
  String get raiFunctionsUserIdOrHandle => 'id= か handle= を指定してください';

  @override
  String get raiFunctionsNotFound => '見つかりませんでした';

  @override
  String raiFunctionsUserCounts(String followers, String following) {
    return ' フォロワー$followers フォロー$following';
  }

  @override
  String get raiFunctionsMissingUser => 'user id (user=) がありません';

  @override
  String raiFunctionsHeadUserPosts(String filter) {
    return '投稿($filter)';
  }

  @override
  String get raiFunctionsMissingKeyword => 'keyword がありません';

  @override
  String raiFunctionsHeadUserSearch(String keyword) {
    return 'ユーザー検索「$keyword」';
  }

  @override
  String get raiFunctionsHeadFollowing => 'フォロー中';

  @override
  String get raiFunctionsHeadFollowers => 'フォロワー';

  @override
  String get raiFunctionsRelFollowing => 'フォロー中';

  @override
  String get raiFunctionsRelFollowedBy => 'フォローされています';

  @override
  String get raiFunctionsRelRequested => '申請中';

  @override
  String get raiFunctionsRelMuted => 'ミュート中';

  @override
  String get raiFunctionsRelBlocked => 'ブロック中';

  @override
  String get raiFunctionsRelBlockedBy => 'ブロックされています';

  @override
  String get raiFunctionsRelNone => 'なし';

  @override
  String raiFunctionsRelation(String flags) {
    return '関係: $flags';
  }

  @override
  String raiFunctionsRequestLine(String user, String id) {
    return '$user [申請 $id]';
  }

  @override
  String raiFunctionsHeadModeration(String kind) {
    return 'モデレーション($kind)';
  }

  @override
  String raiFunctionsHeadNotifications(int unread) {
    String _temp0 = intl.Intl.pluralLogic(
      unread,
      locale: localeName,
      other: '通知(未読 $unread 件)',
    );
    return '$_temp0';
  }

  @override
  String get raiFunctionsNotificationsRead => '通知を既読にしました';

  @override
  String raiFunctionsTrendLine(String tag, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$tag($count 人)',
    );
    return '$_temp0';
  }

  @override
  String get raiFunctionsHeadTrends => 'トレンド';

  @override
  String raiFunctionsListLine(String name, String id, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name [$id]($count 人)',
    );
    return '$_temp0';
  }

  @override
  String get raiFunctionsHeadLists => 'リスト';

  @override
  String get raiFunctionsMissingList => 'list id (list=) がありません';

  @override
  String get raiFunctionsHeadListMembers => 'リストのメンバー';

  @override
  String raiFunctionsClipCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '($count 件)',
    );
    return '$_temp0';
  }

  @override
  String get raiFunctionsHeadClips => 'クリップ';

  @override
  String get raiFunctionsMissingClip => 'clip id (clip=) がありません';

  @override
  String get raiFunctionsHeadClipNotes => 'クリップの中身';

  @override
  String get raiFunctionsHeadFeeds => 'フィード';

  @override
  String raiFunctionsDmUnread(int count) {
    return '(未読 $count)';
  }

  @override
  String raiFunctionsHeadEmoji(String keyword) {
    return '絵文字「$keyword」';
  }

  @override
  String get raiFunctionsUnfollowed => 'フォローを外しました';

  @override
  String get raiFunctionsFollowRequested => 'フォロー申請しました';

  @override
  String get raiFunctionsFollowed => 'フォローしました';

  @override
  String get raiFunctionsListUserArgs => 'list= と user= を指定してください';

  @override
  String get raiFunctionsListAdded => 'リストに追加しました';

  @override
  String get raiFunctionsListRemoved => 'リストから外しました';

  @override
  String get raiFunctionsMissingName => '名前 (name=) がありません';

  @override
  String raiFunctionsListCreated(String name, String id) {
    return 'リスト「$name」を作りました [$id]';
  }

  @override
  String get raiFunctionsClipPostArgs => 'clip= と post= を指定してください';

  @override
  String get raiFunctionsClipAdded => 'クリップに追加しました';

  @override
  String get raiFunctionsClipRemoved => 'クリップから外しました';

  @override
  String raiFunctionsClipCreated(String name, String id) {
    return 'クリップ「$name」を作りました [$id]';
  }

  @override
  String get raiFunctionsAreaKeyArgs => 'area= と key= を指定してください';

  @override
  String raiFunctionsSettingsPageMissing(String area) {
    return '設定ページ「$area」はありません';
  }

  @override
  String get raiFunctionsAreaKeyValueArgs => 'area= と key= と value= を指定してください';

  @override
  String raiFunctionsSettingBadValue(String key, String value, String current) {
    return '「$key」に「$value」は入れられません(今の値: $current)';
  }

  @override
  String raiFunctionsSettingSet(String area, String key, String value) {
    return '$area.$key を $value にしました';
  }

  @override
  String get raiFunctionsMissingText => '本文(text=)がありません';

  @override
  String get raiFunctionsMissingRoom => 'ルーム id (room=) がありません';

  @override
  String raiFunctionsDmRoomMissing(String id) {
    return 'DM ルーム $id はありません';
  }

  @override
  String raiFunctionsComposeFilled(String target) {
    return '$targetの下書きをコンポーザーに入れました(送信はしていません)';
  }

  @override
  String raiFunctionsFeedNotFound(String feed) {
    return 'フィード「$feed」が見つかりません';
  }

  @override
  String raiFunctionsFeedSaved(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$name」を保存しました(保存済み $count 件)',
    );
    return '$_temp0';
  }

  @override
  String raiFunctionsFeedUnsaved(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '「$name」を保存から外しました(保存済み $count 件)',
    );
    return '$_temp0';
  }

  @override
  String get raiFunctionsNoBluesky =>
      'Bluesky のアカウントがありません(カスタムフィードは Bluesky のみ)';

  @override
  String raiFunctionsFeedAlreadyHome(String name) {
    return '「$name」はもうホームのタイムラインに入っています';
  }

  @override
  String raiFunctionsFeedAddedHome(String name, String account) {
    return '「$name」($account)をホームのタイムラインに取り込みました';
  }

  @override
  String get raiFunctionsNotLoggedInRasq => 'RASQ アカウントにログインしていません';

  @override
  String get raiFunctionsRasqListMine => '自分';

  @override
  String get raiFunctionsRasqListUnfetchable => '取り込めない';

  @override
  String get raiFunctionsRasqListFollowing => 'フォロー中';

  @override
  String raiFunctionsRasqListLine(String name, int count, String state) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name($count人・$state)',
    );
    return '$_temp0';
  }

  @override
  String get raiFunctionsHeadRasqLists => 'RASQ リスト';

  @override
  String get raiFunctionsMissingListArg => 'リスト(list=)がありません';

  @override
  String raiFunctionsRasqListNotFound(String query) {
    return 'RASQ リスト「$query」が見つかりません';
  }

  @override
  String get raiFunctionsMissingWord => 'ワード(word=)がありません';

  @override
  String get raiFunctionsNotLoggedIn => 'ログインしていません';

  @override
  String raiFunctionsWordExcludeAlready(String word) {
    return '「$word」の除外はもう入っています';
  }

  @override
  String raiFunctionsWordIncludeAlready(String word) {
    return '「$word」の絞り込みはもう入っています';
  }

  @override
  String raiFunctionsWordExcluded(String word, String scope) {
    return '「$word」を含む投稿を $scope のタイムラインから除外するようにしました';
  }

  @override
  String raiFunctionsWordIncluded(String word, String scope) {
    return '「$word」を含む投稿だけを $scope のタイムラインに通すようにしました';
  }

  @override
  String get raiFunctionsFeedKindLabel => 'フィード';

  @override
  String get raiFunctionsHeadFeedTimeline => 'フィード TL';

  @override
  String raiFunctionsPageList(String name, String id) {
    return 'リスト $name [$id]';
  }

  @override
  String raiFunctionsPageFeed(String name, String uri) {
    return 'フィード $name [$uri]';
  }

  @override
  String get raiFunctionsHeadListsPage => 'リストページ';

  @override
  String get raiFunctionsHeadNotificationsPage => '通知';

  @override
  String get raiFunctionsHeadHomeTimeline => 'ホーム TL';

  @override
  String get raiFunctionsMissingSource => '取り込み元(source=)がありません';

  @override
  String raiFunctionsSeedNoPosts(String label) {
    return '「$label」に投稿が無いので特徴語を取れません';
  }

  @override
  String raiFunctionsSeedNoWords(String label) {
    return '「$label」から特徴語を取れませんでした';
  }

  @override
  String get raiFunctionsSeedWordSeparator => '、';

  @override
  String raiFunctionsSeedAdded(String label, String words) {
    return '「$label」の特徴語($words)をトレンドの指向性(好きなジャンル)に足しました';
  }

  @override
  String get raiFunctionsMissingQuery => '検索語(q=)がありません';

  @override
  String raiFunctionsHeadWeb(String query) {
    return 'web「$query」';
  }

  @override
  String get raiFunctionsNotAutomatableMark => '(自動化不可)';

  @override
  String get raiFunctionsHeadActions => 'アクション';

  @override
  String get raiFunctionsPlusEditUnavailable => '先に PlusEdit の編集画面を開いてください';

  @override
  String get raiFunctionsPlusEditInvalid => '指定したオブジェクト、時刻、レイヤーでは操作できません';

  @override
  String get raiModelsTitle => 'モデル';

  @override
  String get raiModelsClose => '閉じる';

  @override
  String get raiModelsRamUnknown => 'RAM: 不明';

  @override
  String raiModelsRamFree(String gb) {
    return '(空き $gb GB)';
  }

  @override
  String raiModelsCaption(String codename, String ram) {
    return '$codename = この端末で動くモデル。$ram';
  }

  @override
  String raiModelsCaptionDetail(String codename, String label, String ram) {
    return '$codename = 端末内で動くモデル($label)。$ram';
  }

  @override
  String get raiModelsSectionLocal => 'ローカル';

  @override
  String get raiModelsSectionEmbedding => 'RAi の検索と投稿の埋め込み';

  @override
  String get raiModelsPostVisionReady => '関連 TL と TL のアルゴリズムで、投稿の画像も比べます';

  @override
  String get raiModelsPostVisionIdle =>
      '関連 TL と TL のアルゴリズムで、投稿の本文に加えて画像も比べられるようになります(文のモデルも入れてください)';

  @override
  String get raiModelsSectionEmoji => '絵文字の画像検索(2 つとも要ります)';

  @override
  String get raiModelsEmojiTextReady => '打った文で、絵文字の絵を探せます';

  @override
  String get raiModelsEmojiTextIdle => '絵文字の絵を、意味で探せるようになります(画像側も入れてください)';

  @override
  String get raiModelsEmojiVisionReady => '絵文字の絵を、裏で少しずつ読み込みます(サーバーごとに 1 回)';

  @override
  String get raiModelsEmojiVisionIdle => '名前が意味を持たない絵文字も、絵の中身で探せるようになります';

  @override
  String get raiModelsSectionCloud => 'クラウド(端末で答えられないとき)';

  @override
  String get raiModelsCompletionCaption => '完遂率 = 案内や返答が最後までうまくいった割合です。';

  @override
  String get raiModelsCompletionCaptionDetail =>
      '完遂率 = 操作の案内 / 返答が最後まで成立した割合の集計(35B 未満のモデルだけ集計、デモでは「-%」)。';

  @override
  String get raiModelsRateExcluded => '集計外';

  @override
  String get raiModelsNotConnected => '未接続';

  @override
  String get raiModelsPhaseNotInstalled => '未ダウンロード';

  @override
  String raiModelsPhaseDownloading(int percent) {
    return 'ダウンロード中 $percent%';
  }

  @override
  String get raiModelsPhaseReady => '準備完了';

  @override
  String get raiModelsPhaseReadyBundled => '準備完了(同梱)';

  @override
  String get raiModelsPhaseLoading => '読み込み中';

  @override
  String get raiModelsPhaseGenerating => '生成中';

  @override
  String get raiModelsPhaseUnavailable => '使えません';

  @override
  String get raiModelsPillCloud => 'クラウド';

  @override
  String get raiModelsPillLocal => 'ローカル';

  @override
  String raiModelsCloudLine(String label, String params) {
    return '$label · ${params}B · クラウド';
  }

  @override
  String raiModelsCompletionRate(String rate) {
    return '完遂率 $rate';
  }

  @override
  String get raiModelsMemoryNotNeeded => 'メモリ: 端末不要';

  @override
  String raiModelsMemory(String verdict) {
    return 'メモリ: $verdict';
  }

  @override
  String get raiModelsUse => '使う';

  @override
  String get raiModelsExtract => '展開(同梱)';

  @override
  String get raiModelsDownload => 'ダウンロード';

  @override
  String get raiModelsRelease => 'メモリを解放';

  @override
  String get raiModelsDeleteTitle => 'モデルを削除しますか';

  @override
  String raiModelsDeleteMessage(String file) {
    return '$file を端末から消します。';
  }

  @override
  String get raiModelsDelete => '削除';

  @override
  String get raiModelsCancel => 'キャンセル';

  @override
  String raiModelsEmbeddingLine(String file, int size, int dims) {
    return 'onnxruntime · $file · 約 $size MB · $dims 次元';
  }

  @override
  String get raiModelsSearchSemantic => '意味の近さで探します';

  @override
  String raiModelsSearchSemanticDetail(String label) {
    return '検索: $label(意味で引く)';
  }

  @override
  String get raiModelsSearchNgram => 'いまは語の一致で探します。ダウンロードすると言い換えにも強くなります';

  @override
  String get raiModelsSearchNgramDetail =>
      '検索: n-gram 代替(語の一致で引く。ダウンロードすると言い換えにも強くなる)';

  @override
  String get raiModelsServerTitle => 'ローカル推論サーバー';

  @override
  String get raiModelsServerConfigured => '接続先あり';

  @override
  String get raiModelsServerNotConfigured => '未設定';

  @override
  String get raiModelsServerCaption => '端末のモデルが答えられないとき、ここに聞きます。';

  @override
  String get raiModelsServerCaptionDetail =>
      'OpenAI 互換のチャット API(llama-server / vLLM など)。端末内モデルが失敗 / 無応答のとき、質問と近かったリファレンスを添えて渡します。';

  @override
  String get raiModelsServerModelHint => 'モデル名(省略可)';

  @override
  String get raiModelsRamOk => '動作可';

  @override
  String get raiModelsRamTight => 'ぎりぎり';

  @override
  String get raiModelsRamNo => 'メモリ不足';

  @override
  String get raiModelsRamUnknownVerdict => '不明';

  @override
  String get raiModelsFallUpNotConnected => 'フォールアップ先(サーバー側)が未接続です';

  @override
  String raiModelsServerHttpError(int status) {
    return '推論サーバー HTTP $status';
  }

  @override
  String get raiModelsServerNoReply => '推論サーバーから返事がありませんでした';

  @override
  String raiModelsServerUnreachable(String error) {
    return '推論サーバーに届きません: $error';
  }

  @override
  String get raiModelsLlmUnavailableHere => 'この環境では端末内モデルを使えません';

  @override
  String raiModelsLlamaFetching(String tag) {
    return 'llama.cpp のランタイム($tag)を取得中';
  }

  @override
  String get raiModelsLlamaMissingIos =>
      'llama.cpp が組み込まれていません(Runner に llama.xcframework を追加)';

  @override
  String get raiModelsLlamaMissing => 'llama.cpp のライブラリがありません';

  @override
  String raiModelsLlamaFetchFailed(int status) {
    return 'llama.cpp のランタイムを取得できません(HTTP $status)';
  }

  @override
  String raiModelsStateCheckFailed(String error) {
    return 'モデルの状態を確認できません: $error';
  }

  @override
  String get raiModelsExtracting => '同梱モデルを展開中';

  @override
  String get raiModelsExtractTooLarge => 'この端末では同梱モデルを展開できません(ダウンロードしてください)';

  @override
  String raiModelsExtractFailed(String error) {
    return '展開に失敗しました: $error';
  }

  @override
  String raiModelsDownloadFailed(String error) {
    return 'ダウンロードに失敗しました: $error';
  }

  @override
  String raiModelsNotDownloaded(String codename) {
    return '端末内モデル($codename)がまだダウンロードされていません';
  }

  @override
  String get raiModelsDeviceUnavailable => '端末内モデルを使えません';

  @override
  String raiModelsFileMissing(String path) {
    return 'モデルファイルがありません: $path';
  }

  @override
  String get raiModelsTimeoutFirstToken => '端末内モデルが 30 秒返事をしませんでした';

  @override
  String get raiModelsTimeoutOverall => '端末内モデルの返事が長すぎるので打ち切りました';

  @override
  String get raiModelsOnlyThinking => '端末内モデルから返事がありませんでした(思考だけで終わった可能性)';

  @override
  String raiModelsGenerateFailed(String error) {
    return '生成に失敗しました: $error';
  }

  @override
  String get raiModelsHintSystemPolicy =>
      '「system policy」はサンドボックス / ライブラリ検証による拒否です。Debug の entitlements(app-sandbox=false、disable-library-validation)で再ビルドしてください';

  @override
  String get raiModelsHintGatekeeper =>
      'Gatekeeper に止められた場合: 「システム設定 > プライバシーとセキュリティ」で許可するか、Application Support/llama_cpp の dylib に xattr -dr com.apple.quarantine を実行してください';

  @override
  String raiModelsLoadFailedLlama(String error) {
    return 'モデルを読み込めません(llama.cpp): $error';
  }

  @override
  String raiModelsLoadFailed(String error) {
    return 'モデルを読み込めません: $error';
  }

  @override
  String get raiModelsEmbeddingRasqText => 'RAM pico txt';

  @override
  String get raiModelsEmbeddingMiniLmL12 => 'MiniLM-L12 多言語(paraphrase, int8)';

  @override
  String get raiModelsEmbeddingRasqVision => 'RAM pico img';

  @override
  String get raiModelsEmbeddingSiglipText => 'SIG pico txt';

  @override
  String get raiModelsEmbeddingSiglipVision => 'SIG pico img';

  @override
  String raiModelsEmbeddingFailed(String message) {
    return '失敗: $message';
  }

  @override
  String get raiModelsEmbeddingUnavailableHere => 'この環境では端末内の埋め込みモデルを使えません';

  @override
  String get raiModelsChecksumMismatch => 'モデルのファイルが壊れています(sha256 が違います)';

  @override
  String get raiModelsSizeMismatch => 'モデルのファイルが途中で切れています';

  @override
  String get raiModelsCentralNotConfigured => 'RASQ サーバーの接続先が未設定です';

  @override
  String raiModelsLoadFailedOnnx(String error) {
    return 'モデルを読み込めません(onnxruntime): $error';
  }

  @override
  String get raiModelsWebDisabled => 'web 検索はまだ使えません';

  @override
  String get raiModelsWebNoKey => 'Brave Search の鍵が設定されていません';

  @override
  String get raiModelsWebAnswerTitle => 'web の答え';

  @override
  String raiModelsWebFailed(String error) {
    return '検索に失敗: $error';
  }

  @override
  String get raiModelsNoteNotInstalled => '未DL';

  @override
  String get raiModelsRedirectTitle => 'RAi へのリダイレクト';

  @override
  String get raiModelsRedirectCurrent => '現在のモデル';

  @override
  String get raiModelsRedirectSubmit => '開いたときに送信する';

  @override
  String get regionHeading => '住んでいる地域';

  @override
  String get regionCaption => 'お住まいの国・地域を選んでください(自己申告です)。アメリカの場合は州も選びます。';

  @override
  String get regionChoose => '選んでください';

  @override
  String regionCountryAndState(String country, String state) {
    return '$country・$state';
  }

  @override
  String get regionPickerTitle => '住んでいる地域を選ぶ';

  @override
  String get regionStatePickerTitle => '州を選ぶ';

  @override
  String get regionSearchHint => '国・地域の名前で探す';

  @override
  String get regionStateSearchHint => '州の名前で探す';

  @override
  String get regionNoMatch => '見つかりませんでした';

  @override
  String get regionUnavailableBadge => '提供していません';

  @override
  String get regionUnavailableTitle => 'お住まいの地域では、いまは RASQ を提供していません';

  @override
  String get regionUnavailableBody =>
      '現在、お住まいの地域では RASQ アカウントを作成できません(提供地域は今後変わる場合があります)。';

  @override
  String regionUnavailableBodyWith(String region) {
    return '現在、$region では RASQ アカウントを作成できません(提供地域は今後変わる場合があります)。';
  }

  @override
  String get regionUnavailableBack => '戻る';

  @override
  String get regionRequiredError => '住んでいる地域を選んでから、もう一度お試しください';

  @override
  String get relationalPostTitle => '投稿';

  @override
  String relationalEventTitle(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name+$count人',
    );
    return '$_temp0';
  }

  @override
  String relationalEventCaption(int posts, int members) {
    String _temp0 = intl.Intl.pluralLogic(
      posts,
      locale: localeName,
      other: '$posts件',
    );
    String _temp1 = intl.Intl.pluralLogic(
      members,
      locale: localeName,
      other: '$members人',
    );
    return '$_temp0 ・ $_temp1';
  }

  @override
  String relationalEventPostCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
    );
    return '$_temp0';
  }

  @override
  String relationalDurationHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours時間',
    );
    return '$_temp0';
  }

  @override
  String relationalDurationHoursMinutes(int hours, int minutes) {
    return '$hours時間$minutes分';
  }

  @override
  String relationalDurationMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes分',
    );
    return '$_temp0';
  }

  @override
  String relationalLookback(String duration) {
    return '$duration前の会話まで表示中';
  }

  @override
  String get relationalLookbackReset => '戻す';

  @override
  String get relationalHeader => '会話ごとにまとめて表示しています';

  @override
  String relationalHeaderDetail(int bias, int maxMinutes) {
    return '束ねやすさ $bias / 会話のテンポに応じて最長$maxMinutes分で沈む';
  }

  @override
  String get relationalTuningTitle => 'リレーショナルTL調整';

  @override
  String get relationalRetry => '再読み込み';

  @override
  String get relationalEmptyTitle => 'いま進行中の会話はありません';

  @override
  String get relationalEmptyHint => 'フォロー中の人の会話が、ここにまとまって出ます。引っ張ると過去の会話も見られます';

  @override
  String get relationalTuningCancel => 'キャンセル';

  @override
  String get relationalTuningConfirm => '決定';

  @override
  String get relationalAdvanced => '詳細設定';

  @override
  String get relationalSectionLinking => '束ね判定';

  @override
  String get relationalCandidateWindow => '候補ウィンドウ';

  @override
  String get relationalCandidateWindowSubtitle => '親候補を探す直近の範囲';

  @override
  String relationalMinutesValue(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes分',
    );
    return '$_temp0';
  }

  @override
  String relationalSecondsValue(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds秒',
    );
    return '$_temp0';
  }

  @override
  String get relationalSectionWeightsPlain => '重み(通常投稿)';

  @override
  String get relationalWeightContent => '内容類似';

  @override
  String get relationalWeightEntity => 'エンティティ一致';

  @override
  String get relationalWeightTime => '時間減衰';

  @override
  String get relationalWeightAffinity => 'ペア親密度';

  @override
  String get relationalWeightTurn => '発話交替';

  @override
  String get relationalWeightAnchor => 'アンカー';

  @override
  String get relationalSectionFlatBonus => 'フラット加点';

  @override
  String get relationalWeightCommunityPrior => 'コミュニティ事前分布 ±';

  @override
  String get relationalSectionLifecycle => 'ライフサイクル';

  @override
  String get relationalTentativeHold => '仮 ROOT 保留';

  @override
  String get relationalTentativeHoldSubtitle => '新話題として確定するまでの保留時間';

  @override
  String get relationalResetDefaults => '既定に戻す';

  @override
  String get relationalLinkBias => '束ねやすさ';

  @override
  String get relationalLinkBiasSubtitle => '低いほど広く束ねる(しきい値はコミュニティ別に自動調整)';

  @override
  String get relationalTauSubtitle => '大きいほど時間が離れた投稿もリンクしやすい(τ)';

  @override
  String get relationalSectionWeights => '重み';

  @override
  String get relationalSimilarity => '類似性';

  @override
  String get relationalSimilaritySubtitle => '内容類似+エンティティ一致(内訳は詳細設定)';

  @override
  String get relationalCloseness => '親密度';

  @override
  String get relationalClosenessSubtitle => 'ペア親密度+発話交替(内訳は詳細設定)';

  @override
  String get relationalSectionExtra => '追加判定';

  @override
  String get relationalHardAnchor => 'ハードアンカー(URL/引用先)';

  @override
  String get relationalReactive => '反応表現(それな・わかる等)';

  @override
  String get relationalTtlSubtitle => '会話が沈むまでの時間。投稿間隔からこの範囲内で自動調整';

  @override
  String relationalTtlValue(int min, int max) {
    return '$min〜$max分';
  }

  @override
  String get searchChildSafePostsBlocked => '保護者が投稿の検索を止めています';

  @override
  String get searchChildSafeTrendBlocked => '保護者がトレンドを止めています';

  @override
  String get searchTrendSettings => 'トレンド設定';

  @override
  String get searchTrendCustomize => 'トレンドページをカスタマイズ';

  @override
  String get searchTrendPage => 'トレンドページ';

  @override
  String get searchTrendMenu => 'メニュー';

  @override
  String get searchHint => '検索';

  @override
  String get searchSettings => '検索の設定';

  @override
  String get searchSettingsTendency => '検索結果の指向性/刺激性';

  @override
  String get searchSettingsTrendPlugins => 'トレンドプラグインの設定';

  @override
  String get searchSettingsCacheNetwork => 'キャッシュネットワークの設定';

  @override
  String get searchSettingsComingSoon => 'この設定は準備中です。';

  @override
  String get searchSettingsClearHistory => '最近の検索を消す';

  @override
  String searchRecentUserRemove(String name) {
    return '$name を最近の人から外す';
  }

  @override
  String get searchSettingsCancel => 'キャンセル';

  @override
  String get searchSettingsClearUsers => '最近の人を消す';

  @override
  String get searchWordHistory => '最近の検索';

  @override
  String get searchWordTrend => 'トレンド';

  @override
  String searchWordRemove(String word) {
    return '「$word」を最近の検索から消す';
  }

  @override
  String get searchMediaImage => '画像';

  @override
  String get searchMediaAudio => '音声';

  @override
  String get searchMediaVideo => '動画';

  @override
  String get searchMediaNoCdn => 'メディアで探せるキャッシュネットワークが設定されていません';

  @override
  String get searchMediaTooLarge => 'ファイルが大きすぎます';

  @override
  String get searchMediaPickTitle => '添付するメディア';

  @override
  String get searchMediaByPlugin => 'プラグイン';

  @override
  String get searchMediaSearch => '探す';

  @override
  String get searchMediaRemove => '添付を外す';

  @override
  String get searchMediaAdd => 'メディアで探す';

  @override
  String get searchMediaResultsTitle => 'メディアで探した結果';

  @override
  String get searchMediaErrorTitle => '探せませんでした';

  @override
  String get searchMediaRetry => 'もう一度';

  @override
  String get searchMediaEmpty => '似ている投稿は見つかりませんでした';

  @override
  String searchMediaFailed(String message) {
    return '探せませんでした: $message';
  }

  @override
  String searchMediaScore(int percent) {
    return '$percent%';
  }

  @override
  String get searchFilterSummarySemantics => '絞り込みの項目。押すと開く';

  @override
  String get searchSortRelevance => '関連順';

  @override
  String get searchSortNewest => '新しい順';

  @override
  String get searchSortOldest => '古い順';

  @override
  String get searchSortReactions => 'リアクション多い順';

  @override
  String get searchPeriodAll => 'すべて';

  @override
  String get searchPeriodDay => '24時間';

  @override
  String get searchPeriodWeek => '1週間';

  @override
  String get searchPeriodMonth => '1ヶ月';

  @override
  String get searchPeriodChip => '期間';

  @override
  String get searchAgoJustNow => 'たった今';

  @override
  String searchAgoMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分前',
    );
    return '$_temp0';
  }

  @override
  String searchAgoHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 時間前',
    );
    return '$_temp0';
  }

  @override
  String searchAgoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 日前',
    );
    return '$_temp0';
  }

  @override
  String get serversOpen => 'サーバーを開く';

  @override
  String get serversMenuSignup => 'このサーバーに登録';

  @override
  String get serversMenuLogin => 'このサーバーでログイン';

  @override
  String get serversMenuBrowser => 'ブラウザで開く';

  @override
  String serversUsers(String count) {
    return '$count 人';
  }

  @override
  String serversPosts(String count) {
    return '$count 投稿';
  }

  @override
  String get serversRegistrationOpen => '登録受付中';

  @override
  String get serversRegistrationClosed => '招待制 / 受付停止';

  @override
  String get serversStatsSeparator => ' ・ ';

  @override
  String get serversRaiTitle => 'RAi によるユーザーの傾向';

  @override
  String serversRaiSource(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '公開の投稿 $count 件から、クラウド版 RAi がまとめました',
    );
    return '$_temp0';
  }

  @override
  String get serversInfoTitle => 'サーバー情報';

  @override
  String serversInfoUnavailable(String host) {
    return '$host はサーバー情報を出していません(インスタンスの無いサービスか、取れませんでした)';
  }

  @override
  String serversCountHundredMillions(String value) {
    return '$value億';
  }

  @override
  String serversCountTenThousands(String value) {
    return '$value万';
  }

  @override
  String get sessionUnnamedDevice => '名前のない端末';

  @override
  String get sessionShareAskFirstTitle => 'アクセストークンを共有して、SNS アカウントに一斉ログインしますか?';

  @override
  String sessionShareAskDeviceTitle(String device) {
    return '新しい端末($device)にも SNS のアクセストークンを共有しますか?';
  }

  @override
  String sessionShareAskFirstMessage(String devices) {
    return '新しい端末($devices)でこの RASQ アカウントにログインがありました。「はい」を選ぶと、SNS のアクセストークンを端末間で暗号化(E2E)して共有し、新しい端末も SNS にログインします。RASQ サーバーは中身を読めません。あとから「アカウントのセキュリティ」で変更できます。';
  }

  @override
  String sessionShareAskFirstMessageHandle(String devices, String handle) {
    return '新しい端末($devices)で RASQ アカウント @$handle にログインがありました。「はい」を選ぶと、SNS のアクセストークンを端末間で暗号化(E2E)して共有し、新しい端末も SNS にログインします。RASQ サーバーは中身を読めません。あとから「アカウントのセキュリティ」で変更できます。';
  }

  @override
  String get sessionShareAskDeviceMessage =>
      'この RASQ アカウントに新しい端末からログインがありました。心当たりがなければ「いいえ」を選び、「アカウントのセキュリティ」でその端末をログアウトさせてください。';

  @override
  String sessionShareAskDeviceMessageHandle(String handle) {
    return 'RASQ アカウント @$handle に新しい端末からログインがありました。心当たりがなければ「いいえ」を選び、「アカウントのセキュリティ」でその端末をログアウトさせてください。';
  }

  @override
  String get sessionDeviceListSeparator => '、';

  @override
  String get sessionShareYes => 'はい';

  @override
  String get sessionShareNo => 'いいえ';

  @override
  String sessionShareEmailApproved(String device) {
    return 'メールで承認された端末($device)に、SNS のアクセストークンを共有しました';
  }

  @override
  String sessionShareImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '共有されたアクセストークンで、SNS アカウントに一斉ログインしました($count 件)',
    );
    return '$_temp0';
  }

  @override
  String get sessionShareKeyReplaced =>
      '共有鍵が変更された可能性があるため、トークン共有を停止しました。共有中の端末で共有をオフ→オンにし直してください';

  @override
  String get sessionShareBodyUnreadable =>
      '共有されたトークンを復号できないため、共有を停止しました。共有中の端末で共有をオフ→オンにし直してください';

  @override
  String get sessionLoginFailed => 'ログインに失敗しました';

  @override
  String get sessionSanctionLight => '軽度な制限';

  @override
  String get sessionSanctionModerate => '中レベルの制限(発言に検閲遅延)';

  @override
  String get sessionSanctionSevere => '重度の制限(機能停止)';

  @override
  String get sessionSanctionPermanent => '恒久的な凍結';

  @override
  String get sessionSanctionCategoryAdmission => '登録の審査';

  @override
  String get sessionSanctionCategoryAdmissionHelp =>
      '登録の審査で通らなかったため、RASQ の公開機能は使えません。理由に心当たりが無ければ、解除申請(異議申し立て)ができます';

  @override
  String get sessionSanctionNone => '制限なし';

  @override
  String sessionSanctionBlocked(String feature) {
    return 'アカウントの処置により $feature は利用できません。';
  }

  @override
  String sessionSanctionBlockedUntil(String feature, String until) {
    return 'アカウントの処置により $feature は利用できません($until まで)。';
  }

  @override
  String get sessionFeatureAstellJoin => 'ASTell への参加';

  @override
  String get sessionFeatureAstellCreate => 'ASTell ルームの作成';

  @override
  String get sessionFeatureAstellShare => 'ASTell での共有・チャット';

  @override
  String get sessionFeatureAstellStream => 'ASTell の画面共有・配信';

  @override
  String get sessionFeatureStoreReview => 'ストアのレビュー投稿';

  @override
  String get sessionFeatureAccountFollow => 'RASQ アカウントのフォロー';

  @override
  String get sessionFeaturePost => '投稿';

  @override
  String get sessionFeaturePostMedia => 'メディア付き投稿';

  @override
  String get sessionFeatureDm => 'DM';

  @override
  String get sessionFeatureReaction => 'リアクション';

  @override
  String get sessionCentralNotConfigured => 'RASQ Central の接続先が設定されていません';

  @override
  String get sessionLogoutSnsHeading => 'この RASQ アカウントの SNS アカウント';

  @override
  String get sessionLogoutSnsLogout => 'SNS アカウントもログアウトする';

  @override
  String get sessionLogoutSnsLogoutSubtitle => 'この端末から SNS のログインを消します';

  @override
  String get sessionLogoutSnsMoveToLocal => '「この端末のみ」に移す';

  @override
  String get sessionLogoutSnsMoveToLocalSubtitle => '「この端末のみ」のアカウントで、そのまま使えます';

  @override
  String get sessionCancel => 'キャンセル';

  @override
  String get sessionChildSafeAddBlocked => '保護者が SNS アカウントの追加を止めています';

  @override
  String get sessionAccountKindLocal => 'この端末のみ';

  @override
  String get sessionAccountKindCentral => 'RASQ Central';

  @override
  String get sessionCarryThisAccount => 'この RASQ アカウント';

  @override
  String get sessionCarrySemantics => 'この端末の SNS アカウントを加えますか?';

  @override
  String sessionCarryTitle(int count, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'この端末で開いていた $count 件のアカウントを、$account に加えますか?',
    );
    return '$_temp0';
  }

  @override
  String sessionCarryMessage(String account) {
    return '追加したアカウントは $account に紐づき、他端末や Web コンソールでも使えます。追加しないものは「この端末のみ」に残ります(後から追加も可)。';
  }

  @override
  String get sessionCarryInBundle => '(前にこの RASQ アカウントでつないだもの)';

  @override
  String get sessionCarryNone => '加えない';

  @override
  String sessionCarryAdd(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '選んだ $count 件を加える',
    );
    return '$_temp0';
  }

  @override
  String get settingsActionBarTitle => 'プラグインボタン';

  @override
  String get settingsActionBarBackTooltip => '戻る';

  @override
  String get settingsActionBarBundleManual => '手動配置(バーの (+) から足すまで出ない)';

  @override
  String get settingsActionBarBundleAlone => '単体で末尾';

  @override
  String settingsActionBarBundleInto(String label, String percent) {
    return '「$label」のバンドル($percent%)';
  }

  @override
  String get settingsActionBarAutoOnTitle => '面を開いたとき自動でオン';

  @override
  String get settingsActionBarOn => 'オン';

  @override
  String get settingsActionBarOff => 'オフ';

  @override
  String settingsActionBarAutoDefault(String state) {
    return '既定($state)';
  }

  @override
  String settingsActionBarAutoDefaultDeclared(String state) {
    return '既定($state、プラグインの宣言)';
  }

  @override
  String settingsActionBarAutoOverridden(String state) {
    return '設定で上書き中(既定は $state)';
  }

  @override
  String get settingsActionBarEmptyCaption => 'ストアで追加したプラグインがここに並びます';

  @override
  String get settingsActionBarIntroCaption => 'スイッチを切ると、すべてのアカウントで出なくなります。';

  @override
  String get settingsActionBarIntroDetail =>
      'スイッチは端末全体の主電源(オフなら全アカウント・全面で出ず、自動でも動きません)。「面を開いたとき自動でオン」は、その面を開いた瞬間の初期状態です(面の中で切り替えた値は次に持ち越しません)。';

  @override
  String get settingsActionBarPostTileHeader => '投稿タイル';

  @override
  String get settingsActionBarPostTileEmptyDetail =>
      'post.action を宣言したプラグインがここに並びます(ストアから追加)';

  @override
  String get settingsActionBarViewerHeader => '全画面';

  @override
  String get settingsActionBarViewerEmptyDetail =>
      'viewer.overlay を宣言したプラグイン(QR コード検出など)がここに並びます';

  @override
  String get settingsActionBarViewerPlacement => '全画面アクションバーの ON / OFF ボタン';

  @override
  String get settingsActionBarMediaHeader => '加工画面';

  @override
  String get settingsActionBarMediaEmptyDetail =>
      'composer.media を宣言したプラグインがここに並びます';

  @override
  String settingsActionBarFilterPlacement(String placement) {
    return 'フィルター · $placement';
  }

  @override
  String get settingsActionBarComposerTextHeader => 'コンポーザー本文';

  @override
  String get settingsActionBarComposerTextEmptyDetail =>
      'composer.text を宣言したプラグインがここに並びます';

  @override
  String get settingsActionBarComposerTextPlacement =>
      'コンポーザーのアクションバーの ON / OFF ボタン(長押しで設定)';

  @override
  String get settingsActionBarTransformHeader => '投稿加工(自動)';

  @override
  String get settingsActionBarTransformEmptyDetail =>
      'post.transform を宣言したプラグインがここに並びます';

  @override
  String get settingsActionBarTransformPlacement => '表示前に本文を加工(ボタン無し)';

  @override
  String settingsActionBarThisAccountHeader(String account) {
    return 'このアカウント($account)';
  }

  @override
  String get settingsActionBarNoAccount => '未選択';

  @override
  String get settingsActionBarThisAccountEmptyCaption => 'このアカウントで出すかどうか';

  @override
  String get settingsActionBarThisAccountEmptyDetail =>
      '投稿タイルのボタンを、このアカウントで出すかどうか';

  @override
  String settingsActionBarSlotSubtitle(String plugin, String tags) {
    return '$plugin · タグ: $tags';
  }

  @override
  String get settingsActionBarThresholdTitle => '束ねる閾値';

  @override
  String get settingsActionBarThresholdSubtitle => '似たボタンをまとめる度合い';

  @override
  String get settingsActionBarThresholdDetail => 'タグの類似度がこれ以上なら既存ボタンのバンドルに入る';

  @override
  String get settingsActionBarEditButton => 'アクションバーを編集';

  @override
  String get settingsActionBarAppButtonsHeader => 'アプリのボタン';

  @override
  String get settingsActionBarMediaLimitButtonTitle => '添付の「4 枚まで」の切り替え';

  @override
  String get settingsActionBarMediaLimitButtonSubtitle =>
      '横に並べる添付が 5 枚以上の投稿のバーに出す';

  @override
  String get settingsActionBarMediaLimitFourTitle => '横に並べるときも 4 枚まで';

  @override
  String get settingsActionBarMediaLimitFourSubtitle =>
      'オフ(既定)なら全部を横に送る。縦の並びはいつも 4 枚まで';

  @override
  String settingsActionBarOpenPluginPage(String name) {
    return '$name のページを開く';
  }

  @override
  String get settingsBackendTitle => 'RASQ サーバー';

  @override
  String get settingsBackendErrorUnparseable =>
      '接続先を解釈できません。「http://192.168.3.14:8080」や「https://central.example」の形で入れてください。';

  @override
  String get settingsBackendSaved => '保存しました';

  @override
  String get settingsBackendErrorEnterUrl =>
      '接続先を入力してください(例: http://192.168.3.14:8080)';

  @override
  String get settingsBackendCentralNotCentralHint =>
      'Central の欄に、ORGATE ではなく RASQ Central の接続先を入れてください';

  @override
  String settingsBackendCentralConnectFailed(
    String url,
    String error,
    String hint,
  ) {
    return '接続できませんでした($url)— $error$hint';
  }

  @override
  String settingsBackendCentralOk(String algorithm, String keyHead) {
    return '接続 OK — 署名鍵 $algorithm $keyHead…';
  }

  @override
  String settingsBackendAccountLine(String handle, String displayName) {
    return 'RASQ アカウント: @$handle ($displayName)';
  }

  @override
  String get settingsBackendAccountNotCreatedLine =>
      'RASQ アカウント: 未作成(下の「RASQ アカウントを開く」から作成できます)';

  @override
  String settingsBackendAccountLoadFailedLine(String error) {
    return 'RASQ アカウントを取得できませんでした — $error';
  }

  @override
  String get settingsBackendOrgateNotConfiguredLine =>
      'ORGATE: 未設定(RASQ アカウントにログインできません)';

  @override
  String settingsBackendOrgateOk(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個',
    );
    return 'ORGATE: 接続 OK — トークンの公開鍵 $_temp0';
  }

  @override
  String settingsBackendOrgateNoKeys(String url) {
    return 'ORGATE: 応答にトークンの公開鍵がありません($url)';
  }

  @override
  String settingsBackendOrgateConnectFailed(String url, String error) {
    return 'ORGATE に接続できませんでした($url)— $error';
  }

  @override
  String get settingsBackendCaption =>
      'RASQ アカウントやストアのサーバーの接続先です。SNS の投稿やタイムラインは、ここを通りません。';

  @override
  String get settingsBackendCaptionDetail =>
      'RASQ Central は公開・共有のもの(プロフィール・ストア・ASTell・投稿・リストなど)のサーバー、ORGATE は本人だけの情報(ログイン・パスワード・メールアドレス)と Mastodon などのログイン(OAuth ブローカー)のサーバーです。RASQ アカウントへのログインは ORGATE で行い、そのトークンを Central にも使います。SNS の投稿やタイムラインはどちらも通らず、プラグインが各インスタンスへ直接接続します。';

  @override
  String get settingsBackendCentralLabel => 'RASQ Central の接続先(空なら ORGATE を流用)';

  @override
  String get settingsBackendOrgateLabel => 'ORGATE(ログイン・本人だけの情報)の接続先';

  @override
  String get settingsBackendSaveButton => '保存';

  @override
  String get settingsBackendTestButton => '接続テスト';

  @override
  String get settingsBackendCentralDisconnected =>
      'Central: 未接続(RASQ アカウントは作れません)';

  @override
  String get settingsBackendCentralDisconnectedDetail =>
      'Central: 未接続 — プラグインストアは同梱のものだけ、RASQ アカウントは作成できません(この端末のみ)。';

  @override
  String get settingsBackendOrgateDisconnected =>
      'ORGATE: 未接続(RASQ アカウントにログインできません)';

  @override
  String get settingsBackendTestEndpointsSection => 'テスト用の接続先';

  @override
  String get settingsBackendTestEndpointsTitle =>
      'ダミーの SNS とデモの Central / ORGATE を使う';

  @override
  String get settingsBackendTestEndpointsSubtitle => 'プレビューの録画用';

  @override
  String settingsBackendTestEndpointsDetail(
    String misskeyHost,
    String mastodonHost,
    String blueskyHost,
    String centralPort,
    String orgatePort,
  ) {
    return 'プレビュー録画用。Misskey / Mastodon / Bluesky の $misskeyHost / $mastodonHost / $blueskyHost をこのアドレスのダミーへ向け、Central(:$centralPort)と ORGATE(:$orgatePort)も切り替えます';
  }

  @override
  String get settingsBackendTestAddressLabel =>
      'ダミー環境のアドレス(同じ機械なら 127.0.0.1、ほかの機械なら その IP)';

  @override
  String get settingsBackendTestCaption => 'SNS のログイン画面で、サーバーに上のホスト名を入れてください。';

  @override
  String get settingsBackendTestCaptionDetail =>
      'SNS は各ログイン画面でサーバーに上のホスト名を入れます(許可ページは自動で通ります。Bluesky の ID / パスワードは何でも可)。RASQ アカウントはアカウントのログインから。切り替えたら、すでにログインしている SNS は次の読み込みから新しい接続先になります。';

  @override
  String get settingsBackendAccountSection => 'RASQ アカウント';

  @override
  String settingsBackendAccountLoadError(String error) {
    return 'アカウントを取得できませんでした: $error';
  }

  @override
  String get settingsBackendNoServer => '接続先が設定されていません。';

  @override
  String get settingsBackendAccountNotCreated => 'RASQ アカウントは未作成です。';

  @override
  String get settingsBackendOpenAccountButton => 'RASQ アカウントを開く';

  @override
  String get settingsBackendAccountDeviceOnly =>
      'この端末でだけ有効なアカウントです。ハンドルと表示名はプロフィール編集から変更できます。';

  @override
  String get settingsBackendBundleSection => 'アカウントバンドル';

  @override
  String get settingsBackendBundleCaption =>
      'まとめるときに送るのは、SNS アカウントの一覧だけです。ログインの鍵は、端末間の共有・Web 版・アカウントページへの投稿の表示を選んだときだけ送ります。';

  @override
  String get settingsBackendBundleCaptionDetail =>
      '束ねるときにサーバーへ送るのは、SNS の種類・サーバー・アカウント・表示名だけ。アクセストークンは、端末間の共有(E2E、サーバーは読めない)、Web 版の保管庫(サーバーの鍵で暗号化、サーバーは復号できる)、アカウントページへの投稿の表示(同上)を選んだときだけ送る(プライバシーポリシー第 4 項)。';

  @override
  String get settingsBackendNoSessions => 'ログイン中のアカウントはありません。';

  @override
  String get settingsColumnsTitle => 'カラムの幅';

  @override
  String get settingsColumnsIntroCaption => 'タブレットや PC など広い画面で、左右のカラムの幅を決めます。';

  @override
  String get settingsColumnsIntroDetail =>
      '幅の広い画面(タブレット / デスクトップ / Web)で、小型カラム(検索や、ページを開いた側)と大型カラム(開いたページ)の幅の比を決めます。';

  @override
  String get settingsColumnsSplitHeader => '小型 / 大型カラムの比';

  @override
  String settingsColumnsSplitDefault(String hint) {
    return '$hint(既定)';
  }

  @override
  String get settingsColumnsLargeWidthLabel => '大型カラムの幅';

  @override
  String get settingsColumnsSmallWidthLabel => '小型カラムの幅';

  @override
  String get settingsColumnsShrinkCaption => '画面に入らないときは、自動で縮めます。';

  @override
  String settingsColumnsShrinkDetail(String minWidth) {
    return '画面が狭くて入らないときは、もう片方のカラムを $minWidth px 以上残し、小型カラムが大型カラムより広くならないように縮めます。';
  }

  @override
  String get settingsColumnsSwingInColumnTitle => 'Swing を右のカラムで開く';

  @override
  String get settingsColumnsSwingInColumnSubtitle =>
      'オフのときは全画面で開きます(はじめはオン。全画面を指定したプラグインの Swing はいつも全画面)';

  @override
  String get settingsColumnsCurrentHeader => 'いまの画面での幅';

  @override
  String settingsColumnsPreviewWidths(String small, String large) {
    return '小型 $small px / 大型 $large px';
  }

  @override
  String get settingsColumnsNarrowCaption => 'いまの画面は狭いので、カラムは 1 つです。';

  @override
  String settingsColumnsNarrowDetail(String breakpoint) {
    return 'いまの画面は幅が狭いので、カラムを 1 つだけ出しています($breakpoint px 以上で小型 / 大型のカラムに分かれます)。';
  }

  @override
  String get settingsColumnsPreviewSmall => '小型';

  @override
  String get settingsColumnsPreviewLarge => '大型';

  @override
  String get settingsColumnsTimelineDeckMode => 'タイムラインを横に並べる';

  @override
  String get settingsColumnsTimelineColumnWidth => 'タイムラインの幅（論理ピクセル）';

  @override
  String get settingsColumnsTimelineWidthAuto => '自動';

  @override
  String get settingsCommonSeparator => ' ・ ';

  @override
  String settingsCommonBullet(String text) {
    return '・$text';
  }

  @override
  String settingsCommonRange(int min, int max) {
    return '$min〜$max';
  }

  @override
  String get settingsComposerTitle => '投稿コンポーザー';

  @override
  String get settingsComposerAutoAccountTitle => '投稿アカウントの自動選択';

  @override
  String get settingsComposerAutoAccountSubtitle =>
      '下書きに合うアカウントへ、投稿先を自動で切り替えます';

  @override
  String get settingsComposerAutoAccountDetail =>
      '下書きの内容がポスト先の絞り込みに合うアカウントへ、投稿先を自動で切り替えます(手動選択が常に優先)';

  @override
  String get settingsComposerRasqLinkedTitle => 'RASQ アカウントへも連動投稿する';

  @override
  String get settingsComposerRasqLinkedSubtitle =>
      '複数のアカウントに投稿するとき、RASQ アカウントも選べます';

  @override
  String get settingsComposerRasqLinkedDetail =>
      '複数選択モードで、RASQ アカウントの行も選べるようになります(通常投稿 / ノード連動)。届け方と絞り込みは「投稿先のカスタマイズ」の RASQ のタブで決めます。RASQ の上限(1000 文字 / 添付 6 つ / 投票 6 個 / 投稿 3 件)を超える投稿は、RASQ へは送られません';

  @override
  String get settingsComposerDefaultVisibilityTitle => '公開範囲の既定';

  @override
  String get settingsComposerDefaultVisibilityLast => '前回の選択(アプリを開いている間)';

  @override
  String get settingsComposerDefaultVisibilityNote =>
      '投稿コンポーザーを開いたときの公開範囲です。その SNS で選べない範囲は、選べる範囲になります。返信と DM は今まで通りです。';

  @override
  String get settingsEmomTitle => 'EmoM の閾値';

  @override
  String get settingsEmomBandLow => '控えめ — 運営が制限したトレンドを早めに隠します';

  @override
  String get settingsEmomBandMiddle => 'ふつう';

  @override
  String get settingsEmomBandHigh => '広め — 運営が強く制限したトレンドだけを隠します';

  @override
  String get settingsEmomStatusSending => '送っています…';

  @override
  String get settingsEmomStatusNoAccount =>
      'RASQ アカウントでログインすると公開できます(この端末では使えます)';

  @override
  String get settingsEmomStatusFailed =>
      '送れませんでした。次に開いたとき(またはトレンドを読み直したとき)送り直します';

  @override
  String settingsEmomStatusDisclosed(String value) {
    return '公開しています(値 $value)';
  }

  @override
  String get settingsEmomStatusPending => 'まだ届いていません';

  @override
  String get settingsEmomStatusNotDisclosed => '公開していません';

  @override
  String get settingsEmomIntro =>
      'EmoM は投稿やトレンドの刺激の強さを見積もるモデルです(準備中)。現在この閾値は、運営がトレンドを制限する際の目安にのみ使います。';

  @override
  String get settingsEmomThresholdLabel => '閾値';

  @override
  String get settingsEmomScaleLow => '低い(隠れやすい)';

  @override
  String get settingsEmomScaleHigh => '高い(隠れにくい)';

  @override
  String settingsEmomExplanation(String defaultValue) {
    return '閾値が高いほど制限されたトレンドが隠れにくくなり、低いほど早めに隠れます(既定: $defaultValue)。';
  }

  @override
  String get settingsEmomDiscloseTitle => '閾値を公開する(制限の目安に使う)';

  @override
  String get settingsEmomDiscloseSubtitle =>
      '値のみをサーバーに送り、運営は全体の分布だけを参照します(個人の値は見ません)。オフにすると送信済みの値を削除します。';

  @override
  String get settingsEmomRestrictionExplanation =>
      '運営がトレンドを「N%」で制限すると、閾値の低い N% 相当のユーザーに表示されなくなります(非公開でも端末の閾値で同様に判定。閾値はこの端末に保存)。「全員に非表示」は閾値に関係なく隠れます。';

  @override
  String get settingsHomeTitle => '全ての設定';

  @override
  String get settingsHomeSearchHint => '設定や操作を検索';

  @override
  String get settingsHomeSearchClear => '消す';

  @override
  String get settingsHomeSearchError => '設定を探せませんでした';

  @override
  String get settingsHomeSearchEmpty => '見つかりませんでした';

  @override
  String settingsHomeSearchEmptyHint(String query) {
    return '「$query」に当たる設定はありません。言い方を変えるか、RAi に聞いてみてください';
  }

  @override
  String get settingsHomeSearchOperations => '操作(RAi が案内します)';

  @override
  String get settingsHomeOtherHeader => 'その他の設定';

  @override
  String get settingsHomeComposer => '投稿コンポーザー';

  @override
  String get settingsHomeComposerKeywords => '投稿の画面,下書き';

  @override
  String get settingsHomeThemeKeywords => '着せ替え,テーマ,ダークモード,ライト,色,フォント';

  @override
  String get settingsHomeAccountImportant => 'アカウントの重要設定';

  @override
  String get settingsHomeAccountImportantSubtitle => 'パスワードの変更やアカウント削除は web 版で';

  @override
  String get settingsHomeAccountImportantDetail =>
      'パスワードの再設定やアカウント削除など、パスワードがいる処理は web 版で行います';

  @override
  String settingsHomeLogout(String handle) {
    return '@$handleからログアウト';
  }

  @override
  String get settingsHomeLogoutConfirmTitle => 'ログアウトしますか？';

  @override
  String get settingsHomeLogoutConfirmMessage => 'このアカウントのプラグイン構成はデバイスに残ります。';

  @override
  String get settingsHomeLogoutConfirm => 'ログアウト';

  @override
  String get settingsHomeCancel => 'キャンセル';

  @override
  String get settingsHomeOk => 'OK';

  @override
  String get settingsHomeGenericTitle => '設定';

  @override
  String get settingsHomeUnknownSection => '不明な設定セクション';

  @override
  String get settingsHomeThemeModeSystem => 'システム';

  @override
  String get settingsHomeThemeModeLight => 'ライト';

  @override
  String get settingsHomeThemeModeDark => 'ダーク';

  @override
  String get settingsHomePlaceholder => 'この設定は準備中です。';

  @override
  String get settingsHomePlaceholderDetail =>
      'この設定は第二階層以降の仕様確定後(M4: FOW/DSL 描画)に実装します。';

  @override
  String get settingsHomePageMissing => 'このページはありません';

  @override
  String get settingsHomePageMissingHint => 'このアカウントの SNS には、この設定がありません。';

  @override
  String get settingsHomePageLoadError => '設定ページを読み込めません';

  @override
  String get settingsHomeRemoteLoadError => 'サーバーから設定を取得できません';

  @override
  String get settingsHomeRemotePermissionHint =>
      '\n\nアプリの権限が不足しています。一度ログアウトして再ログインすると、新しい権限が付与されます。';

  @override
  String get settingsHomeSaveFailed => '保存できませんでした';

  @override
  String get settingsHomeChildLocked => '見守り中のため、ここは変えられません(閲覧注意のメディアは必ず隠します)。';

  @override
  String get settingsHomeTargetAccount => '設定するアカウント';

  @override
  String settingsHomeMissingSnsPage(String area) {
    return 'SNS プラグインが設定ページ \"$area\" を提供していません';
  }

  @override
  String get settingsHomeSecurityKeywords =>
      'メール,メールアドレス,メール設定,メールの確認,Eメール,email,mail,パスワード,確認コード,2 段階,二段階,ログイン,セキュリティ,退会';

  @override
  String get settingsHomeUltraLowRestartTitle => '次の起動から切り替わります';

  @override
  String get settingsHomeUltraLowRestartMessage =>
      'アプリを閉じて開き直すと、極低リソースモードが切り替わります。';

  @override
  String get settingsInvitesTitle => '招待コード';

  @override
  String get settingsInvitesEntrySubtitle => 'RASQ に人を招くコードを出す';

  @override
  String get settingsInvitesCaption =>
      '招待コードを受け取った人は、登録時に入力すると審査に進めます。コードは発行時のみ表示されるため、その場でコピーしてください';

  @override
  String settingsInvitesRemaining(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'あと $count 個出せます',
    );
    return '$_temp0';
  }

  @override
  String get settingsInvitesIssueButton => '招待コードを出す';

  @override
  String settingsInvitesIssueFailed(String error) {
    return '招待コードを出せませんでした: $error';
  }

  @override
  String get settingsInvitesIssuedTitle => '招待コードを出しました';

  @override
  String settingsInvitesIssuedText(int uses, String date) {
    return '$uses 人まで使えます($date まで)。この画面を閉じると、このコードはもう表示されません';
  }

  @override
  String get settingsInvitesCopyCode => 'コードをコピー';

  @override
  String get settingsInvitesCopied => '招待コードをコピーしました';

  @override
  String get settingsInvitesCopyMessage => '招待の文をコピー';

  @override
  String settingsInvitesShareMessage(String code) {
    return 'RASQ に招待します。アカウントを作るときに、招待コード $code を入れてください';
  }

  @override
  String get settingsInvitesMessageCopied => '招待の文をコピーしました';

  @override
  String get settingsInvitesIssuedHeader => '出したコード';

  @override
  String get settingsInvitesNone => 'まだ出していません';

  @override
  String settingsInvitesItemTitle(String hint) {
    return '$hint…';
  }

  @override
  String settingsInvitesItemActive(int used, int uses, String date) {
    return '$used / $uses 人が使用・$date まで';
  }

  @override
  String settingsInvitesItemExpired(int used, int uses) {
    return '$used / $uses 人が使用・期限切れ';
  }

  @override
  String settingsInvitesItemRevoked(int used, int uses) {
    return '$used / $uses 人が使用・止められました';
  }

  @override
  String get settingsLearningTitle => 'タイムラインのアルゴリズム改良';

  @override
  String settingsLearningError(String error) {
    return 'できませんでした — $error';
  }

  @override
  String get settingsLearningGrantConfirmButton => '同意して参加する';

  @override
  String get settingsLearningGrantPointOptional =>
      '任意です。断っても、やめても、RASQ の機能や有料機能はそのまま使えます';

  @override
  String get settingsLearningGrantPointScope =>
      '対象は、あなたが自分で書いた公開の投稿と、その投稿どうしが同じ会話かどうかだけです';

  @override
  String get settingsLearningGrantPointExcluded =>
      'ほかの人の投稿、DM、限定公開の投稿、ASTell の会話、RAi の質問と答えは送りません';

  @override
  String get settingsLearningGrantPointVerifiedOnly =>
      '持ち主の確認が済んだ SNS アカウントの投稿だけを受け付けます';

  @override
  String get settingsLearningGrantPointPurpose =>
      'リレーショナルタイムラインの会話のまとめ方の改善に使います';

  @override
  String get settingsLearningGrantPointDeletion => 'やめたときは、送ったデータをすぐに消します';

  @override
  String get settingsLearningGrantExtendedNotice =>
      '検証用の設定です。ほかの人の投稿の判定や RAi のやりとりも送ります。';

  @override
  String get settingsLearningGrantExtendedNoticeDetail =>
      'CENTRAL_LEARNING_SCOPE=extended(S-049 / S-050)。正式な環境では使わない。';

  @override
  String get settingsLearningGrantScopeDetail =>
      'D-370 / S-051。関連 TL の会話イベントから自分の投稿(公開と分かるもの。Bluesky はすべて公開)だけを POST /me/learning/contributions へ(v2、self = 自分の SNS アカウント)。Central は持ち主の確認(sns_links.verified_at)と、全投稿が a=-1・vis=public かを確かめる。受け取るたびに年齢と保護者の同意も確かめ直す。本文の @メンションと URL は伏せる。';

  @override
  String get settingsLearningGrantReadFullButton => '説明の全文を読む';

  @override
  String get settingsLearningGrantAgreeCheckbox => '説明を読み、データの提供に同意します';

  @override
  String settingsLearningDocumentVersion(String version) {
    return '文書の版: $version';
  }

  @override
  String get settingsLearningAgeTitle => '年齢の申告';

  @override
  String get settingsLearningAgeConfirmButton => '申告する';

  @override
  String get settingsLearningGuardianConsent => '保護者の同意を得ています';

  @override
  String get settingsLearningAgeDeclared => '年齢を申告しました';

  @override
  String get settingsLearningCodeSheetTitle => '撤回用のコードで撤回';

  @override
  String get settingsLearningCodeConfirmButton => '撤回する';

  @override
  String get settingsLearningCodeSheetBody =>
      '同意したときに発行されたコードを入れます。提供した RASQ アカウントに入れなくなった場合でも撤回できます。';

  @override
  String get settingsLearningCodeHint => '撤回用のコード';

  @override
  String get settingsLearningWithdrawnByCode => 'やめました。送ったデータは消します';

  @override
  String get settingsLearningReasonAgeRequired => '年齢の申告が必要です';

  @override
  String get settingsLearningReasonUnder16 => '16 歳以上から参加できます';

  @override
  String get settingsLearningReasonGuardianRequired => '16〜17 歳の人は、保護者の同意が必要です';

  @override
  String get settingsLearningIntroNotice =>
      'あなたが書いた公開投稿を改善データとして提供し、リレーショナルタイムラインの会話のまとめ方の改良に協力できます。提供は任意で、いつでもやめられます。';

  @override
  String get settingsLearningIntroNoticeDetail =>
      'D-243 / D-363 / D-370。同意は Central の account_consents(kind = learning)に記録。既定の範囲(own)では、関連 TL の会話の中の自分の公開投稿だけを POST /me/learning/contributions へ送る。正式な環境では受付を閉じる(CENTRAL_LEARNING_OPEN=false)。';

  @override
  String get settingsLearningReadAboutTitle => '説明を読む';

  @override
  String get settingsLearningReadAboutSubtitle => '送るもの、使いみち、保存する期間';

  @override
  String get settingsLearningStatusSection => '状態';

  @override
  String get settingsLearningServerNotConfiguredTitle => 'RASQ サーバーの接続先が未設定です';

  @override
  String get settingsLearningServerNotConfiguredSubtitle => '接続先を入れると確認できます';

  @override
  String get settingsLearningNoAccountTitle => 'RASQ アカウントが未作成です';

  @override
  String get settingsLearningNoAccountSubtitle => 'データの提供は RASQ アカウントごとに記録します';

  @override
  String settingsLearningLoadError(String error) {
    return '取得できませんでした: $error';
  }

  @override
  String get settingsLearningStatusTitle => '貢献';

  @override
  String get settingsLearningStatusJoined => '参加中';

  @override
  String get settingsLearningStatusNotJoined => '参加していません';

  @override
  String get settingsLearningSinceTitle => '同意した日';

  @override
  String get settingsLearningOpenTitle => '受付';

  @override
  String get settingsLearningOpenYes => '受付中';

  @override
  String get settingsLearningOpenNo => 'まだ始まっていません';

  @override
  String get settingsLearningAgeUndeclared => '未申告';

  @override
  String get settingsLearningSentTitle => '提供した改善データ';

  @override
  String settingsLearningSentValue(int relational, int rai) {
    String _temp0 = intl.Intl.pluralLogic(
      relational,
      locale: localeName,
      other: '$relational 件',
    );
    String _temp1 = intl.Intl.pluralLogic(
      rai,
      locale: localeName,
      other: '$rai 件',
    );
    return '会話 $_temp0 ・ RAi $_temp1';
  }

  @override
  String get settingsLearningExamplesTitle => 'クラウドの判定の例';

  @override
  String settingsLearningExamplesValue(int examples, int hardNegative) {
    String _temp0 = intl.Intl.pluralLogic(
      examples,
      locale: localeName,
      other: '$examples 件',
    );
    String _temp1 = intl.Intl.pluralLogic(
      hardNegative,
      locale: localeName,
      other: '$hardNegative 件',
    );
    return '$_temp0(怪しいけど違う $_temp1)';
  }

  @override
  String get settingsLearningPostsLabelsTitle => '投稿 / ラベル';

  @override
  String get settingsLearningModelsTitle => 'このデータを使ったモデル';

  @override
  String get settingsLearningModelsNone => 'なし';

  @override
  String get settingsLearningModelsSeparator => '、';

  @override
  String get settingsLearningWithdrawTitle => '貢献をやめる';

  @override
  String get settingsLearningWithdrawMessage => 'データを送るのをすぐに止め、送ったデータも消します。';

  @override
  String get settingsLearningWithdrawConfirm => 'やめる';

  @override
  String get settingsLearningCancel => 'キャンセル';

  @override
  String get settingsLearningWithdrawn => '撤回しました';

  @override
  String get settingsLearningDeclareAgeButton => '年齢を申告する';

  @override
  String get settingsLearningGranted =>
      '参加しました。下のコードを控えておくと、ログインできなくなってもやめられます';

  @override
  String get settingsLearningGrantButton => '内容を確認して参加する';

  @override
  String get settingsLearningGrantClosedButton => '受付はまだ始まっていません';

  @override
  String get settingsLearningCodeSection => '撤回用のコード';

  @override
  String get settingsLearningCodeSubtitle =>
      'タップでコピー。ログインできなくなっても、このコードでやめられます';

  @override
  String get settingsLearningCodeCopied => '撤回用のコードをコピーしました';

  @override
  String get settingsLearningCodeStoredOnGrantDevice =>
      '撤回用のコードは、同意した端末に控えてあります。';

  @override
  String get settingsLearningOtherSection => 'そのほか';

  @override
  String get settingsLearningByCodeTitle => '撤回用のコードでやめる';

  @override
  String get settingsLearningByCodeSubtitle => 'ログインできなくなったとき';

  @override
  String get settingsLearningDeletionCaption =>
      'アカウントを削除したときも、送ったデータは消えます。ほかの人が参加しているかは、だれにも調べられません。';

  @override
  String get settingsLearningDeletionCaptionDetail =>
      'RASQ アカウントを削除したときも、提供の停止と提供済みデータの削除が同時に始まります(learning_contributions は accounts の削除で消える)。ほかの人がデータを提供しているかどうかは、だれにも調べられません(GET /me/learning は自分の状態だけ)。';

  @override
  String get settingsLearningKindsSection => '送るもの';

  @override
  String get settingsLearningKindRelationalTitle => '自分の公開投稿';

  @override
  String get settingsLearningKindRelationalSubtitleExtended => 'タイムラインでまとまった会話';

  @override
  String get settingsLearningKindRelationalSubtitle =>
      'タイムラインで会話にまとまった、あなたの公開の投稿';

  @override
  String get settingsLearningKindRelationalDetailExtended =>
      '会話イベント(束)の公開の投稿。書き手ごとに学習してよいかを判定し、許可の書き手と自分の投稿だけを送る。本文の @メンションと URL は伏せる。';

  @override
  String get settingsLearningKindRelationalDetail =>
      'D-370。会話イベントの中の自分の投稿(公開と分かるもの)と、その投稿どうしが同じ会話であること(関連のラベル)。ほかの人の投稿は数(参加者・投稿数)だけ。';

  @override
  String get settingsLearningUnverifiedNotice =>
      '持ち主の確認が済んでいない SNS アカウントの投稿は受け付けられませんでした。プロフィールの編集から確認できます。';

  @override
  String get settingsLearningUnverifiedButton => '確認する';

  @override
  String get settingsLearningKindCloudTitle => 'クラウドでまとめる';

  @override
  String get settingsLearningKindCloudSubtitle => '迷う会話のまとまりを、クラウドの RAi が判断します';

  @override
  String get settingsLearningKindCloudDetail =>
      'D-367 / S-050。端末のエンジンがしきい値の近くで決めた結び付き(投稿 → 会話)を POST /me/relational/judge に送り、クラウドの LLM の判定で組み直す。書き手が許可済みの組だけ。判定の例(怪しいけど違う = hard_negative、分けたけど同じ = hard_positive)は学習用に残り、やめると消える。';

  @override
  String get settingsLearningKindRaiSubtitle => 'RAi への質問と答え';

  @override
  String get settingsLearningKindRaiDetail =>
      '質問(@メンションと URL は伏せる)、答え、モード、使った関数の名前、モデルの id。ほかの人の投稿は含めない。';

  @override
  String get settingsLearningPreloadTitle => '端末のモデルを先に読み込む';

  @override
  String get settingsLearningPreloadSubtitle => '判定の下見を早くします(ダウンロード済みのときだけ)';

  @override
  String get settingsLearningPreloadDetail =>
      'RAi の端末内モデル(既定 Qwen3.5 2B)を起動の少しあとに読み込み、書き手の下見に使う。未ダウンロードならダウンロードはしない(規則だけで下見)。';

  @override
  String get settingsLearningDebugSection => '開発者向けの詳細';

  @override
  String get settingsLearningDebugActiveTitle => '集めているか';

  @override
  String get settingsLearningDebugActiveYes => 'はい';

  @override
  String get settingsLearningDebugActiveNo => 'いいえ(同意・受付・見守りを確認)';

  @override
  String get settingsLearningDebugScopeTitle => '受け付ける範囲';

  @override
  String get settingsLearningDebugScopeExtended => 'extended(検証用)';

  @override
  String get settingsLearningDebugScopeOwn => 'own(自分の公開投稿だけ)';

  @override
  String get settingsLearningDebugPendingTitle => '送信待ち';

  @override
  String settingsLearningDebugPendingValue(String relational, String rai) {
    return '会話 $relational ・ RAi $rai';
  }

  @override
  String get settingsLearningDebugSentTitle => 'この起動で送った';

  @override
  String settingsLearningDebugSentValue(
    String relational,
    String rai,
    String skipped,
  ) {
    return '会話 $relational ・ RAi $rai ・ 見送り $skipped';
  }

  @override
  String settingsLearningDebugCloudValue(
    String decisions,
    String hardNegative,
    String hardPositive,
    String agree,
    String pending,
    String skipped,
  ) {
    return '判定 $decisions(怪しいけど違う $hardNegative ・ 分けたけど同じ $hardPositive ・ 一致 $agree)・ 待ち $pending ・ 見送り $skipped';
  }

  @override
  String get settingsLearningDebugCloudOff => 'オフ';

  @override
  String get settingsLearningDebugModelTitle => '端末のモデル';

  @override
  String get settingsLearningDebugFlushing => '送信中…';

  @override
  String get settingsLearningDebugFlushButton => '今すぐ送る';

  @override
  String get settingsLearningDebugVerdictsSection => '書き手の判定';

  @override
  String get settingsLearningDebugLogSection => '記録';

  @override
  String get settingsLearningItemFromSns => 'SNS の設定か自己紹介に断りがあるので OFF にしています';

  @override
  String get settingsLearningItemUnknown => '設定を読めなかったので、OFF にしています';

  @override
  String get settingsLearningItemNotConsent =>
      'この項目を ON にする操作や既読にする操作とは別に、改善データの提供には設定の「タイムラインのアルゴリズム改良」で同意が必要です。提供済みのデータは、そこで同意を撤回すると削除されます。';

  @override
  String get settingsLearningItemAllowFailed =>
      'RASQ のサーバーに保存できなかったので、OFF のままです';

  @override
  String get settingsLearningItemRefuseFailed =>
      'この端末では OFF にしました。RASQ のサーバーにはまだ届いていません';

  @override
  String get settingsLegalTitle => 'ヘルプ、法的表示';

  @override
  String get settingsLegalVersionTitle => 'バージョン';

  @override
  String get settingsLegalHelpTitle => 'ヘルプ';

  @override
  String get settingsLegalTourTitle => 'RASQ の使い方をもう一度見る';

  @override
  String get settingsLegalCookiesTitle => 'クッキーについて';

  @override
  String get settingsLegalPluginTermsHeader => 'SNS プラグインの規約';

  @override
  String get settingsLegalPluginNoTerms => '規約の記載なし';

  @override
  String get settingsLegalLicensesHeader => 'ライセンス';

  @override
  String get settingsLegalLicensesTitle => 'オープンソースライセンス';

  @override
  String get settingsLegalLicensesSubtitle => 'Flutter と同梱ライブラリ';

  @override
  String get settingsMuteBlockTitle => 'ミュート/ブロック';

  @override
  String get settingsMuteBlockBlockTab => 'ブロック';

  @override
  String get settingsMuteBlockMuteTab => 'ミュート';

  @override
  String get settingsMuteBlockBlockedUsers => 'ブロックしたユーザー';

  @override
  String get settingsMuteBlockBlockedWords => 'ブロックしたワード';

  @override
  String get settingsMuteBlockBlockedLists => 'ブロックしたリスト';

  @override
  String get settingsMuteBlockComingSoonHint => '準備中です';

  @override
  String get settingsMuteBlockComingSoonDetail => 'ワード/リストのブロックは M2 後半';

  @override
  String get settingsMuteBlockRetryButton => '再読み込み';

  @override
  String get settingsMuteBlockNoBlockedUsers => 'ブロックしたユーザーはいません';

  @override
  String get settingsMuteBlockNoMutedUsers => 'ミュートしたユーザーはいません';

  @override
  String get settingsMuteBlockBlockButton => 'ブロック';

  @override
  String get settingsMuteBlockMuteButton => 'ミュート';

  @override
  String get settingsMuteBlockBlockingButton => 'ブロック中';

  @override
  String get settingsMuteBlockMutingButton => 'ミュート中';

  @override
  String get settingsMuteBlockWordsHint => 'ワードを足す(空白で区切ると全部を含むもの、/…/ は正規表現)';

  @override
  String get settingsMuteBlockWordsAdd => '足す';

  @override
  String get settingsMuteBlockWordsNote =>
      '当たる投稿は、タイムライン・検索・通知に出しません(この端末の全アカウント)。';

  @override
  String get settingsMuteBlockWordsSyncTitle => 'SNS のミュートワードにも反映';

  @override
  String get settingsMuteBlockWordsSyncSubtitle =>
      '足す / 外すたびに、対応している SNS(いまは Misskey)のアカウントにも';

  @override
  String get settingsMuteBlockWordsImport => 'SNS のミュートワードを取り込む';

  @override
  String get settingsMuteBlockWordsEmpty => 'ブロックしたワードはありません';

  @override
  String get settingsMuteBlockWordsRemove => '外す';

  @override
  String get settingsMuteBlockMutedUsers => 'ミュートしたユーザー';

  @override
  String get settingsMuteBlockNotifMute => '通知のミュート';

  @override
  String get settingsMuteBlockNotifMuteNote =>
      '通知の一覧から外すだけです(タイムラインの投稿はそのまま、SNS には送りません)。タブの「ミュート」を押すと、SNS のミュートと切り替えられます。';

  @override
  String get settingsMuteBlockNotifMuteWords => '通知でミュートする言葉';

  @override
  String get settingsMuteBlockNotifMuteUsers => '通知をミュートした人';

  @override
  String get settingsMuteBlockNotifMuteNoWords => 'まだありません';

  @override
  String get settingsMuteBlockNotifMuteNoUsers => 'まだいません(通知の「…」からミュートできます)';

  @override
  String get settingsMuteBlockNotifMuteUnmute => 'ミュートをやめる';

  @override
  String get settingsMuteBlockCollectionBlockedTitle => 'ブロック中です';

  @override
  String get settingsMuteBlockCollectionBlockedHint =>
      'このリスト / クリップはブロックしています。解除すると中身を見られます。';

  @override
  String get settingsMuteBlockCollectionUnblock => 'ブロックを解除';

  @override
  String get settingsMuteBlockCollectionBlock => 'ブロック';

  @override
  String get settingsMuteBlockCollectionsEmpty => 'ブロックしたリスト / クリップはありません';

  @override
  String get settingsMuteBlockCollectionsHint =>
      'リストやクリップの「…」からブロックできます。ブロックしたものは一覧に出さず、開いても中身を出しません。SNS にこの機能が無いため、ブロックはこの端末だけです。';

  @override
  String get settingsMuteBlockCollectionKindRasqList => 'RASQ リスト';

  @override
  String get settingsMuteBlockCollectionKindRasqClip => 'RASQ クリップ';

  @override
  String settingsMuteBlockWordsImported(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件取り込みました',
    );
    return '$_temp0';
  }

  @override
  String settingsMuteBlockWordsSyncFailed(String accounts) {
    return 'SNS に反映できませんでした: $accounts';
  }

  @override
  String settingsMuteBlockCollectionBlockedSnack(String title) {
    return '「$title」をブロックしました(設定の「ミュート/ブロック」で解除できます)';
  }

  @override
  String settingsMuteBlockCollectionKindSnsList(String server) {
    return 'SNS のリスト($server)';
  }

  @override
  String settingsMuteBlockCollectionKindSnsClip(String server) {
    return 'SNS のクリップ($server)';
  }

  @override
  String get settingsNotifyTokenTitle => '通知専用のアクセストークン';

  @override
  String settingsNotifyTokenError(String error) {
    return 'できませんでした — $error';
  }

  @override
  String get settingsNotifyTokenCaption => '通知を受け取るためだけの鍵です。投稿やアカウントの操作はできません。';

  @override
  String get settingsNotifyTokenCaptionDetail =>
      '通知トークンは、RASQ サーバーからの通知を受け取るためだけのトークンです(読めるのは自分宛ての通知の受信箱だけ。投稿やアカウントの操作はできません)。マクロ / ASTell 用の配下トークンもここから発行します。';

  @override
  String get settingsNotifyTokenStatusSection => '状態';

  @override
  String get settingsNotifyTokenPushTitle => 'プッシュ配信';

  @override
  String get settingsNotifyTokenPushPending => '準備中';

  @override
  String get settingsNotifyTokenPushPendingDetail => 'ダミー(APNs / FCM は未接続)';

  @override
  String get settingsNotifyTokenServerNotConfiguredTitle =>
      'RASQ サーバーの接続先が未設定です';

  @override
  String get settingsNotifyTokenServerNotConfiguredSubtitle => '接続先を入れると発行できます';

  @override
  String get settingsNotifyTokenNoAccountTitle => 'RASQ アカウントが未作成です';

  @override
  String get settingsNotifyTokenNoAccountSubtitle => '作成すると通知トークンを発行できます';

  @override
  String settingsNotifyTokenLoadError(String error) {
    return '取得できませんでした: $error';
  }

  @override
  String get settingsNotifyTokenLocalTokenTitle => 'この端末のトークン';

  @override
  String get settingsNotifyTokenLocalTokenActive => '有効';

  @override
  String get settingsNotifyTokenLocalTokenNone => '未発行';

  @override
  String get settingsNotifyTokenDevicesTitle => 'プッシュ登録している端末';

  @override
  String settingsNotifyTokenDevicesValue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台',
    );
    return '$_temp0';
  }

  @override
  String get settingsNotifyTokenTestNotFound => 'テスト通知を積みましたが、受信箱で見つかりませんでした';

  @override
  String settingsNotifyTokenTestFound(
    String title,
    String status,
    int devices,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      devices,
      locale: localeName,
      other: '$devices 台',
    );
    return '受信箱で確認できました: 「$title」($status、端末 $_temp0)';
  }

  @override
  String get settingsNotifyTokenTestButton => 'テスト通知を送る';

  @override
  String get settingsNotifyTokenLocalRevoked => 'この端末のトークンを失効しました';

  @override
  String get settingsNotifyTokenRevokeButton => '失効する';

  @override
  String get settingsNotifyTokenEnabled => '発行して、この端末をプッシュ登録しました';

  @override
  String get settingsNotifyTokenEnableButton => '通知トークンを発行してこの端末を登録';

  @override
  String get settingsNotifyTokenTokensSection => '発行済みのトークン';

  @override
  String get settingsNotifyTokenKindRoot => '通知トークン';

  @override
  String get settingsNotifyTokenKindChild => '配下トークン';

  @override
  String settingsNotifyTokenLabelSuffix(String label) {
    return '($label)';
  }

  @override
  String get settingsNotifyTokenThisDevice => 'この端末';

  @override
  String settingsNotifyTokenIssuedAt(String time) {
    return '発行 $time';
  }

  @override
  String get settingsNotifyTokenUnused => '未使用';

  @override
  String settingsNotifyTokenLastUsedAt(String time) {
    return '最終使用 $time';
  }

  @override
  String get settingsNotifyTokenIssueChildTooltip =>
      '配下トークンを発行(マクロ / ASTell 共用)';

  @override
  String get settingsNotifyTokenChildIssued =>
      '配下トークンを発行してクリップボードにコピーしました(生の値が見られるのは今だけです)';

  @override
  String get settingsNotifyTokenRevoked => '失効しました';

  @override
  String get settingsNotifyTokenStorageCaption => '鍵はこの端末の中に安全に保存します。';

  @override
  String get settingsNotifyTokenStorageCaptionDetail =>
      '生のトークンは発行時にだけ受け取り、端末内の安全な領域に保存します。サーバーに残るのはハッシュだけです。親のトークンを失効すると配下のトークンも失効します。';

  @override
  String get settingsPagesAboutCookiesTitle => 'クッキーについて';

  @override
  String get settingsPagesAboutCookiesSection1Title => 'クッキー';

  @override
  String get settingsPagesAboutCookiesText1 =>
      'iOS・Android・デスクトップのアプリは、RASQ サーバーとの通信にクッキーを使いません。RASQ サーバーとの通信は端末トークン(Authorization ヘッダー)で行い、各 SNS のアクセストークンは端末内の安全な領域に保存します。';

  @override
  String get settingsPagesAboutCookiesText2 =>
      'iOS・Android のアプリの広告(Google AdMob)は、クッキーの代わりに端末の広告 ID を使います。初回に表示する Google の同意画面で、パーソナライズ広告を使うかを選べます。';

  @override
  String get settingsPagesAboutCookiesText3 =>
      'Web 版と、RASQ のプロフィール・投稿の公開の Web ページでは、広告(Google AdSense)のために Google がクッキーを使います。広告のクッキーの扱いは Google のポリシーに従います。';

  @override
  String get settingsPagesAboutCookiesText4 =>
      'SNS の web 版や登録ページをアプリ内のブラウザで開いたときは、その SNS のクッキーの扱いに従います。';

  @override
  String get settingsPagesAboutDeveloperTitle => '開発者モード';

  @override
  String get settingsPagesAboutDeveloperEnabledSubtitle =>
      '画面の説明を、仕組みや送るデータの形まで詳しく表示します';

  @override
  String get settingsPagesAboutDeveloperEnabledDetail =>
      'オンのあいだ、設定や同意の画面で短くしている説明の代わりに、元の詳しい説明(保存先の KV、送る JSON の形など)を出します。表示が変わるだけで、動作は変わりません。';

  @override
  String get settingsPagesAboutDeveloperNotice1 =>
      '表示だけが変わります。設定や送るデータは変わりません。';

  @override
  String get settingsPagesAboutDeveloperDemoTitle => 'プラグインの自動遷移デモ';

  @override
  String get settingsPagesAboutDeveloperDemoSubtitle =>
      'インストール済みの全画面プラグインを順番に表示します';

  @override
  String get settingsPagesAboutDeveloperSnsDemoTitle => 'SNSプラグインの自動遷移デモ';

  @override
  String get settingsPagesAboutDeveloperSnsDemoSubtitle =>
      '各SNSプラグインの設定一覧から全設定ページを巡り、サンプルのタイムラインとプロフィールを表示します';

  @override
  String get settingsPagesAboutDeveloperIosScreenGlimpseTitle =>
      '画面の読み取りを試す(iOS)';

  @override
  String get settingsPagesAboutDeveloperIosScreenGlimpseSubtitle =>
      'iPhone / iPad の「SNS サービスを探す」に「いつものブラウザで見て探す」を出します';

  @override
  String get settingsPagesAboutDeveloperIosScreenGlimpseDetail =>
      '画面の読み取りの Broadcast Upload Extension(ScreenGlimpseBroadcast)が画面収録の選択に出ない端末があるため(未解決)、iOS では既定で隠しています。オンにすると入口を出します。Android は常に出します。';

  @override
  String get settingsPagesAboutHelpTitle => 'ヘルプ';

  @override
  String get settingsPagesAboutHelpSection1Title => '使い方';

  @override
  String get settingsPagesAboutHelpText1 => '操作に迷ったら、サイドメニューの RAi に聞いてください。';

  @override
  String get settingsPagesAboutHelpText1Detail =>
      '操作に迷ったら RAi に聞いてください。サイドメニューの RAi から、インストラクション(ボタンまで案内)とアシスタント(端末内モデルで回答、関数で代行)が使えます。';

  @override
  String get settingsPagesAboutHelpRaiTitle => 'RAi を開く';

  @override
  String get settingsPagesAboutHelpTourAgain1Title => 'RASQ の使い方をもう一度見る';

  @override
  String get settingsPagesAboutHelpTourAgain1Subtitle =>
      '機能の紹介(TL・トレンド・ASTell・RAi など)';

  @override
  String get settingsPagesAboutHelpSection2Title => '困ったとき';

  @override
  String get settingsPagesAboutHelpText2 =>
      'ログインや投稿がうまくいかないときは、権限を確かめて、入り直してください。';

  @override
  String get settingsPagesAboutHelpText2Detail =>
      'ログインできない / 投稿が届かないときは、まず「SNSプラグイン → セキュリティ」で権限を確認し、一度ログアウトして入り直してください。';

  @override
  String get settingsPagesAboutHelpSettingsDslSnsSecurityTitle =>
      'セキュリティ(権限とトークン)';

  @override
  String get settingsPagesAboutHelpSettingsServerTitle => 'RASQ サーバーの接続先';

  @override
  String get settingsPagesAboutSubscriptionTitle => '購読状況';

  @override
  String get settingsPagesAboutSubscriptionSection1Title => 'RASQ の購読';

  @override
  String get settingsPagesAboutSubscriptionValueRow1Title => 'プラン';

  @override
  String get settingsPagesAboutSubscriptionValueRow1Value => '無料';

  @override
  String get settingsPagesAboutSubscriptionValueRow2Title => 'プラグインプロキシ';

  @override
  String get settingsPagesAboutSubscriptionValueRow2Value => '未購読';

  @override
  String get settingsPagesAboutSubscriptionText1 => '有料プランは準備中です。';

  @override
  String get settingsPagesAboutSubscriptionText1Detail =>
      'プラン: 無料(いまは購読プラン無し)。有料プランは今後、RASQ アカウントに紐づけて提供します。';

  @override
  String get settingsPagesAppearanceDisplayTitle => 'インターフェースの表示';

  @override
  String get settingsPagesAppearanceDisplaySection1Title => '表示サイズ';

  @override
  String get settingsPagesAppearanceDisplayTextScaleTitle => '文字とUIの大きさ';

  @override
  String get settingsPagesAppearanceDisplayTextScaleSubtitle =>
      'アプリ全体の文字サイズを変えます(即時反映)';

  @override
  String get settingsPagesAppearanceDisplayLegacyDropdownMenusTitle =>
      'レガシードロップダウン';

  @override
  String get settingsPagesAppearanceDisplayLegacyDropdownMenusSubtitle =>
      'FOW 内の項目を縦向きのリストで表示します';

  @override
  String get settingsPagesAppearanceFabTitle => '＋ ボタンの割り当て';

  @override
  String get settingsPagesAppearanceFabNotice1 =>
      '＋ を押したときに始めるものを選べます。まわりのボタン(内側に 3 つ、外側に 4 つまで)は、＋ を長押し(マウスは乗せる)して歯車から並べ替えます。';

  @override
  String get settingsPagesAppearanceFabNotice1Detail =>
      '領域 appearance.fab(<scope>Tap / <scope>Slots = 置いた順、最大 7)。';

  @override
  String get settingsPagesAppearanceFabSection1Title => 'ホームの ＋ を押したとき';

  @override
  String get settingsPagesAppearanceFabHomeTapPostTitle => '投稿';

  @override
  String get settingsPagesAppearanceFabHomeTapRasqTitle => 'RASQ に投稿';

  @override
  String get settingsPagesAppearanceFabHomeTapSwingTitle => 'Swing を作る';

  @override
  String get settingsPagesAppearanceFabHomeTapAstellTitle => 'ASTell を作る';

  @override
  String get settingsPagesAppearanceFabSection2Title => 'トレンドの ＋ を押したとき';

  @override
  String get settingsPagesAppearanceFabSection3Title => 'ASTell の ＋ を押したとき';

  @override
  String get settingsPagesAppearanceMfmTitle => 'カスタムモーションとアニメーション';

  @override
  String get settingsPagesAppearanceMfmSection1Title => 'MFM のアニメーション';

  @override
  String get settingsPagesAppearanceMfmAnimationsTitle => '動く装飾を再生する';

  @override
  String get settingsPagesAppearanceMfmAnimationsSubtitle =>
      '回転や虹色などの動く装飾を再生します';

  @override
  String get settingsPagesAppearanceMfmAnimationsDetail =>
      'spin / jump / rainbow などの MFM を動かします。オフにすると静止画になります(「モーションの抑制」がオンのときは常に静止)';

  @override
  String get settingsPagesAppearanceMfmSpeedTitle => 'アニメーションの速さ';

  @override
  String get settingsPagesAppearanceMfmSpeedSubtitle => '100% が標準。大きいほど速く動きます';

  @override
  String get settingsPagesAppearanceMfmSettingsDslAppearanceMotionTitle =>
      'モーションの抑制';

  @override
  String get settingsPagesAppearanceMfmSettingsDslAppearanceMotionSubtitle =>
      '画面遷移なども含めてまとめて減らす';

  @override
  String get settingsPagesAppearanceMotionTitle => 'モーションの抑制';

  @override
  String get settingsPagesAppearanceMotionSection1Title => 'アニメーション';

  @override
  String get settingsPagesAppearanceMotionReduceMotionTitle => 'モーションを抑制する';

  @override
  String get settingsPagesAppearanceMotionReduceMotionSubtitle =>
      '動く装飾を止め、画面の動きを減らします';

  @override
  String get settingsPagesAppearanceMotionReduceMotionDetail =>
      'MFM の spin / rainbow などのアニメーションを静止画にし、画面遷移の動きを減らします';

  @override
  String get settingsPagesAppearanceMotionLowResourceSection => '低リソースモード';

  @override
  String get settingsPagesAppearanceMotionLowResourceTitle => '低リソースモード';

  @override
  String get settingsPagesAppearanceMotionLowResourceSubtitle =>
      '画像を小さく読み、動く絵と動きを止めて、メモリーと描画を軽くします';

  @override
  String get settingsPagesAppearanceMotionLowResourceDetail =>
      '画像は表示の大きさでデコード(Web 版も)し、GIF・動く絵文字は 1 コマ目だけにします。画像のキャッシュは 32 MiB まで。隠れた TL のタブは捨て、戻ったら同じ位置から組み直します。モーションの抑制も入ります(MFM の動き・画面遷移、RAi は 2D)。動画は自動で再生しません。Web 版は最初から入ります';

  @override
  String get settingsPagesAppearanceNotificationsTitle => '通知の表示形式';

  @override
  String get settingsPagesAppearanceNotificationsSection1Title => '通知ページ';

  @override
  String get settingsPagesAppearanceNotificationsDefaultTabAllTitle =>
      '「すべて」から開く';

  @override
  String get settingsPagesAppearanceNotificationsDefaultTabFollowingTitle =>
      '「フォロー中」から開く';

  @override
  String get settingsPagesAppearanceNotificationsDefaultTabFollowingSubtitle =>
      'フォローしている人からの通知だけを先に見ます';

  @override
  String get settingsPagesAppearanceNotificationsShowRemindersTitle =>
      'ASTell の開始通知の予定を上に出す';

  @override
  String get settingsPagesAppearanceNotificationsShowRemindersSubtitle =>
      '登録した開始通知を、通知ページの上に出します';

  @override
  String get settingsPagesAppearanceNotificationsShowRemindersDetail =>
      '登録した開始通知(端末のローカル通知)の一覧を通知ページの上に表示します';

  @override
  String get settingsPagesAppearanceNotificationsText1 =>
      '通知する種別は「通知 → プロファイル」で選びます(端末に保存されます)。';

  @override
  String get settingsPagesAppearanceTimelineTitle => 'タイムラインの表示';

  @override
  String get settingsPagesAppearanceTimelineSection1Title => '更新';

  @override
  String get settingsPagesAppearanceTimelineEdgeTilesTitle =>
      'TL の上下に「投稿を読み込む」を出す';

  @override
  String get settingsPagesAppearanceTimelineEdgeTilesSubtitle =>
      'スマホでは既定で出しません(引っ張って更新)';

  @override
  String get settingsPagesAppearanceTimelineEdgeTilesDetail =>
      '見えると、新しい投稿 / 続きを読み込みます。既定は、電話のアプリでは出さず(下に引っ張って更新)、Web 版とパソコンでは出します';

  @override
  String get settingsPagesAppearanceTimelineNewPostsPillTitle =>
      '新しい投稿のお知らせを出す';

  @override
  String get settingsPagesAppearanceTimelineNewPostsPillSubtitle =>
      '更新して新しい投稿が届いたら、ヘッダーのすぐ下に「新しい投稿」';

  @override
  String get settingsPagesAppearanceTimelineNewPostsPillDetail =>
      '投稿した人の顔(3 人まで)と「新しい投稿」を出します。押すといちばん上へ。しばらくたつか、いちばん上まで送ると消えます。ヘッダーをしまっている間は出しません';

  @override
  String get settingsPagesAppearanceVideoTitle => 'ピクチャインピクチャ';

  @override
  String get settingsPagesAppearanceVideoSection1Title => '動画';

  @override
  String get settingsPagesAppearanceVideoAutoplayTitle => '開いたら自動で再生';

  @override
  String get settingsPagesAppearanceVideoAutoplaySubtitle => '全画面と小窓で、すぐに再生します';

  @override
  String get settingsPagesAppearanceVideoAutoplayDetail =>
      '全画面ビューワーと小窓(PiP)で、準備ができ次第再生します';

  @override
  String get settingsPagesAppearanceVideoPipKeepPositionTitle =>
      '小窓へ移るとき再生位置を引き継ぐ';

  @override
  String get settingsPagesAppearanceVideoPipKeepPositionSubtitle =>
      '全画面の「小窓で再生」を押したときの続きから再生します';

  @override
  String get settingsPagesSafetyNsfwTitle => '画像の自動の閲覧注意';

  @override
  String get settingsPagesSafetyNsfwEnabledTitle => 'スクロールが止まったら画像を判定する';

  @override
  String get settingsPagesSafetyNsfwEnabledSubtitle =>
      '閲覧注意らしい画像を、CW と同じように隠します';

  @override
  String get settingsPagesSafetyNsfwEnabledDetail =>
      '判定は端末の中だけで行い、画像を外へ送りません。判定のモデルは GantMan/nsfw_model(MIT)です。Web 版では使えません。';

  @override
  String get settingsPagesSafetyNsfwThresholdSection => 'どのくらいで隠すか';

  @override
  String get settingsPagesSafetyNsfwStrict => 'はっきりしたものだけ';

  @override
  String get settingsPagesSafetyNsfwModerate => 'ふつう';

  @override
  String get settingsPagesSafetyNsfwPermissive => '疑わしいものも';

  @override
  String get settingsPagesThirdColumnTitle => '第3カラム';

  @override
  String get settingsPagesThirdColumnEmptySection => 'カラムが空のときに出すもの';

  @override
  String get settingsPagesThirdColumnSearch => '検索';

  @override
  String get settingsPagesThirdColumnNotifications => '通知';

  @override
  String get settingsPagesThirdColumnNone => '表示しない';

  @override
  String get settingsPagesThirdColumnNote =>
      '幅の広い画面の右のカラムです。カラムの歯車からも変えられます。左のカラムと同じものになるときは、もう片方を出します。';

  @override
  String get settingsPagesThreadRepliesTitle => 'スレッドの返信欄';

  @override
  String get settingsPagesThreadRepliesOrderSection => '並び順';

  @override
  String get settingsPagesThreadRepliesOrderRelevance => '関連順';

  @override
  String get settingsPagesThreadRepliesOrderReactions => 'リアクション数';

  @override
  String get settingsPagesThreadRepliesOrderKeyword => 'キーワード順';

  @override
  String get settingsPagesThreadRepliesOrderNone => 'デフォルト';

  @override
  String get settingsPagesThreadRepliesModeSection => '最初に出す欄(SNS の投稿)';

  @override
  String get settingsPagesThreadRepliesModeReplies => '返信';

  @override
  String get settingsPagesThreadRepliesModeRenotes => '引用(リノート)';

  @override
  String get settingsPagesThreadRepliesModeReactions => 'リアクション(Misskey だけ)';

  @override
  String get settingsPagesThreadRepliesModeQuotes => '共有(引用ノート)';

  @override
  String get settingsPagesThreadRepliesRasqSection => '最初に出す欄(RASQ の投稿)';

  @override
  String get settingsPagesThreadRepliesRasqReplies => '返信';

  @override
  String get settingsPagesThreadRepliesRasqQueues => 'キュー';

  @override
  String get settingsPagesThreadRepliesRasqRebroads => 'リブロード';

  @override
  String get settingsPagesThreadRepliesRasqQuotes => '引用';

  @override
  String get settingsPagesThreadRepliesNote =>
      'すべてのスレッドで共有します。スレッドの欄の見出しの短押し(並び順)と長押し(欄)でも変えられます。';

  @override
  String get settingsPagesHomeHeaderTitle => 'ホームの見出し';

  @override
  String get settingsPagesHomeHeaderCollapsedTitle => '見出しをしまう';

  @override
  String get settingsPagesHomeHeaderCollapsedSubtitle =>
      'しまうと、浮かべたアイコンを押して戻せます';

  @override
  String get settingsPagesAntiCarryTitle => 'AntiCarryMode';

  @override
  String get settingsPagesAntiCarryNotice =>
      'misskey.io・nijimiss.moe・misskey.niri.la のアカウントで取った投稿にだけ効きます。Misskey の文化の定型(与謝野晶子・レターパックなど)と、初心者を持ち上げる bot の投稿を TL・検索・通知から外します。';

  @override
  String get settingsPagesAntiCarryLevelSection => '強さ';

  @override
  String get settingsPagesAntiCarryLevelOff => 'オフ';

  @override
  String get settingsPagesAntiCarryLevelWeak => '弱: 初心者を持ち上げる bot だけ';

  @override
  String get settingsPagesAntiCarryLevelMedium => '中: 文化の定型と、初心者を持ち上げる bot';

  @override
  String get settingsPagesAntiCarryLevelStrong => '強: 文化の定型と、bot の投稿・リノートすべて';

  @override
  String get settingsPagesAntiCarryWeakenTitle => '段階的に弱くする';

  @override
  String get settingsPagesAntiCarryWeakenSubtitle =>
      '選んだ強さから、下の間隔ごとに 1 段ずつ弱くなり、最後はオフになります';

  @override
  String get settingsPagesAntiCarryStepSection => '弱くする間隔';

  @override
  String get settingsPagesAntiCarryStep3 => '3 日ごと';

  @override
  String get settingsPagesAntiCarryStep7 => '1 週間ごと';

  @override
  String get settingsPagesAntiCarryStep14 => '2 週間ごと';

  @override
  String get settingsPagesAppearanceVideoSection2Title => '既定の再生速度';

  @override
  String get settingsPagesAppearanceVideoDefaultSpeed10Title => '1.0×(標準)';

  @override
  String get settingsPagesAppearanceVideoText1 => '小窓は、掴んで好きな場所へ動かせます。';

  @override
  String get settingsPagesAppearanceVideoText1Detail =>
      '小窓は FOW なので、掴んでカラムや上下へ動かせます。';

  @override
  String get settingsPagesAstellBackgroundTitle => '画面オフ時の動作';

  @override
  String get settingsPagesAstellBackgroundSection1Title => '通話中に画面を消したとき';

  @override
  String get settingsPagesAstellBackgroundOnScreenOffKeepTitle => '通話を続ける';

  @override
  String get settingsPagesAstellBackgroundOnScreenOffKeepSubtitle =>
      '音声はそのまま、画面共有の受信だけ止めます';

  @override
  String get settingsPagesAstellBackgroundOnScreenOffMuteTitle =>
      'マイクをミュートして続ける';

  @override
  String get settingsPagesAstellBackgroundOnScreenOffLeaveTitle => 'ルームから出る';

  @override
  String get settingsPagesAstellBackgroundNotice1 =>
      'この設定は準備中です。いまの ASTell は、画面が点いている間だけ動きます。';

  @override
  String get settingsPagesAstellBackgroundNotice1Detail =>
      'この設定は保存されますが、適用は通話の常駐化(バックグラウンド音声)の実装後です。いまの ASTell は画面が点いている間だけ動きます。';

  @override
  String get settingsPagesAstellSubscriptionTitle => 'ASTell 4Uを購読';

  @override
  String get settingsPagesAstellSubscriptionSection1Title => '状態';

  @override
  String get settingsPagesAstellSubscriptionValueRow1Title => '購読';

  @override
  String get settingsPagesAstellSubscriptionValueRow1Value => '未購読';

  @override
  String get settingsPagesAstellSubscriptionValueRow2Title => '提供';

  @override
  String get settingsPagesAstellSubscriptionValueRow2Value => '準備中';

  @override
  String get settingsPagesAstellSubscriptionText1 =>
      'ASTell 4U は準備中の有料プランです。おすすめ欄は無料で使えます。';

  @override
  String get settingsPagesAstellSubscriptionText1Detail =>
      'ASTell 4U は、ASTell のおすすめ(For You)配信とサーバー側の文字起こし / 要約の有料プランです。まだ提供していません。おすすめ欄は RASQ サーバーの無料の推薦で動きます。';

  @override
  String get settingsPagesAstellTilesTitle => 'Tellタイル';

  @override
  String get settingsPagesAstellTilesSection1Title => 'ホームのヘッダー';

  @override
  String get settingsPagesAstellTilesHeaderStripTitle =>
      'フォロー中のホストの ASTell をヘッダーに出す';

  @override
  String get settingsPagesAstellTilesHeaderStripSubtitle =>
      '開催中のルームを、ホームの上に並べます';

  @override
  String get settingsPagesAstellTilesHeaderStripDetail =>
      '開催中のルームを、ホームのヘッダーの角丸の枠に並べます';

  @override
  String get settingsPagesAstellTilesHeaderMaxTitle => '並べる数';

  @override
  String get settingsPagesAstellTilesHeaderMaxUnit => '件';

  @override
  String get settingsPagesAstellTrendTitle => 'トレンドタイムラインへの配信';

  @override
  String get settingsPagesAstellTrendSection1Title => 'ASTell ホームの欄';

  @override
  String get settingsPagesAstellTrendShowRecommendedTitle => '「おすすめ」を表示';

  @override
  String get settingsPagesAstellTrendShowTrendingTitle => '「トレンド」を表示';

  @override
  String get settingsPagesAstellTrendShowTrendingSubtitle =>
      'トレンドのルームを ASTell ホームに並べます';

  @override
  String get settingsPagesAstellTrendText1 =>
      '検索ホームのトレンドにルームを出すには、「トレンドをカスタマイズ」で組みます。';

  @override
  String get settingsPagesAstellTrendText1Detail =>
      'トレンドのタイムライン(検索ホーム)へのルームの差し込みは、トレンドのノード(アルゴリズム)側で組みます。';

  @override
  String get settingsPagesAstellTrendTlconfigTrendTitle => 'トレンドをカスタマイズ';

  @override
  String get settingsPagesMediaSaveTitle => '画像・動画の保存先';

  @override
  String get settingsPagesMediaSaveSection1Title => '「画像を保存」「動画を保存」の保存先';

  @override
  String get settingsPagesMediaSaveDestinationAskTitle => '保存するたびに選ぶ';

  @override
  String get settingsPagesMediaSaveDestinationAskSubtitle =>
      '写真とファイルのどちらにするか、毎回聞きます';

  @override
  String get settingsPagesMediaSaveDestinationAskDetail =>
      '写真とファイルのどちらに保存するかを、そのたびに聞きます(選べる先が 1 つしかない端末では聞きません)';

  @override
  String get settingsPagesMediaSaveDestinationPhotosTitle => '写真(カメラロール)';

  @override
  String get settingsPagesMediaSaveDestinationPhotosSubtitle =>
      'アルバム「RASQ」に入ります';

  @override
  String get settingsPagesMediaSaveDestinationPhotosDetail =>
      'iPhone / iPad / Mac の「写真」、Android のギャラリーの、アルバム「RASQ」に入ります';

  @override
  String get settingsPagesMediaSaveDestinationFilesTitle => 'ファイル';

  @override
  String get settingsPagesMediaSaveDestinationFilesSubtitle =>
      '「ファイル」App や、選んだ場所に保存します';

  @override
  String get settingsPagesMediaSaveDestinationFilesDetail =>
      'iPhone / iPad は「ファイル」App の このiPad(このiPhone)› RASQ › 保存。パソコンは保存する場所を選びます。Android はギャラリーに入ります';

  @override
  String get settingsPagesPluginsAccountPickTitle => '共有 / リノートに使うアカウント';

  @override
  String get settingsPagesPluginsAccountPickSection1Title =>
      '同じ投稿が、複数のアカウントに見えているとき';

  @override
  String get settingsPagesPluginsAccountPickPreferCurrentTitle =>
      '指定しているアカウントを優先';

  @override
  String get settingsPagesPluginsAccountPickPreferCurrentSubtitle =>
      'オフにすると、相手とよく話しているアカウントを選びます';

  @override
  String get settingsPagesPluginsAccountPickPreferCurrentDetail =>
      'SNS アカウントを選んで見ているときは、そのアカウントで共有 / リノートします。切ると、直近のやりとり(リアクション / リノート / 返信)から、その相手とよく話しているアカウントを予測して選びます。RASQ アカウントでまとめて見ているときは、いつも予測で選びます';

  @override
  String get settingsPagesPluginsComposerTitle => '投稿プラグイン';

  @override
  String get settingsPagesPluginsComposerSection1Title => 'コンポーザー';

  @override
  String get settingsPagesPluginsComposerEnabledTitle => '投稿プラグインを使う';

  @override
  String get settingsPagesPluginsComposerEnabledSubtitle =>
      '投稿の文字や画像を加工するプラグインを使います';

  @override
  String get settingsPagesPluginsComposerEnabledDetail =>
      'コンポーザーのテキスト変換(composer.text)とメディア編集(composer.media)のプラグインを有効にします';

  @override
  String get settingsPagesPluginsComposerText1 =>
      'オフにすると、コンポーザーとメディアエディターのプラグイン欄が空になります。';

  @override
  String get settingsPagesPluginsComposerSettingsComposerTitle => '投稿コンポーザーの設定';

  @override
  String get settingsPagesPluginsComposerStoreTitle => 'プラグインストア';

  @override
  String get settingsPagesPluginsEmojiTitle => '絵文字の検索';

  @override
  String get settingsPagesPluginsEmojiSection1Title => '絵文字ピッカーの検索';

  @override
  String get settingsPagesPluginsEmojiSemanticTitle => '意味の近い絵文字も探す';

  @override
  String get settingsPagesPluginsEmojiSemanticSubtitle =>
      '名前が合わなくても、意味の近い絵文字を出します。打った文字は外へ送りません';

  @override
  String get settingsPagesPluginsEmojiSemanticDetail =>
      '名前や別名に打った文字が入っていなくても、意味の近い絵文字を後ろに並べます。端末内の検索用モデル(RAi →「モデル」→ 検索)を入れてあるときだけ効きます。計算は端末の中だけで行い、打った文字は外へ送りません。初めて開いたサーバーでは、裏で索引を作るあいだ「準備中」と出ます';

  @override
  String get settingsPagesPluginsProxyTitle => 'RASQプラグインプロキシの購読';

  @override
  String get settingsPagesPluginsProxySection1Title => '状態';

  @override
  String get settingsPagesPluginsProxyValueRow1Title => '購読';

  @override
  String get settingsPagesPluginsProxyValueRow1Value => '未購読';

  @override
  String get settingsPagesPluginsProxyValueRow2Title => '提供';

  @override
  String get settingsPagesPluginsProxyValueRow2Value => '準備中';

  @override
  String get settingsPagesPluginsProxyText1 =>
      'プラグインプロキシは準備中です。いまはプラグインが端末から直接通信します。';

  @override
  String get settingsPagesPluginsProxyText1Detail =>
      'プラグインプロキシは、wasm プラグインの外部通信を RASQ サーバー経由に束ねる有料サービスです。まだ提供していないため、プラグインは端末から直接 SNS / 自前サーバーへ通信します。 提供: RASQ サーバーの課金基盤と同時。';

  @override
  String get settingsPagesPluginsProxySettingsServerTitle => 'RASQ サーバーの接続先';

  @override
  String get settingsPagesPluginsProxySettingsServerSubtitle =>
      '提供が始まったら、ここで選んだサーバーを使います';

  @override
  String get settingsPagesPluginsReactionTitle => 'リアクションの予測';

  @override
  String get settingsPagesPluginsReactionSection1Title => 'リアクションのボタンの短押し';

  @override
  String get settingsPagesPluginsReactionPredictWhenEmptyTitle =>
      'だれも付けていない投稿でも予測する';

  @override
  String get settingsPagesPluginsReactionPredictWhenEmptySubtitle =>
      'よく使う絵文字を予測して、短押しで付けます';

  @override
  String get settingsPagesPluginsReactionPredictWhenEmptyDetail =>
      '切ってあると、まだリアクションが付いていない投稿では予測せず、押すと絵文字ピッカーが開きます。入れると、自分がよく使う絵文字を予測として出し、短押しでそれを付けます';

  @override
  String get settingsPagesPluginsTelemetryTitle => '怪しい通信の通報';

  @override
  String get settingsPagesPluginsTelemetrySection1Title => 'プラグインの怪しい通信をストアへ通報';

  @override
  String get settingsPagesPluginsTelemetryFetchShapesTitle => '怪しい通信を通報する';

  @override
  String get settingsPagesPluginsTelemetryFetchShapesSubtitle =>
      '通信の形だけを審査に送ります。本文やトークンなどの中身は送りません。既定はオフ';

  @override
  String get settingsPagesPluginsTelemetryFetchShapesDetail =>
      'プラグインが行う通信の「形」(接続先のホスト、メソッド、パスの型、ヘッダの名前、送る JSON のキーの構造)だけを、この端末で初めて見たときに 1 度だけ RASQ のストアへ送ります。トークン、本文、ユーザー名、URL の中の ID などの値は送りません。審査は、承認したあとで通信の形が変わったプラグインを読み直すためにこれを使います。既定はオフです。';

  @override
  String get settingsPagesPluginsTelemetryText1 =>
      '同じ形は 2 度と送りません。オフにすると、同意の取り消しとして記録されます。';

  @override
  String settingsPagesPluginsTelemetryText1Detail(String example) {
    return '送るもの: 例 $example。送らないもの: 値そのもの。同じ形は 2 度と送りません。同意はストアの同意記録にも残り、切ると撤回として記録されます。';
  }

  @override
  String get settingsPagesPluginsTimelineTitle => 'カスタムタイムラインを配置';

  @override
  String get settingsPagesPluginsTimelineSection1Title => 'タイムラインのプラグイン';

  @override
  String get settingsPagesPluginsTimelineEnabledTitle => 'カスタムタイムラインを使う';

  @override
  String get settingsPagesPluginsTimelineEnabledSubtitle =>
      'プラグインのタイムラインを、ホームのタブに出します';

  @override
  String get settingsPagesPluginsTimelineEnabledDetail =>
      'TL プラグイン(tl)が宣言したタイムラインをホームのタブと「タイムラインをカスタマイズ」のアルゴリズムに出します';

  @override
  String get settingsPagesPluginsTimelineText1 =>
      '並びや取り込みは、ホームのタブ行の歯車(タイムラインをカスタマイズ)から組みます。';

  @override
  String get settingsPagesPluginsTimelineStoreTitle => 'プラグインストア';

  @override
  String get settingsPagesPluginsTrendTitle => 'カスタムトレンドの配信';

  @override
  String get settingsPagesPluginsTrendSection1Title => 'トレンドプラグイン';

  @override
  String get settingsPagesPluginsTrendEnabledTitle => 'トレンドプラグインの候補を表示';

  @override
  String get settingsPagesPluginsTrendEnabledSubtitle =>
      '検索ホームのトレンド欄に、プラグインの候補を出します';

  @override
  String get settingsPagesPluginsTrendEnabledDetail =>
      '検索ホームのトレンド欄に、入れているトレンドプラグイン(trend.suggest)の候補チップを出します';

  @override
  String get settingsPagesPluginsTrendText1 =>
      'オフにすると、プラグインは呼び出されません(入れたままでも通信しません)。';

  @override
  String get settingsPagesPluginsTrendStoreTitle => 'プラグインストア';

  @override
  String get settingsPagesPluginsTrendStoreSubtitle => 'トレンドプラグインを探す / 管理する';

  @override
  String get settingsPagesRaiTitle => 'RAi(アシスタント)';

  @override
  String get settingsPagesRaiSection1Title => '自動化';

  @override
  String get settingsPagesRaiTraceGraphAutoTitle => '工程グラフを自動で表示';

  @override
  String get settingsPagesRaiTraceGraphAutoSubtitle => '3 手順以上の自動化を、グラフで表示します';

  @override
  String get settingsPagesRaiTraceGraphAutoDetail =>
      'RAi に任せた自動化が 3 手順以上のとき、工程をノードのグラフで自動表示します。オフなら「グラフビューで表示」ボタンになります';

  @override
  String get settingsPagesRaiText1 => 'AI のモデルや web 検索は、RAi バーのモデルのボタンから設定します。';

  @override
  String get settingsPagesRaiText1Detail =>
      '推論サーバーや web 検索の鍵は RAi バーのモデルチップから設定します。';

  @override
  String get settingsPagesRelationalPluginsTitle => 'プラグインの詳細設定';

  @override
  String get settingsPagesRelationalPluginsSection1Title => '状態';

  @override
  String get settingsPagesRelationalPluginsValueRow1Title => 'プラグイン枠';

  @override
  String get settingsPagesRelationalPluginsValueRow1Value => '準備中';

  @override
  String get settingsPagesRelationalPluginsText1 => 'この画面のプラグインは準備中です。';

  @override
  String get settingsPagesRelationalPluginsText1Detail =>
      'リレーショナルタイムライン用のプラグイン枠(束ね方の差し替え)は契約 v0.7 にはまだありません。ML の類似度は RASQ サーバーの ML ゲートウェイを使います。 プラグイン枠: 未定義。';

  @override
  String get settingsPagesRelationalPluginsSettingsServerTitle =>
      'RASQ サーバーの接続先';

  @override
  String get settingsPagesRelationalRelayTitle => 'Relayタイル';

  @override
  String get settingsPagesRelationalRelaySection1Title => '状態';

  @override
  String get settingsPagesRelationalRelayValueRow1Title => '提供';

  @override
  String get settingsPagesRelationalRelayValueRow1Value => '準備中';

  @override
  String get settingsPagesRelationalRelayText1 =>
      'Relay タイルは準備中です。いまは「投稿クラスター」で会話のまとめ方を変えられます。';

  @override
  String get settingsPagesRelationalRelayText1Detail =>
      'Relay タイルは、会話イベントをまたいで話題が受け渡された流れ(リレー)を 1 枚のタイルにまとめる表示です。束ね方が固まってから足します。いまは「投稿クラスター」の調整で会話イベントの束ね方を変えられます。 提供: アルゴリズム確定後。';

  @override
  String get settingsPagesRelationalTrendTitle => 'トレンドタイムラインへの配信';

  @override
  String get settingsPagesRelationalTrendSection1Title => '状態';

  @override
  String get settingsPagesRelationalTrendValueRow1Title => '提供';

  @override
  String get settingsPagesRelationalTrendValueRow1Value => '準備中';

  @override
  String get settingsPagesRelationalTrendText1 =>
      '「トレンドをカスタマイズ」で、関連タイムラインをトレンドに流せます。';

  @override
  String get settingsPagesRelationalTrendText1Detail =>
      '関連タブの会話イベントをトレンドのタイムラインへ流す配信は、トレンド側のノード(アルゴリズム)に「関連タイムライン」ノードを置く形で組めます。 提供: アルゴリズム確定後。';

  @override
  String get settingsPagesRelationalTrendTlconfigTrendTitle => 'トレンドをカスタマイズ';

  @override
  String get settingsPagesResourcesTitle => 'リソースと広告';

  @override
  String get settingsPagesResourcesSection1Title => '広告';

  @override
  String get settingsPagesResourcesShowAdsTitle => '広告を表示';

  @override
  String get settingsPagesResourcesShowAdsSubtitle => 'タイムラインの投稿の間と、検索ホームの広告です';

  @override
  String get settingsPagesResourcesShowAdsDetail =>
      'タイムラインの投稿の間(10 件ごと、注釈やセンシティブな投稿の隣には置きません)と検索ホームの広告枠(AdMob、いまはテスト用の広告)。個人に合わせた広告は出しません';

  @override
  String get settingsPagesResourcesSection2Title => 'リソース';

  @override
  String get settingsPagesResourcesValueRow1Title => 'プラグインの通信';

  @override
  String get settingsPagesResourcesValueRow1Value => '端末から直接';

  @override
  String get settingsPagesResourcesValueRow2Title => '推論';

  @override
  String get settingsPagesResourcesValueRow2Value => '端末の中 + 選んだサーバー';

  @override
  String get settingsPagesResourcesText1 =>
      'プラグインごとの広告の有無と価格は、プラグインストアの各ページに表示されます。';

  @override
  String get settingsPagesResourcesText1Detail =>
      'プラグインごとの広告の有無と価格は、プラグインストアの各ページに表示されます。 プラグインの通信: 端末から直接(プロキシ無し)。推論: 端末内モデル(RAi)+ 任意の推論サーバー。';

  @override
  String get settingsPagesResourcesStoreTitle => 'プラグインストア';

  @override
  String get settingsPagesTrendCdnTitle => 'キャッシュネットワークの設定';

  @override
  String get settingsPagesTrendCdnSection1Title => '状態';

  @override
  String get settingsPagesTrendCdnValueRow1Title => 'キャッシュネットワーク';

  @override
  String get settingsPagesTrendCdnValueRow1Value => '準備中';

  @override
  String get settingsPagesTrendCdnText1 => '準備中です。いまは各 SNS から直接取得します。';

  @override
  String get settingsPagesTrendCdnText1Detail =>
      'トレンドの取得結果を CDN(キャッシュネットワーク)から読む仕組みは、RASQ サーバーの配信基盤と同時に入ります。いまは各 SNS から直接取得します。 キャッシュネットワーク: 未提供。';

  @override
  String get settingsPagesAppearanceTimelineMediaLimitFourTitle =>
      '添付を横に並べるときも 4 枚まで';

  @override
  String get settingsPagesAppearanceTimelineMediaLimitFourSubtitle =>
      'オフ(既定)なら、横に並べる添付は全部を横に送る';

  @override
  String get settingsPagesAppearanceTimelineMediaLimitFourDetail =>
      '添付の既定の並びは横(5 枚以上は 4:3 の窓に 2 枚ずつの列を横に送る)。オンにすると 4 枚目に「+N」。縦の並び(作者のアイコンのテーマ)はいつも 4 枚まで、スレッドの展開はいつも全部。投稿のバーの切り替え(長押しでアクションバーの編集へ)と同じ設定です';

  @override
  String get settingsPagesAppearanceTimelineHintDefaultsTitle =>
      'アイコンに設定が無い人の表示';

  @override
  String get settingsPagesAppearanceTimelineHintDefaultsText =>
      'アイコンに枠の形と画像の並びを埋め込んでいる人は、その人の設定で表示します。埋め込んでいない人には、ここで選んだ形と並びを使います。';

  @override
  String get settingsPagesAppearanceTimelineIconShapeTitle => 'アイコンの形';

  @override
  String get settingsPagesAppearanceTimelineIconShapeCircle => '丸';

  @override
  String get settingsPagesAppearanceTimelineIconShapeRounded => '角丸';

  @override
  String get settingsPagesAppearanceTimelineMediaArrangementTitle => '画像の並び';

  @override
  String get settingsPagesAppearanceTimelineMediaArrangementAuto =>
      '自動(枚数で決める)';

  @override
  String get settingsPagesAppearanceTimelineMediaArrangementHorizontal =>
      '横に並べる(形はそのまま)';

  @override
  String get settingsPagesAppearanceTimelineMediaArrangementHorizontalPacked =>
      '横に詰める';

  @override
  String get settingsPagesAppearanceTimelineMediaArrangementVertical =>
      '縦に並べる(形はそのまま)';

  @override
  String get settingsPagesAppearanceTimelineMediaArrangementVerticalPacked =>
      '縦に詰める';

  @override
  String get settingsPagesAppearanceTimelineOpenRasqLinksTitle =>
      'RASQ のリンクをアプリで開く';

  @override
  String get settingsPagesAppearanceTimelineOpenRasqLinksSubtitle =>
      '共有された RASQ の Web クライアントのリンクを、ブラウザではなくアプリの中で開きます';

  @override
  String get settingsPagesAppearanceTimelineTabHideTitle => 'タブを一時的にしまったとき';

  @override
  String get settingsPagesAppearanceTimelineTabHideHour => '1 時間で戻す';

  @override
  String get settingsPagesAppearanceTimelineTabHideSession => 'アプリを閉じるまで';

  @override
  String get settingsPagesAppearanceTimelineTabHideForever =>
      'ずっと(「タブを再表示」で戻す)';

  @override
  String get settingsPagesTileLinksTitle => 'リンクの開き方';

  @override
  String get settingsPagesTileLinksAccount => 'プロフィールのアカウントタイルを短押し';

  @override
  String get settingsPagesTileLinksPreview => 'リンクプレビュー（OGP）を短押し';

  @override
  String get settingsPagesTileLinksAppFirst => 'アプリ内を優先';

  @override
  String get settingsPagesTileLinksWebFirst => 'Webブラウザを優先';

  @override
  String get settingsPagesAppearanceMotionUltraLowTitle => '極低リソースモード';

  @override
  String get settingsPagesAppearanceMotionUltraLowSubtitle =>
      '一列の画面にし、RAi・PlusEdit・端末内のモデルなど重い機能を外します(次の起動から)';

  @override
  String get settingsPagesAppearanceMotionUltraLowDetail =>
      'Web の極低リソース版(RASQ_ULTRA_LOW_RESOURCE)と同じ削り方を、電話 / タブレットのアプリで選べるようにしたもの。一列の画面、TL は 60 件まで、画像のキャッシュは 8 MiB / 48 枚、RAi・PlusEdit・Swing の作成・プラグインの自動更新を外し、端末内のモデル(RAi の LLM・埋め込み・閲覧注意の判定)も読みません。低リソースモードも入ったままになります。起動のときに読むので、切り替えは次の起動から';

  @override
  String get settingsPagesAppearanceIconsTitle => 'アイコン';

  @override
  String get settingsPagesAppearanceIconsStyleSection => 'アイコンの見た目';

  @override
  String get settingsPagesAppearanceIconsStyleColor => 'カラー';

  @override
  String get settingsPagesAppearanceIconsStyleColorSubtitle =>
      'RASQ のアイコン。選ばれているとグラデーションで塗ります';

  @override
  String get settingsPagesAppearanceIconsStyleMono => 'モノクロ';

  @override
  String get settingsPagesAppearanceIconsStyleMonoSubtitle =>
      'RASQ のアイコンを、下で選んだ色の濃淡だけで';

  @override
  String get settingsPagesAppearanceIconsStyleLegacy => 'レガシー';

  @override
  String get settingsPagesAppearanceIconsStyleLegacySubtitle =>
      'β.1 までの Material のアイコン(検索・ASTell も)';

  @override
  String get settingsPagesAppearanceIconsMonoSection => 'モノクロの色';

  @override
  String get settingsPagesAppearanceIconsMonoTheme => 'テーマの色';

  @override
  String get settingsPagesAppearanceIconsMonoCyan => '水色';

  @override
  String get settingsPagesAppearanceIconsMonoBlue => '青';

  @override
  String get settingsPagesAppearanceIconsMonoPurple => '紫';

  @override
  String get settingsPagesAppearanceIconsMonoRed => '赤';

  @override
  String get settingsPagesAppearanceIconsMonoOrange => '橙';

  @override
  String get settingsPagesAppearanceIconsMonoYellow => '黄';

  @override
  String get settingsPagesAppearanceIconsMonoGreen => '緑';

  @override
  String get settingsPagesAppearanceIconsMonoGrey => '灰色';

  @override
  String get settingsPagesAppearanceTimelineCatTitle =>
      'Misskey の Cat とアイコンフレーム';

  @override
  String get settingsPagesAppearanceTimelineCatEarsTitle => 'Cat の人のアイコンに猫耳を出す';

  @override
  String get settingsPagesAppearanceTimelineCatEarsSubtitle =>
      'Misskey で「Cat として振る舞う」にしている人';

  @override
  String get settingsPagesAppearanceTimelineCatSpeakTitle =>
      'Cat の人の投稿を猫の話し方で出す';

  @override
  String get settingsPagesAppearanceTimelineCatSpeakSubtitle =>
      '「な」が「にゃ」になります(コード・リンク・メンションはそのまま)';

  @override
  String get settingsPagesAppearanceTimelineAvatarDecorationsTitle =>
      'アイコンフレームを出す';

  @override
  String get settingsPagesAppearanceTimelineAvatarDecorationsSubtitle =>
      'Misskey のアイコンデコレーションをアイコンに重ねます';

  @override
  String get settingsSearchCdnTitle => 'キャッシュネットワークの設定';

  @override
  String get settingsSearchCdnCaption =>
      '検索とトレンドを CDN(キャッシュネットワーク)から読みます。CDN にメディアの口があれば、検索欄の + から画像・音声・動画でも探せます。CDN には誰が探したかを送りません。';

  @override
  String get settingsSearchCdnUrl => 'CDN の URL';

  @override
  String get settingsSearchCdnSave => '保存';

  @override
  String get settingsSearchCdnStatus => '状態';

  @override
  String get settingsSearchCdnNotSet => '未設定(各 SNS から直接読みます)';

  @override
  String get settingsSearchCdnUnreachable => 'つながりません(各 SNS から直接読みます)';

  @override
  String get settingsSearchCdnProtocol => '取り決め';

  @override
  String get settingsSearchCdnMedia => 'メディアで探す';

  @override
  String get settingsSearchCdnMediaNone => 'なし';

  @override
  String get settingsSearchCdnPlugins => 'メディアで探すプラグイン';

  @override
  String get settingsSearchCdnPluginsNone => '入っていません(スロット search.media)';

  @override
  String settingsSearchCdnConnected(String name) {
    return 'つながっています: $name';
  }

  @override
  String get settingsSectionsPluginsTitle => 'プラグインの構成';

  @override
  String get settingsSectionsPluginsProxyTitle => 'RASQプラグインプロキシの購読';

  @override
  String get settingsSectionsPluginsProxySubtitle => '準備中';

  @override
  String get settingsSectionsPluginsProxyDetail => '未購読(第二期)';

  @override
  String get settingsSectionsPluginsActionBarTitle => '投稿にプラグインオートメーションを配置';

  @override
  String get settingsSectionsPluginsActionBarSubtitle => '投稿の下に出すプラグインのボタン';

  @override
  String get settingsSectionsPluginsActionBarDetail =>
      '投稿のアクションバーに出すプラグインボタン(主電源 / 自動でオン / 配置)';

  @override
  String get settingsSectionsPluginsTrendTitle => 'カスタムトレンドの配信';

  @override
  String get settingsSectionsPluginsComposerTitle => '投稿プラグイン';

  @override
  String get settingsSectionsPluginsTimelineTitle => 'カスタムタイムラインを配置';

  @override
  String get settingsSectionsPluginsStoreTitle => 'プラグインの詳細設定';

  @override
  String get settingsSectionsPluginsStoreSubtitle => 'プラグインストア(インストール済みの管理)';

  @override
  String get settingsSectionsPluginsTelemetryTitle => '怪しい通信の通報';

  @override
  String get settingsSectionsPluginsTelemetrySubtitle => '既定はオフ';

  @override
  String get settingsSectionsPluginsTelemetryDetail =>
      '通信の形の報告: プラグインの通信の形(値は含まない)を、初めて見たときだけストアへ。既定はオフ';

  @override
  String get settingsSectionsSnsTitle => 'SNSプラグイン';

  @override
  String get settingsSectionsSnsAccountTitle => 'アカウント';

  @override
  String get settingsSectionsSnsTimelineTitle => 'タイムライン';

  @override
  String get settingsSectionsSnsSecurityTitle => 'セキュリティ';

  @override
  String get settingsSectionsSnsSafetyTitle => 'プライバシーとセーフモード';

  @override
  String get settingsSectionsSnsChildSafeTitle => 'チャイルドセーフ';

  @override
  String get settingsSectionsSnsChildSafeSubtitle => '保護者の見守り / チャイルドモード';

  @override
  String get settingsSectionsSnsChildSafeDetail =>
      '保護者として見守る / チャイルドモード(保護者のコードでつなぐ)';

  @override
  String get settingsSectionsSnsListsTitle => 'リスト';

  @override
  String get settingsSectionsSnsMuteBlockTitle => 'ミュート/ブロック';

  @override
  String get settingsSectionsSnsPluginButtonsTitle => 'プラグインボタン';

  @override
  String get settingsSectionsSnsPluginButtonsSubtitle => 'プラグインのボタンの出し方';

  @override
  String get settingsSectionsSnsPluginButtonsDetail =>
      '面ごとの主電源と「開いたとき自動でオン」、このアカウントの有効 / 無効と束ねる閾値';

  @override
  String get settingsSectionsSnsEmojiSearchTitle => '絵文字の検索';

  @override
  String get settingsSectionsSnsEmojiSearchSubtitle => '意味の近い絵文字も探す';

  @override
  String get settingsSectionsSnsEmojiSearchDetail => '意味の近い絵文字も探す(端末内のモデル)';

  @override
  String get settingsSectionsSnsReactionPredictTitle => 'リアクションの予測';

  @override
  String get settingsSectionsSnsReactionPredictSubtitle => 'だれも付けていない投稿でも予測するか';

  @override
  String get settingsSectionsSnsQuickEmojiTitle => 'すぐ選べる絵文字';

  @override
  String get settingsSectionsSnsQuickEmojiSubtitle =>
      'リアクションのボタンを長押しして、滑らせて選ぶ絵文字';

  @override
  String get settingsSectionsSnsAccountPickTitle => '共有 / リノートに使うアカウント';

  @override
  String get settingsSectionsSnsAccountPickSubtitle => '同じ投稿が複数のアカウントに見えるとき';

  @override
  String get settingsSectionsSnsAccountPickDetail =>
      '複数のアカウントに見えている投稿を、どのアカウントで扱うか';

  @override
  String get settingsSectionsSnsMfmTitle => 'カスタムモーションとアニメーション';

  @override
  String get settingsSectionsSnsResourcesTitle => 'リソースと広告';

  @override
  String get settingsSectionsSnsLegalTitle => 'ヘルプ、法的表示';

  @override
  String get settingsSectionsSnsNote =>
      'アカウント / タイムライン / セキュリティ / プライバシーは、使っている SNS のプラグインが用意するページです(プラグインが用意していないものは出ません)。';

  @override
  String get settingsSectionsSnsNoteDetail =>
      'アカウント / タイムライン / セキュリティ / プライバシーは、設定するアカウントの SNS プラグインが提供する設定ページです(sns.settingsPages。宣言されていないページの行は出さない、D-482)。';

  @override
  String get settingsSectionsAppearanceTitle => 'アプリの外観';

  @override
  String get settingsSectionsAppearanceDisplayTitle => 'インターフェースの表示';

  @override
  String get settingsSectionsAppearanceThemeTitle => 'フォントやカラースキーム';

  @override
  String get settingsSectionsAppearanceThemeSubtitle => '着せ替え(色・アイコン・背景の画像)';

  @override
  String get settingsSectionsAppearanceColumnsTitle => 'カラムの幅';

  @override
  String get settingsSectionsAppearanceColumnsSubtitle => '広い画面での左右のカラムの幅';

  @override
  String get settingsSectionsAppearanceColumnsDetail =>
      '幅の広い画面の小型 / 大型カラムの比(1:1 / 2:3 / 3:5 / 幅を固定)';

  @override
  String get settingsSectionsAppearanceMotionTitle => 'モーションの抑制';

  @override
  String get settingsSectionsAppearanceTimelineTitle => 'タイムラインの表示';

  @override
  String get settingsSectionsAppearanceTimelineSubtitle => 'タイムラインの「投稿を読み込む」';

  @override
  String get settingsSectionsAppearanceTimelineDetail => 'TL の上下の「投稿を読み込む」';

  @override
  String get settingsSectionsAppearancePipTitle => 'ピクチャインピクチャ';

  @override
  String get settingsSectionsAppearanceFabTitle => '＋ ボタンの割り当て';

  @override
  String get settingsSectionsAppearanceFabSubtitle => '押したときに始めるもの';

  @override
  String get settingsSectionsAppearanceMediaSaveTitle => '画像・動画の保存先';

  @override
  String get settingsSectionsAppearanceMediaSaveSubtitle =>
      '写真(カメラロール)/ ファイル / 保存するたびに選ぶ';

  @override
  String get settingsSectionsAppearanceNsfwTitle => '画像の自動の閲覧注意';

  @override
  String get settingsSectionsAppearanceThirdColumnTitle => '第3カラム';

  @override
  String get settingsSectionsAppearanceThirdColumnSubtitle =>
      '幅の広い画面で、空のときに出すもの';

  @override
  String get settingsSectionsAppearanceThreadRepliesTitle => 'スレッドの返信欄';

  @override
  String get settingsSectionsAppearanceThreadRepliesSubtitle => '並び順と最初に出す欄';

  @override
  String get settingsSectionsAppearanceHomeHeaderTitle => 'ホームの見出し';

  @override
  String get settingsSectionsAppearanceUserTabsResetTitle =>
      'プロフィールのタブの表示を既定に戻す';

  @override
  String get settingsSectionsAppearanceUserTabsResetSubtitle =>
      'タブごとの並べ替え・表示(すべての人のページで共有)';

  @override
  String get settingsSectionsAppearanceUserTabsResetConfirm =>
      'プロフィールのタブの並べ替えと表示を、すべて既定に戻しますか?';

  @override
  String get settingsSectionsAppearanceUserTabsResetDone => '既定に戻しました';

  @override
  String get settingsSectionsRaiRedirectsTitle => 'RAi に渡すアクション';

  @override
  String get settingsSectionsRaiRedirectsSubtitle => '使うモデルと、開いたときに送るか';

  @override
  String get settingsSectionsRaiRedirectsEmpty =>
      'RAi に渡すアクションを持つプラグインが、いま動いていません。';

  @override
  String get settingsSectionsRaiRedirectsSubmitOn => '開いたら送る';

  @override
  String get settingsSectionsRaiRedirectsSubmitOff => '入力欄に入れるだけ';

  @override
  String get settingsSectionsAppearanceNotificationsTitle => '通知の表示形式';

  @override
  String get settingsSectionsAstellTitle => 'ASTell';

  @override
  String get settingsSectionsAstellSubscriptionTitle => 'ASTell 4Uを購読';

  @override
  String get settingsSectionsAstellSubscriptionSubtitle => '準備中';

  @override
  String get settingsSectionsAstellSubscriptionDetail => '未購読(第二期)';

  @override
  String get settingsSectionsAstellTilesTitle => 'Tellタイル';

  @override
  String get settingsSectionsAstellTrendTitle => 'トレンドタイムラインへの配信';

  @override
  String get settingsSectionsAstellRoomButtonsTitle => 'ルームのボタン';

  @override
  String get settingsSectionsAstellRoomButtonsSubtitle => '入力欄の左に並ぶボタン';

  @override
  String get settingsSectionsAstellRoomButtonsDetail =>
      'ルームの下段、入力欄の左の丸いボタンの並び(並べ替え / 表示 / 非表示 / プラグインのボタンを追加)';

  @override
  String get settingsSectionsAstellStoreTitle => 'プラグインの詳細設定';

  @override
  String get settingsSectionsAstellStoreSubtitle => 'ASTell で使うプラグイン';

  @override
  String get settingsSectionsAstellStoreDetail => 'ASTell のアクションプラグイン(ストア)';

  @override
  String get settingsSectionsAstellBackgroundTitle => '画面オフ時の動作';

  @override
  String get settingsSectionsRelationalTitle => 'リレーショナルタイムライン';

  @override
  String get settingsSectionsRelationalClusterTitle => '投稿クラスター';

  @override
  String get settingsSectionsRelationalClusterSubtitle => '会話のまとめ方';

  @override
  String get settingsSectionsRelationalClusterDetail =>
      '会話イベントの束ね方(束ねやすさ / 重み / 沈むまでの時間)';

  @override
  String get settingsSectionsRelationalRelayTitle => 'Relayタイル';

  @override
  String get settingsSectionsRelationalTrendTitle => 'トレンドタイムラインへの配信';

  @override
  String get settingsSectionsRelationalPluginsTitle => 'プラグインの詳細設定';

  @override
  String get settingsSectionsRelationalSamplingTitle => 'トレンドのサンプリングレベル';

  @override
  String get settingsSectionsRelationalSamplingSubtitle => '候補に入れる時間の幅';

  @override
  String get settingsSectionsRelationalSamplingDetail =>
      '候補に入れる時間の幅(束ね判定の詳細設定)';

  @override
  String get settingsSectionsRelationalNote => 'Relay タイルとトレンドへの配信は準備中です。';

  @override
  String get settingsSectionsRelationalNoteDetail =>
      'Relay タイルとトレンドへの配信はアルゴリズム確定後(D-011)。';

  @override
  String get settingsSectionsTrendTitle => 'トレンド';

  @override
  String get settingsSectionsTrendGenresTitle => 'ジャンル';

  @override
  String get settingsSectionsTrendTendencyTitle => 'トレンドの指向性/刺激性';

  @override
  String get settingsSectionsTrendEmomTitle => 'EmoM の閾値';

  @override
  String get settingsSectionsTrendEmomSubtitle => '運営が制限したトレンドの隠し方 / 閾値の公開';

  @override
  String get settingsSectionsTrendEmomDetail =>
      'EmoM の閾値(0〜100、既定 50)と「閾値を公開する」(既定オフ)。運営の制限の点数がこの値より大きいトレンドを一覧に出さない (D-404)';

  @override
  String get settingsSectionsTrendPluginsTitle => 'プラグインの詳細設定';

  @override
  String get settingsSectionsTrendCdnTitle => 'キャッシュネットワークの設定';

  @override
  String get settingsSectionsTrendCdnSubtitle => 'CDN の URL とメディアで探す';

  @override
  String get settingsSectionsTrendCdnDetail =>
      '検索とトレンドを CDN から読みます。CDN にメディアの口があれば、画像・音声・動画でも探せます(取り決めは RASQ Search CDN v1)';

  @override
  String get settingsSectionsRaiTitle => 'RAi(アシスタント)';

  @override
  String get settingsSectionsRaiGraphTitle => '工程グラフの自動表示';

  @override
  String get settingsSectionsNotificationsTitle => '通知';

  @override
  String get settingsSectionsNotificationsProfileTitle => 'プロファイル';

  @override
  String get settingsSectionsNotificationsAccessTokenTitle => 'アクセストークン';

  @override
  String get settingsSectionsNotificationsAccessTokenSubtitle => '通知を受け取るための設定';

  @override
  String get settingsSectionsNotificationsAccessTokenDetail =>
      '通知専用のトークンの発行 / 失効、端末のプッシュ登録';

  @override
  String get settingsSectionsNotificationsSecurityTitle => 'セキュリティ';

  @override
  String get settingsSectionsNotificationsSecuritySubtitle =>
      'SNS の権限とアクセストークン';

  @override
  String get settingsSectionsAboutTitle => 'RASQについて';

  @override
  String get settingsSectionsAboutServerTitle => 'RASQ サーバー';

  @override
  String get settingsSectionsAboutServerSubtitle => 'つなぐ先のサーバー';

  @override
  String get settingsSectionsAboutServerDetail =>
      'プラグインストア / RASQ アカウント / ログインの接続先';

  @override
  String get settingsSectionsAboutHelpTitle => 'ヘルプ';

  @override
  String get settingsSectionsAboutTourTitle => 'RASQ の使い方をもう一度見る';

  @override
  String get settingsSectionsAboutTourSubtitle =>
      '機能の紹介(TL・トレンド・ASTell・RAi など)';

  @override
  String get settingsSectionsAboutSubscriptionTitle => '購読状況';

  @override
  String get settingsSectionsAboutCookiesTitle => 'クッキーについて';

  @override
  String get settingsSectionsAboutPrivacyTitle => 'プライバシーポリシー';

  @override
  String get settingsSectionsAboutTermsTitle => '利用規約';

  @override
  String get settingsSectionsAboutLearningTitle => 'タイムラインのアルゴリズム改良';

  @override
  String get settingsSectionsAboutLearningSubtitle =>
      '改善データの提供は任意です。既定では提供しません。';

  @override
  String get settingsSectionsAboutAstellTermsTitle => 'ASTell の利用条件';

  @override
  String get settingsSectionsAboutRaiTermsTitle => 'RAi の利用条件';

  @override
  String get settingsSectionsAboutStoreTermsTitle => 'プラグインストアの利用条件';

  @override
  String get settingsSectionsAboutDevTermsTitle => 'プラグイン開発者の掲載・審査条件';

  @override
  String get settingsSectionsAboutDevTermsSubtitle => '審査料を含む';

  @override
  String get settingsSectionsAboutBillingTitle => '料金・ポイントの条件';

  @override
  String get settingsSectionsAboutCommerceTitle => '特定商取引法に基づく表記';

  @override
  String get settingsSectionsAboutResourcesTitle => 'リソースと広告';

  @override
  String get settingsSectionsAboutLegalTitle => 'ヘルプ、法的表示';

  @override
  String get settingsSectionsAboutDeveloperTitle => '開発者モード';

  @override
  String get settingsSectionsAboutDeveloperSubtitle => '画面の説明を詳しく表示する';

  @override
  String get settingsSectionsLauncherIcon => 'アプリアイコン';

  @override
  String get settingsSectionsIconDefault => '標準';

  @override
  String get settingsSectionsIconPerson => '青天';

  @override
  String get settingsSectionsIconCompany => '黄金';

  @override
  String get settingsSectionsIconGovernment => '漆';

  @override
  String get settingsSectionsLauncherIconApply => 'このアイコンにする';

  @override
  String get settingsSectionsLauncherIconUnsupported =>
      'この端末ではアプリのアイコンを替えられません';

  @override
  String get settingsSectionsProfileExportTitle => '設定のプロファイルを書き出す';

  @override
  String get settingsSectionsProfileExportSubtitle =>
      '外観・ミュート・RAi などの設定を 1 つのファイルに(ログインやトークンは含みません)';

  @override
  String get settingsSectionsProfileImportTitle => '設定のプロファイルを読み込む';

  @override
  String get settingsSectionsProfileImportSubtitle => '書き出したファイルの設定に置き換えます';

  @override
  String get settingsSectionsProfileImportInvalid =>
      'RASQ の設定のプロファイルとして読めませんでした';

  @override
  String get settingsSectionsProfileImportConfirmTitle => '設定を読み込みますか?';

  @override
  String settingsSectionsProfileImportConfirmMessage(int areas, int values) {
    return '$areas 個の設定(値 $values 個)を、ファイルのものに置き換えます。ファイルに無い設定はそのままです。';
  }

  @override
  String get settingsSectionsProfileImportConfirm => '読み込む';

  @override
  String get settingsSectionsProfileImportDone => '設定を読み込みました';

  @override
  String get settingsSectionsSnsAntiCarryTitle => 'AntiCarryMode';

  @override
  String get settingsSectionsSnsAntiCarrySubtitle =>
      'Misskey の文化の定型と初心者を持ち上げる bot を外す';

  @override
  String get settingsSectionsGuideSafari => 'Safari 拡張を有効にする';

  @override
  String get settingsSectionsGuideNotifications => '端末の通知スタイル';

  @override
  String get settingsSectionsGuideSafariSteps =>
      '設定 → アプリ → Safari → 機能拡張で RASQ を選び、有効にします。以前の OS では設定から直接 Safari を開きます。必要なサイトへのアクセスを選んでください。';

  @override
  String get settingsSectionsGuideAppleSteps =>
      '設定 → 通知 → RASQ で「通知を許可」をオンにし、ロック画面・通知センター・バナーから使いたい表示場所を選びます。';

  @override
  String get settingsSectionsGuideAndroidSteps =>
      '端末の設定 → 通知 → アプリの通知 → RASQ を開きます。対応機種ではカテゴリごとに音やポップアップを選べます。名称は機種によって異なります。';

  @override
  String get settingsSectionsGuidePlay => '動画を再生';

  @override
  String get settingsSectionsGuidePause => '一時停止';

  @override
  String get settingsSectionsGuidePlayPip => '小窓で手順を見る';

  @override
  String get settingsSectionsGuideOpenSettings => '端末の設定を開く';

  @override
  String get settingsSectionsGuidePipUnavailable =>
      '小窓を開始できませんでした。端末の PiP 許可と動画の再生状態を確認してください。';

  @override
  String get settingsSectionsSnsRasqSecuritySubtitle =>
      'RASQ アカウントのメールアドレス・パスワード・ログインの確認';

  @override
  String get settingsSectionsAppearanceIconsTitle => 'アイコン';

  @override
  String get settingsSectionsAppearanceIconsSubtitle =>
      'カラー・モノクロ・レガシー(Material)';

  @override
  String get settingsSecurityAgoJustNow => 'たった今';

  @override
  String settingsSecurityAgoMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分前',
    );
    return '$_temp0';
  }

  @override
  String settingsSecurityAgoHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 時間前',
    );
    return '$_temp0';
  }

  @override
  String settingsSecurityAgoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 日前',
    );
    return '$_temp0';
  }

  @override
  String settingsSecurityCodeSentTo(String to) {
    return '$to へ確認コードを送りました';
  }

  @override
  String get settingsSecurityTitle => 'アカウントのセキュリティ';

  @override
  String get settingsSecurityNotSignedIn => 'RASQ アカウントにログインしていません。';

  @override
  String get settingsSecurityToLoginTitle => '既存の RASQ アカウントにログイン';

  @override
  String get settingsSecurityToLoginSubtitle => 'ハンドル(かメール)とパスワード';

  @override
  String get settingsSecurityEmailHeader => 'メールアドレス';

  @override
  String get settingsSecurityEmailCaption =>
      'パスワードを忘れたときの再設定と、ログインの 2 段階目の確認に使います。ほかの人には見えません。';

  @override
  String get settingsSecurityEmailDetail =>
      '登録すると、パスワードを忘れたときの再設定、ほかの端末からログインするときの 2 段階目の確認(パスワードのあとにメールの確認コード)、大事な操作の確認とお知らせに使えます。メールを確認していないと、パスワードを忘れたときに再設定できません。ほかの人には見えません。';

  @override
  String get settingsSecurityEmailCurrentTitle => 'いまのメール';

  @override
  String get settingsSecurityEmailUnregistered => '未登録';

  @override
  String get settingsSecurityEmailNewHint => '新しいメールアドレス';

  @override
  String get settingsSecurityEmailHint => 'メールアドレス';

  @override
  String get settingsSecuritySendCodeButton => 'コードを送る';

  @override
  String get settingsSecurityEmailChangeNeedsPasswordOrCode =>
      '付け替えるには、いまのパスワードか、いまのメールに届く確認コードが要ります。';

  @override
  String get settingsSecurityEmailChangeNeedsCode =>
      '付け替えるには、いまのメールに届く確認コードが要ります。';

  @override
  String get settingsSecurityCurrentPasswordHint => 'いまのパスワード';

  @override
  String get settingsSecurityEmailSendCodeToCurrentButton => 'いまのメールにコードを送る';

  @override
  String get settingsSecurityEmailNeedsPassword =>
      'パスワードを設定したアカウントでは、メールアドレスを付けるのにいまのパスワードが要ります。';

  @override
  String settingsSecurityEmailPendingCaption(String email) {
    return '$email に届いたコードを入れてください(15 分で無効になります)。';
  }

  @override
  String get settingsSecurityEmailVerified => 'メールアドレスを確認しました';

  @override
  String get settingsSecurityVerifyButton => '確認';

  @override
  String get settingsSecurityEmailRemoveTitle => 'メールアドレスを外す';

  @override
  String get settingsSecurityEmailRemoveSubtitle => '確認コードが要ります';

  @override
  String get settingsSecurityPasswordHeader => 'パスワード';

  @override
  String get settingsSecurityPasswordChangeCaption =>
      '変えると、ほかの端末はログアウトになります。いまのパスワードか、メールの確認コードが要ります。';

  @override
  String get settingsSecurityPasswordNoneCaption =>
      'パスワード未設定だと他端末からログインできません。設定すると別の端末からも入れます。';

  @override
  String get settingsSecurityPasswordNewHint => '新しいパスワード(8 文字以上)';

  @override
  String get settingsSecurityPasswordHint => 'パスワード(8 文字以上)';

  @override
  String get settingsSecurityPasswordChanged => 'パスワードを変えました';

  @override
  String get settingsSecurityPasswordSet => 'パスワードを設定しました';

  @override
  String get settingsSecurityPasswordChangeButton => 'パスワードを変える';

  @override
  String get settingsSecurityPasswordSetButton => 'パスワードを設定';

  @override
  String get settingsSecurityPasswordByCodeButton => 'メールのコードで変える';

  @override
  String get settingsSecurityPasswordResetWarning =>
      'パスワードを「再設定」すると、同期した設定は読めなくなります。';

  @override
  String get settingsSecurityPasswordResetWarningDetail =>
      'パスワードは、同期した設定の暗号化にも使います。「パスワードの再設定」(ログイン画面)をすると、前のパスワードで暗号化したデータは復号できなくなります。';

  @override
  String get settingsSecuritySecondFactorHeader => 'ログインの 2 段階目';

  @override
  String get settingsSecuritySecondFactorNeedsEmailCaption =>
      'メールアドレスを確認すると、ほかの端末からログインするとき、パスワードのあとにメールの確認コードも求めます(既定で ON)。';

  @override
  String get settingsSecuritySecondFactorActiveCaption =>
      'ほかの端末からログインするとき、パスワードのあとに、メールに届く確認コード(10 分有効)も求めます。';

  @override
  String get settingsSecuritySecondFactorOffCaption =>
      '切っています。ほかの端末からは、パスワードだけでログインできます。';

  @override
  String get settingsSecuritySecondFactorTitle => 'メールの確認コードも求める';

  @override
  String get settingsSecuritySecondFactorNeedsEmailSubtitle =>
      'メールアドレスの確認が要ります';

  @override
  String get settingsSecuritySecondFactorEnabled => 'ログインの 2 段階目を入れました';

  @override
  String get settingsSecuritySecondFactorDisableNeedsPasswordOrCode =>
      '切るには、いまのパスワードか、メールに届く確認コードが要ります。';

  @override
  String get settingsSecuritySecondFactorDisableNeedsCode =>
      '切るには、メールに届く確認コードが要ります。';

  @override
  String get settingsSecuritySendCodeToEmailButton => 'メールにコードを送る';

  @override
  String get settingsSecurityCancelButton => 'やめる';

  @override
  String get settingsSecuritySecondFactorDisabled => 'ログインの 2 段階目を切りました';

  @override
  String get settingsSecuritySecondFactorDisableButton => '2 段階目を切る';

  @override
  String get settingsSecuritySessionsHeader => 'ログイン中の端末';

  @override
  String settingsSecuritySessionsRevokedOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台',
    );
    return 'ほかの $_temp0をログアウトさせました';
  }

  @override
  String get settingsSecuritySessionsRevokeOthersButton => 'ほかを全部ログアウト';

  @override
  String get settingsSecuritySessionUnnamed => '名前のない端末';

  @override
  String get settingsSecurityThisDeviceSuffix => '(この端末)';

  @override
  String settingsSecuritySessionLastUsed(String ago) {
    return '最後に使った: $ago';
  }

  @override
  String settingsSecuritySessionExpires(String date) {
    return '期限 $date';
  }

  @override
  String get settingsSecuritySessionRevoked => 'ログアウトさせました';

  @override
  String get settingsSecuritySessionLogoutButton => 'ログアウト';

  @override
  String get settingsSecurityConfirmDeleteHeader => 'アカウントの削除の確認';

  @override
  String get settingsSecurityConfirmEmailRemoveHeader => 'メールアドレスを外す確認';

  @override
  String settingsSecurityConfirmCodeCaption(String to) {
    return '$to に届いたコードを入れてください。';
  }

  @override
  String get settingsSecurityDeleteButton => '削除する';

  @override
  String get settingsSecurityRemoveButton => '外す';

  @override
  String get settingsSecurityDeleteHeader => 'アカウントの削除';

  @override
  String get settingsSecurityDeleteTitle => 'RASQ アカウントを削除';

  @override
  String get settingsSecurityDeleteSubtitleWithEmail =>
      'メールの確認コードが要ります。元に戻せません';

  @override
  String get settingsSecurityDeleteSubtitle => '元に戻せません';

  @override
  String get settingsSecurityRolesHeader => '役割';

  @override
  String get settingsSecurityRolesTitle => 'このアカウントの役割';

  @override
  String get settingsSecurityRoleDeveloper => '開発者';

  @override
  String get settingsSecurityRoleReviewer => '審査員';

  @override
  String get settingsSecurityEmailReplaceNeedsPasswordOrCodeError =>
      'いまのパスワードを入れるか、いまのメールに届く確認コードで確かめてください';

  @override
  String get settingsSecurityEmailReplaceNeedsCodeError =>
      'いまのメールに届く確認コードで確かめてください';

  @override
  String get settingsSecurityEnterCurrentPasswordError => 'いまのパスワードを入れてください';

  @override
  String get settingsSecurityCodeSent => '確認コードを送りました';

  @override
  String get settingsSecurityDeleteConfirmMessage =>
      'サーバー上のプロフィール、アカウントバンドル、同期した設定、レビューとブックマーク、ASTell のルームと共有、通知トークン、同意の記録を削除します。元に戻せません。';

  @override
  String get settingsSecuritySendConfirmCodeButton => '確認コードを送る';

  @override
  String get settingsSecurityDeleted => 'RASQ アカウントを削除しました';

  @override
  String get settingsSecurityEmailRemoved => 'メールアドレスを外しました';

  @override
  String get settingsSecurityCodeHint => '確認コード(例 3mJr7-AoUXx)';

  @override
  String get settingsSecurityCodeHelper => 'メールのリンクを貼り付けても確認できます';

  @override
  String get settingsSecurityLoginFailedHelp =>
      'ハンドル(メール)またはパスワードが違います。\nパスワード未設定のアカウントは他端末からログインできません。元の端末の「設定 → アカウントのセキュリティ」でパスワードを設定してからお試しください。';

  @override
  String get settingsSecurityServerNotConfiguredError => 'RASQ サーバーの接続先が未設定です';

  @override
  String get settingsSecurityLoginFailed => 'ログインできませんでした';

  @override
  String settingsSecurityLoggedInAs(String handle) {
    return '@$handle にログインしました';
  }

  @override
  String get settingsSecurityLoginEnterCredentialsError =>
      'ハンドル(かメール)とパスワードを入れてください';

  @override
  String get settingsSecurityVerifiedEmailFallback => '確認済みのメール';

  @override
  String get settingsSecurityLoginTitle => 'RASQ アカウントにログイン';

  @override
  String get settingsSecurityLoginCaption =>
      'ハンドル(@ は無くてもよい)か確認済みのメールアドレスと、パスワードで入ります。';

  @override
  String get settingsSecurityLoginDetail =>
      'ハンドル(@ は無くてもよい)か確認済みのメールアドレスと、パスワードで入ります。確認済みのメールがあるアカウントは、そのあとメールに届く確認コードも入れます(2 段階目の確認)。';

  @override
  String get settingsSecurityLoginIdentifierHint => 'ハンドル または メールアドレス';

  @override
  String get settingsSecurityLoginPasswordHint => 'パスワード';

  @override
  String get settingsSecurityLoginButton => 'ログイン';

  @override
  String get settingsSecurityLoginForgotButton => 'パスワードを忘れた';

  @override
  String get settingsSecurityLoginNoPasswordHint =>
      'パスワード未設定のアカウントは他端末からログインできません。元の端末の「設定 → アカウントのセキュリティ」でパスワードを設定してください。';

  @override
  String get settingsSecurityLoginCodeHeader => '確認コード';

  @override
  String settingsSecurityLoginChallengeCaption(String email, int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes 分有効',
    );
    return '$email に確認コードを送りました($_temp0、1 回きり)。届いたコードを入れてください。';
  }

  @override
  String get settingsSecurityVerifiedEmailAddressFallback => '確認済みのメールアドレス';

  @override
  String get settingsSecurityLoginConfirmButton => '確認してログイン';

  @override
  String get settingsSecurityLoginResendButton => 'コードを送り直す';

  @override
  String get settingsSecurityLoginBackButton => 'ハンドル / パスワードに戻る';

  @override
  String get settingsSecurityLoginNoMailHint =>
      'メールが届かないときは、迷惑メールのフォルダも見てください。ログインに心当たりが無いメールが届いたら、パスワードを変えてください。';

  @override
  String get settingsSecurityLoginChildHeader => '子のアカウント';

  @override
  String get settingsSecurityLoginChildTitle => '保護者からのコードでログイン';

  @override
  String get settingsSecurityLoginChildSubtitle => '保護者が作った子のアカウントに入ります';

  @override
  String get settingsSecurityResetEnterEmailError => '確認済みのメールアドレスを入れてください';

  @override
  String get settingsSecurityResetCodeSent =>
      'そのメールアドレスを確認済みのアカウントがあれば、確認コードを送りました(10 分有効)';

  @override
  String settingsSecurityResetDoneKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台',
    );
    return 'パスワードを再設定しました。ほかの $_temp0の端末をログアウトしました';
  }

  @override
  String settingsSecurityResetDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台',
    );
    return 'パスワードを再設定しました($_temp0の端末をログアウトしました)。新しいパスワードでログインしてください';
  }

  @override
  String get settingsSecurityResetTitle => 'パスワードの再設定';

  @override
  String get settingsSecurityResetCaption =>
      '確認済みメールへ確認コード(10 分有効・1 回限り)を送り、パスワードを再設定します。他の端末はすべてログアウトされます。';

  @override
  String get settingsSecurityResetNoEmailWarning =>
      'メールアドレスを確認していないアカウントは、パスワードを再設定できません。';

  @override
  String get settingsSecurityResetNoEmailDetail =>
      'そのアカウントを作った端末(いまもログインしている端末)で「設定 → アカウントのセキュリティ」から新しいパスワードを設定してください。その端末も無いときは、アカウントに戻る方法はありません。';

  @override
  String get settingsSecurityResetEmailHint => '確認済みのメールアドレス';

  @override
  String get settingsSecurityResendButton => '送り直す';

  @override
  String settingsSecurityResetNewPasswordHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 文字以上',
    );
    return '新しいパスワード($_temp0)';
  }

  @override
  String get settingsSecurityResetConfirmPasswordHint => '新しいパスワード(確認)';

  @override
  String get settingsSecurityResetMismatchError => '一致しません';

  @override
  String get settingsSecurityResetKeepTitle => 'この端末のログインは残す';

  @override
  String get settingsSecurityResetKeepSubtitle =>
      'いまこの端末でログインしているアカウントの再設定のときだけ残ります';

  @override
  String get settingsSecurityResetSyncWarning => '再設定すると、同期した設定は読めなくなります。';

  @override
  String get settingsSecurityResetSyncWarningDetail =>
      'パスワードは、同期した設定の暗号化にも使います。前のパスワードで暗号化したデータは復号できなくなります。';

  @override
  String get settingsSecurityResetSubmitButton => 'パスワードを再設定';

  @override
  String get settingsSnsShareConflictError => 'ほかの端末が先に変えました。もう一度お試しください';

  @override
  String get settingsSnsShareOffConfirmTitle => 'SNS のログインの共有をやめますか?';

  @override
  String get settingsSnsShareOffConfirmMessage =>
      '共有のデータと、すべての端末の鍵を消します。各端末の SNS のログインはそのまま残ります。';

  @override
  String get settingsSnsShareOffConfirmDetail =>
      'RASQ Central にある共有の中身(暗号化したもの)と、すべての端末の鍵を消します。それぞれの端末の SNS のログインはそのまま残ります。';

  @override
  String get settingsSnsShareOffConfirmButton => 'やめる';

  @override
  String get settingsSnsShareCancelButton => 'キャンセル';

  @override
  String get settingsSnsShareStopped => '共有をやめました';

  @override
  String get settingsSnsShareSubtitleLoading => '読み込み中…';

  @override
  String get settingsSnsShareSubtitleUnsupported =>
      'この端末のログインは共有に対応していません。ログインし直してください';

  @override
  String get settingsSnsShareSubtitleOffAsk => 'オフ(別の端末でログインしたときに聞きます)';

  @override
  String get settingsSnsShareSubtitleOff => 'オフ';

  @override
  String get settingsSnsShareSubtitleOnHolding => 'オン ・ この端末は共有しています';

  @override
  String get settingsSnsShareSubtitleOnWaiting => 'オン ・ 共有している端末での承認を待っています';

  @override
  String get settingsSnsShareSubtitleOnNotYet => 'オン ・ この端末は、まだ共有していません';

  @override
  String get settingsSnsShareHeader => 'SNS のログインを端末間で共有';

  @override
  String get settingsSnsShareCaption =>
      '新しい端末でも、SNS に自動でログインできます。中身は暗号化され、RASQ のサーバーは読めません。';

  @override
  String get settingsSnsShareDetail =>
      'SNS のアクセストークンを、この RASQ アカウントでログインしている端末のあいだで暗号化(E2E)して共有します。新しい端末でログインすると、共有している端末で承認したあと、その端末も SNS アカウントに一斉ログインします。RASQ のサーバーは中身を読めません。';

  @override
  String get settingsSnsShareSwitchTitle => 'ほかの端末と SNS のログインを共有';

  @override
  String get settingsSnsShareRequestTitle => 'この端末にも共有してもらう';

  @override
  String get settingsSnsShareRequestSubtitle => '共有している端末に、承認の問いが出ます';

  @override
  String get settingsSnsShareRequested => '共有している端末に、承認を求めました';

  @override
  String get settingsSnsShareDevicesLabel => '端末';

  @override
  String get settingsSnsShareThisDeviceSuffix => '(この端末)';

  @override
  String get settingsSnsShareDeviceShared => '共有しています';

  @override
  String get settingsSnsShareDeviceWaiting => '承認を待っています';

  @override
  String get settingsSnsShareDeviceNotShared => '共有していません';

  @override
  String settingsSnsShareApproved(String name) {
    return '$name に共有しました';
  }

  @override
  String get settingsSnsShareApproveButton => '共有する';

  @override
  String get settingsSnsShareDeclineButton => '断る';

  @override
  String settingsSnsShareRemoved(String name) {
    return '$name を共有から外しました';
  }

  @override
  String get settingsSnsShareRemoveButton => '外す';

  @override
  String get settingsSnsShareRemovedCaption =>
      '外した端末は、それまでのログインを持ったままです。心当たりが無ければ SNS 側でもログアウトしてください。';

  @override
  String get settingsSnsShareRemovedDetail =>
      '「ログイン中の端末」でその端末をログアウトさせると、その端末の鍵も消えます。外した端末は、それまでに受け取ったアクセストークンを持っています(心当たりが無ければ、SNS 側でもログアウトしてください)。';

  @override
  String get settingsTokensTitle => 'アクセストークンの管理';

  @override
  String get settingsTokensRowSubtitle => 'SNS の鍵・RASQ に預けた鍵・通知のトークン';

  @override
  String get settingsTokensCaption => 'どの鍵がどこにあるかを見渡し、外したり取り直したりできます。';

  @override
  String get settingsTokensSeparateTitle => 'RASQ 向けに別の鍵を使う';

  @override
  String get settingsTokensSeparateOn =>
      'アカウントページの投稿と RASQ リストには、読むだけに絞った別の鍵を取って預けます';

  @override
  String get settingsTokensSeparateOff => 'ログインの鍵をそのまま預けます(スイッチは 1 つ)';

  @override
  String get settingsTokensSnsSection => 'SNS アカウントの鍵';

  @override
  String get settingsTokensLoginHere => 'ログインの鍵: この端末にあります';

  @override
  String get settingsTokensLoginNone => 'ログインの鍵: この端末にはありません';

  @override
  String get settingsTokensVaultTitle => 'RASQ に預けた鍵';

  @override
  String get settingsTokensVaultNone => 'なし';

  @override
  String get settingsTokensVaultLogin => 'ログインの鍵';

  @override
  String get settingsTokensVaultSeparate => '別の鍵(読むだけ)';

  @override
  String get settingsTokensVaultBluesky => '鍵は預けていません(公開の API で読みます)';

  @override
  String get settingsTokensVaultUnavailable => '使えません';

  @override
  String get settingsTokensGetSeparate => '別の鍵を取って預ける';

  @override
  String get settingsTokensRegetSeparate => '別の鍵を取り直す';

  @override
  String get settingsTokensWithdraw => '預けた鍵を消す';

  @override
  String get settingsTokensSeparateDeposited => '別の鍵を預けました';

  @override
  String get settingsTokensNotifySection => '通知のトークン';

  @override
  String get settingsTokensNotifyIssued => '発行済み';

  @override
  String get settingsTokensNotifyAdd => '通知のトークンを足す(この端末を登録)';

  @override
  String get settingsTokensNotifyAddChild => '通知のトークンを足す(マクロ / ASTell 用)';

  @override
  String get settingsTokensIntroTitle => 'RASQ でのアクセストークンの使い方';

  @override
  String get settingsTokensIntroMessage =>
      'アカウントページに SNS の投稿を出す / RASQ リストを開くとき、RASQ サーバーに SNS の鍵を預けます。やり方は 2 つです。\n\n・ログインの鍵をそのまま: 手間がかかりません。\n・別の鍵: 読むだけの鍵を別に取って預けます。ログインの鍵は端末から出ません。\n\nあとから「設定 → アクセストークンの管理」で変えられます。';

  @override
  String get settingsTokensIntroSeparate => '別の鍵にする';

  @override
  String get settingsTokensIntroSame => 'ログインの鍵のまま';

  @override
  String get settingsTokensKeyTitle => 'RASQ 向けの別の鍵';

  @override
  String get settingsTokensKeyStart => 'ブラウザで許可する';

  @override
  String get settingsTokensKeyComplete => '許可したら確認する';

  @override
  String get settingsTokensKeyUnsupported => 'この SNS では、別の鍵を取れません';

  @override
  String settingsTokensKeyLead(String account) {
    return '$account に、読むだけに絞った別の鍵を取り、RASQ サーバーに預けます。ログインの鍵は端末から出ません。';
  }

  @override
  String settingsTokensKeyWrongAccount(String got, String want) {
    return '別のアカウント($got)で許可しました。$want で許可してください(取った鍵は捨てました)';
  }

  @override
  String settingsTokensAccountTitle(String account) {
    return '$account のアクセストークン';
  }

  @override
  String get settingsTokensHeldSection => 'RASQ に預けたもの';

  @override
  String get settingsTokensHeldCaption =>
      'RASQ のサーバーにあるトークンです。消すと、それを使っていた端末や機能では使えなくなります。';

  @override
  String get settingsTokensHeldGroupRasqLogin => 'RASQ のログイン';

  @override
  String get settingsTokensHeldGroupWebVault => 'Web 版に預けた SNS のログイン';

  @override
  String get settingsTokensHeldGroupPostDeposit => '投稿の表示のために預けた鍵';

  @override
  String get settingsTokensHeldGroupSnsShare => '端末間共有(端末ごとに包んだ鍵)';

  @override
  String get settingsTokensHeldGroupNotify => '通知のトークン';

  @override
  String get settingsTokensHeldGroupCli => '開発者の CLI 用のトークン';

  @override
  String get settingsTokensHeldGroupOther => 'そのほか';

  @override
  String get settingsTokensHeldThisDevice => 'この端末';

  @override
  String settingsTokensHeldLastUsed(String date) {
    return '最後に使ったのは $date';
  }

  @override
  String settingsTokensHeldCreated(String date) {
    return '作ったのは $date';
  }

  @override
  String get settingsTokensHeldRequested => '共有を待っています';

  @override
  String get settingsTokensHeldRevoke => '消す';

  @override
  String get settingsTokensHeldEmpty => '預けているものはありません';

  @override
  String settingsTokensHeldProblem(String group, String message) {
    return '$groupを読めませんでした: $message';
  }

  @override
  String get settingsTokensHeldRevokeElsewhere => 'この端末以外をまとめて消す';

  @override
  String get settingsTokensHeldRevokeElsewhereTitle => 'まとめて消しますか?';

  @override
  String settingsTokensHeldRevokeElsewhereMessage(int count) {
    return 'この端末で使っているもの以外の $count 件を消します。Web 版に預けた SNS の鍵は、できるものは SNS でも失効させます。元には戻せません。';
  }

  @override
  String get settingsTokensHeldRevokeCurrentTitle => 'この端末のものを消しますか?';

  @override
  String get settingsTokensHeldRevokeCurrentRasq =>
      'この端末の RASQ のログインを消すと、この端末は RASQ のアカウントからログアウトします。';

  @override
  String settingsTokensHeldRevokeCurrentSns(String account) {
    return 'この端末のログインと同じ鍵です。SNS で失効させると、$account はこの端末でもログアウトします。';
  }

  @override
  String get settingsTokensHeldRevokeCurrentOther =>
      'この端末で使っているものです。消すと、この端末ではもう使えません。';

  @override
  String get settingsTokensHeldRevokeConfirm => '消す';

  @override
  String get settingsTokensHeldCancel => 'やめる';

  @override
  String get settingsTokensHeldRevoked => '消しました';

  @override
  String get settingsTokensHeldRevokedSnsToo => '消しました(SNS でも失効させました)';

  @override
  String get settingsTokensHeldRevokedSnsManual =>
      '消しました。SNS 側の失効は API ではできなかったので、SNS の設定の連携アプリから消してください';

  @override
  String get settingsTokensHeldRevokedDeposit =>
      '預けた鍵を消しました。SNS の連携アプリには残っているので、要らなければ SNS の設定から消してください';

  @override
  String get settingsTokensHeldRevokedSignedOut =>
      '消しました。RASQ のアカウントからログアウトしました';

  @override
  String settingsTokensHeldRevokedMany(int count, int failed) {
    String _temp0 = intl.Intl.pluralLogic(
      failed,
      locale: localeName,
      other: '($failed 件は消せませんでした)',
      zero: '',
    );
    return '$count 件を消しました$_temp0';
  }

  @override
  String settingsTokensHeldRevokeFailed(String error) {
    return '消せませんでした: $error';
  }

  @override
  String get settingsTokensSnsAppsSection => 'SNS の連携アプリ';

  @override
  String get settingsTokensSnsAppsCaption =>
      'SNS に残っている鍵です。ほかの端末やクラウドで作った RASQ の鍵も、SNS の設定の連携アプリから消せます。';

  @override
  String get settingsTokensSnsRevokeOwn => 'この端末の鍵を SNS で失効';

  @override
  String get settingsTokensSnsRevokeOwnTitle => 'SNS で失効させますか?';

  @override
  String settingsTokensSnsRevokeOwnMessage(String account) {
    return '$account のこの端末のログインの鍵を SNS で失効させ、この端末からログアウトします。';
  }

  @override
  String get settingsTokensSnsRevokedOwn => 'SNS で失効させ、この端末からログアウトしました';

  @override
  String get settingsTokensSnsRevokeUnsupported =>
      'このサーバーは API での失効を受けません。SNS の設定の連携アプリから消してください';

  @override
  String get settingsTokensSnsOpenSettings => 'SNS の設定で連携アプリを見る';

  @override
  String get settingsTokensSnsAppsUnlisted =>
      'この SNS は連携アプリを API で一覧できません(SNS の設定で確かめてください)';

  @override
  String get settingsTokensSnsAppRevoke => '失効';

  @override
  String get settingsTokensSnsAppRevoked => 'SNS で失効させました';

  @override
  String get settingsTokensSnsAppUnnamed => '(名前なし)';

  @override
  String get shellColumnSplitSmallFixedLabel => '小型カラムの幅を固定';

  @override
  String get shellColumnSplitLargeFixedLabel => '大型カラムの幅を固定';

  @override
  String get shellColumnSplitEvenHint => '同じ幅';

  @override
  String get shellColumnSplitTwoThreeHint => '小型 2 : 大型 3';

  @override
  String get shellColumnSplitThreeFiveHint => '小型 3 : 大型 5';

  @override
  String get shellColumnSplitSmallFixedHint => '小型カラムを決めた幅にし、残りを大型カラムに';

  @override
  String get shellColumnSplitLargeFixedHint => '大型カラムを決めた幅にし、残りを小型カラムに';

  @override
  String get shellColumnWidthErrorEmpty => '幅を入れてください';

  @override
  String get shellColumnWidthErrorNotInteger => '数字(整数)で入れてください';

  @override
  String shellColumnWidthErrorRange(String min, String max) {
    return '$min〜$max px の間で入れてください';
  }

  @override
  String get shellColumnThirdEmptySearch => '検索';

  @override
  String get shellColumnThirdEmptyNotifications => '通知';

  @override
  String get shellColumnThirdEmptyNone => '表示しない';

  @override
  String get shellColumnThirdSettingsTooltip => '第3カラムの設定';

  @override
  String get shellColumnThirdCloseTooltip => '閉じる';

  @override
  String get shellColumnThirdEmptyTitle => '第3カラム';

  @override
  String get shellColumnThirdEmptyHint => '開いている画面をここへ移動できます';

  @override
  String get shellColumnThirdEmptyHintDetail => 'FOW をここへ移動できます(M5c)';

  @override
  String get shellNavHome => 'ホーム';

  @override
  String get shellNavBadgeNew => '新着あり';

  @override
  String shellNavBadgeCount(int count) {
    return '未読 $count 件';
  }

  @override
  String get shellNavSearch => '検索';

  @override
  String get shellNavNotifications => '通知';

  @override
  String get shellHeaderTimelineSwitchTooltip => 'タイムライン切り替え';

  @override
  String get shellHeaderExpandTooltip => 'ヘッダーを戻す';

  @override
  String get shellHeaderScrollToTopTooltip => '先頭へ';

  @override
  String get shellHeaderSearchHint => '検索';

  @override
  String get shellHeaderBackTooltip => '戻る';

  @override
  String get shellHeaderCloseButton => '閉じる';

  @override
  String get shellHeaderMenuTooltip => 'メニュー';

  @override
  String get shellHeaderOpenSidebarSemantics => 'サイドバーを開く';

  @override
  String get shellSidebarSemantics => 'サイドバー';

  @override
  String shellSidebarSwitchToAccountTooltip(String name) {
    return '$name に切り替える';
  }

  @override
  String get shellSidebarRasqAccountTooltip => 'RASQ アカウント';

  @override
  String get shellSidebarHideAccountsTooltip => 'アカウントリストを隠す';

  @override
  String get shellSidebarShowAccountsTooltip => 'アカウントリストを表示';

  @override
  String get shellSidebarAccountSettingsButton => 'アカウントの設定';

  @override
  String get shellSidebarBookmarks => 'ブックマーク';

  @override
  String get shellSidebarCalendar => 'カレンダー';

  @override
  String get shellSidebarLists => 'リスト';

  @override
  String get shellSidebarPlugins => 'プラグイン';

  @override
  String get shellSidebarAllSettings => '全ての設定';

  @override
  String get shellSidebarHelp => 'ヘルプ';

  @override
  String get shellSidebarDevCatalog => 'コンポーネントカタログ (dev)';

  @override
  String get shellSidebarDevWasmPlugin => 'WASMプラグイン試験 (dev)';

  @override
  String get shellSidebarWebConsole => 'Webコンソール';

  @override
  String get shellSidebarWebConsoleNoCentral =>
      'Central が設定されていないので、Web コンソールを開けません';

  @override
  String get shellSidebarLogoSemantics => 'RASQ — Web コンソールを開く';

  @override
  String get shellSidebarLogoLongPressHint => '版の名前を見る';

  @override
  String get shellSidebarAccountActionsTooltip => 'アカウントの操作';

  @override
  String get shellSidebarShowAccountMenu => 'このアカウントを表示';

  @override
  String get shellSidebarLogoutMenu => 'ログアウト';

  @override
  String get shellSidebarHelpNoCentral => 'Central が設定されていないので、ヘルプを開けません';

  @override
  String get shellAccountHeaderPickTooltip => 'アカウントを選ぶ';

  @override
  String shellAccountHeaderReadingAsTooltip(String account) {
    return '$account で読んでいます';
  }

  @override
  String get shellAccountHeaderSwitchSemantics => 'アカウントを切り替える';

  @override
  String get shellAccountHeaderAvatarSemantics => 'アカウント';

  @override
  String get shellAccountPickerSemantics => 'アカウントの選択';

  @override
  String get shellAccountPickerCloseTooltip => '閉じる';

  @override
  String get shellAccountFowTitle => 'RASQ アカウント';

  @override
  String get shellAccountFowCloseButton => '閉じる';

  @override
  String get shellAccountAppealSheetTitle => '処置の解除を申請';

  @override
  String get shellAccountAppealCaption => '運営の担当者が読んで、受理なら処置が解除されます。';

  @override
  String get shellAccountAppealCaptionDetail =>
      '運営(rasq-judge)の担当者が読んで、受理なら処置が解除されます。自動判定は通りません。';

  @override
  String get shellAccountAppealReasonHint => '申請の理由(必須)';

  @override
  String shellAccountAppealFailedError(String error) {
    return '申請できませんでした: $error';
  }

  @override
  String get shellAccountAppealSubmitButton => '申請する';

  @override
  String get shellAccountAppealSentSnack => '解除を申請しました。担当者が確認します';

  @override
  String get shellAccountLocalDisplayName => 'この端末';

  @override
  String get shellAccountMenuAddSns => 'SNS アカウントを追加';

  @override
  String get shellAccountMenuAllSettings => '設定';

  @override
  String get shellAccountMenuAccountPage => 'アカウントページ';

  @override
  String get shellAccountMenuEditProfile => 'プロフィール編集';

  @override
  String get shellAccountMenuAccountSettings => 'アカウント設定';

  @override
  String get shellAccountMenuNotificationSettings => '通知設定';

  @override
  String get shellAccountMenuSecurity => 'セキュリティ(メール / パスワード / 端末)';

  @override
  String get shellAccountMenuLogout => 'ログアウト';

  @override
  String get shellAccountMenuDelete => 'RASQ アカウントを削除';

  @override
  String get shellAccountLogoutTitle => 'RASQ アカウントからログアウト';

  @override
  String get shellAccountLogoutMessage => 'この端末から RASQ アカウントを外します。';

  @override
  String get shellAccountLogoutConfirmButton => 'ログアウト';

  @override
  String get shellAccountLoggedOutWithSnsSnack =>
      'RASQ アカウントと、その SNS アカウントからログアウトしました';

  @override
  String get shellAccountLoggedOutKeptSnsSnack =>
      'RASQ アカウントからログアウトしました。SNS アカウントは「この端末のみ」に移しました';

  @override
  String get shellAccountDeleteReloginRequiredError =>
      'このアカウントに、もう一度ログインしてから削除してください';

  @override
  String get shellAccountDeleteNeedsEmailCodeSnack =>
      '削除には、メールの確認コードが要ります。「アカウントの削除」から進めてください';

  @override
  String get shellAccountDeleteTitle => 'RASQ アカウントを削除';

  @override
  String get shellAccountDeleteMessage =>
      'サーバー上のプロフィール、アカウントバンドル、同期設定、レビュー・ブックマーク、ASTell のルームと共有、通知トークン、同意記録を削除します(改善データの提供に同意していた場合は提供停止と削除も同時に開始)。\n元に戻せません。各 SNS 上のアカウントと投稿は残ります。';

  @override
  String get shellAccountDeleteConfirmButton => '削除する';

  @override
  String get shellAccountDeletedSnack => 'RASQ アカウントを削除しました';

  @override
  String shellAccountDeleteFailedError(String error) {
    return '削除できませんでした: $error';
  }

  @override
  String shellAccountCreatedSnack(String handle) {
    return 'RASQ アカウント @$handle を作成しました';
  }

  @override
  String shellAccountSanctionActive(String level) {
    return 'このアカウントには処置が掛かっています: $level';
  }

  @override
  String shellAccountSanctionRestrictedFeatures(String features) {
    return '止まっている機能: $features';
  }

  @override
  String shellAccountSanctionReviewDelay(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '発言ごとに $seconds 秒の検閲遅延が入ります',
    );
    return '$_temp0';
  }

  @override
  String shellAccountSanctionStaffNote(String note) {
    return '運営より: $note';
  }

  @override
  String get shellAccountSanctionNoExpiry => '期限: なし';

  @override
  String shellAccountSanctionExpiry(String expiresAt) {
    return '期限: $expiresAt';
  }

  @override
  String shellAccountSanctionAppealButton(String category, String level) {
    return '解除を申請($category / $level)';
  }

  @override
  String shellAccountSanctionAppealPending(String category) {
    return '申請中($category)';
  }

  @override
  String get shellAccountEmpty => 'RASQ アカウントはまだありません。';

  @override
  String shellAccountRowSubtitle(String kind, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
    );
    return '$kind ・ SNS $_temp0';
  }

  @override
  String get shellAccountRowInUseSuffix => ' ・ 使用中';

  @override
  String get shellAccountRowNeedsLoginSuffix => ' ・ ログインが必要';

  @override
  String get shellAccountCollapseActionsTooltip => '操作を畳む';

  @override
  String get shellAccountActionsTooltip => 'アカウントの操作';

  @override
  String shellAccountReloginSnack(String handle) {
    return '@$handle に、もう一度ログインしてください';
  }

  @override
  String get shellAccountChildSafeButton => 'チャイルドセーフ';

  @override
  String get shellAccountCreateButton => 'アカウントを新規作成';

  @override
  String get shellAccountLoginButton => 'ログイン';

  @override
  String get shellAccountServerNotConfigured => 'RASQ サーバーの接続先が未設定です';

  @override
  String get shellAccountConfigureServerButton => '接続先を設定';

  @override
  String get shellAccountProfileSheetTitle => 'プロフィール編集';

  @override
  String get shellAccountProfileSaveButton => '保存';

  @override
  String get shellAccountProfileDisplayNameLabel => '表示名';

  @override
  String get shellAccountProfileDisplayNameHint => '表示名';

  @override
  String get shellAccountProfileHandleLabel => 'ハンドル(@なし、a-z 0-9 _)';

  @override
  String get shellAccountProfileCentralCaption => 'RASQ のサーバー上のプロフィールを更新します。';

  @override
  String get shellAccountProfileLocalCaption =>
      'この端末だけのアカウントです。ハンドルは RASQ アカウントを作成すると付きます。';

  @override
  String get shellAccountProfileSavedSnack => 'プロフィールを保存しました';

  @override
  String shellAccountProfileSaveFailedError(String error) {
    return '保存できませんでした: $error';
  }

  @override
  String get shellAccountTileMenuTooltip => 'RASQ アカウント';

  @override
  String get shellTermsSheetTitle => '利用規約への同意';

  @override
  String get shellTermsAgreeButton => '同意する';

  @override
  String get shellTermsNotice =>
      'RASQ アカウントを使い続けるには、いまの利用規約とプライバシーポリシーへの同意が必要です。同意するまで、ASTell・購入・データの預け入れは使えません。';

  @override
  String shellTermsNoticeDetail(String endpoints) {
    return 'D-371 / S-053。サーバーの CENTRAL_TERMS_VERSION / CENTRAL_PRIVACY_VERSION と同じ版の承諾がそろうまで「同意待ち」。PUT /me/consents/$endpoints。';
  }

  @override
  String get shellTermsReadTermsButton => '利用規約を読む';

  @override
  String get shellTermsReadPrivacyButton => 'プライバシーポリシーを読む';

  @override
  String get shellTermsAgeHeader => '年齢';

  @override
  String get shellTermsGuardianConsentCheck => '保護者の同意を得ています';

  @override
  String get shellTermsAgreeCheck => '利用規約とプライバシーポリシーを読み、同意します';

  @override
  String shellTermsVersionCaption(String termsVersion, String privacyVersion) {
    return '版: 利用規約 $termsVersion ・ プライバシーポリシー $privacyVersion';
  }

  @override
  String get shellTermsAcceptedSnack => '利用規約に同意しました';

  @override
  String get shellTermsOutdatedError => '利用規約が新しくなっています。アプリを更新してから同意してください';

  @override
  String shellTermsRecordFailedError(String error) {
    return '同意を記録できませんでした: $error';
  }

  @override
  String get shellTermsBannerText => '利用規約への同意が必要です。同意するまで ASTell・購入などは使えません。';

  @override
  String get shellTermsBannerOpenButton => '確認する';

  @override
  String get staffPiiPrivateToggle => '運営だけに見せる';

  @override
  String get staffPiiPrivateCaption =>
      '「運営だけに見せる」にした欄は公開のプロフィールに出ず、この端末で運営の鍵に包んでから送ります(RASQ のサーバーにも読めません)。';

  @override
  String get staffPiiContactLabel => '連絡先(任意)';

  @override
  String get staffPiiContactHint => '運営から連絡してよいメールアドレスなど';

  @override
  String get staffPiiContactCaption =>
      '連絡先は運営だけが読めるよう、この端末で包んでから送ります。空のままでも送れます。';

  @override
  String get staffPiiErrorNoRootKeys =>
      'このアプリには運営の鍵を確かめる手立てが入っていないため、非公開の情報を送れません。';

  @override
  String get staffPiiErrorNoKeyList =>
      '運営の鍵がまだ配られていないため、非公開の情報を送れません。時間をおいて試してください。';

  @override
  String get staffPiiErrorBadKeyList =>
      '運営の鍵の一覧を確かめられなかったため、送るのをやめました(すり替えの疑いがあります)。';

  @override
  String get storeStatusInReview => '審査中';

  @override
  String get storeStatusPublished => '公開中';

  @override
  String get storeStatusUpdateAvailable => '更新あり';

  @override
  String get storeStatusWarning => '警告';

  @override
  String get storeStatusSuspended => '停止';

  @override
  String get storeStatusWithdrawn => '取り下げ';

  @override
  String get storeStatusUnlisted => '非公開';

  @override
  String get storeStatusBeta => 'ベータ';

  @override
  String get storeStatusRevoked => '失効';

  @override
  String get storeOriginOfficial => '公式';

  @override
  String get storeOriginVerified => '検証済み';

  @override
  String get storeOriginCommunity => 'コミュニティ';

  @override
  String get storeTypeComposer => '投稿作成';

  @override
  String get storeTypePost => '投稿';

  @override
  String get storeTypeViewer => '全画面表示';

  @override
  String get storeTypeTimeline => 'タイムライン';

  @override
  String get storeTypeTrend => 'トレンド';

  @override
  String get storeTypeTheme => '着せ替え';

  @override
  String get storeTypeAssets => 'ステッカー / 素材';

  @override
  String get storeTypeCustom => 'カスタム';

  @override
  String get storeTypeOther => 'その他';

  @override
  String get storeFilterFree => '無料';

  @override
  String get storeFilterNoAds => '広告なし';

  @override
  String get storeFilterOfficial => '公式';

  @override
  String get storeFilterVerified => '認証済み';

  @override
  String get storeFilterRecent => '30 日以内';

  @override
  String get storeFilterLightweight => '軽量(5MB 未満)';

  @override
  String get storeFilterOffline => 'オフライン';

  @override
  String get storePermNetwork => 'ネットワーク';

  @override
  String get storePermNetworkDescription => '外部への通信';

  @override
  String get storePermStorage => 'ストレージ';

  @override
  String get storePermStorageDescription => '端末内の保存領域';

  @override
  String get storePermFiles => 'ファイル';

  @override
  String get storePermFilesDescription => 'ユーザーが選んだファイルの読み書き';

  @override
  String get storePermSns => '投稿とアカウント';

  @override
  String get storePermSnsDescription => 'SNS アカウントを使った操作';

  @override
  String get storePermDm => 'ダイレクトメッセージ';

  @override
  String get storePermDmDescription => 'DM の読み書き';

  @override
  String get storePermGpuMl => 'GPU / 機械学習';

  @override
  String get storePermGpuMlDescription => 'GPU 実行・モデル推論';

  @override
  String get storePermClipboard => 'クリップボード';

  @override
  String get storePermClipboardDescription => 'コピー内容の読み書き';

  @override
  String get storePermBackground => 'バックグラウンド実行';

  @override
  String get storePermBackgroundDescription => '画面を閉じても動作';

  @override
  String get storePermUi => '画面と配置';

  @override
  String get storePermUiDescription => '画面の表示とボタンの配置';

  @override
  String get storePermOther => 'その他';

  @override
  String get storeReviewSortHelpful => '関連性';

  @override
  String get storeReviewSortRecent => '最新';

  @override
  String get storeReviewSortRatingHigh => '評価が高い';

  @override
  String get storeReviewSortRatingLow => '評価が低い';

  @override
  String storeScopePermission(String permission) {
    return '権限 $permission';
  }

  @override
  String storeScopeHost(String host) {
    return '接続先 $host';
  }

  @override
  String get storeScopeInstance => '接続先 ログイン先のインスタンス';

  @override
  String storeScopeSlot(String slot) {
    return '使う場所 $slot';
  }

  @override
  String storeScopeReason(String permission, String reason) {
    return '用途 $permission — $reason';
  }

  @override
  String storeScopeDataHandling(String text) {
    return 'データの扱い — $text';
  }

  @override
  String storeNeedsOrgate(String feature) {
    return '$featureは ORGATE-Server につなぐと使えます(接続先が設定されていません)';
  }

  @override
  String get storeFeaturePurchase => '購入';

  @override
  String get storeFeaturePoints => 'ポイント';

  @override
  String get storeFeatureReview => 'レビュー';

  @override
  String storeSessionPluginMismatch(String actual, String expected) {
    return '構成のプラグイン ($actual) が頼んだもの ($expected) と違います';
  }

  @override
  String storeSessionVersionMismatch(String actual, String expected) {
    return '構成の版 ($actual) が頼んだ版 ($expected) と違います';
  }

  @override
  String get storeNoBundle => '配布物がありません';

  @override
  String get storeListSeparator => '、';

  @override
  String get storeDotSeparator => ' ・ ';

  @override
  String get storeVerifyHashOnly => 'SHA-512 照合 OK(署名なし)';

  @override
  String get storeVerifyFull => 'SHA-512 + ed25519 署名 検証 OK';

  @override
  String get storeVerifyHashMismatch =>
      '整合性検証に失敗しました(SHA-512 不一致)。時間をおいて再取得してください';

  @override
  String get storeVerifyKeyMismatch => 'ストアの署名鍵がアプリに焼き込んだ鍵と一致しません。接続先を確認してください';

  @override
  String get storeVerifyUnsigned => '配布物に署名がありません(このビルドは署名済みストアのみを許可します)';

  @override
  String get storeVerifyBadSignature => '配布物の署名が正しくありません。インストールを中止しました';

  @override
  String storeVerifyError(String error) {
    return '署名を検証できませんでした: $error';
  }

  @override
  String get storeWidenedNoRecord => '最後に許可した内容の記録がないため(プラグインを管理から確かめて入れてください)';

  @override
  String storeWidenedOver(String items) {
    return '最後に許可した内容より広がるため($items)';
  }

  @override
  String get storeManifestUnavailable => '構成(マニフェスト)を取得できませんでした';

  @override
  String storeManifestVersionNotFound(String version) {
    return 'Ver.$version の構成が見つかりませんでした';
  }

  @override
  String storeConsentChanged(String version) {
    return '確認した内容(Ver.$version)と、ストアの構成が変わりました。もう一度確かめてください';
  }

  @override
  String storePackageInvalid(String error) {
    return '配布物の中身を検証できませんでした: $error';
  }

  @override
  String storePackageMismatch(String actual, String expected) {
    return '配布物の中身($actual)がストアの掲載($expected)と違います';
  }

  @override
  String storePackageRequires(String plugins) {
    return 'このプラグインには $plugins が必要です(未対応のため入れられません)';
  }

  @override
  String storeThemeSaveFailed(String error) {
    return '着せ替えを保存できませんでした: $error';
  }

  @override
  String storeAssetsSaveFailed(String error) {
    return 'アセットパックを保存できませんでした: $error';
  }

  @override
  String get storeSlotRegisterFailed => 'スロットに登録できませんでした';

  @override
  String storeVersionBundleChanged(String version) {
    return 'Ver.$version の配布物がインストール時と違うため読み込みません(入れ直してください)';
  }

  @override
  String storeVersionLoadFailed(String version, String error) {
    return 'Ver.$version を読み込めませんでした: $error';
  }

  @override
  String get storeVersionNoScopeRecord => 'この版で許す内容の記録がありません(入れ直すと確かめられます)';

  @override
  String storeVersionNotInstalled(String version) {
    return 'Ver.$version は入っていません';
  }

  @override
  String get storeNotInstalled => 'インストールされていません';

  @override
  String storeVersionInUse(String version) {
    return 'Ver.$version は使われています(既定 / アカウントの指定を外してから)';
  }

  @override
  String get storeManageTitle => 'プラグインを管理';

  @override
  String get storeManageUpdatesHeader => 'アップデート';

  @override
  String get storeManageUpdateSettingsTitle => 'アップデートの設定';

  @override
  String get storeManageUpdateSettingsSubtitle => '自動で更新するかどうか ・ 更新ログ';

  @override
  String get storeManageUpdateSettingsDetail =>
      'SNS / アクション / ビューごとに、おまかせ・インストールだけ・手動 ・ 更新ログ';

  @override
  String get storeManagePointsTitle => 'ポイント';

  @override
  String get storeManagePointsDisabled => '公開テストでは使えません';

  @override
  String storeManagePointsBalance(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ポイント $count',
    );
    return '$_temp0';
  }

  @override
  String get storeManagePointsSignIn => 'RASQ アカウントにログインすると使えます';

  @override
  String get storeManagePointsBuyInConsole => 'Web コンソールで買えます(付与から 1 か月で失効)';

  @override
  String storeManagePointsExpiring(int month, int day, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$month/$day に $count ポイントが失効 ・ Web コンソールで買う',
    );
    return '$_temp0';
  }

  @override
  String get storeNoInstalledPlugins => 'インストール済みのプラグインはありません';

  @override
  String get storeManageImportTitle => 'プラグインのインポート';

  @override
  String get storeManageImportSubtitle => '開発中のプラグインを入れる(審査前)';

  @override
  String get storeManageImportDetail => '開発中の wasm / .rasqpkg を入れる(審査を通っていません)';

  @override
  String get storeManageHomeHeader => 'ホームの表示';

  @override
  String get storeManageShowInstalledTitle => 'インストール済みもホームに出す';

  @override
  String get storeManageShowInstalledSubtitle =>
      '今週のトレンド / 新着の列に、入れたプラグインも並べます';

  @override
  String get storeBookmarksTitle => 'ブックマーク';

  @override
  String storeManageSwitchTo(String version) {
    return '$version に切り替え';
  }

  @override
  String storeVersionMadeDefault(String version) {
    return '$version を既定の版にしました';
  }

  @override
  String storeManageUpdateTo(String version) {
    return '$version に更新';
  }

  @override
  String get storeManageOffline => 'ストアに接続できません';

  @override
  String get storeManageUpToDate => '最新です';

  @override
  String get storeManageDeployedVersion => 'デプロイしたバージョン';

  @override
  String get storeAccountVersionsTitle => 'アカウントごとにバージョンを設定';

  @override
  String storeManageAccountVersionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'アカウントごと($count 件指定)',
    );
    return '$_temp0';
  }

  @override
  String get storePluginNotFound => 'このプラグインは見つかりませんでした';

  @override
  String storeInstallFailed(String error) {
    return 'インストールできませんでした: $error';
  }

  @override
  String get storeHasAds => '広告あり';

  @override
  String get storeBuyDisabled => '公開テストでは購入できません';

  @override
  String get storeTileGet => '入手';

  @override
  String get storeTileUpdate => '更新';

  @override
  String get storeOpen => '開く';

  @override
  String get storeTileUnavailable => '停止中';

  @override
  String storeDownloadsTenThousands(String value) {
    return '$value万';
  }

  @override
  String storeNotAssetPack(String id) {
    return 'アセットパックではありません: $id';
  }

  @override
  String get storeUpdatesNoneApplied => '自動で入れる更新はありませんでした';

  @override
  String get storeUpdateSettingsTitle => 'アップデート/デプロイの設定';

  @override
  String get storeUpdateSettingsModeHeader => 'アップデート/デプロイ';

  @override
  String get storeUpdateSettingsPopup => 'アップデート後の起動時にポップアップを表示';

  @override
  String get storeUpdateLogTitle => '更新ログ';

  @override
  String get storeUpdateSettingsCheckNow => 'いま確かめる';

  @override
  String get storeUpdateSettingsCaption => '許可した内容が広がる版と有料の版は、自動では入りません';

  @override
  String get storeUpdateSettingsCaptionDetail =>
      '最後に許可した内容より権限・接続先・使う場所・用途が広がる版(確かめられない版も)と、買っていない有料の版は、どのモードでも自動では使い始めません(更新ログに理由が残ります)。起動するたびに 1 回確かめます。';

  @override
  String get storeUpdateLogEmpty => 'まだありません';

  @override
  String get storeUpdateLogEmptyHint => 'アップデートすると、ここに残ります';

  @override
  String get storeInstalledTitle => 'インストール済み';

  @override
  String get storeInstalledEmptyHint => 'ストアから追加できます';

  @override
  String storeInstalledItemSubtitle(String version, String id) {
    return 'v$version ・ $id';
  }

  @override
  String get storeUnknown => '不明';

  @override
  String get storeInstalledMissingHint => '削除済みか、別の端末で入れたものです';

  @override
  String get storeInstalledSourceSnapshot => 'インストールしたときの掲載の写しです。';

  @override
  String get storeInstalledSourceManifest => 'プラグイン自身の宣言(権限の id だけ)です。';

  @override
  String get storeInstalledRemoveTitle => '削除しますか？';

  @override
  String storeInstalledRemoveMessage(String name) {
    return '$name を端末から削除します。';
  }

  @override
  String get storeRemove => '削除';

  @override
  String get storeCancel => 'キャンセル';

  @override
  String get storeInstalledOffline => 'ストアに接続できないので、手元の情報を出しています。';

  @override
  String get storeInstalledUnlisted =>
      'ストアの掲載は見つかりません(取り下げられた可能性があります)。このまま使い続けることも、削除することもできます。';

  @override
  String get storeInstalledVersionHeader => 'インストール済みのバージョン';

  @override
  String storeInstalledAt(String date) {
    return 'インストール: $date';
  }

  @override
  String storeInstalledAtVerified(String date, String sha512) {
    return 'インストール: $date ・ 検証済み SHA-512 $sha512';
  }

  @override
  String storeInstalledNewerTitle(String version) {
    return 'ストアには v$version があります';
  }

  @override
  String get storeInstalledNewerSubtitle => 'ストアのページから入れ直せます';

  @override
  String storeInstalledSlots(String slots) {
    return '動いている場所: $slots';
  }

  @override
  String get storeInstalledOpenStore => 'ストアのページを開く';

  @override
  String get storePrivacyHeader => 'プライバシーと必要な権限';

  @override
  String get storeVersionsInstalledHeader => '入っている版';

  @override
  String get storeVersionsDefault => '既定の版';

  @override
  String storeVersionsUsers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count アカウントが使用中',
    );
    return '$_temp0';
  }

  @override
  String storeVersionsInstalledOn(int year, int month, int day) {
    return '入れた日 $year/$month/$day';
  }

  @override
  String get storeMenu => 'メニュー';

  @override
  String get storeVersionsMakeDefault => '既定の版にする';

  @override
  String get storeVersionsRemove => 'この版を消す';

  @override
  String storeVersionsRemoved(String version) {
    return '$version を消しました';
  }

  @override
  String get storeVersionsOthersHeader => 'ほかの版を入れる';

  @override
  String get storeVersionsMorePermissions => '権限が増えます';

  @override
  String get storeVersionsInstall => '入れる';

  @override
  String get storeVersionsPerAccountHeader => 'アカウントごと';

  @override
  String get storeVersionsPerAccountCaption => 'アカウントごとに、使う版を選べます';

  @override
  String get storeVersionsPerAccountDetail =>
      'そのアカウントを使っている間、スロットプラグインとノードの並べ替えは、ここで選んだ版で動きます。';

  @override
  String storeVersionsFollowDefault(String version) {
    return '既定に従う($version)';
  }

  @override
  String storeVersionsAccountFollows(String account) {
    return '$account は既定の版に従います';
  }

  @override
  String storeVersionsAccountUses(String account, String version) {
    return '$account は $version を使います';
  }

  @override
  String storeVersionsDefaultShort(String version) {
    return '既定($version)';
  }

  @override
  String get storeVersionsPackNote => '着せ替え / ステッカー・素材は端末全体で 1 つの版を使います(既定の版)。';

  @override
  String get storeUpdateModeAuto => 'おまかせ';

  @override
  String get storeUpdateModeAutoDescription =>
      '新しい版を入れて、既定の版にします(アカウントごとに指定した版はそのまま)';

  @override
  String get storeUpdateModeInstallOnly => 'インストールだけおまかせ';

  @override
  String get storeUpdateModeInstallOnlyDescription => '新しい版を入れておくだけで、使う版は変えません';

  @override
  String get storeUpdateModeManual => '全て手動で構成';

  @override
  String get storeUpdateModeManualDescription => '自動では何もしません(プラグインを管理から入れます)';

  @override
  String get storeUpdateGroupSns => 'SNSプラグイン';

  @override
  String get storeUpdateGroupAction => 'アクションプラグイン';

  @override
  String get storeUpdateGroupView => 'ビュープラグイン';

  @override
  String storeUpdateLogActivated(String from, String to) {
    return '$from → $to(既定の版にしました)';
  }

  @override
  String storeUpdateLogInstalled(String from, String to) {
    return '$to を入れました(使う版は $from のまま)';
  }

  @override
  String storeUpdateLogSwitched(String from, String to) {
    return '$from → $to(入っていた版を既定に)';
  }

  @override
  String storeUpdateLogSkipped(String to) {
    return '$to は自動では入れません';
  }

  @override
  String storeUpdateLogSkippedNote(String to, String note) {
    return '$to は自動では入れません($note)';
  }

  @override
  String storeUpdateLogFailed(String to) {
    return '$to を入れられませんでした';
  }

  @override
  String storeUpdateLogFailedNote(String to, String note) {
    return '$to を入れられませんでした($note)';
  }

  @override
  String get storeUpdatePopupTitle => 'プラグインをアップデートしました';

  @override
  String get storeClose => '閉じる';

  @override
  String get storeReviewsTitle => 'レビュー';

  @override
  String get storeReviewsLoadFailed => 'レビューを取得できませんでした';

  @override
  String get storeReviewWrite => 'レビューを書く';

  @override
  String get storeReviewsEmpty => 'まだレビューがありません';

  @override
  String get storeReviewsEmptyHint => '右下の + から最初のレビューを書けます';

  @override
  String get storeCopyLink => 'リンクをコピー';

  @override
  String get storeReviewReport => 'レビューを報告';

  @override
  String get storeReviewLinkCopied => 'レビューのリンクをコピーしました';

  @override
  String get storeReviewReportUnavailable => 'レビューの報告は準備中です';

  @override
  String storeReloadFailed(String error) {
    return '読み直せませんでした: $error';
  }

  @override
  String get storeNoNewPlugins => '新しく公開されたプラグインはありません';

  @override
  String storeNewPluginsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '新しく公開されたプラグインを $count 件追加しました',
    );
    return '$_temp0';
  }

  @override
  String get storeSearchTitle => 'プラグインを検索';

  @override
  String get storeSearchRecentPick => '最近の投稿内容から選出';

  @override
  String get storeSearchFailed => '検索できませんでした';

  @override
  String get storeSearchNoRecentPosts => '最近の投稿が見つかりませんでした';

  @override
  String get storeSearchNoRecentPostsHint =>
      'SNS アカウントで投稿すると、その内容に近いプラグインを選びます';

  @override
  String storeSearchRecentCaption(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '最近の投稿 $count 件の内容に近い順(端末の中で選んでいます)',
    );
    return '$_temp0';
  }

  @override
  String get storeSearchNoRecentMatches => '最近の投稿に近いプラグインは見つかりませんでした';

  @override
  String get storeSearchNoResults => '見つかりませんでした';

  @override
  String get storeSearchNoResultsHint => 'ワードや絞り込みを変えてみてください';

  @override
  String get storeHomeTitle => 'プラグインストア';

  @override
  String get storeConnectFailed => 'ストアに接続できませんでした';

  @override
  String get storeHomeOffline => 'RASQ サーバーにつながっていません。アプリに入っているプラグインだけを表示しています';

  @override
  String get storeHomeOfflineDetail =>
      'Central 未接続: 同梱の実物(Misskey コネクタとスロットのサンプル)だけ。評価 / ダウンロード数 / レビュー / 購入はサーバーにつなぐと出ます。';

  @override
  String get storeHomeTrending => '今週のトレンド';

  @override
  String get storeHomeRecent => '新着';

  @override
  String get storeHomeReviewedOnly => '掲載されるのは審査済みのプラグインだけです';

  @override
  String get storeHomeReviewedOnlyDetail =>
      '開発中のプラグインは、開発者モードで右上の歯車 → プラグインを管理 →「プラグインのインポート」から入れられます。';

  @override
  String get storeRowEmpty => 'いまは表示できるプラグインがありません';

  @override
  String get storeInstallManifestUnavailable => '構成を取得できませんでした';

  @override
  String storeInstallSheetTitle(String name, String version) {
    return '$name $version をインストール';
  }

  @override
  String get storeInstallPermissionsHeader => 'このプラグインが使う権限';

  @override
  String get storeInstallHostsHeader => '接続先';

  @override
  String get storeInstallSlotsHeader => '使う場所';

  @override
  String get storeInstallLoginInstance => 'ログイン先のインスタンス';

  @override
  String get storeInstallScopeNoRecord => '許可する内容(前に入れたときの記録がありません)';

  @override
  String get storeInstallScopeWidened => '最後に許可した内容から広がるもの';

  @override
  String get storeInstallPermissionsAdded => '前のバージョンから増えた権限';

  @override
  String storeInstallBundleSummary(String size, String signature) {
    return '${size}MB ・ $signature';
  }

  @override
  String get storeInstallSignedShort => 'ストアの署名あり';

  @override
  String get storeInstallUnsignedShort => 'ストアの署名なし';

  @override
  String storeInstallBundleDetail(
    String size,
    String sha512,
    String signature,
  ) {
    return '配布物: ${size}MB ・ SHA-512 $sha512… ・ $signature';
  }

  @override
  String get storeInstallSignedDetail => 'ストア署名つき (ed25519)';

  @override
  String get storeInstallUnsignedDetail => 'ストア署名なし(ハッシュ照合のみ)';

  @override
  String get storeInstallConfirm => 'インストールする';

  @override
  String storeInstallThemeDarkOnly(String name) {
    return '$name を使います。暗いモードのときに効きます';
  }

  @override
  String storeInstallThemeLightOnly(String name) {
    return '$name を使います。明るいモードのときに効きます';
  }

  @override
  String storeInstallThemeApplied(String name) {
    return '$name を使います';
  }

  @override
  String storeInstallDone(String name, String version) {
    return '$name $version をインストールしました';
  }

  @override
  String storeVersionScopeTitle(String version) {
    return 'Ver.$version は許可する内容が広がります';
  }

  @override
  String get storeVersionScopeConfirm => '許可して使う';

  @override
  String get storeVersionScopeCancel => 'やめる';

  @override
  String storePurchasePointsFailed(String error) {
    return 'ポイントを確かめられませんでした(RASQ アカウントにログインしていますか?): $error';
  }

  @override
  String storePurchaseTitle(String name) {
    return '$name を購入';
  }

  @override
  String storePurchasePrice(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ポイント',
    );
    return '$_temp0';
  }

  @override
  String storePurchaseBalance(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '残り $count ポイント',
    );
    return '$_temp0';
  }

  @override
  String storePurchaseBalanceExpiring(int count, String date, int expiring) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '残り $count ポイント ・ $date に $expiring ポイントが失効',
    );
    return '$_temp0';
  }

  @override
  String get storePurchaseCaption => '買ったプラグインは、同じアカウントならどの端末でも使えます';

  @override
  String get storePurchaseCaptionDetail =>
      '買ったプラグインは、同じ RASQ アカウントならどの端末でも入れられます。ポイントは有効期限の近いものから使います。';

  @override
  String storePurchaseBuy(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ポイントで購入する',
    );
    return '$_temp0';
  }

  @override
  String storePurchaseShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ポイントが足りません(あと $count ポイント)',
    );
    return '$_temp0';
  }

  @override
  String get storePurchaseConsole => 'Web コンソールでポイントを買う';

  @override
  String get storePurchaseFailed => '購入できませんでした';

  @override
  String storeReleaseNotesSemantics(String version) {
    return 'リリースノート $version';
  }

  @override
  String get storeReleaseBeta => 'プレビュー版 (β)';

  @override
  String get storeReleaseStable => '安定版';

  @override
  String storeReleasePublishedOn(int year, int month, int day) {
    return '$year/$month/$day 公開';
  }

  @override
  String get storeReleaseCurrentListing => '現在の掲載版';

  @override
  String get storeReleaseInstalled => 'インストール中';

  @override
  String get storeReleaseNoNotes => 'この版のリリースノートはありません。';

  @override
  String get storeReleasePermissionsAdded => 'この版で増えた権限';

  @override
  String get storeReleasePermissionsNote =>
      '権限が増える更新は自動アップデートの対象外です。内容を確認してから入れてください。';

  @override
  String storeReleaseAlreadyInstalled(String version) {
    return 'Ver.$version はインストール済み';
  }

  @override
  String storeReleaseBlocked(String status) {
    return '$statusのためインストールできません';
  }

  @override
  String storeReleaseInstall(String version) {
    return 'Ver.$version をインストール';
  }

  @override
  String storeReleaseReplaces(String version) {
    return '現在 v$version が入っています。この版に置き換わります。';
  }

  @override
  String get storeReviewNoVotes => 'まだ評価がありません';

  @override
  String storeReviewHelpfulCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count人が参考になったと評価しました',
    );
    return '$_temp0';
  }

  @override
  String get storeShare => '共有';

  @override
  String get storeReviewHelpful => '参考になった';

  @override
  String get storeReviewNotHelpful => '参考にならなかった';

  @override
  String get storeReviewAnonymous => '匿名';

  @override
  String get storeReviewVerifiedUse => '実利用済み';

  @override
  String storeReviewDeveloperReply(String reply) {
    return '開発者の返信: $reply';
  }

  @override
  String get storeReviewNoBody => '(本文なし)';

  @override
  String get storeReviewComposeTitle => 'レビューの作成';

  @override
  String get storeReviewSend => '送信';

  @override
  String get storeRatingLabel => '評価';

  @override
  String get storeReviewTitleHint => '見出し(任意)';

  @override
  String get storeReviewBodyHint => '使用感や気になった点を入力してください';

  @override
  String storeReviewUsedVersion(String version) {
    return '利用バージョン: v$version';
  }

  @override
  String get storeReviewPickRating => '★ を選んでください';

  @override
  String get storeReviewSent => 'レビューを送信しました';

  @override
  String storeReviewSendFailed(String error) {
    return 'レビューを送信できませんでした: $error';
  }

  @override
  String get storeReviewNeedsInstall => 'インストールしたプラグインにだけレビューを書けます';

  @override
  String get storeReviewNeedsInstallServer =>
      '導入済みのプラグインにのみレビューを書けます。ログイン状態で再インストール(または更新)してください';

  @override
  String get storeSafetyNoPermissions => '必要な権限: なし';

  @override
  String get storeSafetyExternalHeader => '外部通信とデータ';

  @override
  String get storeSafetyNoHosts => '外部通信先: なし';

  @override
  String storeSafetyHosts(String hosts) {
    return '外部通信先: $hosts';
  }

  @override
  String storeSafetyDataHandling(String text) {
    return 'データの扱い: $text';
  }

  @override
  String storeSafetySdks(String sdks) {
    return '外部 SDK: $sdks';
  }

  @override
  String get storeSafetyRuntimeHeader => '実行環境';

  @override
  String storeSafetyCrashFree(String rate) {
    return '正常起動率 $rate%';
  }

  @override
  String get storeSafetyBackground => 'バックグラウンド実行あり';

  @override
  String get storeSafetyNoBackground => 'バックグラウンド実行なし';

  @override
  String get storeSafetyGpu => 'GPU 使用';

  @override
  String get storeSafetyNoGpu => 'GPU 不使用';

  @override
  String get storeSafetyNoAds => '広告なし';

  @override
  String storeSafetyAds(String placements) {
    return '広告あり($placements)';
  }

  @override
  String get storePageMenuPostReview => 'レビューを投稿';

  @override
  String get storePageMenuReport => 'プラグインを報告';

  @override
  String get storePageLinkCopied => 'ストアページのリンクをコピーしました';

  @override
  String get storePageTitle => 'プラグイン';

  @override
  String get storePageMaybeWithdrawn => '取り下げられた可能性があります';

  @override
  String get storePageOpenInstalled => 'インストール済みの情報を見る';

  @override
  String get storePageRequiresPrefix => 'このプラグインを利用するには ';

  @override
  String get storePageRequiresSuffix => ' のインストールが必要です。';

  @override
  String storePageInstalledVersion(String version) {
    return 'インストール済み v$version';
  }

  @override
  String storePageInstalledVersionVerified(String version) {
    return 'インストール済み v$version(SHA-512 検証済み)';
  }

  @override
  String get storeFree => '無料';

  @override
  String storePriceYen(String amount) {
    return '¥$amount';
  }

  @override
  String get storePageInstall => 'インストール';

  @override
  String storePageBuy(String amount) {
    return '¥$amount で購入';
  }

  @override
  String get storePageThemeInUse => '使用中';

  @override
  String get storePageThemeUse => '使う';

  @override
  String get storePageUnknownDeveloper => '提供元不明';

  @override
  String storePageRatingDownloads(String rating, String downloads) {
    return '★$rating ・ $downloads DL';
  }

  @override
  String storePageStatus(String status) {
    return '状態: $status';
  }

  @override
  String get storePagePreview => 'プレビュー';

  @override
  String get storePageDownloadsLastMonth => '先月のダウンロード数';

  @override
  String storePageReviewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
    );
    return '$_temp0';
  }

  @override
  String get storePageReviewsEmptyBody => '最初のレビューを書いてみませんか。';

  @override
  String get storePageUpdatesHeader => 'アップデートとバージョン';

  @override
  String get storePageNoReleaseNotes => 'リリースノートはまだありません。';

  @override
  String get storeInUse => '利用中';

  @override
  String storePermissionsAddedList(String permissions) {
    return '権限の追加: $permissions';
  }

  @override
  String get storePagePermissionsHeader => '権限';

  @override
  String get storePageNoPermissions => 'このプラグインは追加の権限を要求しません。';

  @override
  String get storePageCompatibilityHeader => '互換性';

  @override
  String storePageRuntimes(String runtimes) {
    return 'ランタイム: $runtimes';
  }

  @override
  String storePageRequiredPlugins(String plugins) {
    return '必要プラグイン: $plugins';
  }

  @override
  String storePageConflicts(String plugins) {
    return '競合: $plugins';
  }

  @override
  String storePageRasqFeatures(String features) {
    return '利用する RASQ 機能: $features';
  }

  @override
  String get storePageVersionsTitle => 'バージョン';

  @override
  String storePageNoPreview(String name) {
    return '$name のプレビュー画像はまだありません';
  }

  @override
  String get storePageBookmarkRemove => 'ブックマークを外す';

  @override
  String get storePageBookmarkAdd => 'ブックマークする';

  @override
  String storePageBookmarkFailed(String error) {
    return 'ブックマークを更新できませんでした: $error';
  }

  @override
  String storeNeedsServer(String feature) {
    return '$featureは RASQ サーバーにつなぐと使えます';
  }

  @override
  String get storeNoListing => '掲載がありません';

  @override
  String get storePermWeb => 'Web ページ';

  @override
  String get storePermWebDescription =>
      'プラグインが RASQ の中で Web ページを開いたり、埋め込みを出したりします。ページはあなたのログインのまま開きますが、「開く」「埋め込む」だけのプラグインはページの中身を読めません';

  @override
  String get storeWebOpenOnly => '開くだけ・中身は読めません';

  @override
  String get storeWebEmbed => '埋め込みを出すだけ・ログインは使いません';

  @override
  String get storeWebRead => '画面の文字を読む・毎回あなたが許したときだけ';

  @override
  String get storeWebFill => '入力欄に書き込む・送信はあなたが押します';

  @override
  String storeSafetyWebHosts(String hosts) {
    return 'Web カラムで開くドメイン: $hosts';
  }

  @override
  String storeScopeWebHost(String host) {
    return 'Web カラムで開くドメイン $host';
  }

  @override
  String storeScopeWebFillHost(String host) {
    return '書き込む入力欄のドメイン $host';
  }

  @override
  String get storeHomeCustomPlugins => 'カスタムプラグイン';

  @override
  String get storeHomeRecommended => 'おすすめ';

  @override
  String get storeSourceTitle => 'インストール元';

  @override
  String get storeSourceOfficial => '公式ストア(RASQ)';

  @override
  String get storeSourceUnreviewed =>
      '公式でないストアです。ここから入れたプラグインは審査を通っていないので、サイドロードと同じく制限モードで動きます(自分の開発者鍵の署名があればフル機能)。';

  @override
  String get storeSourceHint =>
      'RASQ のストアと同じ口(/api/v1/store/…)を持つサーバーの URL。空にすると公式ストアに戻ります。';

  @override
  String get storeSourceUseOfficial => '公式ストアに戻す';

  @override
  String get storeSourceCancel => 'キャンセル';

  @override
  String get storeSourceSave => '決定';

  @override
  String get storeSourceInvalid => 'http:// か https:// で始まる URL を入れてください';

  @override
  String get storeHomeStories => 'ストーリー';

  @override
  String get storeStoryKindInterview => '開発者インタビュー';

  @override
  String get storeStoryKindArticle => '記事';

  @override
  String get storeStoryKindReward => 'ポイントリワード';

  @override
  String get storeStoryPlugins => 'この記事のプラグイン';

  @override
  String storeStoryRewardSoon(int points) {
    return '$points ポイントを受け取る(準備中)';
  }

  @override
  String get storeStorySample => '見本(開発者モード)';

  @override
  String get storeStorySampleTitle => '開発者に聞く: プラグインができるまで';

  @override
  String get storeStorySampleSummary => '作ったきっかけと、これからのこと';

  @override
  String get storeStorySampleBody =>
      'ここに取材の記事が入ります。運営が置いたストーリーは、サーバーにつなぐとここに並びます。';

  @override
  String get storeManageTileStyleTitle => 'プラグインタイルの表示';

  @override
  String get storeTileStyleOutline => '外枠のみ';

  @override
  String get storeTileStyleMono => 'モノクロ';

  @override
  String get storeTileStyleColor => 'カラー';

  @override
  String storeSourcesSummary(Object count, Object hosts) {
    return '公式ストア + $count 件($hosts)';
  }

  @override
  String storeSourcesHint(Object max) {
    return '公式ストアに足すストアの URL を 1 行に 1 つ($max 件まで)。RASQ のストアと同じ口(/api/v1/…)を持つサーバー(pluginstore-osp など)。同じ ID のプラグインは公式が先です。空にすると公式ストアだけに戻ります。';
  }

  @override
  String get storeCatalogMisskeyName => 'Misskey コネクタ';

  @override
  String get storeCatalogMisskeySummary =>
      'Misskey を RASQ に繋ぐ SNS プラグイン(wasm サンプル)。TL 取得/投稿/リアクション/絵文字/投稿加工まで一式。';

  @override
  String get storeCatalogMisskeyDescription =>
      'rasq-sdk-sample の Rust 製 wasm プラグインです。sns.login / sns.timeline / post.transform / tl.sort などの契約(PROTOCOL.md)を実装し、RRL タイルで TL を描画します。ノード定義を持たない投稿加工は、取得ノードに渡す直前に適用されます。';

  @override
  String get storeCatalogFeatureTimelineRrl => 'タイムライン描画 (RRL)';

  @override
  String get storeCatalogFeatureNodeGraph => 'ノードグラフ (tl.sort)';

  @override
  String get storeCatalogMisskeyPerm1 =>
      'Misskey インスタンスの API を呼ぶため(接続先はログイン時に指定したホストのみ)';

  @override
  String get storeCatalogMisskeyPerm2 => 'セッショントークンと TL 設定の保存';

  @override
  String get storeCatalogMisskeyHost => '<ログインした Misskey インスタンス>';

  @override
  String get storeCatalogMisskeyDataHandling =>
      '投稿・トークンは端末内(storage.safe)にのみ保存。開発元への送信はありません。';

  @override
  String get storeCatalogSampleDataHandling => '処理は端末内の wasm で完結し、外部送信はありません。';

  @override
  String get storeCatalogAstellName => 'ASTell 効果音・効果映像';

  @override
  String get storeCatalogAstellSummary =>
      'ASTell のプラグインアクションから効果音 / 生成した効果映像 / 定型テキストを流します。';

  @override
  String get storeCatalogAstellDescription =>
      'スロット `astell.action`。ルーム下段の、このプラグインが宣言したボタンで FOW を開き、システム音(ピンポン / クリック)、紙吹雪・花火・拍手の生成 PNG、定型テキストを共有します。「ASTell で共有」した投稿の受け取りも表示します。';

  @override
  String get storeCatalogFeatureAstellAction => 'ASTell プラグインアクション';

  @override
  String get storeCatalogAstellPerm1 => '操作パネル(FOW)を出すため';

  @override
  String get storeCatalogAstellPerm2 => '効果の使用回数の保存';

  @override
  String get storeCatalogComposerMediaName => 'メディア加工';

  @override
  String get storeCatalogComposerMediaSummary => '添付画像のガンマ補正 / 回転 / 色相 / クロップ。';

  @override
  String get storeCatalogComposerMediaDescription =>
      'スロット `composer.media`。コンポーザーの添付タイルの「プラグインで加工」で FOW を開き、プレビューを見ながら適用します。処理は端末内の wasm だけで完結します。';

  @override
  String get storeCatalogFeatureMediaComposer => 'メディアコンポーザー';

  @override
  String get storeCatalogComposerMediaPerm1 => '加工パネル(FOW)を出すため';

  @override
  String get storeCatalogComposerMediaPerm2 => '前回の設定の保存';

  @override
  String get storeCatalogComposerTextName => 'ハッシュタグ候補';

  @override
  String get storeCatalogComposerTextSummary => '本文で # を打つと候補が出て、タップで挿入します。';

  @override
  String get storeCatalogComposerTextDescription =>
      'スロット `composer.text`。本文の変化を受け取り、カーソル直前が #〜 のときに候補 FOW(最近使ったタグ + 辞書)を出します。';

  @override
  String get storeCatalogFeatureTextComposer => 'テキストコンポーザー';

  @override
  String get storeCatalogComposerTextPerm1 => '候補パネル(FOW)を出すため';

  @override
  String get storeCatalogComposerTextPerm2 => '最近使ったタグの保存';

  @override
  String get storeCatalogMediaFullscreenName => 'QR コード検出';

  @override
  String get storeCatalogMediaFullscreenSummary =>
      '全画面表示の画像から QR コードを見つけて枠を出し、タップでリンクを開けます。';

  @override
  String get storeCatalogMediaFullscreenDescription =>
      'スロット `viewer.overlay`。全画面ビューワーの画像を受け取って QR を検出し、バウンディングボックスを重ねます。タップでリンク FOW(コピー / ブラウザで開く / ミュート語に追加)。';

  @override
  String get storeCatalogFeatureViewerPlugin => '全画面表示プラグイン';

  @override
  String get storeCatalogMediaFullscreenPerm1 => 'リンクパネル(FOW)を出すため';

  @override
  String get storeCatalogMediaFullscreenPerm2 =>
      '「このリンクをミュート」でミュート語に追加するため(毎回確認)';

  @override
  String get storeCatalogPostProcessName => '相対日付を日付に';

  @override
  String get storeCatalogPostProcessSummary => '「今日」「昨日」「明日」を投稿日基準の日付に置き換えます。';

  @override
  String get storeCatalogPostProcessDescription =>
      'スロット `post.transform`。全 TL の表示直前に本文の相対日付を「9/10(今日)」のように書き換えます(JST)。URL の中は触りません。';

  @override
  String get storeCatalogFeaturePostTransform => '投稿加工 (post.transform)';

  @override
  String get storeCatalogTimelineName => 'Unicode 昇順 TL';

  @override
  String get storeCatalogTimelineSummary => 'ホームに本文の Unicode 順で並ぶタブを足します。';

  @override
  String get storeCatalogTimelineDescription =>
      'スロット `tl`。基礎 TL(ホーム)を受け取り、本文の Unicode コードポイント昇順で並べ替えたカスタムタブを出します。';

  @override
  String get storeCatalogFeatureTimelineSort => 'タイムライン (tl.sort)';

  @override
  String get storeCatalogPostShareName => '共有テンプレート';

  @override
  String get storeCatalogPlusEditName => 'ExE サンプル';

  @override
  String get storeCatalogPlusEditSummary =>
      'PlusEdit の効果の見本: トランジション・3D 回転・エッジ抽出・ノイズ・扇形';

  @override
  String get storeCatalogPlusEditDescription =>
      '動画編集の PlusEdit モードで、オブジェクトやグループの配下に置く効果の見本です。トランジション(直線移動・加速度移動・イージング・はずむ・ばね)はパラメーターの変化に、3D 回転は変形に、エッジ抽出とノイズは画面効果(組み込みのシェーダー)に、扇形は図形のオブジェクトに使えます。wasm でフレームを加工するノイズ(B の口)も入っています。';

  @override
  String get storeCatalogFeaturePlusEdit => 'PlusEdit の効果';

  @override
  String get storeCatalogPostShareSummary =>
      '共有 FOW から投稿をテンプレート(リンク / 引用 / 作者に言及)で整えてコンポーザーへ。';

  @override
  String get storeCatalogPostShareDescription =>
      'スロット `post.share`。投稿の共有 FOW の「プラグイン」節に自動で並び、タップするとインライン FOW で文面を選んでコンポーザー / コピー / ブラウザ / ASTell へ渡します。';

  @override
  String get storeCatalogFeaturePostShare => '投稿共有 (post.share)';

  @override
  String get storeCatalogPostSharePerm1 => 'テンプレート選択パネル(FOW)を出すため';

  @override
  String get storeCatalogPostSharePerm2 => '前回のテンプレートの保存';

  @override
  String get storeCatalogMediaTransformName => '変形ハンドル';

  @override
  String get storeCatalogMediaTransformSummary =>
      '画像の上に回転 / クロップのハンドルを重ねて編集します。';

  @override
  String get storeCatalogMediaTransformDescription =>
      'スロット `composer.media`(変形)。メディアエディターのプレビューに RRL の重ね(契約 v0.5 `composer.media.overlay`)でハンドルを描き、指でなぞって回転角やクロップ範囲を決めます。';

  @override
  String get storeCatalogFeatureOverlay => '重ね (overlay)';

  @override
  String get storeCatalogMediaTransformPerm1 => 'パネル(FOW)を出すため';

  @override
  String get storeCatalogMediaProcessName => '加工(顔ぼかし / スタンプ)';

  @override
  String get storeCatalogMediaProcessSummary =>
      '顔を検知してぼかす、スタンプをオブジェクトとして貼る(移動 / 拡縮 / 回転 / 削除 / 複製)。';

  @override
  String get storeCatalogMediaProcessDescription =>
      'スロット `composer.media`(加工)。顔検知は端末内の wasm(rustface)で行い、外部送信はありません。スタンプは重ねの枠とハンドルで動かせます。';

  @override
  String get storeCatalogMediaProcessPerm1 => 'スタンプ選択パネル(FOW)を出すため';

  @override
  String get storeCatalogMediaDrawName => '描画(ペン / 図形)';

  @override
  String get storeCatalogMediaDrawSummary =>
      'ペンの軌跡をスプライン曲線で描く、四角 / 丸を追加して編集します。';

  @override
  String get storeCatalogMediaDrawDescription =>
      'スロット `composer.media`(描画)。ペンは指の軌跡を Catmull-Rom スプラインで滑らかにして描きます。図形はオブジェクトとして移動 / 拡縮 / 削除 / 複製できます。';

  @override
  String get storeCatalogMediaDrawPerm1 => 'ペンの太さ / 色のパネル(FOW)を出すため';

  @override
  String get storeCatalogMediaDrawPerm2 => 'ペンの設定の保存';

  @override
  String get storeCatalogPostActionName => '投稿ボタン';

  @override
  String get storeCatalogPostActionSummary =>
      '後で読む / 本文をコピー / 引用の下書き — タグで既存ボタンのバンドルに入ります。';

  @override
  String get storeCatalogPostActionDescription =>
      'スロット `post.action`。マニフェストのタグ(希望スロット)が既存のアクションボタンに近ければ、そのバンドルの最下層に自動で入ります。「アクションリストの編集」でアカウントごとに有効 / 無効と閾値を変えられます。';

  @override
  String get storeCatalogFeaturePostAction => '投稿のアクションボタン (post.action)';

  @override
  String get storeCatalogPostActionPerm1 => '後で読む一覧(FOW)を出すため';

  @override
  String get storeCatalogPostActionPerm2 => '後で読むの保存';

  @override
  String get storeCatalogThemeStarryName => '着せ替え「星空」';

  @override
  String get storeCatalogThemeStarrySummary => '夜空の背景、星の粒を重ねた投稿タイル、星のいいね。';

  @override
  String get storeCatalogThemeStarryDescription =>
      '着せ替え(`kind: \"theme\"`、契約 v0.16)。コードを持たない配布物で、色 / アイコンの差し替え / 画面・投稿タイル・FOW・ボタンの背景の画像のレイヤーを宣言します。インストール後に 設定 → アプリの外観 → フォントやカラースキーム で選びます(暗いモードのときに効きます)。';

  @override
  String get storeCatalogFeatureTheme => '着せ替え';

  @override
  String get storeCatalogThemeRasqName => '着せ替え「RASQ」';

  @override
  String get storeCatalogThemeRasqSummary =>
      '投稿の上に紺のグラデーションの帯と薄い RASQ のマーク、FOW は緑のグラデーション。';

  @override
  String get storeCatalogThemeRasqDescription =>
      '着せ替え(`kind: \"theme\"`、契約 v0.17)。投稿タイルの上辺に #1F1E33 から投稿の背景色へ溶けるグラデーションの帯、背景に薄い RASQ のマーク、FOW の背景は上から下へ #02775C → #178178 のグラデーション(文字は白)。明るい / 暗いモードのどちらでも効きます。';

  @override
  String get storeCatalogPaintName => 'みんなで落書き';

  @override
  String get storeCatalogPaintSummary =>
      '1 人 1 マスの落書きを、期限つきでみんなに見せ合います。ASTell のルームやプロフィールで。';

  @override
  String get storeCatalogPaintDescription =>
      'カスタムプラグイン(スロット `page`、契約 v0.23)。3:4 のマスを 2 列に並べ(並びは人ごとにシャッフル)、自分のマスを押すとメディア編集画面の SVG モードで落書きします(保存は zstd で縮めて送ります)。表示期間は各自が選び、管理者(セッションの持ち主)が既定と上限を決めます。期限が来ると Central が消します。管理者は他人の落書きを削除できます。';

  @override
  String get storeCatalogFeatureCustomPage => 'カスタムプラグイン (page)';

  @override
  String get storeCatalogFeatureSvgPaint => 'SVG の落書き';

  @override
  String get storeCatalogFeatureDisplayPeriod => '表示期間';

  @override
  String get storeCatalogFeatureProfile => 'プロフィール';

  @override
  String get storeCatalogPaintPerm1 => '落書きのマスを表示し、編集画面を開くため';

  @override
  String get storeCatalogPaintPerm2 => 'みんなの落書きと管理者の設定を、期限つきで共有するため';

  @override
  String get storeCatalogBoardName => 'みんなのボード';

  @override
  String get storeCatalogBoardSummary =>
      'カウンター・投票・寄せ書き・🎉。ASTell のルームやプロフィールで、みんなで同じボードを使えます。';

  @override
  String get storeCatalogBoardDescription =>
      'カスタムプラグイン(スロット `page`、契約 v0.18)。ページを 1 枚足し、共有セッションではサーバー変数(カウンター / 投票 / 寄せ書き)とサーバー関数(🎉 を全員に)で同じ画面を共有します。セッションが無いときは端末の中だけで動きます。';

  @override
  String get storeCatalogBoardPerm1 => 'ページを描くため';

  @override
  String get storeCatalogBoardPerm2 => 'みんなの値(カウンター / 投票 / 寄せ書き)を共有するため';

  @override
  String get storeCatalogBoardPerm3 => '1 人で使うときのボードの保存';

  @override
  String get storeCatalogTrendName => 'トレンドサジェスト';

  @override
  String get storeCatalogTrendSummary => '今のトレンド語から関連タグをローカル規則で提案します。';

  @override
  String get storeCatalogTrendDescription =>
      'スロット `trend.suggest`。TL のノード(トレンドを取得 / Today / 候補のチップ)と、検索ホームの「検索の候補」で出します。サーバー無しの共起辞書 + 前方一致です。';

  @override
  String get storeCatalogFeatureTrendSuggest => 'トレンド (trend.suggest)';

  @override
  String storePkgMissingPlugin(String id) {
    return '配布物に $id がありません';
  }

  @override
  String get storePkgNotPackage => '配布物が .rasqpkg(zstd)ではありません';

  @override
  String storePkgUnpack(String error) {
    return '配布物を展開できません(壊れているか、大きすぎます): $error';
  }

  @override
  String storePkgTar(String error) {
    return '配布物の tar を読めません: $error';
  }

  @override
  String get storePkgTooManyFiles => '配布物のファイル数が多すぎます';

  @override
  String storePkgNotRegularFile(String path) {
    return '配布物に通常ファイルでないものがあります: $path';
  }

  @override
  String storePkgDuplicatePath(String path) {
    return '配布物内のパスが重複しています: $path';
  }

  @override
  String get storePkgBundleFirst => '配布物の先頭が bundle.json ではありません';

  @override
  String storePkgBundleRead(String error) {
    return 'bundle.json を読めません: $error';
  }

  @override
  String storePkgBundleSchema(String schema) {
    return 'bundle.json の schema が rasq.bundle/1 ではありません: $schema';
  }

  @override
  String storePkgFileShape(String what) {
    return 'bundle.json: $what の wasm / file の形が違います';
  }

  @override
  String storePkgNoPath(String what) {
    return 'bundle.json: $what に path がありません';
  }

  @override
  String storePkgSizeMismatch(String path) {
    return '$path: 大きさが目次と違います';
  }

  @override
  String storePkgHashMismatch(String path) {
    return '$path: SHA-512 が目次と違います';
  }

  @override
  String storePkgNoSha512(String what) {
    return 'bundle.json: $what に sha512 がありません';
  }

  @override
  String storePkgNotWasm(String path) {
    return '$path: wasm ではありません';
  }

  @override
  String storePkgPluginShape(String what) {
    return 'bundle.json: $what の形が違います';
  }

  @override
  String storePkgBadId(String what, String id) {
    return 'bundle.json: $what の id が不正です: $id';
  }

  @override
  String storePkgBadVersion(String id, String version) {
    return 'bundle.json: $id の version が不正です: $version';
  }

  @override
  String storePkgBadKind(String id, String kind) {
    return 'bundle.json: $id の kind が不正です: $kind';
  }

  @override
  String storePkgNoManifest(String id) {
    return 'bundle.json: $id に manifest がありません';
  }

  @override
  String storePkgManifestRead(String path, String error) {
    return '$path を読めません: $error';
  }

  @override
  String storePkgManifestMismatch(
    String path,
    String id,
    String version,
    String kind,
  ) {
    return '$path: id / version / kind が目次($id $version $kind)と違います';
  }

  @override
  String storePkgChildPackKind(String id, String kind) {
    return 'bundle.json: 子 $id は kind = $kind にできません';
  }

  @override
  String storePkgPackHasWasm(String kind, String id) {
    return 'bundle.json: $kind $id が wasm を持っています';
  }

  @override
  String storePkgMissingKey(String key) {
    return 'bundle.json: $key がありません';
  }

  @override
  String get storePkgChildrenNotSns =>
      'bundle.json: sns 以外の root は children を持てません';

  @override
  String storePkgChildPrefix(String id, String root) {
    return 'bundle.json: 子 $id の id が $root. で始まっていません';
  }

  @override
  String storePkgChildSns(String id) {
    return 'bundle.json: 子 $id は kind = sns にできません';
  }

  @override
  String get storePkgDuplicateId => 'bundle.json: プラグインの id が重複しています';

  @override
  String get storePkgLibsShape => 'bundle.json: libs の形が違います';

  @override
  String get storePkgAssetsShape => 'bundle.json: assets の形が違います';

  @override
  String get storePkgPackExtras =>
      'bundle.json: アセットパック / 着せ替えは children / libs / models を持てません';

  @override
  String get storePkgPackWasm => 'アセットパック / 着せ替えに wasm が入っています';

  @override
  String storePkgPackImageCount(int max, int count) {
    return 'アセットパックの画像は 1〜$max 枚です: $count';
  }

  @override
  String storePkgNotImage(String path) {
    return '$path: 画像(PNG / JPEG / WebP / GIF)ではありません';
  }

  @override
  String storePkgImageTooLarge(String path, int mib) {
    return '$path: 大きすぎます(1 枚 $mib MiB まで)';
  }

  @override
  String storePkgAssetNotListed(String path) {
    return 'manifest.assets の $path が配布物の目次にありません';
  }

  @override
  String get storePkgModelsShape => 'bundle.json: models の形が違います';

  @override
  String get storePkgRequiresShape => 'bundle.json: requires の形が違います';

  @override
  String get storePkgNoSums => 'SHA512SUMS がありません';

  @override
  String storePkgSumsMissingFile(String path) {
    return '$path: SHA512SUMS にあるのに中にありません';
  }

  @override
  String storePkgSumsMismatch(String path) {
    return '$path: SHA512SUMS と違います';
  }

  @override
  String storePkgUnlisted(String path) {
    return '$path: 目次に載っていないファイルがあります';
  }

  @override
  String get storePkgThemeMissing => '着せ替えのマニフェストに theme がありません';

  @override
  String storePkgThemeAsset(String where, String id) {
    return 'theme.$where の画像 $id が assets(use: theme)にありません';
  }

  @override
  String storePkgThemeSurface(String surface) {
    return 'theme.surfaces の $surface は使えません(app / postTile / fow / actionButton)';
  }

  @override
  String storePkgThemeLayer(String surface) {
    return 'theme.surfaces.$surface.layers: asset か gradient のどちらか 1 つを書いてください';
  }

  @override
  String storePkgThemeColors(String surface) {
    return 'theme.surfaces.$surface.layers: gradient.colors は 2〜8 色です';
  }

  @override
  String storePkgThemeStops(String surface) {
    return 'theme.surfaces.$surface.layers: gradient.stops は colors と同じ数です';
  }

  @override
  String storePkgBadPath(String path) {
    return '配布物内のパスとして使えません: $path';
  }

  @override
  String storePkgSigAlg(String alg) {
    return '署名の alg が ed25519 ではありません: $alg';
  }

  @override
  String get storePkgSigDigest => 'sig.json の digest が配布物と違います(配布物が差し替わっています)';

  @override
  String get storePkgSigRead => 'sig.json の publicKey / signature を読めません';

  @override
  String get storePkgSigLength => 'sig.json の鍵 / 署名の長さが違います';

  @override
  String get storePkgSigInvalid => '開発者鍵の署名が合いません';

  @override
  String storePkgFileMissing(String path) {
    return '$path: 目次にあるのに中にありません';
  }

  @override
  String storePkgTwice(String path) {
    return 'bundle.json: $path が 2 回出てきます';
  }

  @override
  String get storePkgKindTheme => '着せ替え';

  @override
  String get storePkgKindAssets => 'アセットパック';

  @override
  String swingActionFailed(String error) {
    return 'できませんでした: $error';
  }

  @override
  String get swingReplyHint => '返信を送る…';

  @override
  String swingReplyToHint(String handle) {
    return '@$handle に返信…';
  }

  @override
  String swingReplyCount(int count) {
    return '返信 $count';
  }

  @override
  String get swingQueueTooltip => 'キュー(長押しで絵を選ぶ)';

  @override
  String get swingThreadBackReply => '前の返信へ戻る';

  @override
  String get swingThreadBackSwing => 'Swing の返信へ戻る';

  @override
  String swingRepliesTo(String handle, int count) {
    return '@$handle への返信 $count';
  }

  @override
  String get swingThreadClose => '返信をしまう';

  @override
  String swingLoadFailed(String error) {
    return '読み込めませんでした: $error';
  }

  @override
  String get swingNoReplies => '返信はまだありません。';

  @override
  String swingViewReplies(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '返信 $_temp0を見る';
  }

  @override
  String swingAttachments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '添付 $_temp0';
  }

  @override
  String get swingPoll => '投票';

  @override
  String swingReplyOf(String name) {
    return '$name の返信';
  }

  @override
  String get swingImageSwing => '画像の Swing';

  @override
  String get swingVideoSwing => '動画の Swing';

  @override
  String get swingPluginSwing => 'プラグインの Swing';

  @override
  String swingOf(String name) {
    return '$name の Swing';
  }

  @override
  String get swingBarSemantics => 'Swing の返信とシークバー';

  @override
  String swingReportIntro(String name) {
    return '$name の Swing を通報します。RASQ の審査で確認します。';
  }

  @override
  String get swingReported => '通報しました。審査で確認します';

  @override
  String swingReportFailed(String error) {
    return '通報できませんでした: $error';
  }

  @override
  String get swingDeleteTitle => 'Swing を削除';

  @override
  String get swingDeleteMessage => 'この Swing と、付いている返信を削除します。元に戻せません。';

  @override
  String get swingDeleteConfirm => '削除する';

  @override
  String get swingCancel => 'キャンセル';

  @override
  String swingDeleteFailed(String error) {
    return '削除できませんでした: $error';
  }

  @override
  String get swingDeleted => 'Swing を削除しました';

  @override
  String get swingViewerEmptyMine => '出している Swing はありません';

  @override
  String get swingViewerEmptyMineHint => '＋ を上へスワイプすると Swing を作れます';

  @override
  String get swingViewerEmpty => 'Swing はありません';

  @override
  String get swingViewerEmptyHint =>
      'フォローしている人や、RASQ リストに入れてくれた人の Swing がここに流れます';

  @override
  String get swingClose => '閉じる';

  @override
  String swingRemainingHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours 時間',
    );
    return 'あと $_temp0';
  }

  @override
  String swingRemainingMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes 分',
    );
    return 'あと $_temp0';
  }

  @override
  String get swingRemainingSoon => 'まもなく消えます';

  @override
  String swingRemainingAndPosition(String remaining, String position) {
    return '$remaining ・ $position';
  }

  @override
  String swingViewCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人',
    );
    return '見た人 $_temp0';
  }

  @override
  String get swingReport => '通報';

  @override
  String get swingMenu => 'メニュー';

  @override
  String get swingDelete => '削除';

  @override
  String get swingSensitive => 'センシティブな内容';

  @override
  String get swingReveal => '表示する';

  @override
  String swingPluginJoinNote(String name) {
    return '$name さんのページにみんなで入ります。インストールせずに、この Swing を見ている間だけ動かします。';
  }

  @override
  String get swingPluginJoin => '参加する';

  @override
  String get swingPluginConsent =>
      '審査されていないプラグインです。通信はできない状態で、この Swing を見ている間だけ動かします。';

  @override
  String get swingPluginConsentDetail =>
      '制限モード(network / storage.unsafe / interstitial・system の FOW / URL を開くなどは閉、GPU は可)。子プラグインを持たない 1 つだけ。';

  @override
  String get swingPluginRun => '動かす';

  @override
  String swingPluginNeedsInstall(String name) {
    return '$name を入れると見られます';
  }

  @override
  String get swingPluginNeedsInstallHint => 'プラグインの Swing です。ストアからインストールしてください';

  @override
  String get swingViewInStore => 'ストアで見る';

  @override
  String get swingPluginOpenFailed => '開けませんでした';

  @override
  String get swingPluginTapToExpand => '押すと全画面に戻ります';

  @override
  String get swingPluginSwipeHint => '左右・上下にスワイプで次の Swing へ';

  @override
  String get swingPluginShrink => '全画面から縮小';

  @override
  String get swingAd => '広告';

  @override
  String get swingAdSwipeHint => 'スワイプで次の Swing へ';

  @override
  String get swingKindText => 'テキスト';

  @override
  String get swingKindImage => '画像';

  @override
  String get swingKindVideo => '動画';

  @override
  String get swingKindPlugin => 'プラグイン';

  @override
  String swingKindSwing(String kind) {
    return '$kindの Swing';
  }

  @override
  String swingBannerNew(int count) {
    return '新着 $count';
  }

  @override
  String swingBannerTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '$_temp0';
  }

  @override
  String get swingComposerPluginShared => 'みんなで使う: 見た人は、あなたが作る同じページに入ります';

  @override
  String get swingComposerPluginFullscreen => '見る人の端末で全画面で動きます';

  @override
  String get swingComposerPluginPage => '見る人の端末でページとして動きます';

  @override
  String swingTtlLabel(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours 時間で消える',
    );
    return '$_temp0';
  }

  @override
  String get swingTtl => '消えるまで';

  @override
  String swingTtlHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours 時間',
    );
    return '$_temp0';
  }

  @override
  String get swingBackgroundImage => '画像を背景にする';

  @override
  String get swingBackgroundVideo => '動画を背景にする';

  @override
  String get swingPickVideoFile => '動画のファイルを選んでください';

  @override
  String get swingPickImageFile => '画像のファイルを選んでください';

  @override
  String get swingChangeBackground => '背景を変える';

  @override
  String get swingAudience => '届け先';

  @override
  String get swingLoadFailedShort => '読み込めませんでした';

  @override
  String swingSent(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours 時間で消えます',
    );
    return 'Swing を出しました($_temp0)';
  }

  @override
  String get swingErrorLimit => '同時に出しておける Swing は 20 個までです';

  @override
  String swingSendFailed(String error) {
    return '出せませんでした: $error';
  }

  @override
  String get swingComposerTitle => 'Swing を作る';

  @override
  String get swingNext => '次へ';

  @override
  String get swingSend => '出す';

  @override
  String get swingNeedsAccount => 'RASQ アカウントが要ります';

  @override
  String get swingNeedsAccountHint =>
      'Swing は RASQ アカウントから出します。サイドバーからログインしてください';

  @override
  String swingUnreviewed(String name) {
    return '$name(未審査)';
  }

  @override
  String swingTtlRemaining(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours 時間で消えます',
    );
    return '$_temp0';
  }

  @override
  String get swingRepick => '選び直す';

  @override
  String get swingReedit => '編集し直す';

  @override
  String swingCwTooLong(int max) {
    return 'CW は $max 文字までです';
  }

  @override
  String get swingCwHint => 'CW の文';

  @override
  String get swingCwOff => 'CW をはずす';

  @override
  String get swingCwOn => 'CW を付ける(センシティブな内容)';

  @override
  String get swingPluginSection => '配るプラグイン';

  @override
  String get swingPluginNone =>
      'Swing で配れるカスタムプラグインが入っていません。ストアで入れるか、下の「ファイルから」で自分のプラグインを配れます。';

  @override
  String get swingPluginNoneDetail =>
      'ページ型(カスタムプラグイン)のうち、ほかのプラグインと親子関係の無いもの(solo / shared どちらも)。';

  @override
  String get swingFromFile => 'ファイルから(未審査)';

  @override
  String get swingFromFileSubtitle => '自分で作った .rspkg / .rasqpkg / .wasm を配ります';

  @override
  String get swingFromFileDetail =>
      '審査していないプラグインは、見る人の端末で通信できない状態で動きます(GPU は使えます)。ほかのプラグインを土台にする子プラグインは配れません。';

  @override
  String get swingAudienceEmpty => '届け先を 1 つ以上選んでください';

  @override
  String get swingAudienceFollowers => 'フォロワー';

  @override
  String get swingAudienceFollowersSubtitle => 'RASQ アカウントをフォローしている人';

  @override
  String get swingAudienceList => 'RASQ リスト';

  @override
  String get swingAudienceNoLists => 'RASQ リストを作ると、リストに入れた人にも届けられます';

  @override
  String swingPackageFetchFailed(int status) {
    return 'プラグインを取れませんでした(HTTP $status)';
  }

  @override
  String get swingNotLoggedIn => 'RASQ アカウントにログインしていません';

  @override
  String get swingUnreadable => 'Swing を読めませんでした';

  @override
  String get swingErrorSendHeld =>
      '通報された Swing の確認ができなかったため、しばらく Swing を出せません(72 時間で解除されます)';

  @override
  String get swingP2pFetching => '相手の端末から受け取っています…';

  @override
  String get swingP2pUnavailable => 'いま届けられる人がいません。少し待ってからもう一度開いてください';

  @override
  String get swingP2pUnverified => '作った人の署名を確かめられないため、表示しません';

  @override
  String get swingP2pRetry => 'もう一度';

  @override
  String get swingOspBadge => 'Swing OSP';

  @override
  String get swingOspClose => '閉じる';

  @override
  String get swingOspUnreadable => 'Swing OSP の記述を読めませんでした';

  @override
  String swingOspVoteConfirm(String choice) {
    return '「$choice」に投票しますか?';
  }

  @override
  String get swingOspVote => '投票する';

  @override
  String get swingOspCancel => 'キャンセル';

  @override
  String themeNotAThemePack(String id) {
    return '着せ替えパックではありません: $id';
  }

  @override
  String get themePickerLabel => '着せ替え(.rspkg / .rasqpkg)';

  @override
  String themeNotATheme(String id, String kind) {
    return '着せ替え(kind: theme)ではありません: $id($kind)';
  }

  @override
  String themeLoadFailed(String error) {
    return '読み込めませんでした: $error';
  }

  @override
  String get themeTitle => 'フォントやカラースキーム';

  @override
  String get themeCaption => '色やアイコン、背景を変えられます。使えるのは 1 つだけです';

  @override
  String get themeCaptionDetail =>
      '着せ替え(テーマ)は、色・アイコン・画面 / 投稿タイル / FOW / ボタンの背景を変えるパックです。コードは動きません。同時に使えるのは 1 つです。';

  @override
  String get themeColorScheme => 'カラースキーム';

  @override
  String get themeModeSystem => 'システムに合わせる';

  @override
  String get themeModeLight => 'ライト';

  @override
  String get themeModeDark => 'ダーク';

  @override
  String get themePacks => '着せ替え';

  @override
  String get themeNone => '着せ替えなし(既定)';

  @override
  String get themeDarkOnly => '暗いモードのときに効きます';

  @override
  String get themeLightOnly => '明るいモードのときに効きます';

  @override
  String get themeSideloaded => 'ファイルから読み込み(未審査)';

  @override
  String get themeSeparator => ' ・ ';

  @override
  String get themeRemove => '削除';

  @override
  String themeDarkOnlyNotice(String name) {
    return '「$name」は暗いモードのときに効きます。いまは明るいモードです。';
  }

  @override
  String themeLightOnlyNotice(String name) {
    return '「$name」は明るいモードのときに効きます。いまは暗いモードです。';
  }

  @override
  String get themeSwitchToDark => '暗いモードにする';

  @override
  String get themeSwitchToLight => '明るいモードにする';

  @override
  String get themeEmpty => 'インストールした着せ替えはまだありません。';

  @override
  String get themeFindInStore => 'ストアで着せ替えを探す';

  @override
  String get themeImport => 'ファイルから読み込む(.rspkg / .rasqpkg)';

  @override
  String get themeImportSubtitle => '自分で作った着せ替えを読み込みます';

  @override
  String get themeImportDetail =>
      'rasq build で作った着せ替えパック。コードを含まないので、未審査でもそのまま使えます';

  @override
  String get themeMuteThis => 'このテーマを表示しない';

  @override
  String get themeDisplayTitle => 'ほかの人のテーマ';

  @override
  String get themeOriginIcon => 'アイコンに埋め込まれたテーマ';

  @override
  String get themeOriginAtmos => 'RASQ Atmos(プロモーション)';

  @override
  String get themeOriginCommunity => 'コミュハッシュタグ';

  @override
  String get themeScopeFollowees => 'フォローしている人だけ';

  @override
  String get themeScopeAll => '全員';

  @override
  String get themeScopeOff => '表示しない';

  @override
  String get themeDisplayOverPlugin => '着せ替えより優先する';

  @override
  String get themeDisplayOverPluginSubtitle => 'オフのときは、着せ替えを選んでいる間はこのテーマを出しません';

  @override
  String get themeMutedTitle => 'ミュートしたテーマ';

  @override
  String themeMutedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '$_temp0';
  }

  @override
  String get themeMutedEmpty => 'ミュートしたテーマはありません';

  @override
  String get themeMutedEmptyHint => 'テーマが付いたページの「…」の「このテーマを表示しない」でミュートできます';

  @override
  String get themeMutedCaption => '同じ値のテーマは、誰のものでも表示しません。';

  @override
  String get themeUnmute => '解除';

  @override
  String get themeDisplayFollowBrightness => 'テーマに明暗の切替を任せる';

  @override
  String get themeDisplayFollowBrightnessSubtitle =>
      'オフのときは、自分のライト / ダークに合う色があるテーマだけを出します';

  @override
  String get trendTitle => 'トレンド';

  @override
  String get trendTabNotes => 'ノート';

  @override
  String get trendTabFollowing => 'フォロー中';

  @override
  String get trendTabUsers => 'ユーザー';

  @override
  String get trendBackToHome => 'トレンドホームへ戻る';

  @override
  String get trendSourceAccountMark => 'トレンドに出したアカウント';

  @override
  String get trendSettingsTooltip => 'トレンド設定';

  @override
  String get trendCustomizeTooltip => 'トレンド TL をカスタマイズ';

  @override
  String get trendReload => '再読み込み';

  @override
  String get trendEmptyTitle => 'なんにもないようです';

  @override
  String get trendEmptyHint => 'ワードやフィルタを変えると見つかるかもしれません';

  @override
  String get trendFollowingEmptyTitle => 'フォロー中の投稿はありません';

  @override
  String get trendFollowingEmptyHint => 'このワードについてフォロイーはまだ投稿していません';

  @override
  String get trendUsersBlocked => '保護者がユーザーの検索を止めています';

  @override
  String get trendUsersEmpty => 'ユーザーはいません';

  @override
  String trendUserReactions(int count) {
    return 'リアクション $count';
  }

  @override
  String get trendMenuOpenAs => '別のアカウントで開く';

  @override
  String get trendMenuReport => '通報';

  @override
  String trendMenuAccountSourced(String account) {
    return '$account(トレンドに出したアカウント)';
  }

  @override
  String get trendReportTitle => '通報';

  @override
  String trendReportMessage(String tag) {
    return 'トレンド「$tag」を通報します。RASQ の審査で確認します。通報したトレンドは、トレンドの一覧に出なくなります。';
  }

  @override
  String trendReportMessageWithServer(String tag, String server) {
    return 'トレンド「$tag」($server)を通報します。RASQ の審査で確認します。通報したトレンドは、トレンドの一覧に出なくなります。';
  }

  @override
  String get trendReportNoteHint => '補足(任意)';

  @override
  String get trendReportSend => '通報する';

  @override
  String get trendReportSent => '通報しました。RASQ の審査で確認します';

  @override
  String get trendReportStored => 'この端末に控えました。RASQ アカウントに繋がったら送ります';

  @override
  String get trendReportFailed => '送れなかったので、この端末に控えました(あとで送り直します)';

  @override
  String get trendReportUnhide => '表示に戻す';

  @override
  String get trendPluginFallbackName => 'トレンドプラグイン';

  @override
  String get trendPluginLoadFailed => '読み込めませんでした';

  @override
  String get trendPluginNoWords => '候補のワードはまだありません';

  @override
  String trendPluginWordQuoted(String word) {
    return '「$word」';
  }

  @override
  String trendPluginTodayEmpty(String words) {
    return '$wordsの投稿はまだありません';
  }

  @override
  String trendPluginTodayHeading(String words) {
    return '$wordsの投稿';
  }

  @override
  String get trendEmotionJoy => '喜び';

  @override
  String get trendEmotionTrust => '信頼';

  @override
  String get trendEmotionFear => '恐れ';

  @override
  String get trendEmotionSurprise => '驚き';

  @override
  String get trendEmotionSadness => '悲しみ';

  @override
  String get trendEmotionDisgust => '嫌悪';

  @override
  String get trendEmotionAnger => '怒り';

  @override
  String get trendEmotionAnticipation => '期待';

  @override
  String get trendExamplesNoCandidates => '候補がありません';

  @override
  String get trendExamplesAllow => '好き';

  @override
  String get trendExamplesDeny => '好きではない';

  @override
  String get trendExamplesDecide => '決定';

  @override
  String trendExamplesLoadFailed(String source, String error) {
    return '$sourceを読み込めませんでした: $error';
  }

  @override
  String get trendExamplesAllSeen => '全部見ました';

  @override
  String trendExamplesAllSeenHint(
    String allowLabel,
    int allow,
    String denyLabel,
    int deny,
  ) {
    return '$allowLabel $allow / $denyLabel $deny。決定で保存します';
  }

  @override
  String trendExamplesIntro(String allowLabel, String denyLabel) {
    return '内容を見て「$allowLabel」「$denyLabel」を選びます(左右スワイプ可)。新しい項目は例との近さで判定します。';
  }

  @override
  String trendExamplesSummary(
    String intro,
    String allowLabel,
    int allow,
    String denyLabel,
    int deny,
    int remaining,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      remaining,
      locale: localeName,
      other: '$remaining 件',
    );
    return '$intro($allowLabel $allow / $denyLabel $deny・残り $_temp0)';
  }

  @override
  String get trendExamplesSearch => '探す';

  @override
  String get trendExamplesSkip => 'とばす';

  @override
  String trendExamplesMorePosts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return '+$_temp0';
  }

  @override
  String get trendExamplesPostsUnreadable => '投稿を読めませんでした(名前と説明で比べます)';

  @override
  String trendExamplesOthers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件',
    );
    return 'ほか $_temp0';
  }

  @override
  String get trendExamplesSourceActions => '最近のアクション';

  @override
  String get trendExamplesSourceActionsEmpty => '最近のアクションがありません';

  @override
  String get trendExamplesSourceActionsEmptyHint =>
      'リアクションやブックマークをすると、ここから選べます';

  @override
  String get trendExamplesSourcePlugins => 'プラグイン';

  @override
  String get trendExamplesSourcePluginsEmpty => '入れているプラグインはありません';

  @override
  String get trendExamplesSourceClips => 'クリップ';

  @override
  String get trendExamplesSourceClipsEmpty => 'クリップはありません';

  @override
  String get trendExamplesSourceLists => 'リスト';

  @override
  String get trendExamplesSourceListsEmpty => 'リストはありません';

  @override
  String get trendExamplesSourceStore => 'ストア';

  @override
  String get trendExamplesSourceStoreHint => 'ストアを探す(空 = 一覧)';

  @override
  String get trendExamplesSourceStoreEmpty => '見つかりませんでした';

  @override
  String get trendExamplesKindPlugin => 'プラグイン';

  @override
  String get trendExamplesKindClip => 'クリップ';

  @override
  String get trendExamplesKindList => 'リスト';

  @override
  String get trendExamplesKindPost => '投稿';

  @override
  String get trendExamplesKindText => 'ことば';

  @override
  String get trendProfileSheetTitle => 'トレンドプロファイル設定';

  @override
  String get trendProfileClose => '閉じる';

  @override
  String get trendProfileDecide => '決定';

  @override
  String get trendProfileGenres => '好きなジャンル/方向性';

  @override
  String get trendProfileGenresSnsDefault => '好きなジャンル/方向性(SNS 側の設定に任せる)';

  @override
  String get trendProfileGenresAuto => '好きなジャンル/方向性(アクションから自動抽出)';

  @override
  String get trendProfileAddGenrePill => '+ ジャンルを追加';

  @override
  String get trendProfileEdit => '編集';

  @override
  String get trendProfileTendencyTitle => 'トレンドの指向性/刺激性';

  @override
  String trendProfileTendencySummary(String directivity, String stimulus) {
    return '指向性 $directivity ・ 刺激性 $stimulus';
  }

  @override
  String get trendProfilePluginsTitle => 'トレンドプラグインの設定';

  @override
  String get trendProfilePluginsSubtitle => 'TL のノード / 検索の候補';

  @override
  String get trendProfilePluginsDetail =>
      'trend.suggest のプラグイン。TL のカスタマイズのノード(トレンドを取得 / Today / カスタム)と検索の候補で出します';

  @override
  String get trendProfileCacheNetworkTitle => 'キャッシュネットワークの設定';

  @override
  String get trendProfileComingSoon => '準備中';

  @override
  String get trendProfileAlgorithmTitle => 'アルゴリズム(ノード)を編集';

  @override
  String get trendProfileAlgorithmSubtitle => 'トレンドの集め方・並べ方を編集します';

  @override
  String get trendProfileAlgorithmDetail =>
      'トレンドの取得・並べ替えの鎖(ml.tendency ノードでこのプロファイルを使えます)';

  @override
  String get trendProfileSharedCaption => 'この設定は、おすすめ / トレンド / 関連 TL で共通です。';

  @override
  String get trendProfileSharedCaptionDetail =>
      'このプロファイルは storage.safe(trend.profile)に保存され、おすすめ / トレンド / 関連 TL の既定と、ノードエディタの「指向性/刺激性」ノードが共通で読みます。';

  @override
  String get trendProfileDirNarrow => '狭い';

  @override
  String get trendProfileDirWide => '広い';

  @override
  String get trendProfileDirNormal => 'ふつう';

  @override
  String get trendProfileStimNone => '制限なし';

  @override
  String trendProfileStimCapped(String emotions) {
    return '$emotionsを抑える';
  }

  @override
  String get trendProfileListSeparator => '・';

  @override
  String get trendProfileDirectivityTitle => 'トレンドの指向性';

  @override
  String get trendProfileDirectivitySubtitle => '狭いほど、好きなジャンルから外れた投稿を出しません。';

  @override
  String get trendProfileDirectivityDetail =>
      '好きなジャンル/方向性への近さのしきい値(狭い ⇄ 広い)。狭いほど外れた投稿を落とします。';

  @override
  String get trendProfileShareTitle => '設定を共有';

  @override
  String get trendProfileShareSubtitle => 'おすすめ / トレンド / 関連 TL にこの設定を使います';

  @override
  String get trendProfileShareDetail => 'オフにすると TL の既定適用を止めます(ノードで明示した分は効きます)';

  @override
  String get trendProfileStimulusTitle => 'トレンドの刺激性';

  @override
  String get trendProfileStimulusCaption => '各感情の上限。中心に寄せるほど抑えます';

  @override
  String get trendProfileStimulusReset => '刺激性をリセット';

  @override
  String get trendProfileEchoChamberWarning =>
      'トレンドの指向性・刺激性を強くすると、エコーチェンバーに陥りやすくなります。';

  @override
  String get trendProfileStimulusEstimate => '刺激性は、いまは言葉の傾向から推定しています。';

  @override
  String get trendProfileStimulusEstimateDetail => '刺激性は語彙ルールで推定しています。';

  @override
  String get trendProfileTendencySaved => 'トレンドの指向性/刺激性を保存しました';

  @override
  String get trendProfileSnsDefaultTitle => 'SNS 側の設定に任せる';

  @override
  String get trendProfileSnsDefaultSubtitle => 'オンの間は端末側で絞りません';

  @override
  String get trendProfileAutoGenreTitle => 'あなたのアクションから自動抽出';

  @override
  String get trendProfileAutoGenreSubtitle => 'リアクションした投稿の特徴語を好きなジャンルに足します';

  @override
  String get trendProfilePickFromActions => '最近のアクションから好きなものを選択';

  @override
  String get trendProfileGenresTapToRemove => '好きなジャンル/方向性(タップで外す)';

  @override
  String get trendProfileNoneYet => 'まだありません';

  @override
  String get trendProfileAddGenreHint => 'ジャンル/キーワードを追加';

  @override
  String get trendProfileAddGenre => 'ジャンルを追加';

  @override
  String trendProfileExamplesLabel(int allow, int deny) {
    return '例(好き $allow / 好きではない $deny。タップで外す)';
  }

  @override
  String trendProfileExampleAllow(String label) {
    return '好き: $label';
  }

  @override
  String trendProfileExampleDeny(String label) {
    return '好きではない: $label';
  }

  @override
  String get trendProfileDislikedTapToRemove => '好きではない(タップで外す)';

  @override
  String get trendProfileGenresSaved => '好きなジャンル/方向性を保存しました';

  @override
  String get trendProfilePickTitle => 'アクションからジャンルを選択';

  @override
  String get trendProfilePickIntro =>
      '最近のアクションを話題ごとに表示しています。カードを「好き」「好きではない」に振り分けてください(左右スワイプ可)。';

  @override
  String trendProfilePickIntroDetail(int perPage) {
    String _temp0 = intl.Intl.pluralLogic(
      perPage,
      locale: localeName,
      other: '$perPage 件',
    );
    return '最近のアクションを類似した話題でまとめ、話題性の強いものから $_temp0ずつ出しています(上のチップでプラグイン / クリップ / リストからも)。カードをタップして選び、候補のジャンルを選んで下の「好き」/「好きではない」(右/左スワイプでも)。';
  }

  @override
  String get userActionConfigTitle => 'アイコン長押しのボタン';

  @override
  String get userActionConfigCaption =>
      'プラグインのボタンの並び・出す / 隠す・出す条件を決めます。ボタンを押すと条件を変えられます。';

  @override
  String get userActionConfigNoPlugins => 'アイコン長押しにボタンを出すプラグインが入っていません';

  @override
  String get userActionConfigShownHeader => '出すボタン';

  @override
  String get userActionConfigHiddenHeader => '隠したボタン';

  @override
  String get userActionConfigShownEmpty => '出すボタンはありません';

  @override
  String get userActionConfigHiddenEmpty => '隠したボタンはありません';

  @override
  String get userActionConfigSectionOpen => '開く';

  @override
  String get userActionConfigSectionClose => '閉じる';

  @override
  String get userActionConfigClose => '閉じる';

  @override
  String get userActionConfigAllSns => 'すべての SNS';

  @override
  String get userActionConfigSnsLabel => '出す SNS';

  @override
  String get userActionConfigSnsHint => 'どれも選ばなければ、すべての SNS で出します';

  @override
  String get userActionConfigWhoLabel => '出す相手';

  @override
  String get userActionConfigWhoAny => 'だれでも';

  @override
  String get userActionConfigWhoSelf => '自分';

  @override
  String get userActionConfigWhoOthers => 'ほかの人';

  @override
  String get userActionConfigOpen => 'ボタンの並びと条件';

  @override
  String get userActionConfigLongPressSettings => '長押しの設定';

  @override
  String userPageViewTitle(String tab) {
    return '$tabの表示';
  }

  @override
  String get userPageViewCancel => 'キャンセル';

  @override
  String get userPageViewConfirm => '決定';

  @override
  String userPageViewSearchHint(String tab) {
    return 'この人の$tabから探す';
  }

  @override
  String get userPageViewSortLabel => '並べ替え';

  @override
  String get userPageViewSortNewest => '新しい順';

  @override
  String get userPageViewSortOldest => '古い順';

  @override
  String get userPageViewSortReactions => 'リアクション数';

  @override
  String get userPageViewSortTendency => '傾向に合う順';

  @override
  String get userPageViewShowLabel => '表示';

  @override
  String get userPageViewShowPinned => 'ピン留め';

  @override
  String get userPageViewShowRenotes => 'リノート';

  @override
  String get userPageViewShowQuotes => '引用ノート';

  @override
  String get userPageViewShowReposts => 'リポスト';

  @override
  String get userPageViewShowAll => 'すべて表示';

  @override
  String get userPageViewShowRelated => '前後の投稿に関連するものだけ';

  @override
  String get userPageViewHide => '非表示';

  @override
  String get userPageViewShowMedia => 'メディア';

  @override
  String get userPageViewMediaOff => 'メディアで絞り込まない';

  @override
  String get userPageViewMediaAll => 'すべての形式';

  @override
  String get userPageViewMediaVideo => '動画';

  @override
  String get userPageViewMediaImage => '画像';

  @override
  String get userPageViewMediaAudio => '音声';

  @override
  String get userPageViewMediaLong => '長尺メディア（PDFなど）';

  @override
  String get userPageViewMediaOther => 'その他';

  @override
  String get userPageViewShowDigest => 'ダイジェスト';

  @override
  String get userPageViewTendencyLabel => '指向性 / 刺激性';

  @override
  String get userPageViewDirectivityTitle => '指向性';

  @override
  String get userPageViewDirectivityNoGenres => '好きなジャンルを決めると効きます';

  @override
  String get userPageViewStimulusTitle => '刺激性';

  @override
  String get userPageViewReset => 'リセット';

  @override
  String userPageViewCount(int shown, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total 件中 $shown 件',
    );
    return '$_temp0';
  }

  @override
  String get userPageViewEmptyTitle => '条件に合う投稿はありません';

  @override
  String get userPageViewEmptyHint => 'タブを長押しして、表示の設定を変えるかリセットしてください';

  @override
  String userPageViewShowPinnedCount(int count) {
    return 'ピン留め $count';
  }

  @override
  String userPageViewShowMediaCount(int count) {
    return 'メディア $count';
  }

  @override
  String get userPageViewPinsTitle => 'ピン留めの表示';

  @override
  String get userPageViewPinsCount => '出す数';

  @override
  String get userPageViewPinsWhich => '出すもの';

  @override
  String get userPageViewPinsReadable => '読めるものだけ';

  @override
  String get userPageViewPinsReadableHint =>
      'Keybase などの持ち主の確認の文・鍵や署名・コードのような表記のものは出しません';

  @override
  String get userPageViewPinsPlain => '制限の無いものだけ';

  @override
  String get userPageViewPinsPlainHint => '注釈(CW)・閲覧注意・公開範囲の制限が付いたものは出しません';

  @override
  String get userPageViewMediaTitle => 'メディアで絞り込む';

  @override
  String get userPageViewMediaHint => 'いくつでも選べます。選んだ種類のメディアが付いた投稿だけを出します';

  @override
  String get usersMenuShareExternal => '他のアプリで共有';

  @override
  String get usersImageViewerBack => '戻る';

  @override
  String get usersFollowRequestsTabRelevance => '関連性';

  @override
  String get usersFollowRequestsTabFollowing => 'フォロー中';

  @override
  String get usersFollowRequestsTabOther => 'その他';

  @override
  String get usersFollowRequestsTitle => 'フォロー申請';

  @override
  String get usersReload => '再読み込み';

  @override
  String usersNotFoundOnAccount(String account) {
    return '$account ではこの人を見つけられませんでした';
  }

  @override
  String usersShowOnOrigin(String host) {
    return '元のサーバー($host)で表示';
  }

  @override
  String get usersFollowRequestsEmpty => 'フォロー申請はありません';

  @override
  String get usersFollowRequestsEmptyOther => 'なし';

  @override
  String get usersFollowRequestAccept => '許可';

  @override
  String get usersFollowRequestReject => '拒否';

  @override
  String get usersFollowsTabFollowing => 'フォロー中';

  @override
  String get usersFollowsTabFollowers => 'フォロワー';

  @override
  String get usersFollowsTitle => 'フォロー/フォロワー';

  @override
  String get usersFollowersEmpty => 'フォロワーはいません';

  @override
  String get usersFollowingEmpty => 'フォロー中のユーザーはいません';

  @override
  String get usersPageTabNotes => 'ノート';

  @override
  String get usersPageTabReplies => '返信';

  @override
  String get usersPageTabQuotes => '引用';

  @override
  String get usersPageTabMedia => 'メディア';

  @override
  String get usersPageTabClips => 'クリップ/Play';

  @override
  String get usersRestrictedTitle => '制限されたユーザーです';

  @override
  String get usersRestrictedHint => '「表示」を押すと内容を表示します';

  @override
  String get usersMenuCopyLink => 'リンクをコピー';

  @override
  String get usersMenuAddToRasqList => 'RASQ リストに追加';

  @override
  String get usersMenuServerInfo => 'サーバー情報';

  @override
  String get usersMenuUnmute => 'ミュート解除';

  @override
  String get usersMenuMute => 'ミュート';

  @override
  String get usersMenuUnblock => 'ブロック解除';

  @override
  String get usersMenuBlock => 'ブロック';

  @override
  String get usersMenuReport => '報告';

  @override
  String get usersMenuRenoteMute => 'リノートをミュート';

  @override
  String get usersMenuAddToList => 'リストに追加';

  @override
  String get usersMenuAddToAntenna => 'アンテナに追加';

  @override
  String get usersMenuDm => 'DM を送る';

  @override
  String get usersMenuNoLists => 'リストがありません';

  @override
  String usersMenuAdded(String name) {
    return '$name に追加しました';
  }

  @override
  String get usersMenuRenoteMuted => 'リノートをミュートしました';

  @override
  String usersBlockConfirmTitle(String name) {
    return '$name をブロックしますか？';
  }

  @override
  String get usersBlockConfirmMessage => '相手からのフォロー・リアクション・返信が届かなくなります。';

  @override
  String get usersCancel => 'キャンセル';

  @override
  String usersReportConfirmTitle(String name) {
    return '$name を報告しますか？';
  }

  @override
  String get usersReportConfirmMessage => 'サーバー管理者に報告します。';

  @override
  String get usersPostsEmpty => '投稿はありません';

  @override
  String get usersPinnedBadge => 'ピン留め';

  @override
  String get usersClipsUnsupportedTitle => 'クリップ / Play';

  @override
  String get usersClipsUnsupportedHint => 'この SNS はクリップ・Play に対応していません';

  @override
  String get usersClipsEmpty => '公開クリップ・Play はありません';

  @override
  String get usersClipsHeader => 'クリップ';

  @override
  String usersClipNoteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件',
    );
    return '$_temp0';
  }

  @override
  String get usersClipSubtitleSeparator => ' ・ ';

  @override
  String get usersNotFound => 'このユーザーは存在しないようです。';

  @override
  String usersFieldMentionNotFound(String handle) {
    return '$handle は見つかりませんでした';
  }

  @override
  String get usersDefaultTab => '最初に開くタブ';

  @override
  String usersDefaultTabSet(String tab) {
    return '次から「$tab」を開きます';
  }

  @override
  String get usersTabsSettings => 'タブの設定';

  @override
  String get usersTabsCancel => 'キャンセル';

  @override
  String get usersTabsDone => '決定';

  @override
  String usersFollowsRemoteNote(String host) {
    return '$host の人です。この一覧は、あなたのサーバーが知っている分だけです。';
  }

  @override
  String usersFollowsRemoteOpen(String host) {
    return '$host で全部を見る';
  }

  @override
  String usersKnownFollowersOne(String a) {
    return '$aさんにフォローされています';
  }

  @override
  String usersKnownFollowersTwo(String a, String b) {
    return '$aさんと$bさんにフォローされています';
  }

  @override
  String usersKnownFollowersMany(String a, String b, int n) {
    return '$aさんと$bさん、他$n人以上にフォローされています';
  }

  @override
  String get vcSectionInvited => '招待';

  @override
  String get vcSectionRecommended => 'おすすめ';

  @override
  String get vcSectionUpcoming => '近日開催';

  @override
  String get vcSectionTrending => 'トレンド';

  @override
  String get vcSectionFollowing => 'フォロー中';

  @override
  String vcSectionSettingsTooltip(String title) {
    return '$titleの設定';
  }

  @override
  String get vcSearchHint => 'ASTell / Swing を検索';

  @override
  String get vcSignupInlineLead => 'ASTell を使うには RASQ アカウントが要ります。ここで作れます。';

  @override
  String get vcSearchRefineHint => 'さらに絞る';

  @override
  String vcSearchTermChip(String term) {
    return '「$term」 ×';
  }

  @override
  String get vcSearchClear => '消す';

  @override
  String get vcCreateTooltip => 'ASTell を作成';

  @override
  String get vcHomeLoadError => 'ASTell を取得できませんでした';

  @override
  String vcJoinedRoom(String title) {
    return '参加中: $title';
  }

  @override
  String vcJoinedPeers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count人 ・ タップで開く',
    );
    return '$_temp0';
  }

  @override
  String get vcConnecting => '接続しています…';

  @override
  String vcInvitedBy(String name) {
    return '$name から招待 ・ タップで見る';
  }

  @override
  String get vcInviteDecline => '辞退';

  @override
  String get vcRecommendedEmpty => 'おすすめの ASTell はまだありません';

  @override
  String get vcTrendingEmpty => 'トレンドの ASTell はまだありません';

  @override
  String get vcFollowingEmpty => 'フォロー中のユーザーの ASTell はありません';

  @override
  String get vcSearchNoResults => '見つかりませんでした';

  @override
  String get vcSearchNoResultsInSection => 'この節にはありません';

  @override
  String vcSearchNoResultsFor(String query) {
    return '「$query」に当たる ASTell / Swing はありません';
  }

  @override
  String get vcTileOpen => '見てみる';

  @override
  String get vcBookmarkRemove => 'ブックマークから削除';

  @override
  String get vcBookmarkSave => 'ブックマークに保存';

  @override
  String get vcRemindCancel => '開始通知を解除';

  @override
  String get vcRemindSet => '開始を通知';

  @override
  String get vcMenuTooltip => 'メニュー';

  @override
  String vcScheduledAt(String when) {
    return '開催予定 $when';
  }

  @override
  String get vcSummaryPrivate => 'ざっくり要約は非公開です。';

  @override
  String get vcTileStripEmpty => 'ASTell はまだありません';

  @override
  String get vcLinkCopied => 'リンクをコピーしました';

  @override
  String get vcBookmarkSaved => 'ブックマークに保存しました';

  @override
  String get vcBookmarkRemoved => 'ブックマークから削除しました';

  @override
  String vcRemindRegistered(String when) {
    return '$when に通知します';
  }

  @override
  String get vcRemindRemoved => '通知を解除しました';

  @override
  String get vcRemindUnavailable => 'この端末では通知を登録できませんでした';

  @override
  String get vcRemindNotScheduled => '開催予定のないルームです';

  @override
  String get vcMenuShareAsPost => '投稿で共有';

  @override
  String get vcMenuCopyLink => 'リンクをコピー';

  @override
  String get vcMenuStartNow => '今すぐ開催する';

  @override
  String get vcMenuBackToRoom => 'ルームへ戻る';

  @override
  String get vcMenuJoin => '参加する';

  @override
  String get vcMenuClose => '終了する';

  @override
  String get vcMenuUnfollowHost => 'ホストのフォローを解除';

  @override
  String get vcMenuFollowHost => 'ホストをフォロー';

  @override
  String get vcMenuMute => 'ミュート';

  @override
  String get vcMenuReport => '報告';

  @override
  String vcUnfollowed(String name) {
    return '$name のフォローを解除しました';
  }

  @override
  String vcFollowed(String name) {
    return '$name をフォローしました';
  }

  @override
  String vcReportWhatRoom(String title) {
    return 'ルーム「$title」';
  }

  @override
  String vcMenuNotYet(String title, String action) {
    return '「$title」の操作($action)は M5 後段で入ります';
  }

  @override
  String get vcCloseRoomTitle => 'ルームを終了';

  @override
  String vcCloseScheduledBody(String title) {
    return '「$title」の予約を取り消します。ブックマークや開始通知を登録した人には届きません。';
  }

  @override
  String vcCloseRoomBody(String title) {
    return '「$title」を終了します。参加中のメンバーは退出になります。';
  }

  @override
  String vcClosedScheduled(String title) {
    return '「$title」の予約を取り消しました';
  }

  @override
  String vcClosedRoom(String title) {
    return '「$title」を終了しました';
  }

  @override
  String vcCloseFailed(String error) {
    return '終了できませんでした: $error';
  }

  @override
  String get vcTileBack => '戻る';

  @override
  String get vcReminderNotificationTitle => 'ブックマークした ASTell が始まります！';

  @override
  String vcReminderNotificationBody(String host, String title) {
    return '$host の「$title」';
  }

  @override
  String vcShareTextScheduled(String title, String when) {
    return '「$title」を $when に開催します';
  }

  @override
  String vcShareTextOpen(String title) {
    return '「$title」を開催中です';
  }

  @override
  String get vcViewerPluginsTooltip => '全画面表示プラグイン(準備中)';

  @override
  String vcViewerSharedBy(String name) {
    return '$name が共有';
  }

  @override
  String get vcViewerSave => '保存';

  @override
  String get vcViewerSaveNotYet => '保存は準備中です';

  @override
  String get vcViewerShare => '共有';

  @override
  String get vcViewerShareNotYet => '共有は準備中です';

  @override
  String get vcBarSpeaker => 'スピーカー';

  @override
  String get vcBarMic => 'マイク';

  @override
  String get vcBarScreen => '画面共有';

  @override
  String get vcBarFullscreen => '全画面(共有枠に画面があるとき)';

  @override
  String get vcBarCaptions => '字幕(文字起こし)';

  @override
  String vcCallConnectFailed(String error) {
    return '通話の接続に失敗しました: $error';
  }

  @override
  String get vcOpenNotFound => 'このルームは見つかりません(終了したか、リンクが違うかもしれません)';

  @override
  String get vcOpenFailed => 'ルームを開けませんでした';

  @override
  String get vcOpenGoHome => 'ASTell のホームへ';

  @override
  String vcOpenHost(String name, String handle) {
    return 'ホスト: $name(@$handle)';
  }

  @override
  String get vcOpenRoom => 'ルームを開く';

  @override
  String get vcShareBlockDirect => 'ダイレクトの投稿は ASTell に共有できません';

  @override
  String get vcShareBlockLocalOnly => 'ローカル限定の投稿は ASTell に共有できません';

  @override
  String get vcShareBlockUnknownVisibility => '公開範囲が分からない投稿は ASTell に共有できません';

  @override
  String get vcShareBlockLimited => '公開範囲が限定された投稿は ASTell に共有できません';

  @override
  String get vcShares => '共有';

  @override
  String vcSharesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '共有 ($count)',
    );
    return '$_temp0';
  }

  @override
  String get vcSharesShowAll => 'すべての共有を見る';

  @override
  String get vcSharesEmpty => 'チャットで 📌 したものがここに並びます。';

  @override
  String get vcShareActions => '共有の操作';

  @override
  String get vcShareTranscriptSource => 'RASQ ・ 文字起こし';

  @override
  String get vcUnpin => 'ピン留めを外す';

  @override
  String get vcYou => 'あなた';

  @override
  String get vcNoDescription => '説明はありません。';

  @override
  String get vcReportReasonSpam => 'スパム';

  @override
  String get vcReportReasonHarassment => '嫌がらせ・暴言';

  @override
  String get vcReportReasonIllegal => '違法・危険な内容';

  @override
  String get vcReportReasonOther => 'その他';

  @override
  String get vcJoinPolicyAnyone => '誰でも';

  @override
  String get vcJoinPolicyAnyoneHint => '公開ルームは誰でも参加できます';

  @override
  String get vcJoinPolicyFollowers => 'フォロワーだけ';

  @override
  String get vcJoinPolicyFollowersHint => 'あなた(ホスト)を RASQ アカウントでフォローしている人';

  @override
  String get vcJoinPolicyFollowing => 'フォロー中の人だけ';

  @override
  String get vcJoinPolicyFollowingHint => 'あなたがフォローしている人';

  @override
  String get vcJoinPolicyMutual => '相互フォローだけ';

  @override
  String get vcJoinPolicyMutualHint => 'お互いにフォローしている人';

  @override
  String get vcSharePolicyEveryone => '全員';

  @override
  String get vcSharePolicyModerators => 'モデレーターだけ';

  @override
  String vcShareContentWarning(String warning) {
    return '⚠ $warning(閲覧注意)';
  }

  @override
  String vcSharePluginWant(String name) {
    return '「$name」を使いたい';
  }

  @override
  String get vcKindPost => '投稿';

  @override
  String get vcKindMedia => 'メディア';

  @override
  String get vcKindVideo => '動画';

  @override
  String get vcKindLink => 'リンク';

  @override
  String get vcKindText => 'テキスト';

  @override
  String get vcKindPlugin => 'プラグイン';

  @override
  String get vcMediaInsecureContext => 'Web 版の通話は https で開いたときだけ使えます';

  @override
  String get vcMediaPermissionDenied => 'マイク(カメラ)の許可がありません。端末の設定で許可してください';

  @override
  String get vcMediaNoDevice => 'マイク(カメラ)が見つかりません';

  @override
  String get vcMediaUnsupported => 'この端末では使えません';

  @override
  String vcMediaUnsupportedDetail(String detail) {
    return 'この端末では使えません($detail)';
  }

  @override
  String get vcMediaMicClosed => '閉じた通話のマイクは開けません';

  @override
  String get vcStreamNotConnected => '配信サーバーに繋がっていません';

  @override
  String get vcStreamPublishFailed => '映像を配信サーバーに上げられませんでした';

  @override
  String get vcScreenSharingNotification => '画面を共有しています';

  @override
  String get vcScreenPickTitle => '共有する画面を選ぶ';

  @override
  String get vcScreenPickScreen => '画面全体';

  @override
  String get vcScreenPickWindow => 'ウィンドウ';

  @override
  String get vcScreenPickCancel => 'やめる';

  @override
  String get vcScreenPickShare => '共有する';

  @override
  String get vcNoticeAudioBlocked => '音が止まっています。画面をタップすると鳴ります';

  @override
  String vcNoticeCallFull(int cap) {
    return '通話は満員です($cap 人まで)。配信があれば、配信で聞けます';
  }

  @override
  String get vcNoticeHoldWaiting => '開催までお待ちください。保留音を鳴らしています';

  @override
  String get vcNoticeStarted => '開催が始まりました';

  @override
  String get vcNoticeHoldIdle => '静かなので保留音を鳴らしています';

  @override
  String get vcShareClassImage => '画像';

  @override
  String get vcShareClassFile => 'ファイル';

  @override
  String get vcShareClassTranscript => '文字起こし';

  @override
  String get vcShareStyleCards => 'カード(横スライド)';

  @override
  String get vcShareStyleList => '一覧(レガシー)';

  @override
  String get vcTermsRequired => '利用規約への同意が必要です(ASTell のいちばん上の案内から同意できます)';

  @override
  String get vcClosedByModeration => '運営によりルームが閉鎖されました';

  @override
  String get vcClosedByHost => 'ホストがルームを終了しました';

  @override
  String get vcKickedBanned => 'このルームから BAN されました';

  @override
  String get vcKickedSanctioned => 'アカウントの処置により退出させられました';

  @override
  String get vcKickedByModerator => 'モデレーターにルームから退出させられました';

  @override
  String get vcKickedBlocked => 'ホストにブロックされているため、このルームに入れません';

  @override
  String get vcKickedLocked => '運営により新しい入室が止められているため、このルームに入れません';

  @override
  String get vcKickedUnavailable => '入室条件を確認できないためルームに入れませんでした。しばらくしてからお試しください';

  @override
  String get vcClosedBeforeJoin => 'このルームは終了しています';

  @override
  String get vcJoinConnectionLost => 'ルームに入る前に接続が切れました';

  @override
  String vcShareHeld(String seconds) {
    return '検閲中: $seconds 秒後に判定して配信されます(アカウントの処置)';
  }

  @override
  String vcShareRejected(String source) {
    return '検閲で却下されました($source)。この発言は配信されていません';
  }

  @override
  String get vcShareRejectedBanned => 'このルームから BAN されたため、保留中の発言は配信されませんでした';

  @override
  String get vcShareRejectedClosed => 'ルームが終了したため、保留中の発言は配信されませんでした';

  @override
  String get vcShareRejectedRestricted => 'アカウントの処置により、保留中の発言は配信されませんでした';

  @override
  String get vcShareRejectedBlocked => 'ホストにブロックされたため、保留中の発言は配信されませんでした';

  @override
  String get vcShareRejectedLocked => '運営により新しい入室が止められたため、保留中の発言は配信されませんでした';

  @override
  String get vcShareRejectedLeft => 'ルームを出たため、保留中の発言は配信されませんでした';

  @override
  String get vcShareRejectedSharePolicy =>
      '共有がモデレーターだけになったため、保留中の発言は配信されませんでした';

  @override
  String get vcShareRejectedUnavailable =>
      '配信の条件を確かめられなかったため、保留中の発言は配信されませんでした';

  @override
  String get vcShareRejectedOther => '保留中の発言は配信されませんでした';

  @override
  String get vcNotInRoom => 'ルームに入っていません';

  @override
  String vcStreamReceiveFailed(String error) {
    return '映像を受けられません: $error';
  }

  @override
  String get vcStreamBlockedByScreenShare => '画面共有中は配信を始められません(共有をやめてから)';

  @override
  String vcStreamStartFailed(String error) {
    return '配信を始められません: $error';
  }

  @override
  String vcStreamClearFailed(String error) {
    return '配信の印を消せませんでした: $error';
  }

  @override
  String get vcScreenShareBlockedByStream => '配信中は画面共有を始められません(配信を止めてから)';

  @override
  String vcScreenShareStartFailed(String error) {
    return '画面共有を始められません: $error';
  }

  @override
  String get vcStreamUnavailable => '配信はまだ使えません(配信サーバーが未設定)';

  @override
  String vcStreamForbidden(String message) {
    return '許可されていません($message)';
  }

  @override
  String get vcTtsNotConfigured => '読み上げバックエンドが未設定です(CENTRAL_TTS_URL)';

  @override
  String get vcLoginRequired => 'RASQ アカウントにログインしてください';

  @override
  String get vcMenuShareOutsidePost => '投稿以外で共有';

  @override
  String get vcMenuShareOutsidePostFailed => '共有画面を開けませんでした';

  @override
  String vcCreateUninvite(String name) {
    return '$name の招待をやめる';
  }

  @override
  String vcCreateInvite(String name) {
    return '$name を招待';
  }

  @override
  String get vcCreateCancel => 'キャンセル';

  @override
  String get vcCreateShareAfterOn => '作成後に投稿で共有する(オン)';

  @override
  String get vcCreateShareAfter => '作成後に投稿で共有する';

  @override
  String vcCreateScheduled(String title, String when) {
    return '「$title」を $when に予約しました';
  }

  @override
  String get vcCreateScheduleInPast => '開催予定は今より後にしてください';

  @override
  String vcCreateGenresMax(int max) {
    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: 'ジャンルは $max 個までです',
    );
    return '$_temp0';
  }

  @override
  String get vcCreateTitleRequired => 'タイトルを入力してください';

  @override
  String vcCreateInviteFailed(String error) {
    return '招待を送れませんでした: $error';
  }

  @override
  String vcCreateFailed(String error) {
    return '作成できませんでした: $error';
  }

  @override
  String get vcCreateSearchAdd => '検索して追加';

  @override
  String get vcCreateHandleHint => '@handle(RASQ アカウント)';

  @override
  String vcCreateHandleNotFound(String handle) {
    return '見つかりませんでした: $handle';
  }

  @override
  String get vcCreateAddInvitee => '招待に追加';

  @override
  String get vcCreateTitleHint => 'タイトル';

  @override
  String get vcCreateInviteFollowers => 'フォロワーを招待';

  @override
  String vcCreateInviteFollowersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'フォロワーを招待($count)',
    );
    return '$_temp0';
  }

  @override
  String get vcCreateWelcomeToggle => '参加時にウェルカムメッセージを表示する';

  @override
  String get vcCreateWelcomeHint => 'ウェルカムメッセージを設定..';

  @override
  String vcCreateGenresLabel(int max) {
    String _temp0 = intl.Intl.pluralLogic(
      max,
      locale: localeName,
      other: 'ジャンルを選定(最大 $max)',
    );
    return '$_temp0';
  }

  @override
  String get vcCreateGenreHint => 'ジャンルを入力';

  @override
  String get vcCreateGenreAdd => 'ジャンルを追加';

  @override
  String get vcCreateSchedule => '開催を予約する';

  @override
  String get vcCreateScheduleCaption => '予約中は、あなたが入るまで他の人は入れません。';

  @override
  String get vcCreateScheduleCaptionDetail =>
      '予約中はあなた(とモデレーター)が入るまで他の人は参加できません。近日開催の節と共有リンクから開始通知を登録できます。';

  @override
  String get vcCreateSummaryHint => 'ざっくり要約(任意。空なら自動で作ります)';

  @override
  String get vcCreateMicAfterCreate => 'マイク(作成後に切替)';

  @override
  String get vcCreateScheduleButton => '予約';

  @override
  String get vcCreateButton => '作成';

  @override
  String get vcRoomHostPresent => '参加中';

  @override
  String get vcRoomHostBeforeStart => '開催前';

  @override
  String get vcRoomHostAbsent => '不在';

  @override
  String vcRoomMembersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 人が参加しています',
    );
    return '$_temp0';
  }

  @override
  String get vcRoomMembersHostOnly => 'ホストのほかには、まだ誰もいません';

  @override
  String get vcRoomMembersNone => 'まだ誰もいません';

  @override
  String vcRoomMembersRest(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '他$count人',
    );
    return '$_temp0';
  }

  @override
  String get vcRoomScreenShown => '共有枠に表示中';

  @override
  String get vcRoomScreenShow => '画面共有を表示';

  @override
  String vcRoomNotYet(String what) {
    return '$what は準備中です';
  }

  @override
  String get vcRoomDeviceSettingsTitle => 'ASTell の設定(この端末)';

  @override
  String get vcRoomEditBar => '下段のボタンの並びを編集';

  @override
  String get vcRoomEditBarSubtitle => '並べ替え / 表示 / 非表示 / プラグインのボタンを追加';

  @override
  String get vcRoomAutoShareLabel => 'チャットの内容を自動で共有欄に出す(ピン留めしなくても)';

  @override
  String get vcRoomShareStyleLabel => '共有欄の表示';

  @override
  String get vcRoomAutoPlayLabel => '自動再生';

  @override
  String get vcRoomAutoPlayScreen => '画面共有が始まったら共有枠に出す';

  @override
  String get vcRoomHoldMusicLabel => '保留音';

  @override
  String get vcRoomHoldMusicDevice => '保留音を鳴らす(この端末)';

  @override
  String get vcRoomHoldMusicSourceLabel => '保留音の音源';

  @override
  String get vcRoomHoldMusicSourceAstronomies =>
      'We：Astronomies on the Blue Planet';

  @override
  String get vcRoomHoldMusicSourceClassic => '保留音';

  @override
  String get vcRoomHoldMusicVolume => '保留音の音量';

  @override
  String vcRoomHoldMusicVolumeValue(int percent) {
    return '$percent%';
  }

  @override
  String get vcRoomDeviceSettingsCaption =>
      'ルームの設定は、参加後にルームの歯車から変更できます(オーナーのみ)。';

  @override
  String get vcRoomDeviceSettingsCaptionDetail =>
      'ルームごとの設定(参加できる人・読み上げなど)は、参加してからルームの歯車で変えられます(オーナー)。';

  @override
  String get vcRoomClose => '閉じる';

  @override
  String get vcRoomShare => '共有';

  @override
  String get vcRoomHost => 'ホスト';

  @override
  String get vcRoomMembers => '参加メンバー';

  @override
  String get vcRoomLocked => '運営により新しい入室が止められています。';

  @override
  String get vcRoomLockedDetail => '運営により新規入室が停止されています(D-151)。';

  @override
  String get vcRoomRemindOn => '開始を通知します';

  @override
  String get vcRoomWaitForHost => 'ホストが始めるまで参加できません';

  @override
  String get vcRoomRemindOff => '通知を解除';

  @override
  String get vcRoomSummary => 'ざっくり要約';

  @override
  String get vcRoomSummaryPrivate => 'このルームはざっくり要約を公開していません。';

  @override
  String vcRoomWelcome(String message) {
    return 'ようこそ: $message';
  }

  @override
  String get vcRoomMicAfterJoin => 'マイク(参加後に切替)';

  @override
  String get vcRoomCaptions => '字幕';

  @override
  String get vcRoomJoin => '参加';

  @override
  String get vcRoomSettings => '設定';

  @override
  String get vcRoomTabHome => 'ホーム';

  @override
  String get vcRoomTabChat => 'チャット';

  @override
  String get vcRoomTabToc => '目次';

  @override
  String get vcRoomTabRoom => 'ルーム';

  @override
  String get vcRoomLeft => '退出しました';

  @override
  String get vcRoomLeave => '退出';

  @override
  String get vcRoomStreamingScreen => '画面を配信しています';

  @override
  String get vcRoomStreamingCamera => 'カメラで配信しています';

  @override
  String get vcRoomStopSharing => '共有をやめる';

  @override
  String get vcRoomStopStream => '配信を止める';

  @override
  String get vcRoomSpeakerUnmute => 'スピーカーミュート解除';

  @override
  String get vcRoomSpeakerMute => 'スピーカーミュート';

  @override
  String get vcRoomMutedByModerator => 'モデレーターにミュートされています';

  @override
  String get vcRoomMicOpening => 'マイクを準備中(押すとやめる)';

  @override
  String get vcRoomMicOff => 'マイクオフ';

  @override
  String get vcRoomMicOn => 'マイクオン';

  @override
  String get vcRoomScreenShareOff => '画面共有オフ';

  @override
  String get vcRoomFullscreen => '全画面';

  @override
  String get vcRoomCaptionsOff => '字幕オフ';

  @override
  String get vcRoomCaptionsOn => '字幕オン';

  @override
  String get vcRoomShareAsLinkLimited => '公開範囲が限定された投稿なので、リンクとして共有します';

  @override
  String vcRoomShareAsLinkFailed(String error) {
    return '投稿を取れなかったのでリンクとして共有します: $error';
  }

  @override
  String vcRoomPickFileFailed(String error) {
    return 'ファイルを選択できませんでした: $error';
  }

  @override
  String get vcRoomDropHint => '離すとルームに共有します';

  @override
  String get vcRoomStream => '配信';

  @override
  String vcRoomLiveCardTitle(String kind, String title) {
    return '$kind: $title';
  }

  @override
  String vcRoomPeerScreen(String name) {
    return '$name の画面';
  }

  @override
  String vcRoomPeerScreenTitled(String name, String title) {
    return '$name の画面 — $title';
  }

  @override
  String get vcRoomAllShares => 'すべての共有';

  @override
  String get vcRoomSettingsTitle => 'ASTell の設定';

  @override
  String get vcRoomModerationLabel => 'モデレーション(オーナー)';

  @override
  String get vcRoomJoinPolicyLabel => '参加できる人';

  @override
  String get vcRoomSharePolicyLabel => '共有(チャットへの投稿)できる人';

  @override
  String vcRoomModeratorsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'モデレーター($count)— メンバーの「…」から追加',
    );
    return '$_temp0';
  }

  @override
  String get vcRoomRemoveModerator => 'モデレーターを外す';

  @override
  String get vcRoomTendencyLabel => '発信傾向';

  @override
  String get vcRoomTendencyFilter => '荒らしの入室を断る(試験中)';

  @override
  String get vcRoomTendencyCaption => 'オンにすると、敵対的と判定された人は入れません。判定はまだ仮のものです。';

  @override
  String get vcRoomTendencyCaptionDetail =>
      '本命は rasq-judge の GoEmotion(発信の感情傾向)で、学習が要るので今はサーバーのダミー判定(表示名に hostile / 荒らし を含む人だけ敵対的)。オンにすると敵対的と判定された人は入室できません。メンバー行の「…」から判定結果を見られます。';

  @override
  String get vcRoomHostStreamLabel => '配信(ホスト)';

  @override
  String get vcRoomStreamCamera => 'カメラで配信する';

  @override
  String get vcRoomStreamScreen => '画面を配信する';

  @override
  String get vcRoomStreamScreenIos => 'iPhone / iPad はこのアプリの画面だけ(ほかのアプリは映りません)';

  @override
  String get vcRoomHostStreamCaption => '映像と声を配信します。通話に入りきらない人も配信で聞けます。';

  @override
  String vcRoomHostStreamCaptionDetail(int cap) {
    return '映像とマイクを配信サーバー(LiveKit)に上げます。参加者は通話の声のまま映像を見られ、通話に入りきらない人($cap 人目より後)は配信であなたの声を聞きます。';
  }

  @override
  String get vcRoomHoldMusicRoom => 'このルームで保留音を許す(オーナー)';

  @override
  String get vcRoomHoldMusicCaption => '開始を待つ間や、しばらく誰も話さないときに鳴ります。';

  @override
  String vcRoomHoldMusicCaptionDetail(int minutes) {
    return '開催予約の開始を待っている間と、全員がマイクを下ろして(画面共有 / 配信も無く)チャットが $minutes 分以上流れていない間に鳴ります。誰かが話し始めるか、チャットが流れると止まります。';
  }

  @override
  String get vcRoomTts => '読み上げ';

  @override
  String get vcRoomTtsUnavailable => '読み上げ(使えません)';

  @override
  String vcRoomTtsDetail(String model) {
    return '読み上げ($model、プリセット音声)';
  }

  @override
  String vcRoomTtsDetailUnavailable(String model) {
    return '読み上げ($model、プリセット音声) — サーバー未設定';
  }

  @override
  String get vcRoomTtsNone => '読み上げなし';

  @override
  String get vcRoomTtsCaptionOwner => '読み上げの声はサーバーで作ります(アプリでの再生は準備中)。';

  @override
  String get vcRoomTtsCaptionGuest => '読み上げ音声はホストが選びます。';

  @override
  String get vcRoomTtsCaptionOwnerDetail =>
      'チャットと共有の読み上げは Central 側で合成します(端末での再生は今後の対応)。';

  @override
  String get vcRoomDiagnosticsLabel => '接続の状態(開発者向け)';

  @override
  String get vcRoomDiagnosticsOpen => '通話 / 配信の接続を見る';

  @override
  String get vcRoomDiagnosticsOpenSubtitle => 'ICE の状態・候補・送受信の量・受けているトラック';

  @override
  String get vcRoomDiagnosticsTitle => '接続の状態';

  @override
  String vcRoomHostStreamTitle(String name) {
    return '$name の配信';
  }

  @override
  String get vcRoomPostViewNotYet => 'この投稿の表示(対応 SNS プラグインが未導入)';

  @override
  String get vcRoomOpen => '開く';

  @override
  String get vcRoomDelete => '削除';

  @override
  String get vcRoomCopied => 'コピーしました';

  @override
  String vcRoomReportWhatShare(String headline) {
    return '共有「$headline」';
  }

  @override
  String get vcRoomPinToFrame => '共有枠に表示';

  @override
  String get vcRoomUnfollow => 'フォロー解除';

  @override
  String get vcRoomFollow => 'フォロー';

  @override
  String get vcRoomUnmute => 'ミュート解除';

  @override
  String get vcRoomModUnmute => '全員向けミュートを解除';

  @override
  String get vcRoomModMute => '全員向けにミュート';

  @override
  String get vcRoomKick => 'キック';

  @override
  String get vcRoomMakeModerator => 'モデレーターにする';

  @override
  String get vcRoomShowTendency => '発信傾向を見る(試験中)';

  @override
  String get vcRoomUnblock => 'ブロック解除';

  @override
  String get vcRoomBlock => 'ブロック';

  @override
  String get vcRoomReport => '通報';

  @override
  String vcRoomTendencyResult(String name, String source, String summary) {
    return '$name の発信傾向($source): $summary';
  }

  @override
  String vcRoomTendencyResultHostile(
    String name,
    String source,
    String summary,
  ) {
    return '$name の発信傾向($source): $summary — 敵対的';
  }

  @override
  String vcRoomUnblocked(String name) {
    return '$name のブロックを解除しました';
  }

  @override
  String vcRoomBlocked(String name) {
    return '$name をブロックしました(発言を隠し、あなたのルームには入れません)';
  }

  @override
  String vcRoomActionFailed(String error) {
    return 'できませんでした: $error';
  }

  @override
  String get vcRoomPinToShares => '共有欄にピン留め';

  @override
  String vcRoomReportWhatChat(String name) {
    return '$name の発言';
  }

  @override
  String get vcRoomShowSummary => 'プレビューにざっくり要約を表示する';

  @override
  String get vcRoomAutoGenre => 'ジャンルを自動選択する';

  @override
  String get vcRoomEditAutoGenres => '自動選択されたジャンルを編集';

  @override
  String get vcRoomGenres => 'ジャンル';

  @override
  String get vcRoomChatEmpty => '話した内容の文字起こしと、チャット・共有がここに並びます。';

  @override
  String vcRoomChatHiddenBlocked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ブロック中のユーザーの発言 $count 件を隠しています',
    );
    return '$_temp0';
  }

  @override
  String get vcRoomTyping => '入力中…';

  @override
  String get vcRoomDraft => '下書き';

  @override
  String get vcRoomTypingLabel => '入力中';

  @override
  String get vcRoomChatActions => 'チャットの操作';

  @override
  String vcRoomTocStart(String title) {
    return '開始: $title';
  }

  @override
  String vcRoomTocShared(String name, String kind, String headline) {
    return '$name が $kind を共有: $headline';
  }

  @override
  String get vcRoomTocCaption => '共有と文字起こしの区切りです。';

  @override
  String vcRoomMembersWithCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '参加メンバー($count)',
    );
    return '$_temp0';
  }

  @override
  String get vcRoomModerator => 'モデレーター';

  @override
  String get vcRoomCustomPlugins => 'カスタムプラグイン';

  @override
  String vcRoomUpdateFailed(String error) {
    return '設定を更新できませんでした: $error';
  }

  @override
  String get vcRoomShareAction => '共有する';

  @override
  String get vcRoomSendDone => '送信完了する';

  @override
  String vcRoomPeerScreenTap(String name) {
    return '$name の画面(タップで全画面)';
  }

  @override
  String get vcRoomPinnedSharesEmpty => 'ピン留めした共有がここに出ます';

  @override
  String vcRoomCompactShare(String headline) {
    return '共有: $headline';
  }

  @override
  String get vcRoomNoTranscripts => '文字起こしはまだありません';

  @override
  String get vcRoomTranscriptsDisabled => '文字起こしは無効(要約非公開)';

  @override
  String get vcRoomSharesCollapse => '共有を畳む';

  @override
  String get vcRoomSharesExpand => '共有をすべて表示';

  @override
  String vcRoomSharedByPinned(String name) {
    return '$name が共有 ・ 📌';
  }

  @override
  String vcRoomSharedByAuto(String name) {
    return '$name が共有 ・ 自動表示';
  }

  @override
  String vcRoomTranscriptMetaPinned(String name, String time) {
    return '$name ・ $time ・ 📌';
  }

  @override
  String vcRoomTranscriptMetaAuto(String name, String time) {
    return '$name ・ $time ・ 自動表示';
  }

  @override
  String get vcRoomMuted => 'ミュート中';

  @override
  String get vcRoomScreenFrameActions => '共有枠の操作';

  @override
  String vcRoomMemberSelf(String name) {
    return '$name(あなた)';
  }

  @override
  String get vcRoomForceMuted => '強制ミュート';

  @override
  String get vcRoomMemberActions => 'メンバーの操作';

  @override
  String get vcRoomDiagnosticsLogHint =>
      'ブラウザ / Xcode のログにも「astell call:」「astell stream:」で出ます。';

  @override
  String get vcRoomCopy => 'コピー';

  @override
  String vcRoomBansLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'BAN($count)— メンバー行の「…」から',
    );
    return '$_temp0';
  }

  @override
  String vcRoomBansLoadFailed(String error) {
    return 'BAN 一覧を読めませんでした: $error';
  }

  @override
  String get vcRoomUnban => 'BAN を解除';

  @override
  String vcRoomReportBody(String what) {
    return '$what を通報します。RASQ の審査で確認します。';
  }

  @override
  String get vcRoomReportNoteHint => '補足(任意)';

  @override
  String vcRoomReportFailed(String error) {
    return '通報できませんでした: $error';
  }

  @override
  String get vcRoomReportSubmit => '通報する';

  @override
  String get vcRoomReported => '通報しました。審査で確認します';

  @override
  String vcRoomLiveBy(String name, String kind) {
    return '$name が$kind中';
  }

  @override
  String webColumnBandOpenedBy(String name) {
    return '$name が開いたページ';
  }

  @override
  String webColumnBandOutside(String name) {
    return '$name の宣言の外のページ';
  }

  @override
  String get webColumnLoginApp => 'アプリ全体のログイン';

  @override
  String get webColumnLoginAccount => 'RASQ アカウントのログイン';

  @override
  String get webColumnLoginPlugin => 'このプラグインだけのログイン';

  @override
  String get webColumnLoginNotIsolated => 'アプリ全体のログイン(この端末では分けられません)';

  @override
  String get webColumnUnsupported => 'この端末では、アプリの中で Web ページを開けません';

  @override
  String webLoginStoresPruned(int count) {
    return 'Web ページのログインの置き場が上限を超えたので、古いもの $count つを消しました';
  }

  @override
  String get webLoginSettingsTitle => 'Web ページのログイン';

  @override
  String get webLoginSettingsRowSubtitle => 'プラグインが開く Web ページのログインの分け方';

  @override
  String get webLoginSettingsLead =>
      'プラグインが開く Web ページ(Web カラム)は、ここで選んだ置き場のログインで開きます。置き場はこの端末の中だけにあり、RASQ のサーバーには送りません';

  @override
  String get webLoginSafeModeTitle => 'セーフモード';

  @override
  String get webLoginSafeModeSubtitle => 'オンの間は、どのプラグインもそのプラグインだけのログインで開きます';

  @override
  String get webLoginSafeModeSupervised => '見守られている端末では、いつもオンです';

  @override
  String get webLoginScopeTitle => '分け方';

  @override
  String get webLoginScopePlugin => 'プラグインごと';

  @override
  String get webLoginScopePluginSubtitle => 'いちばん安全。プラグインごとにログインし直します';

  @override
  String get webLoginScopeAccount => 'RASQ アカウントごと';

  @override
  String get webLoginScopeAccountSubtitle =>
      '一度ログインすれば、そのアカウントのどのプラグインの Web カラムでも使えます';

  @override
  String get webLoginScopeApp => 'アプリ全体で 1 つ';

  @override
  String get webLoginScopeAppSubtitle => 'アプリの中のブラウザと同じログイン。アカウントを切り替えても変わりません';

  @override
  String get webLoginStrongNote =>
      '画面の文字を読む・入力欄に書き込むプラグインは、ここの選択に関係なく、いつもそのプラグインだけのログインで開きます';

  @override
  String webLoginStoresTitle(int count, int limit) {
    return '発行済みのログインの置き場($count / $limit)';
  }

  @override
  String get webLoginStoresEmpty => 'まだありません';

  @override
  String get webLoginStoreAccount => 'RASQ アカウントの置き場';

  @override
  String webLoginStoreSubtitle(String hosts, String date) {
    return '$hosts · 最後に使った日 $date';
  }

  @override
  String get webLoginStoreRemove => '消す';

  @override
  String get webEmbedLoading => '埋め込みを読み込んでいます…';

  @override
  String get webEmbedsTitle => '埋め込み';

  @override
  String get webEmbedsOfficialTitle => '公式の埋め込み(X・YouTube・Bluesky)';

  @override
  String get webEmbedsOfficialSubtitle =>
      'スレッドを開いたとき、投稿の中のリンクを各サービスの公式の埋め込みで出します(タイムラインには出しません)。埋め込みを読むと、見ている投稿がそのサービスに伝わります(ログインは使いません)';

  @override
  String webReadAsk(String name, String prompt) {
    return '$name がこの画面の文字を読みたがっています:『$prompt』';
  }

  @override
  String get webReadNote => '渡すのは画面の文字だけです(画像や入力欄の中身、パスワードは渡しません)';

  @override
  String get webReadAllow => '読ませる';

  @override
  String get webReadDeny => '断る';

  @override
  String get webReadNeverHere => 'このページでは聞かない';

  @override
  String webFillDone(String name, int count) {
    return '$name が $count 欄に書き込みました。中身を確かめてから送信してください';
  }

  @override
  String get webToolbarBack => '戻る';

  @override
  String get webToolbarForward => '進む';

  @override
  String get webToolbarReload => '読み込み直す';

  @override
  String get webToolbarAddressHint => 'URL か検索する言葉';

  @override
  String get webToolbarShare => '共有';

  @override
  String get webShareSemantics => 'Web ページの共有';

  @override
  String get webAppLinkConfirmTitle => 'RASQ で開きますか?';

  @override
  String webAppLinkConfirmMessage(String url) {
    return 'このページのリンクが、RASQ の画面を開こうとしています。\n$url';
  }

  @override
  String get webAppLinkConfirmOpen => '開く';

  @override
  String get webAppLinkConfirmCancel => 'やめる';
}
