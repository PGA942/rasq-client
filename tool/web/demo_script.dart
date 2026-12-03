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
  compose(composerFowId),
  quote(composerFowId),
  emoji(emojiPickerFowId),
  markup(mfmPickerFowId),
  poll(),
  warning(),
  drafts(composerDraftsFowId),
  preview('composer.preview'),
  share(postShareFowId),
  astell(astellPreviewFowId),
  astellScheduled(astellPreviewFowId),
  astellCreate(astellCreateFowId),
  calendar(devicePlanAdjustmentFowId),
  calendarCreate(devicePlanCreateFowId),
  accounts(rasqAccountFowId),
  notificationSettings('notifications.prefs'),
  trendGenres('trend.genres'),
  trendTendency('trend.tendency'),
  actionBar(actionBarEditFowId),
  threadInPane(),
  authorInPane(),
  paneHistory('thirdColumn.back'),
  backToTimeline(),
  avatarPreview('accountPreview'),
  exEditTools(),
  exEditShape(),
  expand(),
  close();

  const DemoOperation([this.overlayId]);
  final String? overlayId;
}

class DemoCue {
  const DemoCue(this.second, this.operation);

  final int second;
  final DemoOperation operation;
  Duration get at => Duration(seconds: second);
}

class DemoScene {
  const DemoScene(this.location, this.seconds, [this.cues = const []]);

  final String location;
  final int seconds;
  final List<DemoCue> cues;
  Duration get duration => Duration(seconds: seconds);
}

const recordingScenes = <DemoScene>[
  DemoScene(Routes.home, 12, [
    DemoCue(1, DemoOperation.accounts),
    DemoCue(5, DemoOperation.expand),
    DemoCue(10, DemoOperation.close),
  ]),
  DemoScene(Routes.home, 26, [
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
  DemoScene(Routes.home, 20, [
    DemoCue(1, DemoOperation.compose),
    DemoCue(3, DemoOperation.poll),
    DemoCue(7, DemoOperation.preview),
    DemoCue(12, DemoOperation.close),
    DemoCue(14, DemoOperation.drafts),
    DemoCue(18, DemoOperation.close),
  ]),
  DemoScene('/post/p1', 14, [
    DemoCue(2, DemoOperation.share),
    DemoCue(6, DemoOperation.expand),
    DemoCue(12, DemoOperation.close),
  ]),
  DemoScene(Routes.home, 16, [
    DemoCue(1, DemoOperation.quote),
    DemoCue(4, DemoOperation.expand),
    DemoCue(7, DemoOperation.preview),
    DemoCue(13, DemoOperation.close),
  ]),
  DemoScene('/user/demo-author', 9),
  DemoScene(Routes.home, 22, [
    DemoCue(2, DemoOperation.avatarPreview),
    DemoCue(6, DemoOperation.close),
    DemoCue(8, DemoOperation.threadInPane),
    DemoCue(12, DemoOperation.authorInPane),
    DemoCue(16, DemoOperation.paneHistory),
    DemoCue(19, DemoOperation.backToTimeline),
  ]),
  DemoScene(Routes.exEdit, 12, [
    DemoCue(2, DemoOperation.exEditTools),
    DemoCue(5, DemoOperation.exEditShape),
  ]),
  DemoScene('/post/p2', 9),
  DemoScene(Routes.notifications, 13, [
    DemoCue(2, DemoOperation.notificationSettings),
    DemoCue(11, DemoOperation.close),
  ]),
  DemoScene(Routes.dm, 8),
  DemoScene(Routes.vc, 14, [
    DemoCue(2, DemoOperation.astell),
    DemoCue(6, DemoOperation.expand),
    DemoCue(12, DemoOperation.close),
  ]),
  DemoScene(Routes.vc, 15, [
    DemoCue(2, DemoOperation.astellScheduled),
    DemoCue(7, DemoOperation.expand),
    DemoCue(13, DemoOperation.close),
  ]),
  DemoScene(Routes.vc, 17, [
    DemoCue(2, DemoOperation.astellCreate),
    DemoCue(7, DemoOperation.expand),
    DemoCue(14, DemoOperation.close),
  ]),
  DemoScene(Routes.bookmarks, 10),
  DemoScene(Routes.devicePlans, 18, [
    DemoCue(2, DemoOperation.calendar),
    DemoCue(7, DemoOperation.expand),
    DemoCue(15, DemoOperation.close),
  ]),
  DemoScene(Routes.devicePlans, 16, [
    DemoCue(2, DemoOperation.calendarCreate),
    DemoCue(7, DemoOperation.expand),
    DemoCue(14, DemoOperation.close),
  ]),
  DemoScene(Routes.search, 20, [
    DemoCue(2, DemoOperation.trendGenres),
    DemoCue(8, DemoOperation.close),
    DemoCue(10, DemoOperation.trendTendency),
    DemoCue(18, DemoOperation.close),
  ]),
  DemoScene(Routes.snsDiscoverContent, 12),
  DemoScene(Routes.snsDiscoverPeople, 9),
  DemoScene(Routes.snsDiscoverQr, 9),
  DemoScene(Routes.settings, 9),
  DemoScene('/settings/section/appearance', 17, [
    DemoCue(2, DemoOperation.actionBar),
    DemoCue(7, DemoOperation.expand),
    DemoCue(15, DemoOperation.close),
  ]),
  DemoScene(Routes.settingsColumns, 10),
  DemoScene('/settings/section/sns', 12, [
    DemoCue(2, DemoOperation.accounts),
    DemoCue(10, DemoOperation.close),
  ]),
  DemoScene('/settings/dsl/sns.account', 10),
  DemoScene('/settings/dsl/sns.timeline', 8),
  DemoScene('/settings/composer', 11),
  DemoScene('/settings/section/astell', 9),
  DemoScene('/settings/section/notifications', 12, [
    DemoCue(2, DemoOperation.notificationSettings),
    DemoCue(10, DemoOperation.close),
  ]),
  DemoScene('/settings/section/about', 9),
  DemoScene(Routes.settingsLegal, 8),
  DemoScene(Routes.home, 0),
];
