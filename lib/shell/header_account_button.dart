import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../app/providers.dart';
import '../l10n/l10n.dart';

/// **ヘッダーのアカウントのボタン** (D-415、D-411 の浮かべたタイルを置き換えた): 戻る `<` の右に置く丸いアイコン。どのアカウント
/// (のセッション)でこの画面を読んでいるかをアイコンで出し、タップでその場に**アカウントの選択**を開く
/// (上に RASQ アカウント = アイコン・表示名・@ハンドル・閉じる `^`、下にその RASQ アカウントの SNS アカウント、いまのものにチェック)。
/// 選ぶと [onPick]。トレンドTL・投稿の詳細(スレッド)で使う。
class HeaderAccountButton extends ConsumerWidget {
  const HeaderAccountButton({
    super.key,
    required this.account,
    required this.onPick,
    this.id = 'accountButton',
    this.marked = const [],
    this.markLabel = '',
    this.busy = false,
    this.size = RasqSizes.searchBarHeight,
  });

  /// 読んでいるアカウント。null = いまのアカウント。
  final AccountId? account;

  /// 選んだアカウント(いま読んでいるものを選び直したときは呼ばない)。
  final ValueChanged<AccountId> onPick;

  /// 選択の id(オーバーレイの重複防止。選択の部品のキーの頭にも使う)。
  final String id;

  /// 選択で印を付けるアカウント(トレンドを出したアカウント / 開いたアカウント)と、その印の文言。
  final List<AccountId> marked;
  final String markLabel;

  /// 切り替え中(別のアカウントで投稿を探している間)。
  final bool busy;

  /// アイコンの直径。
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final current = ref.watch(currentAccountProvider);
    final shown = account ?? current;
    final sessions = ref.watch(sessionsProvider).value;
    final me = ref.watch(currentUserProvider);
    final session = shown == null ? null : sessions?.allSessions.where((s) => s.account == shown).firstOrNull;
    // アイコンは、いまのアカウントなら me() のプロフィール、ほかはセッションに控えたもの。
    final avatarUrl = shown != null && me.account == shown ? me.avatarUrl : session?.avatarUrl;
    final name = shown != null && me.account == shown ? me.displayName : (session?.displayName ?? shown?.handle ?? '');
    return Tooltip(
      message: shown == null ? context.l10n.shellAccountHeaderPickTooltip : context.l10n.shellAccountHeaderReadingAsTooltip('$shown'),
      child: Semantics(
        button: true,
        label: context.l10n.shellAccountHeaderSwitchSemantics,
        child: Builder(builder: (ctx) {
          return InkResponse(
            onTap: busy ? null : () => _pick(ctx, ref, shown),
            radius: size / 2 + 6,
            child: SizedBox(
              width: size + 8,
              height: RasqSizes.minTap,
              child: Center(
                child: Stack(alignment: Alignment.center, children: [
                  DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: scheme.outlineVariant)),
                    child: RasqAvatar(imageUrl: avatarUrl, size: size, fallbackLabel: name, semanticsLabel: context.l10n.shellAccountHeaderAvatarSemantics),
                  ),
                  if (busy) SizedBox(width: size, height: size, child: CircularProgressIndicator(strokeWidth: 2, color: scheme.primary)),
                ]),
              ),
            ),
          );
        }),
      ),
    );
  }

  Future<void> _pick(BuildContext ctx, WidgetRef ref, AccountId? shown) async {
    final accounts = ref.read(sessionsProvider).value?.sessions ?? const <AccountSession>[];
    if (accounts.isEmpty) return;
    final picked = await showAccountPickerPanel(ctx, ref, id: id, accounts: [for (final s in accounts) s.account], selected: shown, marked: marked, markLabel: markLabel);
    if (picked == null || picked == shown) return;
    onPick(picked);
  }
}

/// スレッドページの < の右のアイコンを押したときのアカウントの選択 (D-415) を、[ctx] の位置に重ねて開く
/// (RASQ アカウントの行がボタンの位置に来る)。共有 FOW の見出しのアカウント (D-630) もこれを使う。選んだアカウント(閉じたら null)。
Future<AccountId?> showAccountPickerPanel(
  BuildContext ctx,
  WidgetRef ref, {
  required String id,
  required List<AccountId> accounts,
  AccountId? selected,
  List<AccountId> marked = const [],
  String markLabel = '',
  String? settingsLabel,
  VoidCallback? onSettings,
}) async {
  if (accounts.isEmpty) return null;
  final rasq = ref.read(rasqAccountProvider);
  final box = ctx.findRenderObject() as RenderBox;
  final origin = box.localToGlobal(Offset.zero);
  // ボタンの上に重ねて開く。錨は高さ 0 の線にして、その下に出す。
  final anchor = Rect.fromLTWH(origin.dx - RasqSpacing.sm, origin.dy, 0, 0);
  // 押したボタンの丸から広がって出て、閉じるときはその丸へ縮んで消える (ユーザー指定 2026-11-23)。
  final morph = GlobalKey<AccountPickerMorphState>();
  final button = Size.square(box.size.shortestSide);
  final picked = await ref.read(overlayManagerProvider).show(RasqOverlayEntry(
    id: '$id.pick',
    layer: OverlayLayer.dropdown,
    anchor: anchor,
    semanticsLabel: ctx.l10n.shellAccountPickerSemantics,
    builder: (context, handle) => AccountPickerMorph(
      key: morph,
      from: button,
      child: AccountPickerPanel(
        id: id,
        rasq: rasq,
        accounts: accounts,
        selected: selected,
        marked: marked,
        markLabel: markLabel,
        settingsLabel: settingsLabel,
        onSettings: onSettings == null
            ? null
            : () async {
                await morph.currentState?.dismiss();
                handle.cancel();
                onSettings();
              },
        onClose: () async {
          await morph.currentState?.dismiss();
          handle.cancel();
        },
        onPick: (a) async {
          await morph.currentState?.dismiss();
          handle.close(result: a.key);
        },
      ),
    ),
  ));
  if (picked is! String) return null;
  return accounts.where((a) => a.key == picked).firstOrNull;
}

