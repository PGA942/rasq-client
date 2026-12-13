import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../app/router.dart';
import '../../shell/headers.dart';
import 'rai_chat.dart';
import 'rai_diagnostics.dart';
import 'rai_embedding_model.dart';
import 'rai_llm.dart';
import 'rai_mascot_3d.dart';
import 'rai_overlay.dart';
import 'rai_redirect.dart';
import 'rai_pack_screen.dart';
import 'rai_providers.dart';
import 'rai_stats.dart';
import 'rai_widgets.dart';
import '../../l10n/l10n.dart';

/// スタンバイの枠 (D-199): 自分のグローバル矩形を [raiStandbySlotProvider] に報告する。3D では枠だけ、2D では薄い RAi。
class _StandbySlot extends ConsumerStatefulWidget {
  const _StandbySlot({required this.size});
  final double size;
  @override
  ConsumerState<_StandbySlot> createState() => _StandbySlotState();
}

class _StandbySlotState extends ConsumerState<_StandbySlot> {
  /// dispose では ref を使えないので通知先を持っておく。
  late final RaiStandbySlot _slot = ref.read(raiStandbySlotProvider.notifier);

  void _report() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    // 報告元付き (D-214): 別の枠の後始末で消されない。
    if (ref.read(raiStandbySlotProvider) != rect) _slot.set(rect, owner: this);
  }

  /// 画面遷移のアニメーション中に取った矩形はずれる (D-217: 開いた直後だけ右にずれていた)。
  /// 2 フレーム続けて同じになるまで(最大 90 フレーム)取り直す。
  Rect? _last;
  int _stableFrames = 0;
  int _budget = 0;

  void _reportUntilStable() {
    _budget = 90;
    _stableFrames = 0;
    _last = null;
    void tick(Duration _) {
      if (!mounted) return;
      final box = context.findRenderObject();
      final rect = box is RenderBox && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
      if (rect != null) {
        if (rect == _last) {
          _stableFrames++;
        } else {
          _stableFrames = 0;
          _last = rect;
        }
        _report();
      }
      if (_stableFrames >= 2 || --_budget <= 0) return;
      WidgetsBinding.instance.addPostFrameCallback(tick);
    }
    WidgetsBinding.instance.addPostFrameCallback(tick);
  }

  @override
  void initState() {
    super.initState();
    _slot; // ignore: unnecessary_statements, 早めに解決しておく
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reportUntilStable();
    // 遷移が終わった瞬間にも取り直す。
    final anim = ModalRoute.of(context)?.animation;
    if (anim != null && !identical(anim, _routeAnim)) {
      _routeAnim?.removeStatusListener(_onRouteStatus);
      _routeAnim = anim;
      anim.addStatusListener(_onRouteStatus);
    }
  }

  Animation<double>? _routeAnim;
  void _onRouteStatus(AnimationStatus st) {
    if (st == AnimationStatus.completed && mounted) _reportUntilStable();
  }

  @override
  void dispose() {
    _routeAnim?.removeStatusListener(_onRouteStatus);
    final n = _slot;
    WidgetsBinding.instance.addPostFrameCallback((_) => n.set(null, owner: this));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
    final three = raiMascotUses3d(context, ref.watch(raiMascot3dProvider));
    // 描かない (D-466、ホームページのシーンの撮影): 枠(スタンバイの位置)は報告し続ける。
    final hidden = ref.watch(raiMascotHiddenProvider);
    return SizedBox(
      key: const ValueKey('rai.home.mascot'),
      width: widget.size,
      height: widget.size * 1.25,
      child: three || hidden ? null : RaiMascot(size: widget.size, opacity: 0.35),
    );
  }
}

/// RAi ホーム (D-179、ワイヤーフレーム p.4): マスコット + 「マクロとか、お任せください！」+
/// 直近の質問。開くと RAi バー(アシスタントモード)が出る。
///
/// サイドバー (D-214): ヘッダーの ← の右の RAi アイコンで開く。開いている間は入力タイルが消え、
/// 「新しい会話」/ 会話の履歴 / アチーブメント / マクロ(ダミー)が出る。
class RaiHomeScreen extends ConsumerStatefulWidget {
  const RaiHomeScreen({super.key, this.ask = false, this.launch, this.mode = RaiMode.assistant});

  /// 開いたら入力欄にフォーカスする (D-483: ホーム画面のショートカット「RAiと探す」、`/rai?ask=1`)。
  final bool ask;
  final RaiLaunch? launch;
  final RaiMode mode;
  @override
  ConsumerState<RaiHomeScreen> createState() => _RaiHomeScreenState();
}

class _RaiHomeScreenState extends ConsumerState<RaiHomeScreen> {
  late final RaiController _rai = ref.read(raiProvider.notifier);

  @override
  void initState() {
    super.initState();
    _rai; // ignore: unnecessary_statements, dispose では ref を使えないので先に解決しておく
    _open();
  }

  @override
  void didUpdateWidget(RaiHomeScreen old) {
    super.didUpdateWidget(old);
    if (old.launch != widget.launch || old.mode != widget.mode || old.ask != widget.ask) _open();
  }

