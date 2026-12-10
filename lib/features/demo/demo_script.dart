import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart';
import 'package:rasq_client/features/compose/drafts_fow.dart';
import 'package:rasq_client/features/compose/emoji_picker_fow.dart';
import 'package:rasq_client/features/compose/mfm_picker_fow.dart';
import 'package:rasq_client/features/device_plans/device_plan_adjustment.dart';
import 'package:rasq_client/features/home/action_bar_edit_sheet.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_shapes.dart'
    show plusEditShapeIds;
import 'package:rasq_client/features/post/share_fow.dart';
import 'package:rasq_client/features/vc/astell_fows.dart';
import 'package:rasq_client/shell/rasq_account_fow.dart';
import 'package:sns_misskey/sns_misskey.dart' show MiAuthFlow;

enum DemoOperation {
  compose('コンポーザーを開く', composerFowId),
  quote('引用を開く', composerFowId),
  emoji('絵文字を選ぶ', emojiPickerFowId),
  markup('装飾を選ぶ', mfmPickerFowId),
  poll('投票を設定'),
  warning('閲覧注意を設定'),
  drafts('下書きを開く', composerDraftsFowId),
  preview('プレビューを開く', 'composer.preview'),
  share('共有を開く', postShareFowId),
  astell('ルームを確認', astellPreviewFowId),
  astellScheduled('予定を確認', astellPreviewFowId),
  astellCreate('ルームを作成', astellCreateFowId),
  calendar('カレンダーの予定を確認', devicePlanAdjustmentFowId),
  calendarCreate('カレンダーの予定を作成', devicePlanCreateFowId),
  accounts('アカウントを開く', rasqAccountFowId),
  notificationSettings('通知の設定を開く', 'notifications.prefs'),
  trendGenres('トレンドのジャンルを表示', 'trend.genres'),
  trendTendency('トレンドの傾向を表示', 'trend.tendency'),
  actionBar('アクションバーを編集', actionBarEditFowId),
  threadInPane('右カラムでスレッドを開く'),
  authorInPane('右カラムで投稿者を開く'),
  paneHistory('右カラムの履歴を表示', 'thirdColumn.back'),
  backToTimeline('履歴からタイムラインに戻る'),
  avatarPreview('アイコンを長押し', 'accountPreview'),
  plusEditTools('PlusEdit の道具を表示'),
  plusEditShape('PlusEdit に図形を追加'),
  press('操作'),
  longPress('長押し'),
  back('戻る'),
  choose('選択'),
  radio('選択'),
  permission('権限の説明を表示'),
  scrollToEnd('最後までスクロール'),
  close('FOW を閉じる');

  const DemoOperation(this.label, [this.overlayId]);
  final String label;
  final String? overlayId;
}

class DemoCue {
  const DemoCue(this.second, this.operation)
    : target = null,
      stage = null,
      expectedLocation = null;

  const DemoCue.press(
    this.second,
    this.target,
    this.stage, {
    this.expectedLocation,
  }) : operation = DemoOperation.press;

  const DemoCue.longPress(this.second, this.target, this.stage)
    : operation = DemoOperation.longPress,
      expectedLocation = null;

  const DemoCue.back(this.second, this.expectedLocation, this.stage)
    : operation = DemoOperation.back,
      target = null;

  const DemoCue.choose(this.second, String menu, int index, this.stage)
    : target = 'dropdown.$menu.$index',
      operation = DemoOperation.choose,
      expectedLocation = null;

  const DemoCue.radio(this.second, this.target, this.stage)
    : operation = DemoOperation.radio,
      expectedLocation = null;

  const DemoCue.permission(this.second, String scope)
    : target = scope,
      stage = '権限の説明を表示 · $scope',
      operation = DemoOperation.permission,
      expectedLocation = null;

  const DemoCue.scrollToEnd(this.second, this.target, this.stage)
    : operation = DemoOperation.scrollToEnd,
      expectedLocation = null;

