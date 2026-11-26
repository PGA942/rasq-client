import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/features/settings/settings_profile.dart';
import 'package:rasq_client/session/session_providers.dart' show sessionStorageProvider;
import 'package:rasq_client/session/session_storage.dart';

// D-710: 設定のプロファイルの書き出し / 読み込み。
void main() {
  ProviderContainer container(MemorySessionStorage s) {
    final c = ProviderContainer(overrides: [sessionStorageProvider.overrideWithValue(s)]);
    addTearDown(c.dispose);
    return c;
  }

  test('書き出す: 載せる置き場の空でない設定だけ。トークン・接続先・Web のログインは載せない', () async {
    final s = MemorySessionStorage({
      'appearance.timeline.v1': jsonEncode({'edgeTiles': false}),
      'thirdColumn.v1': jsonEncode({'empty': 'notifications'}),
      'tokens.v1': jsonEncode({'secret': 'x'}),
      'backend.v1': jsonEncode({'central': 'https://evil.test'}),
      'plugins.web.v1': jsonEncode({'cookie': 'y'}),
    });
    final text = await exportSettingsProfile(container(s), now: DateTime.utc(2026, 11, 26));
    final j = jsonDecode(text) as Map;
    expect(j['schema'], settingsProfileSchema);
    expect((j['areas'] as Map).keys.toSet(), {'appearance.timeline', 'thirdColumn'});
    expect(text, isNot(contains('secret')));
    expect(text, isNot(contains('evil.test')));
  });

  test('読み込む: 知らない置き場・形の合わない値は読まず、載っている置き場を置き換える', () async {
    final profile = SettingsProfile.parse(jsonEncode({
      'schema': settingsProfileSchema,
      'areas': {
        'thirdColumn': {'empty': 'none'},
        'tokens': {'secret': 'x'},
        'backend': {'central': 'https://evil.test'},
        'appearance.timeline': {'edgeTiles': true, 'ok': [1, 'a', {'b': null}]},
      },
    }))!;
    expect(profile.areas.keys.toSet(), {'thirdColumn', 'appearance.timeline'});
    expect(profile.skipped, containsAll(['tokens', 'backend']));
    final s = MemorySessionStorage({'thirdColumn.v1': jsonEncode({'empty': 'search', 'old': 1}), 'mute.v1': jsonEncode({'words': ['a']})});
    final c = container(s);
    await profile.apply(c);
    expect(await c.read(settingsAreaProvider('thirdColumn').future), {'empty': 'none'});
    expect(jsonDecode((await s.read('thirdColumn.v1'))!), {'empty': 'none'});
    expect(jsonDecode((await s.read('mute.v1'))!), {'words': ['a']}, reason: '載っていない置き場はそのまま');
  });

  test('形の違うファイルは読まない', () {
    expect(SettingsProfile.parse('not json'), isNull);
    expect(SettingsProfile.parse(jsonEncode({'schema': 'other', 'areas': {}})), isNull);
    expect(SettingsProfile.parse(jsonEncode([1, 2])), isNull);
  });
}
