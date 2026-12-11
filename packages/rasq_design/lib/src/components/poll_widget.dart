import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rasq_models/rasq_models.dart';

import '../tokens/sizes.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'timestamp.dart';
import '../l10n/design_l10n.dart';

/// 投票コンポーネント (L2 composite `PollWidget`, RRL tag `vote` / `vote_option`).
///
/// State machine is derived from the [Poll] props (原典: UI_Elements「投票コンポー
/// ネント(状態切り替え)」):
///
/// | state | display |
/// |---|---|
/// | 未投票 | option buttons; multiple-choice shows checkboxes + 「投票する」 + 「投票せずに結果を見る」 |
/// | 未投票・結果を見ている | results + 「投票に戻る」 |
/// | 投票済み / 投票できない | result bars + percent + votes, own choice highlighted |
/// | 期限切れ | results even if not voted |
///
/// 色はテーマの強調色(`colorScheme.primary`。既定は青)— 押せないときも灰色にしない (D-645)。
///
/// The only local state is ephemeral UI state (the pending multi-select and
/// whether the viewer is peeking); the vote itself goes out through [onVote]
/// and comes back as a new [Poll] from the Store.
class RasqPollWidget extends StatefulWidget {
  const RasqPollWidget({super.key, required this.poll, this.onVote, this.busy = false, this.allowPeek = true, this.now, this.optionDecorator});

  /// 選択肢の行を包む([index], 行 → 包んだもの)。選択肢のメディアの小さな正方形を横に並べる (D-888) など。
  final Widget Function(int index, Widget row)? optionDecorator;

  final Poll poll;

  /// Called with the chosen option indices. `null` → read-only (options are
  /// shown but cannot be chosen).
  final ValueChanged<Set<int>>? onVote;

  /// 票を送っている間。押しても何もしない(タイルのタップにも渡さない)。
  final bool busy;

  /// 「投票せずに結果を見る」を出すか(画像として配る見本では出さない)。
  final bool allowPeek;

  /// Injected clock for tests; defaults to `DateTime.now()`.
  final DateTime? now;

  @override
  State<RasqPollWidget> createState() => _RasqPollWidgetState();
}

class _RasqPollWidgetState extends State<RasqPollWidget> {
  final Set<int> _pending = {};
  var _peeking = false;
  Timer? _closing;

  @override
  void initState() {
    super.initState();
    _scheduleClosing();
  }

  @override
  void didUpdateWidget(covariant RasqPollWidget old) {
    super.didUpdateWidget(old);
    // [Poll] は作り直されるたびに別の実体なので、中身で比べる(選びかけを消さない)。
    if (!_sameBallot(old.poll, widget.poll)) {
      _pending.clear();
      _peeking = false;
    }
    if (old.poll.expiresAt != widget.poll.expiresAt) _scheduleClosing();
  }

  @override
  void dispose() {
    _closing?.cancel();
    super.dispose();
  }

  static bool _sameBallot(Poll a, Poll b) {
    if (a.multiple != b.multiple || a.options.length != b.options.length) return false;
    if (a.votedIndices.length != b.votedIndices.length || !a.votedIndices.containsAll(b.votedIndices)) return false;
    for (var i = 0; i < a.options.length; i++) {
      if (a.options[i].text != b.options[i].text) return false;
    }
    return true;
  }

