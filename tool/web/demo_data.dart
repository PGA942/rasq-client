import 'dart:convert';

import 'package:rasq_client/features/device_plans/device_plans.dart';
import 'package:rasq_client/features/onboarding/feature_tour.dart';
import 'package:rasq_client/features/vc/astell_client.dart';
import 'package:rasq_client/features/vc/astell_models.dart';
import 'package:rasq_client/mock/mock_data.dart';
import 'package:rasq_client/session/session_providers.dart'
    show SessionsNotifier;
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:sns_misskey/sns_misskey.dart'
    show MisskeyPlugin, MisskeySession;

const _pluginId = 'rasq.demo.sns';
const _account = AccountId(
  kind: SnsKind.misskey,
  instance: 'misskey.rasq.test',
  handle: 'demo',
);

/// Seed the same mock conversation, ASTell rooms and calendar for each recording.
class DemoData {
  DemoData(this.now, {this.story = const []});

  factory DemoData.fromEnvironment(DateTime now) {
    const story = String.fromEnvironment('RASQ_DEMO_STORY');
    return DemoData(
      now,
      story: story.isEmpty
          ? const []
          : (jsonDecode(story) as List).cast<Map<String, Object?>>(),
    );
  }

  final DateTime now;
  final List<Map<String, Object?>> story;

  late final session = AccountSession(
    account: _account,
    pluginId: _pluginId,
    token: 'local-demo',
    createdAt: now,
    displayName: 'デモユーザー',
  );

  late final posts = story.isNotEmpty
      ? [for (final (index, item) in story.indexed) _storyPost(index, item)]
      : [
          for (final post in MockData.timeline(_account))
            Post(
              id: post.id,
              account: post.account,
              author: UserSummary(
                id: post.author.id,
                account: post.author.account,
                displayName: post.author.displayName,
              ),
              createdAt: now.subtract(
                Duration(
                  minutes: switch (post.id) {
                    'p1' => 3,
                    'p2' => 120,
                    _ => 1440,
                  },
                ),
              ),
              body: post.body,
              visibility: post.visibility,
              poll: post.poll,
              counts: post.counts,
              reactions: post.reactions,
            ),
        ];

  Post _storyPost(int index, Map<String, Object?> item) {
    final author = item['author'] as Map<String, Object?>;
    final poll = item['poll'] as Map<String, Object?>?;
    Uri? image(Object? value) => value is String ? Uri.tryParse(value) : null;
    return Post(
      id: 'p${index + 1}',
      account: _account,
      author: UserSummary(
        id: author['id'] as String,
        account: AccountId(
          kind: _account.kind,
          instance: _account.instance,
          handle: author['handle'] as String,
        ),
        displayName: author['name'] as String,
        avatarUrl: image(author['avatar']),
      ),
      createdAt: now.subtract(Duration(minutes: 3 + index * 5)),
      body: item['text'] as String,
      bodyFormat: 'mfm',
      contentWarning: item['cw'] as String?,
      visibility: 'public',
      media: [
        for (final media
            in (item['media'] as List).cast<Map<String, Object?>>())
          if (image(media['url']) case final url?)
            MediaItem(
              id: media['id'] as String,
              type: MediaType.image,
              url: url,
              thumbnailUrl: image(media['thumbnail']),
              width: media['width'] as int,
              height: media['height'] as int,
              alt: media['alt'] as String?,
            ),
      ],
      poll: poll == null
          ? null
          : Poll(
              options: [
                for (final text in (poll['choices'] as List).cast<String>())
                  PollOption(text: text),
              ],
              multiple: poll['multiple'] == true,
            ),
    );
  }

  late final _liveRoom = MockAstellClient.seededRooms().firstWhere(
    (room) => room.id == 'r-launch',
  );
  late final _scheduledRoom = MockAstellClient.seededRooms()
      .firstWhere((room) => room.id == 'r-planned')
      .copyWith(scheduledAt: DateTime(now.year, now.month, now.day, 19, 30));

  AstellHome get astell =>
      AstellHome(recommended: [_liveRoom], upcoming: [_scheduledRoom]);

