import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../l10n/l10n.dart';
import '../../shell/rasq_shell.dart';
import '../onboarding/onboarding_steps.dart' show OnboardingAccountStep;
import '../onboarding/rasq_register_screen.dart' show finishRasqAccountCreation;
import '../../shell/window_controls.dart';

/// 未ログインの ASTell (D-626): RASQ アカウントに入っていないときは、ASTell のタブの中に、アカウントを作る ①
/// (ユーザー名・パスワード・年齢 — サイドバーの「新規作成」と同じ [OnboardingAccountStep])をそのまま出す。
/// ② の規約は今まで通りページで開き、「同意して登録する」で戻ってから登録する。持っている人向けにログインの口も置く。
class AstellSignupInline extends ConsumerWidget {
  const AstellSignupInline({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final me = ref.watch(currentUserProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    void message(String m) => messenger?.showSnackBar(SnackBar(content: Text(m)));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // ほかのタブと同じく、左上のアイコンでサイドバー。
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, RasqSpacing.sm, RasqSpacing.sm, 0),
            child: Row(children: [
              AvoidWindowControls(child: RasqAvatar(imageUrl: me.avatarUrl, size: RasqSizes.avatarSm, fallbackLabel: me.displayName, onTap: () => RasqShell.openSidebar(context, ref))),
              const SizedBox(width: RasqSpacing.sm),
              Expanded(
                child: Text(
                  context.l10n.vcSignupInlineLead,
                  key: const ValueKey('astell.signup.lead'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
            ]),
          ),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: OnboardingAccountStep(
                  key: const ValueKey('astell.signup'),
                  narrow: true,
                  standalone: true,
                  onCreated: (req) => finishRasqAccountCreation(ref.read(routerProvider), ref.read, req, onMessage: message),
                  alternatives: [
                    const SizedBox(height: RasqSpacing.sm),
                    TextButton(
                      key: const ValueKey('astell.signup.login'),
                      onPressed: () => ref.read(routerProvider).push('${Routes.settings}/account-login'),
                      child: Text(context.l10n.onboardingEntryHaveAccount, textAlign: TextAlign.center),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