  /// 見ている間に締め切られたら結果へ(1 日より先のものは待たない)。
  void _scheduleClosing() {
    _closing?.cancel();
    _closing = null;
    final end = widget.poll.expiresAt;
    if (end == null || widget.now != null) return;
    final left = end.difference(DateTime.now());
    if (left.isNegative || left > const Duration(days: 1)) return;
    _closing = Timer(left + const Duration(milliseconds: 500), () {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final poll = widget.poll;
    final l10n = context.designL10n;
    final primary = Theme.of(context).colorScheme.primary;
    final caption = RasqTypography.caption.copyWith(color: primary);
    final now = widget.now ?? DateTime.now();
    final decided = poll.showsResults(now);
    final expired = poll.isExpired(now);
    final canPeek = widget.allowPeek && !decided && !poll.countsHidden;
    final peeking = canPeek && _peeking;
    final results = decided || peeking;
    final onVote = widget.onVote;
    final end = poll.expiresAt;
    return Semantics(
      container: true,
      label: l10n.designPollVote,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < poll.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: (widget.optionDecorator ?? _plain)(i, results
                ? _ResultRow(option: poll.options[i], total: poll.totalVotes, chosen: poll.votedIndices.contains(i), countsHidden: poll.countsHidden)
                : _OptionRow(
                    option: poll.options[i],
                    multiple: poll.multiple,
                    selected: _pending.contains(i),
                    enabled: onVote != null && !widget.busy,
                    onTap: onVote == null ? null : () => _choose(i, onVote),
                  )),
          ),
        if (canPeek || (!results && poll.multiple))
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: RasqSpacing.sm,
              children: [
                if (canPeek)
                  TextButton.icon(
                    key: const ValueKey('poll.peek'),
                    onPressed: () => setState(() => _peeking = !_peeking),
                    style: TextButton.styleFrom(foregroundColor: primary, padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: const Size(RasqSizes.minTap, RasqSizes.minTap)),
                    icon: Icon(peeking ? Icons.how_to_vote_outlined : Icons.visibility_outlined, size: 18),
                    label: Text(peeking ? l10n.designPollBackToVote : l10n.designPollViewResults),
                  ),
                if (!results && poll.multiple)
                  FilledButton(
                    onPressed: onVote == null || widget.busy || _pending.isEmpty ? null : () => onVote(Set.of(_pending)),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(88, 36),
                      disabledBackgroundColor: primary.withValues(alpha: 0.18),
                      disabledForegroundColor: primary,
                    ),
                    child: Text(l10n.designPollSubmit),
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Wrap(spacing: RasqSpacing.sm, runSpacing: 2, children: [
            Text(poll.countsHidden ? l10n.designPollCountsHidden : l10n.designPollVotes(poll.totalVotes), style: caption),
            if (end == null)
              Text(l10n.designPollNoDeadline, style: caption)
            else ...[
              if (expired)
                Text(l10n.designPollEnded, style: caption)
              else
                RasqTimestamp(end, mode: RasqTimestampMode.remaining, style: caption, now: widget.now == null ? null : () => now),
              // サーバーの時刻は UTC で来る。日時は端末の時間で出す。
              Text(l10n.designPollUntil(RasqTimestamp.format(end.toLocal(), mode: RasqTimestampMode.absolute)), style: caption),
            ],
          ]),
        ),
      ]),
    );
  }

  static Widget _plain(int _, Widget row) => row;

  void _choose(int i, ValueChanged<Set<int>> onVote) {
    if (widget.busy) return;
    if (!widget.poll.multiple) return onVote({i});
    setState(() => _pending.contains(i) ? _pending.remove(i) : _pending.add(i));
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({required this.option, required this.multiple, required this.selected, required this.enabled, required this.onTap});
  final PollOption option;
  final bool multiple;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final radius = BorderRadius.circular(RasqSizes.radiusSm);
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: option.text,
      child: Material(
        color: selected ? primary.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md, vertical: 4),
            decoration: BoxDecoration(border: Border.all(color: primary, width: selected ? 2 : 1), borderRadius: radius),
            child: Row(children: [
              if (multiple) ...[
                Icon(selected ? Icons.check_box : Icons.check_box_outline_blank, size: 20, color: primary),
                const SizedBox(width: RasqSpacing.sm),
              ],
              Expanded(child: Text(option.text, style: RasqTypography.listTile.copyWith(color: primary), textAlign: multiple ? TextAlign.start : TextAlign.center)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.option, required this.total, required this.chosen, required this.countsHidden});
  final PollOption option;
  final int total;
  final bool chosen;
  final bool countsHidden;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final primary = scheme.primary;
    final l10n = context.designL10n;
    final ratio = total == 0 || countsHidden ? 0.0 : option.votes / total;
    final percent = (ratio * 100).round();
    final counts = countsHidden ? '' : ' $percent% ${l10n.designPollVotes(option.votes)}';
    return Semantics(
      label: '${option.text}$counts${chosen ? l10n.designPollVoted : ''}',
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          border: Border.all(color: chosen ? primary : primary.withValues(alpha: 0.45), width: chosen ? 2 : 1),
          borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          Align(alignment: Alignment.centerLeft, child: FractionallySizedBox(widthFactor: ratio.clamp(0.0, 1.0), heightFactor: 1, child: ColoredBox(color: primary.withValues(alpha: chosen ? 0.3 : 0.16)))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md),
            child: Center(
              child: Row(children: [
                if (chosen) ...[Icon(Icons.check, size: 16, color: primary), const SizedBox(width: 4)],
                // 帯の上に載るので、選択肢の文はふつうの文字色で読みやすく。
                Expanded(child: Text(option.text, style: RasqTypography.listTile.copyWith(color: scheme.onSurface), overflow: TextOverflow.ellipsis)),
                if (!countsHidden) ...[
                  Text('$percent%', style: RasqTypography.listTile.copyWith(color: primary, fontWeight: FontWeight.w600)),
                  const SizedBox(width: RasqSpacing.sm),
                  Text(l10n.designPollVotes(option.votes), style: RasqTypography.caption.copyWith(color: primary)),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