  final int second;
  final DemoOperation operation;
  final String? target;
  final String? stage;
  final String? expectedLocation;
  String get label => stage ?? operation.label;
  Duration get at => Duration(seconds: second);
}

class DemoScene {
  const DemoScene(
    this.location,
    this.seconds,
    this.label, [
    this.cues = const [],
  ]);

  final String location;
  final int seconds;
  final String label;
  final List<DemoCue> cues;
  Duration get duration => Duration(seconds: seconds);
}

final recordingScenes = <DemoScene>[
  const DemoScene(Routes.home, 12, 'アカウントを表示', [
    DemoCue(1, DemoOperation.accounts),
    DemoCue(10, DemoOperation.close),
  ]),
  const DemoScene(Routes.home, 14, 'タイムラインのヘッダーと一時変更', [
    DemoCue.press(1, 'home.header.collapse', 'タイムラインのヘッダーをたたむ'),
    DemoCue.press(3, 'home.header.expand', 'ヘッダーを表示する'),
    DemoCue.press(5, 'home.timeline.tabs', '選択中のタブからタイムラインの一時変更を開く'),
    DemoCue.press(7, 'tl.temp.search', 'タイムライン検索の条件を開く'),
    DemoCue.press(8, 'tl.temp.search.fuzzy', 'タイムラインの近似検索を入れる'),
    DemoCue.press(9, 'tl.temp.search.fuzzy', 'タイムラインの近似検索を切る'),
    DemoCue.press(10, 'tl.temp.search', 'タイムライン検索の条件をたたむ'),
  ]),
  const DemoScene(Routes.home, 31, 'コンポーザーの投稿先・公開範囲・リアクション', [
    DemoCue(1, DemoOperation.compose),
    DemoCue.press(2, 'composer.pill.sns', '投稿先を開く'),
    DemoCue.press(4, 'composer.pill.sns', '投稿先をたたむ'),
    DemoCue.press(5, 'composer.visibility.menu', '公開範囲を開く'),
    DemoCue.choose(7, 'composer.visibility', 1, 'ホームに公開'),
    DemoCue.press(9, 'composer.visibility.menu', '公開範囲を開く'),
    DemoCue.choose(10, 'composer.visibility', 2, 'フォロワーに公開'),
    DemoCue.press(12, 'composer.visibility.menu', '公開範囲を開く'),
    DemoCue.choose(13, 'composer.visibility', 0, '公開する'),
    DemoCue.press(15, 'composer.reaction.menu', 'リアクションの受け入れ設定を開く'),
    DemoCue.choose(16, 'composer.reaction', 1, 'いいねのみ'),
    DemoCue.press(18, 'composer.reaction.menu', 'リアクションの受け入れ設定を開く'),
    DemoCue.choose(19, 'composer.reaction', 2, 'リモートはいいねのみ'),
    DemoCue.press(21, 'composer.reaction.menu', 'リアクションの受け入れ設定を開く'),
    DemoCue.choose(22, 'composer.reaction', 3, 'センシティブなリアクションを除く'),
    DemoCue.press(24, 'composer.reaction.menu', 'リアクションの受け入れ設定を開く'),
    DemoCue.choose(25, 'composer.reaction', 4, 'ローカルとリモートで受け入れを分ける'),
    DemoCue.press(27, 'composer.reaction.menu', 'リアクションの受け入れ設定を開く'),
    DemoCue.choose(28, 'composer.reaction', 0, 'すべてのリアクションを受け入れる'),
  ]),
  const DemoScene(Routes.home, 14, '投稿先メニューからカスタマイズを開く', [
    DemoCue(1, DemoOperation.compose),
    DemoCue.press(3, 'composer.pill.sns', '投稿先を開く'),
    DemoCue.press(
      5,
      'composer.target.customize',
      '投稿先のカスタマイズを開く',
      expectedLocation: Routes.composerConfig,
    ),
    DemoCue.back(10, Routes.home, 'コンポーザーに戻る'),
  ]),
  const DemoScene(Routes.home, 26, 'コンポーザーを操作', [
    DemoCue(1, DemoOperation.compose),
    DemoCue(5, DemoOperation.emoji),
    DemoCue(10, DemoOperation.close),
    DemoCue(12, DemoOperation.markup),
    DemoCue(17, DemoOperation.close),
    DemoCue(19, DemoOperation.warning),
    DemoCue(21, DemoOperation.preview),
    DemoCue(24, DemoOperation.close),
  ]),
  const DemoScene(Routes.home, 20, '投票と下書きを表示', [
    DemoCue(1, DemoOperation.compose),
    DemoCue(3, DemoOperation.poll),
    DemoCue.press(4, 'composer.poll.timed', '投票に期限を設定する'),
    DemoCue.press(6, 'composer.poll.timed', '投票の期限設定をたたむ'),
    DemoCue(7, DemoOperation.preview),
    DemoCue(12, DemoOperation.close),
    DemoCue(14, DemoOperation.drafts),
    DemoCue(18, DemoOperation.close),
  ]),
  const DemoScene('/post/p1', 14, '投稿を共有', [
    DemoCue(2, DemoOperation.share),
    DemoCue(12, DemoOperation.close),
  ]),
  const DemoScene(Routes.home, 16, '引用を作成', [
    DemoCue(1, DemoOperation.quote),
    DemoCue(7, DemoOperation.preview),
    DemoCue(13, DemoOperation.close),
  ]),
  const DemoScene('/user/demo-author', 9, '投稿者のプロフィールを表示'),
  const DemoScene(Routes.home, 22, 'タイムラインのカラムを操作', [
    DemoCue(2, DemoOperation.avatarPreview),
    DemoCue(6, DemoOperation.close),
    DemoCue(8, DemoOperation.threadInPane),
    DemoCue(12, DemoOperation.authorInPane),
    DemoCue(16, DemoOperation.paneHistory),
    DemoCue(19, DemoOperation.backToTimeline),
  ]),
  const DemoScene(Routes.plusEdit, 34, 'PlusEdit の道具とシーン設定を操作', [
    DemoCue(2, DemoOperation.plusEditTools),
    DemoCue(5, DemoOperation.plusEditShape),
    DemoCue.press(7, 'exedit.tools.close', 'オブジェクトの道具をたたむ'),
    DemoCue.press(9, 'exedit.genre.scene', 'シーンの道具を開く'),
    DemoCue.press(10, 'exedit.blur', 'シーンのぼかしを開く'),
    DemoCue.choose(11, 'exedit.blur.menu', 1, 'ぼかしを 2 に設定'),
    DemoCue.press(12, 'exedit.blur', 'シーンのぼかしを開く'),
    DemoCue.choose(13, 'exedit.blur.menu', 2, 'ぼかしを 5 に設定'),
    DemoCue.press(14, 'exedit.blur', 'シーンのぼかしを開く'),
    DemoCue.choose(15, 'exedit.blur.menu', 3, 'ぼかしを 10 に設定'),
    DemoCue.press(16, 'exedit.blur', 'シーンのぼかしを開く'),
    DemoCue.choose(17, 'exedit.blur.menu', 0, 'シーンのぼかしを切る'),
    DemoCue.press(18, 'exedit.fps', 'フレームレートを開く'),
    DemoCue.choose(19, 'exedit.fps.menu', 0, '24 fps を選ぶ'),
    DemoCue.press(20, 'exedit.fps', 'フレームレートを開く'),
    DemoCue.choose(21, 'exedit.fps.menu', 2, '60 fps を選ぶ'),
    DemoCue.press(22, 'exedit.fps', 'フレームレートを開く'),
    DemoCue.choose(23, 'exedit.fps.menu', 1, '30 fps を選ぶ'),
    DemoCue.press(24, 'exedit.tools.close', 'シーンの道具をたたむ'),
    DemoCue.press(25, 'exedit.genre.view', '表示の道具を開く'),
    DemoCue.press(26, 'exedit.zoomIn', 'タイムラインの表示を拡大する'),
    DemoCue.press(27, 'exedit.zoomOut', 'タイムラインの表示を縮小する'),
    DemoCue.press(28, 'exedit.tools.close', '表示の道具をたたむ'),
    DemoCue.press(29, 'exedit.genre.media', 'メディアの道具を開く'),
    DemoCue.press(31, 'exedit.tools.close', 'メディアの道具をたたむ'),
  ]),
  const DemoScene(Routes.home, 3, 'ホームに戻る'),
  DemoScene(
    Routes.plusEdit,
    plusEditShapeIds.length * 2 + 12,
    'PlusEdit の図形の種類を切り替える',
    [
      const DemoCue(1, DemoOperation.plusEditTools),
      const DemoCue(3, DemoOperation.plusEditShape),
      const DemoCue.press(5, 'exedit.object.*', '追加した図形の設定を開く'),
      for (final (index, shape) in plusEditShapeIds.indexed)
        DemoCue.press(
          index * 2 + 7,
          'exedit.shapeType.$shape',
          'PlusEdit の図形を選ぶ · $shape',
        ),
    ],
  ),
  const DemoScene('/post/p2', 33, 'スレッドの並び替えと表示内容を切り替える', [
    DemoCue.press(2, 'thread.section.bar', 'スレッドの並び替えを開く'),
    DemoCue.choose(3, 'sort.thread', 0, '関連順を選ぶ'),
    DemoCue.press(5, 'thread.section.bar', 'スレッドの並び替えを開く'),
    DemoCue.choose(6, 'sort.thread', 1, 'リアクション数順を選ぶ'),
    DemoCue.press(8, 'thread.section.bar', 'スレッドの並び替えを開く'),
    DemoCue.choose(9, 'sort.thread', 2, 'キーワード順を選ぶ'),
    DemoCue.press(11, 'thread.section.bar', 'スレッドの並び替えを開く'),
    DemoCue.choose(12, 'sort.thread', 3, '既定の並び順に戻る'),
    DemoCue.longPress(14, 'thread.section.bar', 'スレッドの表示内容を開く'),
    DemoCue.choose(15, 'thread.mode', 0, 'リノートを表示する'),
    DemoCue.longPress(17, 'thread.section.bar', 'スレッドの表示内容を開く'),
    DemoCue.choose(18, 'thread.mode', 2, 'リアクションを表示する'),
    DemoCue.longPress(20, 'thread.section.bar', 'スレッドの表示内容を開く'),
    DemoCue.choose(21, 'thread.mode', 3, '引用を表示する'),
    DemoCue.longPress(24, 'thread.section.bar', 'スレッドの表示内容を開く'),
    DemoCue.choose(25, 'thread.mode', 1, '返信を表示する'),
  ]),
  const DemoScene(Routes.notifications, 13, '通知を表示', [
    DemoCue(2, DemoOperation.notificationSettings),
    DemoCue(11, DemoOperation.close),
  ]),
  const DemoScene(Routes.dm, 8, 'メッセージを表示'),
  const DemoScene(Routes.vc, 23, 'ASTell のルームと端末の設定を表示', [
    DemoCue(2, DemoOperation.astell),
    DemoCue.press(4, 'astell.prejoin.settings', 'ルームの端末設定を開く'),
    DemoCue.press(6, 'astell.shares.style.list', '共有を一覧表示にする'),
    DemoCue.press(8, 'astell.shares.style.cards', '共有をカード表示にする'),
    DemoCue.scrollToEnd(10, 'astell.device.settings', '保留音の選択肢までスクロールする'),
    DemoCue.press(12, 'astell.holdMusic.source.classic', '保留音を選ぶ'),
    DemoCue.press(15, 'astell.holdMusic.source.astronomies', '開催のチャイムと同じ音源を選ぶ'),
    DemoCue(18, DemoOperation.close),
    DemoCue(21, DemoOperation.close),
  ]),
  const DemoScene(Routes.vc, 15, 'ASTell の予定を表示', [
    DemoCue(2, DemoOperation.astellScheduled),
    DemoCue(13, DemoOperation.close),
  ]),
  const DemoScene(Routes.vc, 17, 'ASTell のルームを作成', [
    DemoCue(2, DemoOperation.astellCreate),
    DemoCue(14, DemoOperation.close),
  ]),
  const DemoScene(Routes.bookmarks, 10, 'ブックマークを表示'),
  const DemoScene(Routes.devicePlans, 18, 'カレンダーの表示形式を切り替える', [
    DemoCue.press(1, 'devicePlans.view.*', '週と日の表示からメニューを開く'),
    DemoCue.choose(2, 'devicePlans.views', 1, '日だけを表示する'),
    DemoCue.press(4, 'devicePlans.view.*', '日の表示からメニューを開く'),
    DemoCue.choose(5, 'devicePlans.views', 2, '数か月のカレンダーを開く'),
    DemoCue.press(8, 'devicePlans.monthView.menu', '数か月の表示からメニューを開く'),
    DemoCue.choose(9, 'devicePlans.views', 2, '数か月の表示を選ぶ'),
    DemoCue.press(11, 'devicePlans.monthView.menu', '数か月の表示からメニューを開く'),
    DemoCue.choose(12, 'devicePlans.views', 0, '週と日の表示に戻る'),
  ]),
  const DemoScene(Routes.devicePlans, 18, 'カレンダーの予定を表示', [
    DemoCue(2, DemoOperation.calendar),
    DemoCue(15, DemoOperation.close),
  ]),
  const DemoScene(Routes.devicePlans, 16, 'カレンダーの予定を作成', [
    DemoCue(2, DemoOperation.calendarCreate),
    DemoCue(14, DemoOperation.close),
  ]),
  const DemoScene(Routes.search, 20, 'トレンドを表示', [
    DemoCue(2, DemoOperation.trendGenres),
    DemoCue(8, DemoOperation.close),
    DemoCue(10, DemoOperation.trendTendency),
    DemoCue(18, DemoOperation.close),
  ]),
  const DemoScene(Routes.search, 31, '検索の並び順と期間を切り替える', [
    DemoCue.press(1, 'search.filter', '検索の条件を開く'),
    DemoCue.press(3, 'search.filter.sort', '並び替えを開く'),
    DemoCue.choose(4, 'search.sort', 1, '新しい順を選ぶ'),
    DemoCue.press(6, 'search.filter.sort', '並び替えを開く'),
    DemoCue.choose(7, 'search.sort', 2, '古い順を選ぶ'),
    DemoCue.press(9, 'search.filter.sort', '並び替えを開く'),
    DemoCue.choose(10, 'search.sort', 3, 'リアクション数順を選ぶ'),
    DemoCue.press(12, 'search.filter.sort', '並び替えを開く'),
    DemoCue.choose(13, 'search.sort', 0, '関連順に戻る'),
    DemoCue.press(15, 'search.filter.period', '検索期間を開く'),
    DemoCue.choose(16, 'search.period', 1, '過去 24 時間を選ぶ'),
    DemoCue.press(18, 'search.filter.period', '検索期間を開く'),
    DemoCue.choose(19, 'search.period', 2, '過去 1 週間を選ぶ'),
    DemoCue.press(21, 'search.filter.period', '検索期間を開く'),
    DemoCue.choose(22, 'search.period', 3, '過去 1 か月を選ぶ'),
    DemoCue.press(24, 'search.filter.period', '検索期間を開く'),
    DemoCue.choose(25, 'search.period', 0, 'すべての期間に戻る'),
    DemoCue.press(27, 'search.filter', '検索の条件をたたむ'),
  ]),
  const DemoScene(Routes.snsDiscoverContent, 12, 'コンテンツ検索を表示'),
  const DemoScene(Routes.snsDiscoverPeople, 9, 'アカウント検索を表示'),
  const DemoScene(Routes.snsDiscoverQr, 9, 'QR 検索を表示'),
  const DemoScene(Routes.settings, 14, '設定のアカウント選択と検索を表示', [
    DemoCue.press(1, 'settings.search', '設定検索の条件を開く'),
    DemoCue.press(4, 'settings.search', '設定検索の条件をたたむ'),
    DemoCue.press(7, 'settings.accountPicker', '設定する RASQ アカウントを開く'),
    DemoCue(11, DemoOperation.close),
  ]),
  const DemoScene('/settings/section/appearance', 17, '外観の設定を操作', [
    DemoCue(2, DemoOperation.actionBar),
    DemoCue(15, DemoOperation.close),
  ]),
  const DemoScene(Routes.settingsColumns, 13, 'カラムの幅の選択肢を試す', [
    DemoCue.press(1, 'columns.split.even', '等幅を選ぶ'),
    DemoCue.press(3, 'columns.split.threeFive', '3:5 を選ぶ'),
    DemoCue.press(5, 'columns.split.smallFixed', '小型カラムを固定する'),
    DemoCue.press(7, 'columns.split.largeFixed', '大型カラムを固定する'),
    DemoCue.press(9, 'columns.split.twoThree', '2:3 を選ぶ'),
  ]),
  const DemoScene('/settings/section/sns', 12, 'SNS の設定を表示', [
    DemoCue(2, DemoOperation.accounts),
    DemoCue(10, DemoOperation.close),
  ]),
  const DemoScene('/settings/dsl/sns.account', 10, 'SNS のアカウント設定を表示'),
  const DemoScene('/settings/dsl/sns.timeline', 8, 'SNS のタイムライン設定を表示'),
  const DemoScene('/settings/dsl/sns.safety', 12, 'SNS の閲覧注意メディアの設定を試す', [
    DemoCue.radio(2, 'show', 'そのまま表示する'),
    DemoCue.radio(5, 'hide', '非表示にする'),
    DemoCue.radio(8, 'blur', 'ぼかして表示する'),
  ]),
  DemoScene(
    '/settings/dsl/sns.security',
    MiAuthFlow.defaultPermissions.length * 4 + 2,
    'SNS の権限説明を表示',
    [
      for (final (index, scope) in MiAuthFlow.defaultPermissions.indexed) ...[
        DemoCue.permission(index * 4 + 1, scope),
        DemoCue(index * 4 + 3, DemoOperation.close),
      ],
    ],
  ),
  const DemoScene('/settings/composer', 13, '投稿の既定公開範囲を試す', [
    DemoCue.press(2, 'composerPrefs.defaultVisibility.public', '公開を選ぶ'),
    DemoCue.press(4, 'composerPrefs.defaultVisibility.home', 'ホームを選ぶ'),
    DemoCue.press(6, 'composerPrefs.defaultVisibility.followers', 'フォロワーを選ぶ'),
    DemoCue.press(8, 'composerPrefs.defaultVisibility.last', '前回の値を使う'),
  ]),
  const DemoScene('/settings/section/astell', 9, 'ASTell の設定を表示'),
  const DemoScene('/settings/section/notifications', 12, '通知の設定を表示', [
    DemoCue(2, DemoOperation.notificationSettings),
    DemoCue(10, DemoOperation.close),
  ]),
  const DemoScene('/settings/section/about', 9, 'RASQ についてを表示'),
  const DemoScene(Routes.settingsLegal, 8, '利用規約を表示'),
  const DemoScene(Routes.home, 0, 'デモが完了しました'),
];
