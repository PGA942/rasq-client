import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/settings/launcher_icon.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';

// D-708: アプリのアイコンは見本のページで選び、「このアイコンにする」で端末へ。
void main() {
  testWidgets('選ぶと見本が替わり、押すまで端末に渡さない', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcherIconChannel, (c) async {
      calls.add(c);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(launcherIconChannel, null));
    await tester.pumpWidget(MaterialApp(
      theme: RasqTheme.light(),
      locale: const Locale('ja'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const LauncherIconScreen(initial: 'default'),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('launcherIcon.preview.default')), findsOneWidget);
    for (final label in ['青天', '黄金', '漆']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('launcherIcon.apply'))).onPressed, isNull, reason: 'いまと同じ');
    await tester.tap(find.byKey(const ValueKey('launcherIcon.choice.VerifiedPerson')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('launcherIcon.preview.VerifiedPerson')), findsOneWidget);
    expect(calls, isEmpty);
    await tester.tap(find.byKey(const ValueKey('launcherIcon.apply')));
    await tester.pumpAndSettle();
    expect(calls.single.method, 'set');
    expect(calls.single.arguments, 'VerifiedPerson');
    debugDefaultTargetPlatformOverride = null;
  });
}
