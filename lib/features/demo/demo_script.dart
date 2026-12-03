import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart';
import 'package:rasq_client/features/compose/drafts_fow.dart';
import 'package:rasq_client/features/compose/emoji_picker_fow.dart';
import 'package:rasq_client/features/compose/mfm_picker_fow.dart';
import 'package:rasq_client/features/device_plans/device_plan_adjustment.dart';
import 'package:rasq_client/features/home/action_bar_edit_sheet.dart';
import 'package:rasq_client/features/post/share_fow.dart';
import 'package:rasq_client/features/vc/astell_fows.dart';
import 'package:rasq_client/shell/rasq_account_fow.dart';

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
  exEditTools('ExEdit の道具を表示'),
  exEditShape('ExEdit に図形を追加'),
  expand('FOW を広げる'),
  close('FOW を閉じる');

  const DemoOperation(this.label, [this.overlayId]);
  final String label;
  final String? overlayId;
}

class DemoCue {
  const DemoCue(this.second, this.operation);

  final int second;
  final DemoOperation operation;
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

const recordingScenes = <DemoScene>[
  DemoScene(Routes.home, 12, 'アカウントを表示', [
    DemoCue(1, DemoOperation.accounts),
    DemoCue(5, DemoOperation.expand),
    DemoCue(10, DemoOperation.close),
  ]),
  DemoScene(Routes.home, 26, 'コンポーザーを操作', [
    DemoCue(1, DemoOperation.compose),
    DemoCue(3, DemoOperation.expand),
    DemoCue(5, DemoOperation.emoji),
    DemoCue(10, DemoOperation.close),
    DemoCue(12, DemoOperation.markup),
    DemoCue(17, DemoOperation.close),
    DemoCue(19, DemoOperation.warning),
    DemoCue(21, DemoOperation.preview),
    DemoCue(24, DemoOperation.close),
  ]),
  DemoScene(Routes.home, 20, '投票と下書きを表示', [
    DemoCue(1, DemoOperation.compose),
    DemoCue(3, DemoOperation.poll),
    DemoCue(7, DemoOperation.preview),
    DemoCue(12, DemoOperation.close),
    DemoCue(14, DemoOperation.drafts),
    DemoCue(18, DemoOperation.close),
  ]),
  DemoScene('/post/p1', 14, '投稿を共有', [
    DemoCue(2, DemoOperation.share),
    DemoCue(6, DemoOperation.expand),
    DemoCue(12, DemoOperation.close),
  ]),
  DemoScene(Routes.home, 16, '引用を作成', [
    DemoCue(1, DemoOperation.quote),
    DemoCue(4, DemoOperation.expand),
    DemoCue(7, DemoOperation.preview),
    DemoCue(13, DemoOperation.close),
  ]),
  DemoScene('/user/demo-author', 9, '投稿者のプロフィールを表示'),
  DemoScene(Routes.home, 22, 'タイムラインのカラムを操作', [
    DemoCue(2, DemoOperation.avatarPreview),
    DemoCue(6, DemoOperation.close),
    DemoCue(8, DemoOperation.threadInPane),
    DemoCue(12, DemoOperation.authorInPane),
    DemoCue(16, DemoOperation.paneHistory),
    DemoCue(19, DemoOperation.backToTimeline),
  ]),
  DemoScene(Routes.exEdit, 12, 'ExEdit を操作', [
    DemoCue(2, DemoOperation.exEditTools),
    DemoCue(5, DemoOperation.exEditShape),
  ]),
  DemoScene('/post/p2', 9, '投稿の詳細を表示'),
  DemoScene(Routes.notifications, 13, '通知を表示', [
    DemoCue(2, DemoOperation.notificationSettings),
    DemoCue(11, DemoOperation.close),
  ]),
  DemoScene(Routes.dm, 8, 'メッセージを表示'),
  DemoScene(Routes.vc, 14, 'ASTell のルームを表示', [
    DemoCue(2, DemoOperation.astell),
    DemoCue(6, DemoOperation.expand),
    DemoCue(12, DemoOperation.close),
  ]),
  DemoScene(Routes.vc, 15, 'ASTell の予定を表示', [
    DemoCue(2, DemoOperation.astellScheduled),
    DemoCue(7, DemoOperation.expand),
    DemoCue(13, DemoOperation.close),
  ]),
  DemoScene(Routes.vc, 17, 'ASTell のルームを作成', [
    DemoCue(2, DemoOperation.astellCreate),
    DemoCue(7, DemoOperation.expand),
    DemoCue(14, DemoOperation.close),
  ]),
  DemoScene(Routes.bookmarks, 10, 'ブックマークを表示'),
  DemoScene(Routes.devicePlans, 18, 'カレンダーの予定を表示', [
    DemoCue(2, DemoOperation.calendar),
    DemoCue(7, DemoOperation.expand),
    DemoCue(15, DemoOperation.close),
  ]),
  DemoScene(Routes.devicePlans, 16, 'カレンダーの予定を作成', [
    DemoCue(2, DemoOperation.calendarCreate),
    DemoCue(7, DemoOperation.expand),
    DemoCue(14, DemoOperation.close),
  ]),
  DemoScene(Routes.search, 20, 'トレンドを表示', [
    DemoCue(2, DemoOperation.trendGenres),
    DemoCue(8, DemoOperation.close),
    DemoCue(10, DemoOperation.trendTendency),
    DemoCue(18, DemoOperation.close),
  ]),
  DemoScene(Routes.snsDiscoverContent, 12, 'コンテンツ検索を表示'),
  DemoScene(Routes.snsDiscoverPeople, 9, 'アカウント検索を表示'),
  DemoScene(Routes.snsDiscoverQr, 9, 'QR 検索を表示'),
  DemoScene(Routes.settings, 9, '設定を表示'),
  DemoScene('/settings/section/appearance', 17, '外観の設定を操作', [
    DemoCue(2, DemoOperation.actionBar),
    DemoCue(7, DemoOperation.expand),
    DemoCue(15, DemoOperation.close),
  ]),
  DemoScene(Routes.settingsColumns, 10, 'カラムの設定を表示'),
  DemoScene('/settings/section/sns', 12, 'SNS の設定を表示', [
    DemoCue(2, DemoOperation.accounts),
    DemoCue(10, DemoOperation.close),
  ]),
  DemoScene('/settings/dsl/sns.account', 10, 'SNS のアカウント設定を表示'),
  DemoScene('/settings/dsl/sns.timeline', 8, 'SNS のタイムライン設定を表示'),
  DemoScene('/settings/composer', 11, 'コンポーザーの設定を表示'),
  DemoScene('/settings/section/astell', 9, 'ASTell の設定を表示'),
  DemoScene('/settings/section/notifications', 12, '通知の設定を表示', [
    DemoCue(2, DemoOperation.notificationSettings),
    DemoCue(10, DemoOperation.close),
  ]),
  DemoScene('/settings/section/about', 9, 'RASQ についてを表示'),
  DemoScene(Routes.settingsLegal, 8, '利用規約を表示'),
  DemoScene(Routes.home, 0, 'デモが完了しました'),
];
