import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/backend/rasq_account.dart';
import 'package:rasq_client/features/onboarding/onboarding_steps.dart';
import 'package:rasq_client/l10n/l10n.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-626: RASQ アカウントに入っていないときに ASTell を開くと、アカウントを作る ① をタブの中に出す。
void main() {
  Future<void> pump(WidgetTester tester, {bool central = true}) async {
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        if (central) centralBaseUrlProvider.overrideWithValue(Uri.parse('https://central.test')),
        orgateAccountProvider.overrideWith(_SignedOut.new),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ASTell'));
    await tester.pumpAndSettle();
  }

  testWidgets('未ログイン: ASTell のタブに作成の ① とログインの口', (tester) async {
    await pump(tester);
    expect(find.byKey(const ValueKey('astell.signup')), findsOneWidget);
    expect(find.byType(OnboardingAccountStep), findsOneWidget);
    expect(find.text(appL10n.vcSignupInlineLead), findsOneWidget);
    expect(find.byKey(const ValueKey('astell.signup.login')), findsOneWidget);
    expect(find.byKey(const ValueKey('astell.search')), findsNothing, reason: 'ASTell のホームは出さない');
  });

  testWidgets('Central に繋がらない構成では今まで通り(作れないので)', (tester) async {
    await pump(tester, central: false);
    expect(find.byKey(const ValueKey('astell.signup')), findsNothing);
    expect(find.byKey(const ValueKey('astell.search')), findsOneWidget);
  });
}

class _SignedOut extends OrgateAccountNotifier {
  @override
  Future<RasqAccount?> build() async => null;
}
