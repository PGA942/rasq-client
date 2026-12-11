import 'package:flutter/material.dart';
import 'package:rasq_models/rasq_models.dart';

import '../theme/rasq_tokens_extension.dart';
import '../tokens/colors.dart';
import '../tokens/sizes.dart';
import '../platform/media_policy.dart';
import '../platform/media_image.dart';

/// Single avatar with optional presence ring/badge (LIVE / VC中).
///
/// L2 atomic. Geometry (size/position) is owned by the host: plugins may only
/// supply image source + decoration (スロットポリシー avatar slot).
class RasqAvatar extends StatelessWidget {
  const RasqAvatar({
    super.key,
    this.imageUrl,
    this.size = RasqSizes.avatarMd,
    this.presence = UserPresence.none,
    this.fallbackLabel,
    this.onTap,
    this.badge,
    this.badgeAlignment = Alignment.bottomRight,
    this.semanticsLabel,
    this.rounded = false,
    this.catEars = false,
    this.decorations = const [],
  });

  /// [UserSummary] の Cat(猫耳)とアイコンフレームを当てる (D-891 / D-892)。[showCat] / [showFrames] = 見る側の設定。
  static ({bool catEars, List<AvatarDecoration> decorations}) extrasOf(UserSummary u, {bool showCat = true, bool showFrames = true}) => (
        catEars: showCat && u.isCat && u.account.kind == SnsKind.misskey,
        decorations: showFrames && u.account.kind == SnsKind.misskey ? u.avatarDecorations : const <AvatarDecoration>[],
      );

  /// 猫耳 (D-891、Misskey の Cat)。アイコンの左上と右上に、アイコンの後ろから覗く耳。
  final bool catEars;

  /// アイコンフレーム (D-892、Misskey のアイコンデコレーション)。アイコンの 2 倍の大きさで上に重ねる(はみ出して描く)。
  final List<AvatarDecoration> decorations;

  final Uri? imageUrl;
  final double size;
  final UserPresence presence;

  /// Shown when no image is available (first character is used; `?` when null or empty).
  final String? fallbackLabel;
  final VoidCallback? onTap;

  /// Arbitrary overlay widget (e.g. SNS pill, count) placed at [badgeAlignment].
  final Widget? badge;
  final Alignment badgeAlignment;
  final String? semanticsLabel;

  /// 角丸(一辺の 20%)の枠にする(false = 丸)。アイコンに埋め込まれたテーマの予約ビット(フレーム = 角丸)で使う (D-580)。
  final bool rounded;

