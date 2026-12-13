import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_client/backend/orgate_client.dart' show centralBaseUrlProvider;
import 'package:rasq_client/features/settings/settings_section_screen.dart';
import 'package:rasq_client/features/settings/settings_sections.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';

/// D-921: 設定のヘルプは Web 版(Central の `/help`)へ。Central が無ければアプリの中のヘルプ。
void main() {
  final opened = <String>[];
  final pushed = <String>[];

  Future<void> pump(WidgetTester tester, Uri? central) async {
    opened.clear();
    pushed.clear();
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') opened.add('${(call.arguments as Map)['url']}');
      return true;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Consumer(
          builder: (context, ref, _) => Scaffold(body: TextButton(key: const ValueKey('help'), onPressed: () => openSettingsRow(context, ref, const SettingsRow('help', external: true, route: settingsActionWebHelp)), child: const Text('help'))),
        ),
      ),
      GoRoute(path: '/settings/dsl/:area', builder: (_, s) {
        pushed.add(s.pathParameters['area']!);
        return const Scaffold(body: Text('in-app help'));
      }),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [centralBaseUrlProvider.overrideWithValue(central)],
      child: MaterialApp.router(theme: RasqTheme.light(), localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Central があれば /help をブラウザで', (tester) async {
    await pump(tester, Uri.parse('https://central.test'));
    await tester.tap(find.byKey(const ValueKey('help')));
    await tester.pumpAndSettle();
    expect(opened, ['https://central.test/help']);
    expect(pushed, isEmpty);
  });

  testWidgets('Central が無ければアプリの中のヘルプ', (tester) async {
    await pump(tester, null);
    await tester.tap(find.byKey(const ValueKey('help')));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(pushed, ['about.help']);
  });
}
