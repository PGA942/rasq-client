import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/dm/dm_providers.dart';
import 'package:rasq_client/features/home/new_posts_pill.dart';
import 'package:rasq_client/features/notifications/notifications_screen.dart';
import 'package:rasq_client/features/vc/astell_models.dart';
import 'package:rasq_client/features/vc/astell_providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/shell/nav.dart';
import 'package:rasq_client/shell/nav_badges.dart';
import 'package:rasq_models/rasq_models.dart';

/// フッターのバッジ (D-611)。
void main() {
  const me = AccountId(kind: SnsKind.misskey, instance: 'example.test', handle: 'me');
  DmRoom room(String id, int unread) => DmRoom(id: id, peer: UserSummary(id: id, account: me, displayName: id), unreadCount: unread);

  ProviderContainer container({int unread = 0, List<DmRoom> rooms = const [], AstellHome home = const AstellHome()}) {
    final c = ProviderContainer(overrides: [
      sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
      unreadNotificationCountProvider.overrideWithValue(unread),
      dmRoomsProvider.overrideWith((ref) async => rooms),
      astellHomeProvider.overrideWith((ref) async => home),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('通知 = 未読の数、DM = 未読の合計、無ければ出さない。検索は出さない', () async {
    final c = container(unread: 3, rooms: [room('a', 2), room('b', 0), room('c', 5)]);
    await c.read(dmRoomsProvider.future);
    c.listen(navBadgeProvider(RasqNavTab.dm), (_, _) {});
    expect(c.read(navBadgeProvider(RasqNavTab.notifications)), 3);
    expect(c.read(navBadgeProvider(RasqNavTab.dm)), 7);
    expect(c.read(navBadgeProvider(RasqNavTab.search)), isNull);
    final none = container();
    await none.read(dmRoomsProvider.future);
    expect(none.read(navBadgeProvider(RasqNavTab.notifications)), isNull);
    expect(none.read(navBadgeProvider(RasqNavTab.dm)), isNull);
  });

  test('ホーム = 「新しい投稿」の札を出している TL があれば点', () {
    final c = container();
    expect(c.read(navBadgeProvider(RasqNavTab.home)), isNull);
    c.read(homeUnseenTimelinesProvider.notifier).set('home', true);
    expect(c.read(navBadgeProvider(RasqNavTab.home)), 0);
    c.read(homeUnseenTimelinesProvider.notifier).set('home', false);
    expect(c.read(navBadgeProvider(RasqNavTab.home)), isNull);
  });

  test('ASTell = フォロー中 / 招待のルームが開いていれば点(予約中は除く)', () async {
    AstellRoom r(String id, {DateTime? scheduledAt}) => AstellRoom.fromJson({'id': id, 'title': id, if (scheduledAt != null) 'scheduledAt': scheduledAt.toUtc().toIso8601String()});
    final live = container(home: AstellHome(following: [r('a')]));
    await live.read(astellHomeProvider.future);
    expect(live.read(navBadgeProvider(RasqNavTab.vc)), 0);
    final later = container(home: AstellHome(invited: [r('b', scheduledAt: DateTime.now().add(const Duration(days: 1)))], recommended: [r('c')]));
    await later.read(astellHomeProvider.future);
    expect(later.read(navBadgeProvider(RasqNavTab.vc)), isNull, reason: '予約中と、おすすめだけでは付けない');
  });

  testWidgets('数は 99 を超えたら 99+、点は数なし。止めたタブには出さない', (tester) async {
    Future<void> pump(int unread, {bool blocked = false}) => tester.pumpWidget(ProviderScope(
          overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage()), unreadNotificationCountProvider.overrideWithValue(unread)],
          child: MaterialApp(home: Scaffold(body: RasqNavBadge(tab: RasqNavTab.notifications, blocked: blocked, child: const Icon(Icons.notifications)))),
        ));
    await pump(120);
    expect(find.text('99+'), findsOneWidget);
    await pump(4);
    expect(find.text('4'), findsOneWidget);
    await pump(4, blocked: true);
    expect(find.byKey(const ValueKey('nav.badge.notifications')), findsNothing);
  });
}
