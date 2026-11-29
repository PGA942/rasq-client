import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:rasq_models/rasq_models.dart';

import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import '../l10n/design_l10n.dart';

/// Standard error block used by TL / search / store screens.
///
/// Wireframe rules: a (replaceable) image, `Error:CODE Title`, a hint line;
/// 404/408 use the compact variant; TL errors recover via pull-to-refresh.
///
/// 画像の既定は RAi のエラーバナー (D-700、[RasqErrorBanner]): コードの系統ごとに 3 カット。小さい形(404 / 408)は小さく出す。
class RasqErrorView extends StatelessWidget {
  const RasqErrorView({super.key, required this.code, this.image, this.onRetry, this.retryLabel, this.compact});

  final ErrorCode code;
  final Widget? image;
  final VoidCallback? onRetry;
  /// 省略すると「見てみる」(表示の言語で、D-484)。
  final String? retryLabel;

  /// Force compact rendering; defaults to [ErrorCode.isCompact].
  final bool? compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isCompact = compact ?? code.isCompact;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.all(RasqSpacing.xl),
        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(
            width: isCompact ? 96 : 160,
            height: isCompact ? 96 : 160,
            child: image ?? RasqErrorBanner(code: code),
          ),
          SizedBox(height: isCompact ? RasqSpacing.xs : RasqSpacing.md),
          Text(code.display, style: RasqTypography.title.copyWith(color: scheme.onSurface), textAlign: TextAlign.center),
          if (code.message != null) ...[
            const SizedBox(height: RasqSpacing.xs),
            Text(code.message!, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant), textAlign: TextAlign.center),
          ],
          if (onRetry != null) ...[
            const SizedBox(height: RasqSpacing.lg),
            FilledButton.tonal(onPressed: onRetry, child: Text(retryLabel ?? context.designL10n.designErrorRetry)),
          ],
        ]),
      ),
    );
  }
}

/// Inner-frame error (inline, inside a tile): `Error:401 Unauthorized` + hint.
class RasqInlineErrorTile extends StatelessWidget {
  const RasqInlineErrorTile({super.key, required this.code, this.onTap});
  final ErrorCode code;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(RasqSpacing.md),
        decoration: BoxDecoration(border: Border.all(color: scheme.onSurface), borderRadius: BorderRadius.circular(12)),
        child: Column(children: [
          Text(code.display, style: RasqTypography.listTile.copyWith(color: scheme.onSurface)),
          if (code.message != null) Text(code.message!, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

/// RAi のエラーバナー (D-700 → D-758): コードの系統ごとの絵(各 3 カット、`assets/error_banners/`、480px の WebP、背景は透明)。
/// カットは出すたびに 3 つから抽選(ユーザー指定 2026-11-29「各エラー種別の 3 バナーからランダム抽選」)。同じ表示のあいだ
/// (描き直し)は同じカットのまま。飾りなので読み上げない(コードと文は横に文字で出る)。
class RasqErrorBanner extends StatefulWidget {
  const RasqErrorBanner({super.key, required this.code, this.cut});
  final ErrorCode code;

  /// カット(1〜3)。null = 抽選。
  final int? cut;

  /// 抽選に使う乱数(テストで差し替える)。
  static math.Random random = math.Random();

  /// 系統ごとのカットの数。
  static const cuts = 3;

  /// コード → 絵のジャンル(ファイル名の頭)。
  static String genreOf(ErrorCode code) => switch (code.family) {
        ErrorFamily.settings => 'app_a_settings',
        ErrorFamily.affectedSettings => 'app_b_affected_settings',
        ErrorFamily.pluginTransfer => 'app_c_plugin_transfer',
        ErrorFamily.dataCorruption => 'app_d_data_corruption',
        ErrorFamily.regulation => 'app_e_regulation',
        ErrorFamily.reserved => 'http_500',
        ErrorFamily.http => switch (int.tryParse(code.code) ?? 0) {
            401 || 403 || 407 => 'http_401',
            404 || 410 => 'http_404',
            408 || 504 || 524 || < 100 => 'http_408',
            >= 400 && < 500 => 'http_405',
            _ => 'http_500',
          },
      };

  /// 絵のアセットのパス(パッケージ rasq_design の中)。[cut] は 1〜[cuts]。
  static String assetOf(ErrorCode code, {required int cut}) => 'assets/error_banners/${genreOf(code)}_0${cut.clamp(1, cuts)}.webp';

  @override
  State<RasqErrorBanner> createState() => _RasqErrorBannerState();
}

class _RasqErrorBannerState extends State<RasqErrorBanner> {
  late int _cut = widget.cut ?? RasqErrorBanner.random.nextInt(RasqErrorBanner.cuts) + 1;

  @override
  void didUpdateWidget(RasqErrorBanner old) {
    super.didUpdateWidget(old);
    // 別の種類のエラーに変わったら引き直す。
    if (widget.cut != null) {
      _cut = widget.cut!;
    } else if (RasqErrorBanner.genreOf(old.code) != RasqErrorBanner.genreOf(widget.code)) {
      _cut = RasqErrorBanner.random.nextInt(RasqErrorBanner.cuts) + 1;
    }
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Image.asset(
          RasqErrorBanner.assetOf(widget.code, cut: _cut),
          package: 'rasq_design',
          key: ValueKey('errorBanner.${widget.code.code}'),
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => Icon(Icons.image_not_supported_outlined, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}
