import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/error_journal.dart' show currentOsDescription, rasqAppVersion, rasqBuildMode;
import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import 'rai_llm.dart' show raiLlmProvider;
import 'rai_providers.dart';

/// RAi へのフィードバック (ユーザー指定 2026-11-23「RAi への質問 & 結果と、望ましい動作を送信。ベータ版の間は
/// rasq.beta@gmail.com に送信」)。アプリからは送らず、宛先と本文を入れたメールアプリを開く(送るのは本人)。
/// メールアプリが無ければ本文をコピーして知らせる。
const raiFeedbackAddress = 'rasq.beta@gmail.com';
const raiFeedbackFowId = 'rai.feedback';

/// メールアプリを開く(テストは差し替える)。開けたら true。
Future<bool> Function(Uri) raiFeedbackLauncher = (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// いちばん新しい質問と、その答え(無ければ null)。
({String? question, String? answer}) raiLastExchange(RaiState s) {
  for (final u in s.log.reversed) {
    if (u.query != null && u.query!.trim().isNotEmpty) return (question: u.query, answer: u.text);
  }
  final last = s.log.isEmpty ? null : s.log.last;
  return (question: s.query, answer: last?.text);
}

/// メールの本文(読むのは開発者なので、見出しは英語で固定)。
String raiFeedbackBody({String? question, String? answer, required String desired, String? model}) {
  final b = StringBuffer()
    ..writeln('[Question]') // l10n-ignore
    ..writeln(question?.trim().isNotEmpty == true ? question!.trim() : '-')
    ..writeln()
    ..writeln('[RAi result]') // l10n-ignore
    ..writeln(answer?.trim().isNotEmpty == true ? answer!.trim() : '-')
    ..writeln()
    ..writeln('[Expected]') // l10n-ignore
    ..writeln(desired.trim().isEmpty ? '-' : desired.trim())
    ..writeln()
    ..writeln('---')
    ..writeln('app: $rasqAppVersion ($rasqBuildMode)') // l10n-ignore
    ..writeln('os: ${currentOsDescription()}'); // l10n-ignore
  if (model != null) b.writeln('model: $model'); // l10n-ignore
  return b.toString();
}

/// `mailto:` の URI(件名・本文は URL エンコード)。
Uri raiFeedbackMailUri(String body) => Uri(
      scheme: 'mailto',
      path: raiFeedbackAddress,
      query: 'subject=${Uri.encodeComponent('[RASQ beta] RAi feedback')}&body=${Uri.encodeComponent(body)}',
    );

/// [anchor] = 押したボタン。あれば、ボタンにつながった FOW で開く(2026-11-23)。
Future<void> showRaiFeedback(WidgetRef ref, {int column = 0, Rect? anchor}) async {
  final manager = ref.read(overlayManagerProvider);
  if (manager.contains(raiFeedbackFowId)) return;
  final exchange = raiLastExchange(ref.read(raiProvider));
  final model = ref.read(raiLlmProvider).spec.codename;
  final desired = TextEditingController();
  try {
    final ok = await manager.showFow<bool>(
      id: raiFeedbackFowId,
      spec: FowSpec(
        title: appL10n.raiFeedbackTitle,
        cancelText: appL10n.raiFeedbackCancel,
        confirmText: appL10n.raiFeedbackSend,
        initialHeightFactor: 0.6,
        maxHeightFactor: 0.9,
        columnIndex: column,
        anchor: anchor,
        tether: anchor == null ? null : const FowTether(anchorChild: Icon(Icons.feedback_outlined, size: 20), width: 360),
      ),
      builder: (ctx, _) => RaiFeedbackBody(question: exchange.question, answer: exchange.answer, desired: desired),
    );
    if (ok != true) return;
    final body = raiFeedbackBody(question: exchange.question, answer: exchange.answer, desired: desired.text, model: model);
    var opened = false;
    try {
      opened = await raiFeedbackLauncher(raiFeedbackMailUri(body));
    } catch (_) {}
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: body));
      await manager.showAlert(id: 'rai.feedback.copied', title: appL10n.raiFeedbackTitle, message: appL10n.raiFeedbackNoMailApp(raiFeedbackAddress), confirmText: appL10n.raiFeedbackCancel);
    }
  } finally {
    desired.dispose();
  }
}

class RaiFeedbackBody extends StatelessWidget {
  const RaiFeedbackBody({super.key, required this.question, required this.answer, required this.desired});
  final String? question;
  final String? answer;
  final TextEditingController desired;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    Widget block(String label, String? text, Key key) => Padding(
          padding: const EdgeInsets.only(bottom: RasqSpacing.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(label, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Container(
              key: key,
              padding: const EdgeInsets.all(RasqSpacing.sm),
              decoration: BoxDecoration(color: scheme.surfaceContainer, borderRadius: BorderRadius.circular(RasqSizes.radiusSm)),
              child: Text(text?.trim().isNotEmpty == true ? text!.trim() : l.raiFeedbackNone, style: RasqTypography.bodySmall, maxLines: 8, overflow: TextOverflow.ellipsis),
            ),
          ]),
        );
    return ListView(padding: const EdgeInsets.all(RasqSpacing.page), children: [
      block(l.raiFeedbackQuestion, question, const ValueKey('rai.feedback.question')),
      block(l.raiFeedbackAnswer, answer, const ValueKey('rai.feedback.answer')),
      TextField(
        key: const ValueKey('rai.feedback.desired'),
        controller: desired,
        minLines: 3,
        maxLines: 8,
        decoration: InputDecoration(hintText: l.raiFeedbackDesiredHint, border: const OutlineInputBorder()),
      ),
      const SizedBox(height: RasqSpacing.sm),
      Text(l.raiFeedbackNote(raiFeedbackAddress), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
    ]);
  }
}
