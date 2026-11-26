import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/home/home_header.dart' show homeHeaderArea;
import 'package:rasq_client/features/post/thread_section.dart';
import 'package:rasq_client/features/profile/rasq_post_screen.dart' show RasqSectionMode;
import 'package:rasq_client/features/settings/settings_sections.dart';
import 'package:rasq_client/l10n/l10n.dart';
import 'package:rasq_client/shell/third_column.dart' show thirdColumnEmptyChoicesOf;

// D-701 (HANDOFF 2026-11-26): 設定の入口は、画面の側と同じ置き場・同じ値を使う(二重に保存しない)。
void main() {
  Map<String, Object?> page(String area) => jsonDecode(File('assets/settings/$area.rrl.json').readAsStringSync()) as Map<String, Object?>;
  Map<String, Set<String>> radios(Map<String, Object?> p) {
    final out = <String, Set<String>>{};
    for (final n in ((p['root'] as Map)['c'] as List).cast<Map>()) {
      if (n['t'] == 'RadioListTile') out.putIfAbsent(n['k'] as String, () => {}).add((n['p'] as Map)['value'] as String);
    }
    return out;
  }

  test('第3カラム: 置き場 thirdColumn の empty、選択肢は歯車と同じ', () {
    final p = page('thirdColumn');
    expect(p['area'], 'thirdColumn');
    expect(radios(p)['empty'], {for (final (v, _) in thirdColumnEmptyChoicesOf(appL10n)) v});
    expect((p['defaults'] as Map)['empty'], 'search');
  });

  test('返信欄: 置き場 threadReplies、並び順・欄・RASQ の欄は画面の値と同じ', () {
    final p = page('threadReplies');
    expect(p['area'], threadRepliesKvArea);
    final r = radios(p);
    expect(r['order'], {for (final v in ThreadSortOrder.values) v.name});
    expect(r['mode'], {for (final v in ThreadSectionMode.values) v.name});
    expect(r['rasqMode'], {for (final v in RasqSectionMode.values) v.name});
  });

  test('ホームの見出し: 置き場 home.header の collapsed', () {
    final p = page('home.header');
    expect(p['area'], homeHeaderArea);
    expect(((p['root'] as Map)['c'] as List).cast<Map>().single['k'], 'collapsed');
  });

  test('設定の行: 表示と RAi に入口がある', () {
    final s = settingsSectionsOf(appL10n);
    final appearance = [for (final r in s['appearance']!.rows) r.route];
    expect(appearance, containsAll(['/settings/dsl/thirdColumn', '/settings/dsl/threadReplies', '/settings/dsl/home.header', settingsActionUserTabsReset]));
    expect([for (final r in s['rai']!.rows) r.route], contains(settingsActionRaiRedirects));
  });
}
