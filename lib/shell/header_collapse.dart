import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/settings/settings_dsl.dart';

/// 通知 / DM のヘッダーをしまう (D-609 / D-610)。ホームのヘッダー (D-377、`home.header`) と同じ動き: 右上の ↑ でバーとタブの行を
/// しまい、左のアイコンだけを浮かべる。浮かべたアイコン(幅の広い画面ではレールのアイコン)を押すと戻す。
/// しまったかは設定の領域ごとの `collapsed`(端末に残る)。
const notificationsHeaderArea = 'notifications.header';
const dmHeaderArea = 'dm.header';

final headerCollapsedProvider = Provider.family<bool, String>((ref, area) => ref.watch(settingsAreaProvider(area)).value?['collapsed'] == true);

Future<void> setHeaderCollapsed(WidgetRef ref, String area, bool v) => ref.read(settingsAreaProvider(area).notifier).set('collapsed', v);