  late final plans = [
    DevicePlan(
      source: 'manual:demo-observation',
      id: 'demo-observation',
      title: '観測写真を整理',
      body: '撮影メモと写真をまとめる。',
      at: DateTime(now.year, now.month, now.day, 10),
      notificationId: -1,
    ),
    DevicePlan(
      source: 'manual:demo-astell',
      id: 'demo-astell',
      title: _scheduledRoom.title,
      body: _scheduledRoom.description,
      at: _scheduledRoom.scheduledAt!,
      notificationId: -2,
    ),
  ];

  MemorySessionStorage storage({AccountSession? demoAccount}) =>
      MemorySessionStorage({
        SessionsNotifier.storageKey: jsonEncode({
          'sessions': [(demoAccount ?? session).toJson()],
          'current': (demoAccount ?? session).account.key,
        }),
        DevicePlans.storageKey: jsonEncode([
          for (final plan in plans) plan.toJson(),
        ]),
      });
}

class DemoSnsPlugin extends SnsPlugin {
  DemoSnsPlugin(this.data);

  final DemoData data;

  @override
  SnsKind get kind => _account.kind;

  @override
  List<String> get settingsPages => MisskeyPlugin().settingsPages;

  @override
  PluginManifest get manifest => PluginManifest(
    id: _pluginId,
    name: 'Demo SNS',
    version: '1.0.0',
    kind: PluginKind.sns,
    supportedSns: [kind],
    actions: MisskeySession.defaultActions,
  );

  @override
  SnsSession open(AccountSession session) => _DemoSession(data);

  @override
  Future<AuthFlow> beginAuth(String host, {Uri? callback}) async =>
      throw UnsupportedError('The recording session is already signed in.');

  @override
  Future<ServerInfo> inspectServer(String host) async => ServerInfo(
    host: _account.instance,
    name: manifest.name,
    software: 'misskey',
  );
}

class _DemoSession extends SnsSessionBase {
  _DemoSession(this.data);

  final DemoData data;

  @override
  AccountId get account => _account;

  @override
  String get pluginId => _pluginId;

  @override
  List<ActionDescriptor> get actions => MisskeySession.defaultActions;

  @override
  Future<UserSummary> me() async => UserSummary(
    id: 'demo',
    account: account,
    displayName: data.session.displayName ?? account.handle,
  );

  @override
  Future<UserProfile> user(String id) async {
    final summary = switch (id) {
      'demo' => await me(),
      'demo-author' => data.posts.first.author,
      _ => data.posts.firstWhere((post) => post.author.id == id).author,
    };
    return UserProfile(summary: summary);
  }

  @override
  Future<Page<Post>> userPosts(
    String id, {
    String? cursor,
    int limit = 20,
    UserPostsFilter filter = UserPostsFilter.posts,
  }) async {
    final author = id == 'demo-author' ? data.posts.first.author.id : id;
    return Page(
      items: cursor != null
          ? const []
          : data.posts
                .where((post) => post.author.id == author)
                .take(limit)
                .toList(),
    );
  }

  @override
  Future<Map<String, Object?>> settingsRead(String area) async => const {};

  @override
  Future<List<TrendTag>> trendingTags() async => const [
    TrendTag(
      tag: '打ち上げ',
      usersCount: 27,
      postsCount: 42,
      chart: [3, 5, 4, 12, 17],
    ),
    TrendTag(
      tag: '観測写真',
      usersCount: 14,
      postsCount: 21,
      chart: [2, 4, 7, 5, 8],
    ),
  ];

  @override
  Future<Page<Post>> timeline(
    TimelineKind kind, {
    String? cursor,
    int limit = 20,
  }) async =>
      Page(items: cursor == null ? data.posts.take(limit).toList() : const []);

  @override
  Future<Post> post(String id) async =>
      data.posts.firstWhere((post) => post.id == id);

  @override
  Future<Thread> thread(String id) async => Thread(post: await post(id));

  @override
  Future<Page<Post>> favorites({String? cursor, int limit = 20}) async =>
      Page(items: cursor == null && limit > 0 ? [data.posts.first] : const []);

  @override
  Future<Page<NotificationItem>> notifications({
    String? cursor,
    int limit = 20,
  }) async => const Page(items: []);
}

class DemoInstallMarker implements FeatureTourInstallMarker {
  const DemoInstallMarker();

  @override
  Future<bool?> checkAndMark(SessionStorage storage) async => false;
}
