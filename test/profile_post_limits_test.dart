import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart' show rasqLinkPluginId;
import 'package:rasq_client/features/users/user_providers.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

class _Session extends SnsSessionBase {
  _Session(this.pluginId);
  @override
  final AccountId account = const AccountId(kind: SnsKind.mastodon, instance: 'mstdn.rasq.test', handle: 'me');
  @override
  final String pluginId;
}

void main() {
  test('profile posts: RASQ reads 20 at a time, linked SNS 30 (2026-12-17)', () {
    expect(userPostsPageSize(_Session(rasqLinkPluginId)), 20);
    expect(userPostsPageSize(_Session('rasq.mastodon')), 30);
  });
}