  void _open() {
    final launch = widget.launch;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || launch != widget.launch) return;
      try {
        showRai(ref, mode: widget.mode, asking: widget.ask || launch != null);
        if (launch == null) return;
        final draft = ref.read(raiInputProvider);
        draft.value = TextEditingValue(text: launch.text, selection: TextSelection.collapsed(offset: launch.text.length));
        final model = raiModelSpecs.where((m) => m.id == launch.model).firstOrNull;
        if (model != null) await ref.read(raiLlmProvider).select(model);
        if (!mounted || launch != widget.launch || draft.text != launch.text) return;
        if (launch.submit && launch.text.isNotEmpty) {
          draft.clear();
          await _rai.ask(launch.text);
        }
      } catch (e, st) {
        if (mounted) ref.read(raiDiagnosticsProvider.notifier).add('open', '$e\n$st');
      }
    });
  }

  @override
  void dispose() {
    // 画面を離れたらサイドバーは閉じる(バーを隠したままにしない)。
    final n = _rai;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        n.toggleSidebar(open: false);
        // 一時停止した案内があれば続きから (D-220)。
        n.resumeSuspended();
      } catch (_) {}
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(raiInputProvider);
    final s = ref.watch(raiProvider);
    final screen = MediaQuery.sizeOf(context);
    final sidebarWidth = math.min(320.0, screen.width * 0.85);
    return Scaffold(
      appBar: RasqPageHeader(
        title: 'RAi',
        onBack: () => Navigator.of(context).maybePop(),
        // サイドバーのボタン (D-214): ← の右に RAi のアイコン。
        leading: Semantics(
          button: true,
          label: context.l10n.raiHomeSidebarSemantics,
          toggled: s.sidebarOpen,
          child: InkResponse(
            key: const ValueKey('rai.sidebar.toggle'),
            radius: 22,
            onTap: () => _rai.toggleSidebar(),
            child: SizedBox(
              width: RasqSizes.minTap,
              height: RasqSizes.minTap,
              child: Center(
                child: RaiHeaderIcon(selected: s.sidebarOpen),
              ),
            ),
          ),
        ),
      ),
      body: Stack(children: [
        // 大画面はコラム形式 (D-185)。ページの組みは「RAi に聞く」と共通 (D-558、[RaiChatFrame]):
        // 背景に RAi(層側が描く。ここは枠だけ報告)、その上に発言の履歴。入力は層の RAi バー。
        RaiChatFrame(background: (size) => _StandbySlot(size: size), list: const RaiChatList()),
        // サイドバー (D-214): 左からスライド。外側のタップで閉じる。
        if (s.sidebarOpen)
          Positioned.fill(
            child: GestureDetector(
              key: const ValueKey('rai.sidebar.scrim'),
              behavior: HitTestBehavior.opaque,
              onTap: () => _rai.toggleSidebar(open: false),
              child: ColoredBox(color: Colors.black.withValues(alpha: 0.25)),
            ),
          ),
        AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: s.sidebarOpen ? 0 : -sidebarWidth - 8,
          top: 0,
          bottom: 0,
          width: sidebarWidth,
          child: RaiSidebar(open: s.sidebarOpen),
        ),
      ]),
    );
  }
}

/// RAi サイドバー (D-214 → D-215): 新しい会話 / 会話の履歴 / アチーブメント(ページへ)/ マクロ(第二期、遷移しない)。
class RaiSidebar extends ConsumerWidget {
  const RaiSidebar({super.key, required this.open});
  final bool open;