  @override
  Widget build(BuildContext context) {
    final tokens = RasqTokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    final ringColor = switch (presence) {
      UserPresence.live => tokens.live,
      UserPresence.inVc => tokens.inVc,
      UserPresence.none => null,
    };

    Widget clip({required Widget child}) => rounded ? ClipRRect(borderRadius: BorderRadius.circular(size * 0.2), child: child) : ClipOval(child: child);
    Widget circle = clip(
      child: SizedBox(
        width: size,
        height: size,
        // プラグインの面では、その権限で読めない URL は読まずに頭文字 (D-407)。
        child: imageUrl == null || !rasqMediaAllowed(context, imageUrl)
            ? ColoredBox(
                color: RasqColors.accent,
                child: ExcludeSemantics(
                  child: Center(
                    child: Text(
                      fallbackLabel?.characters.firstOrNull ?? '?',
                      style: TextStyle(color: RasqColors.white, fontSize: size * 0.42, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              )
            : Image(
                image: rasqMediaImage(context, imageUrl!, decodeWidth: size),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => ColoredBox(color: scheme.surfaceContainerHighest),
              ),
      ),
    );

    if (ringColor != null) {
      circle = Container(
        padding: EdgeInsets.all(size * 0.06),
        decoration: rounded
            ? BoxDecoration(borderRadius: BorderRadius.circular(size * 0.26), border: Border.all(color: ringColor, width: size * 0.06))
            : BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ringColor, width: size * 0.06)),
        child: circle,
      );
    }

    final children = <Widget>[
      // 耳はアイコンの後ろ(上へはみ出す)。
      if (catEars) Positioned(left: -size * 0.04, right: -size * 0.04, top: -size * 0.22, height: size * 0.62, child: IgnorePointer(child: CustomPaint(key: const ValueKey('avatar.catEars'), painter: _CatEarsPainter(outer: scheme.outline, inner: const Color(0xFFF4A6B8))))),
      circle,
      // アイコンフレームは上に、2 倍の大きさで真ん中から(Misskey の描き方)。
      for (final (i, d) in decorations.indexed)
        Positioned(
          left: -size / 2,
          top: -size / 2,
          width: size * 2,
          height: size * 2,
          child: IgnorePointer(
            child: Transform.translate(
              offset: Offset(d.offsetX * size, d.offsetY * size),
              child: Transform.rotate(
                angle: d.angle * 2 * 3.141592653589793,
                child: Transform.flip(
                  flipX: d.flipH,
                  child: rasqMediaAllowed(context, d.url)
                      ? Image(key: ValueKey('avatar.decoration.$i'), image: rasqMediaImage(context, d.url, decodeWidth: size * 2), fit: BoxFit.contain, errorBuilder: (_, _, _) => const SizedBox.shrink())
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
    ];
    if (presence == UserPresence.live) {
      children.add(Positioned(
        left: 0,
        right: 0,
        bottom: -size * 0.08,
        child: Center(
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: size * 0.12, vertical: size * 0.02),
            decoration: BoxDecoration(color: tokens.live, borderRadius: BorderRadius.circular(4)),
            child: Text('LIVE', style: TextStyle(color: RasqColors.white, fontSize: size * 0.2, fontWeight: FontWeight.w800)),
          ),
        ),
      ));
    }
    if (badge != null) {
      children.add(Positioned.fill(child: Align(alignment: badgeAlignment, child: badge)));
    }

    Widget result = SizedBox(
      width: size,
      height: size,
      child: Stack(clipBehavior: Clip.none, children: children),
    );
    if (semanticsLabel != null) {
      result = Semantics(label: semanticsLabel, image: true, child: result);
    }
    if (onTap != null) {
      result = GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: result);
    }
    return result;
  }
}

/// Stacked group avatar used by VC participants / grouped notifications /
/// DM rooms ("アイコン（シングル・グループ・VC中・LIVE表示）").
class RasqGroupAvatar extends StatelessWidget {
  const RasqGroupAvatar({
    super.key,
    required this.users,
    this.size = RasqSizes.avatarMd,
    this.maxVisible = 3,
    this.overflowCount,
  });

  final List<UserSummary> users;
  final double size;
  final int maxVisible;

  /// Explicit "+N" override; defaults to `users.length - maxVisible`.
  final int? overflowCount;

  @override
  Widget build(BuildContext context) {
    final visible = users.take(maxVisible).toList();
    final extra = overflowCount ?? (users.length - visible.length);
    final step = size * 0.55;
    final width = size + step * (visible.length - 1).clamp(0, maxVisible) + (extra > 0 ? step : 0);
    return SizedBox(
      width: width,
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < visible.length; i++)
            Positioned(
              left: step * i,
              child: RasqAvatar(
                imageUrl: visible[i].avatarUrl,
                size: size,
                presence: visible[i].presence,
                fallbackLabel: visible[i].displayName,
              ),
            ),
          if (extra > 0)
            Positioned(
              left: step * visible.length,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(shape: BoxShape.circle, color: RasqColors.accent),
                alignment: Alignment.center,
                child: Text('+$extra', style: TextStyle(color: RasqColors.white, fontSize: size * 0.34, fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
    );
  }
}

/// 猫耳 (D-891): 左右に 1 つずつ、外側の三角と内側の薄い三角。描く枠はアイコンの幅で、耳の根元は枠の下端(アイコンの上の縁の後ろ)。
class _CatEarsPainter extends CustomPainter {
  _CatEarsPainter({required this.outer, required this.inner});
  final Color outer;
  final Color inner;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Path ear(bool left) {
      // 根元の 2 点と先。先は外側へ少し開く。
      final base0 = Offset(left ? w * 0.04 : w * 0.96, h * 0.98);
      final base1 = Offset(left ? w * 0.46 : w * 0.54, h * 0.62);
      final tip = Offset(left ? w * 0.06 : w * 0.94, 0);
      return Path()
        ..moveTo(base0.dx, base0.dy)
        ..quadraticBezierTo(tip.dx + (left ? -w * 0.02 : w * 0.02), h * 0.4, tip.dx, tip.dy)
        ..quadraticBezierTo((tip.dx + base1.dx) / 2, h * 0.2, base1.dx, base1.dy)
        ..close();
    }

    Path innerEar(bool left) {
      final base0 = Offset(left ? w * 0.12 : w * 0.88, h * 0.9);
      final base1 = Offset(left ? w * 0.38 : w * 0.62, h * 0.66);
      final tip = Offset(left ? w * 0.11 : w * 0.89, h * 0.2);
      return Path()
        ..moveTo(base0.dx, base0.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(base1.dx, base1.dy)
        ..close();
    }

    final o = Paint()..color = outer;
    final i = Paint()..color = inner;
    for (final left in const [true, false]) {
      canvas.drawPath(ear(left), o);
      canvas.drawPath(innerEar(left), i);
    }
  }

  @override
  bool shouldRepaint(_CatEarsPainter old) => old.outer != outer || old.inner != inner;
}

/// 見る側の Cat / アイコンフレームの表示の設定 (D-891 / D-892)。アプリの一番下に置く。無ければどちらも出す。
class RasqAvatarExtrasScope extends InheritedWidget {
  const RasqAvatarExtrasScope({super.key, required this.cat, required this.frames, required super.child});
  final bool cat;
  final bool frames;

  static ({bool cat, bool frames}) of(BuildContext context) {
    final s = context.dependOnInheritedWidgetOfExactType<RasqAvatarExtrasScope>();
    return (cat: s?.cat ?? true, frames: s?.frames ?? true);
  }

  @override
  bool updateShouldNotify(RasqAvatarExtrasScope old) => old.cat != cat || old.frames != frames;
}

/// [u] の Cat(猫耳)とアイコンフレームを当てたアイコン (D-891 / D-892)。見る側の設定は [RasqAvatarExtrasScope]。
class RasqUserAvatar extends StatelessWidget {
  const RasqUserAvatar({super.key, required this.user, this.size = RasqSizes.avatarMd, this.onTap, this.rounded = false, this.badge, this.badgeAlignment = Alignment.bottomRight, this.semanticsLabel, this.presence});
  final UserSummary user;
  final double size;
  final VoidCallback? onTap;
  final bool rounded;
  final Widget? badge;
  final Alignment badgeAlignment;
  final String? semanticsLabel;

  /// 省略すると [UserSummary.presence]。
  final UserPresence? presence;

  @override
  Widget build(BuildContext context) {
    final show = RasqAvatarExtrasScope.of(context);
    final x = RasqAvatar.extrasOf(user, showCat: show.cat, showFrames: show.frames);
    return RasqAvatar(imageUrl: user.avatarUrl, size: size, presence: presence ?? user.presence, fallbackLabel: user.displayName, onTap: onTap, rounded: rounded, badge: badge, badgeAlignment: badgeAlignment, semanticsLabel: semanticsLabel, catEars: x.catEars, decorations: x.decorations);
  }
}
