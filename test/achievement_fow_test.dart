import 'package:flutter/material.dart' hide Page;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/notifications/notifications_screen.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

// D-704: 実績の通知を押すと、トロフィーのアイコンから FOW が出る。
void main() {
  testWidgets('実績の通知 → アイコンにつながった FOW(Web で見る / 閉じる)', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final manager = OverlayManager();
    const account = AccountId(kind: SnsKind.misskey, instance: 'misskey.test', handle: 'me');
    final item = NotificationItem(id: 'a1', account: account, kind: NotificationKind.system, createdAt: DateTime(2026, 9, 18), systemType: 'achievementEarned', achievementId: 'login600');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage()),
        overlayManagerProvider.overrideWithValue(manager),
      ],
      child: MaterialApp(
        theme: RasqTheme.light(),
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OverlayHost(manager: manager, child: Scaffold(body: ListView(children: [NotificationTile(item: item)]))),
      ),
    ));
    await tester.pumpAndSettle();
    final icon = tester.getRect(find.byIcon(Icons.emoji_events_outlined));
    await tester.tap(find.byType(NotificationTile));
    await tester.pumpAndSettle();
    expect(manager.contains('notif.achievement'), isTrue);
    expect(find.byType(AlertDialog), findsNothing);
    // FOW はアイコンの近く(アイコンのすぐ下か上)に出る。
    final cap = find.byIcon(Icons.emoji_events_outlined);
    expect(cap, findsWidgets);
    expect(tester.getRect(cap.last).center.dx, closeTo(icon.center.dx, 24));
  });
}