  static String _when(DateTime d) => '${d.month}/${d.day} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final s = ref.watch(raiProvider);
    final n = ref.read(raiProvider.notifier);
    final conversations = ref.watch(raiConversationsProvider);
    final stats = ref.watch(raiStatsProvider);
    final progress = raiAchievementProgress(stats);
    final unlocked = progress.where((p) => p.unlocked).length;
    return ExcludeSemantics(
      excluding: !open,
      child: Material(
        key: const ValueKey('rai.sidebar'),
        color: scheme.surface,
        elevation: 6,
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.only(bottom: RasqSpacing.xl), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.xs, 0),
              child: Row(children: [
                const RaiIcon(size: 28),
                const SizedBox(width: RasqSpacing.xs),
                Expanded(child: Text('RAi', style: RasqTypography.title)),
                RasqIconButton(key: const ValueKey('rai.sidebar.close'), icon: Icons.close, size: 20, tooltip: context.l10n.raiHomeClose, onPressed: () => n.toggleSidebar(open: false)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
              child: FilledButton.icon(
                key: const ValueKey('rai.sidebar.new'),
                onPressed: n.newConversation,
                icon: const Icon(Icons.add_comment_outlined, size: 18),
                label: Text(context.l10n.raiHomeNewConversation),
              ),
            ),
            RasqSectionHeader(title: context.l10n.raiHomeHistory),
            if (s.log.isNotEmpty)
              RasqListTile(
                key: const ValueKey('rai.sidebar.conv.current'),
                title: s.log.last.query ?? s.log.last.text,
                subtitle: context.l10n.raiHomeCurrentConversation(s.log.length),
                leading: Icon(Icons.chat_bubble, size: 20, color: RasqColors.accent),
                chevron: false,
                onTap: () {
                  n.toggleHistory(open: true);
                  n.toggleSidebar(open: false);
                },
              ),
            for (final c in conversations)
              if (c.id != s.conversationId)
                RasqListTile(
                  key: ValueKey('rai.sidebar.conv.${c.id}'),
                  title: c.title,
                  subtitle: context.l10n.raiHomeConversationSubtitle(_when(c.startedAt), c.log.length),
                  leading: Icon(Icons.chat_bubble_outline, size: 20, color: scheme.onSurfaceVariant),
                  trailing: RasqIconButton(key: ValueKey('rai.sidebar.conv.delete.${c.id}'), icon: Icons.delete_outline, size: 18, tooltip: context.l10n.raiHomeDelete, onPressed: () => ref.read(raiConversationsProvider.notifier).remove(c.id)),
                  chevron: false,
                  onTap: () => n.openConversation(c),
                ),
            if (s.log.isEmpty && conversations.where((c) => c.id != s.conversationId).isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.xs),
                child: Text(context.l10n.raiHomeHistoryEmpty, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
              ),
            RasqSectionHeader(title: context.l10n.raiHomeOther),
            // アチーブメントはページ (D-215)。マクロはまだ遷移しない(第二期)。
            RasqListTile(
              key: const ValueKey('rai.sidebar.achievements'),
              title: context.l10n.raiAchievementsTitle,
              subtitle: context.l10n.raiAchievementsProgress(unlocked, progress.length),
              leading: Icon(Icons.emoji_events_outlined, size: 20, color: unlocked > 0 ? RasqColors.yellow : scheme.onSurfaceVariant),
              onTap: () {
                n.toggleSidebar(open: false);
                GoRouter.of(context).push(Routes.raiAchievements);
              },
            ),
            // 3D の RAi のパック (D-916): モデル・動き・音・まわりの物を差し替える。
            RasqListTile(
              key: const ValueKey('rai.sidebar.pack'),
              title: context.l10n.raiPackTitle,
              subtitle: context.l10n.raiPackSidebarHint,
              leading: Icon(Icons.view_in_ar_outlined, size: 20, color: scheme.onSurfaceVariant),
              onTap: () {
                n.toggleSidebar(open: false);
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RaiPackScreen()));
              },
            ),
            // 診断 (D-516、開発者モードだけ): 3D / 端末内モデルの状態と、記録された失敗。
            if (RasqDeveloperMode.of(context)) const RaiDiagnosticsSection(),
            RasqListTile(
              key: const ValueKey('rai.sidebar.macros'),
              title: context.l10n.raiHomeMacro,
              subtitle: context.l10n.raiHomeMacroSoon,
              leading: RasqGlyphIcon(RasqGlyph.automation, size: 20, color: scheme.onSurfaceVariant),
              chevron: false,
              enabled: false,
            ),
          ]),
        ),
      ),
    );
  }
}

/// RAi の診断 (D-516、開発者モードのサイドバー): 3D のマスコット・端末内 LLM・埋め込みの状態と、記録された失敗。
/// 実機で「RAi が開かない」などを調べるときの手がかり(同じ内容は `adb logcat -s flutter` の `RAi diag` にも出る)。
class RaiDiagnosticsSection extends ConsumerWidget {
  const RaiDiagnosticsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final supported = ref.watch(raiMascot3dSupportedProvider);
    final fallback = ref.watch(raiMascot3dFallbackProvider);
    final String mascot;
    if (fallback != null) {
      mascot = l.raiDiag3dFailed(fallback);
    } else if (raiMascotUses3d(context, supported)) {
      mascot = l.raiDiag3dOn;
    } else {
      mascot = l.raiDiag3dOff;
    }
    final llm = ref.watch(raiLlmStatusProvider).value ?? ref.read(raiLlmProvider).current;
    final emb = ref.watch(raiEmbeddingStatusProvider).value ?? ref.read(raiEmbeddingModelProvider).current;
    final log = ref.watch(raiDiagnosticsProvider);
    final caption = RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant);
    String when(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';
    return Column(
      key: const ValueKey('rai.sidebar.diagnostics'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RasqSectionHeader(title: l.raiDiagTitle),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.xs),
          child: SelectableText(
            [
              mascot,
              l.raiDiagLlm(llm.phase.name, llm.message ?? '-'),
              l.raiDiagEmbedding(emb.phase.name, emb.message ?? '-'),
              if (log.isEmpty) l.raiDiagEmpty,
              for (final d in log.reversed) '${when(d.at)} [${d.area}] ${d.message}',
            ].join('\n'),
            style: caption,
          ),
        ),
        if (fallback != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
              child: TextButton(
                key: const ValueKey('rai.sidebar.diagnostics.retry3d'),
                onPressed: () => ref.read(raiMascot3dFallbackProvider.notifier).reset(),
                child: Text(l.raiDiagRetry3d),
              ),
            ),
          ),
      ],
    );
  }
}