/// アカウントの選択 (D-415): 上に RASQ アカウント(アイコン・表示名・@ハンドル・閉じる `^`)、下にその SNS アカウント。
/// いま読んでいるものにチェック、[marked] には印の文言([markLabel])を添える。
class AccountPickerPanel extends StatelessWidget {
  const AccountPickerPanel({
    super.key,
    required this.id,
    required this.rasq,
    required this.accounts,
    required this.selected,
    required this.onPick,
    required this.onClose,
    this.marked = const [],
    this.markLabel = '',
    this.settingsLabel,
    this.onSettings,
  });

  /// アカウントの選択の幅(スレッドの見出し・共有の FOW などで揃える、ユーザー指定 2026-11-23)。
  static const double width = 320;

  /// 下の ⚙ の行(呼び出し側が文言と行き先を決める。null なら出さない)。
  final String? settingsLabel;
  final VoidCallback? onSettings;

  final String id;
  final UserSummary rasq;
  final List<AccountId> accounts;
  final AccountId? selected;
  final ValueChanged<AccountId> onPick;
  final VoidCallback onClose;
  final List<AccountId> marked;
  final String markLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    return ConstrainedBox(
      key: ValueKey('$id.picker'),
      constraints: const BoxConstraints.tightFor(width: AccountPickerPanel.width),
      child: Material(
        color: scheme.surface,
        // ボタンに付く FOW の見た目 (D-659)。
        elevation: kFowElevation,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(RasqSizes.radiusLg), side: fowRimSide(scheme)),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: RasqSpacing.xs),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, 0, RasqSpacing.xs, RasqSpacing.xs),
              child: Row(children: [
                RasqAvatar(imageUrl: rasq.avatarUrl, size: RasqSizes.searchBarHeight, fallbackLabel: rasq.displayName),
                const SizedBox(width: RasqSpacing.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(rasq.displayName, key: ValueKey('$id.rasqName'), style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('@${rasq.account.handle}', style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                RasqIconButton(key: ValueKey('$id.close'), icon: Icons.keyboard_arrow_up, size: 20, tooltip: context.l10n.shellAccountPickerCloseTooltip, onPressed: onClose),
              ]),
            ),
            for (final a in accounts)
              InkWell(
                key: ValueKey('$id.item.${a.key}'),
                onTap: () => onPick(a),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm, vertical: 6),
                  child: Row(children: [
                    RasqSnsPill(account: a, showLabel: false, dotSize: 16),
                    const SizedBox(width: RasqSpacing.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text('$a', style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (markLabel.isNotEmpty && marked.contains(a))
                          Text(markLabel, key: ValueKey('$id.mark.${a.key}'), style: RasqTypography.caption.copyWith(color: tokens.link)),
                      ]),
                    ),
                    SizedBox(
                      width: 24,
                      child: a == selected ? Icon(Icons.check, key: ValueKey('$id.check.${a.key}'), size: 18, color: scheme.primary) : null,
                    ),
                  ]),
                ),
              ),
            if (settingsLabel != null && onSettings != null)
              Center(
                child: TextButton.icon(
                  key: ValueKey('$id.settings'),
                  onPressed: onSettings,
                  icon: Icon(Icons.settings, size: 18, color: tokens.link),
                  label: Text(settingsLabel!, style: RasqTypography.bodySmall.copyWith(color: tokens.link)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// 押したボタンの丸から、角丸のパネルへ変形して出る(中身はあとから見えてくる)。[dismiss] で逆に縮んで消える。
/// 動きを減らす設定のときは動かさない。
class AccountPickerMorph extends StatefulWidget {
  const AccountPickerMorph({super.key, required this.from, required this.child});

  /// 元のボタンの大きさ(丸の直径)。
  final Size from;
  final Widget child;

  @override
  State<AccountPickerMorph> createState() => AccountPickerMorphState();
}

class AccountPickerMorphState extends State<AccountPickerMorph> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  /// 縮んで消える(終わるまで待つ)。
  Future<void> dismiss() async {
    if (!mounted || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) return;
    try {
      await _c.reverse().orCancel;
    } on TickerCanceled {
      // 先に閉じられた。
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final t = Curves.easeInOutCubic.transform(_c.value);
          final fade = Curves.easeIn.transform(((_c.value - 0.35) / 0.65).clamp(0.0, 1.0));
          return ClipPath(clipper: _MorphClipper(t, widget.from), child: Opacity(opacity: fade, child: child));
        },
      );
}

/// 丸(元のボタン、左上を合わせる)→ 角丸の矩形。
class _MorphClipper extends CustomClipper<Path> {
  _MorphClipper(this.t, this.from);
  final double t;
  final Size from;

  @override
  Path getClip(Size size) {
    final w = from.width + (size.width - from.width) * t;
    final h = from.height + (size.height - from.height) * t;
    final r = from.shortestSide / 2 + (RasqSizes.radiusLg - from.shortestSide / 2) * t;
    return Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), Radius.circular(r)));
  }

  @override
  bool shouldReclip(_MorphClipper old) => old.t != t || old.from != from;
}
