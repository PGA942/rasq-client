import '../../backend/announcements_api.dart';
import '../../l10n/l10n.dart';

/// 開発者モードだけに出す見本 (D-656)。Central の `docs/examples/announcements.sample.json` と同じ作り(あちらも下書きで配られない)。
RasqAnnouncement sampleAnnouncement(AppLocalizations l, String tag) {
  Map<String, Object?> head(String title) => {
        't': 'SectionHeader',
        'p': {'title': title},
      };
  Map<String, Object?> text(String text) => {
        't': 'Text',
        'p': {'text': text},
      };
  return RasqAnnouncement(
    id: 'sample-relational-training',
    sample: true,
    title: {tag: l.notificationsAnnouncementSampleTitle},
    summary: {tag: l.notificationsAnnouncementSampleSummary},
    page: {
      't': 'Column',
      'c': [
        head(l.notificationsAnnouncementSampleHowHead),
        text(l.notificationsAnnouncementSampleHow),
        head(l.notificationsAnnouncementSampleDataHead),
        text(l.notificationsAnnouncementSampleData),
        head(l.notificationsAnnouncementSampleScopeHead),
        text(l.notificationsAnnouncementSampleScope),
        head(l.notificationsAnnouncementSampleRefuseHead),
        text(l.notificationsAnnouncementSampleRefuse),
        {
          't': 'Slot',
          'p': {'name': 'learning.preferences'},
        },
      ],
    },
  );
}
