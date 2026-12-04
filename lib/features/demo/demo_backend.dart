import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:sns_misskey/sns_misskey.dart';

const demoMisskeyHost = 'misskey.rasq.test';

class DemoBackend {
  const DemoBackend({
    required this.plugin,
    required this.account,
    required this.post,
    this.secondPost,
  });

  final SnsPlugin plugin;
  final AccountSession account;
  final Post post;
  final Post? secondPost;

  static Future<DemoBackend> connect() async {
    if (devSnsBaseFor(demoMisskeyHost) == null) {
      throw StateError('The dummy Misskey API address is missing.');
    }
    final plugin = MisskeyPlugin(appName: 'RASQ recording demo');
    // The published dummy server issues the viewer session from the check endpoint.
    final flow = await plugin.beginAuth(demoMisskeyHost) as BrowserAuthFlow;
    final auth = await flow.complete();
    final session = plugin.open(auth.session);
    try {
      final timeline = await session.timeline(TimelineKind.home, limit: 10);
      if (timeline.items.isEmpty) {
        throw StateError('The dummy timeline is empty.');
      }
      return DemoBackend(
        plugin: plugin,
        account: auth.session,
        post: timeline.items.first,
        secondPost: timeline.items.skip(1).firstOrNull,
      );
    } finally {
      await session.close();
    }
  }
}
