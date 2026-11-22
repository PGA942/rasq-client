import 'package:meta/meta.dart';

/// SNS のサーバーからのお知らせ 1 件 (D-657。Misskey の announcements など)。
@immutable
class SnsAnnouncement {
  const SnsAnnouncement({required this.id, required this.title, this.text = '', this.imageUrl, this.createdAt, this.read = false});

  final String id;
  final String title;

  /// 本文(その SNS の書き方。Misskey は MFM)。
  final String text;
  final Uri? imageUrl;
  final DateTime? createdAt;
  final bool read;
}
