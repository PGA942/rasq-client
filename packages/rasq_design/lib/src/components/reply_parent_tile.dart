import 'package:flutter/material.dart';

import 'package:rasq_models/rasq_models.dart';

import '../tokens/sizes.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'avatar.dart';
import 'blurred_image.dart';
import '../platform/media_image.dart';
import '../platform/media_policy.dart';
import '../l10n/design_l10n.dart';

/// リプライ元投稿の省略タイル (D-069、L2 composite `ReplyParentTile`)。
///
/// ワイヤーフレーム p.5 の DM ルーム/通知の形: 小アバター + 名前、右端に
/// 「N件の添付ファイル/リンク」のサマリー、下に本文 1 行。アバターの下から
/// **スレッド線(stem)**が伸びて、下の返信タイルへ繋がる。
/// TL に流れてきたリプライ・リプライ欄(スレッド展開)の 1 つ前の投稿で共用。
///
/// スレッド展開画面では [tall] (D-650): 高さは [tallHeight](ふつうの約 1.7 倍)、アイコンのすぐ右に正方形の画像の見本、
/// 名前と本文(2 行)はその右へ。線は投稿タイルのアイコンの中心に揃える。
class RasqReplyParentTile extends StatelessWidget {
  const RasqReplyParentTile({super.key, required this.author, required this.content, this.attachmentSummary, this.onTap, this.tall = false, this.preview, this.previewHidden = false, this.lineAbove = false});

  final UserSummary author;

  /// 本文の抜粋(ホストが RSL を 1 行の RichText にして渡す)。
  final Widget content;

  /// 右端の添付サマリー(「1件の添付ファイル」「1件の添付リンク」等)。
  /// null = 非表示。
  final String? attachmentSummary;
  final VoidCallback? onTap;

  /// スレッド展開画面の形 (D-650)。
  final bool tall;

  /// 正方形の見本にする画像([tall] のときだけ)。null = 見本を出さない(名前と本文は左へ詰める)。
  final Uri? preview;

  /// 見本を隠すか(閲覧注意 / CW)。ぼけた絵で出す。
  final bool previewHidden;

  /// 上の投稿から線が来ているか([tall] のときだけ)。
  final bool lineAbove;

  /// [tall] の高さ(文字を大きくしていれば伸びる)。
  static const tallHeight = 80.0;

  /// [tall] の見本の一辺。
  static const previewSize = 64.0;

  @override
  Widget build(BuildContext context) {
    if (tall) return _buildTall(context);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: onTap != null,
      label: context.designL10n.designReplyParentSemantics(author.displayName),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // 左列: 小アバター + 下へ伸びるスレッド線(返信タイルへ接続)。
              SizedBox(
                width: RasqSizes.avatarMd,
                child: Column(children: [
                  RasqAvatar(imageUrl: author.avatarUrl, size: 22, fallbackLabel: author.displayName),
                  Expanded(
                    child: Center(child: Container(width: 2, margin: const EdgeInsets.only(top: 2), color: scheme.outlineVariant)),
                  ),
                ]),
              ),
              const SizedBox(width: RasqSpacing.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Expanded(
                      child: Text(author.displayName, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (attachmentSummary != null)
                      Padding(
                        padding: const EdgeInsets.only(left: RasqSpacing.sm),
                        child: Text(attachmentSummary!, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
                      ),
                  ]),
                  Padding(padding: const EdgeInsets.only(top: 1, bottom: 6), child: content),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildTall(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const avatar = RasqSizes.avatarMd;
    const avatarTop = (tallHeight - avatar) / 2;
    const lineLeft = RasqSpacing.page + RasqSizes.avatarLg / 2 - 1;
    final line = ColoredBox(color: scheme.outlineVariant);
    final url = preview;
    return Semantics(
      button: onTap != null,
      label: context.designL10n.designReplyParentSemantics(author.displayName),
      child: InkWell(
        onTap: onTap,
        child: Stack(children: [
          if (lineAbove) Positioned(key: const ValueKey('replyParent.lineAbove'), left: lineLeft, top: 0, width: 2, height: avatarTop - 2, child: line),
          Positioned(key: const ValueKey('replyParent.lineBelow'), left: lineLeft, top: avatarTop + avatar + 2, bottom: 0, width: 2, child: line),
          Padding(
            padding: const EdgeInsets.only(left: RasqSpacing.page, right: RasqSpacing.page),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: tallHeight),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: avatarTop),
                  child: SizedBox(width: RasqSizes.avatarLg, child: Center(child: RasqAvatar(imageUrl: author.avatarUrl, size: avatar, fallbackLabel: author.displayName))),
                ),
                if (url != null)
                  Padding(
                    padding: const EdgeInsets.only(left: RasqSpacing.xs, top: (tallHeight - previewSize) / 2),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
                      child: SizedBox.square(key: const ValueKey('replyParent.preview'), dimension: previewSize, child: _preview(context, url)),
                    ),
                  ),
                const SizedBox(width: RasqSpacing.sm),
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(minHeight: tallHeight),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(vertical: RasqSpacing.xs),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(author.displayName, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: RasqSpacing.xxs),
                      content,
                      // 見本の分だけ名前の幅が狭いので、添付の数は名前の右ではなく本文の下。
                      if (attachmentSummary != null) Text(attachmentSummary!, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _preview(BuildContext context, Uri url) {
    final scheme = Theme.of(context).colorScheme;
    Widget broken() => ColoredBox(color: scheme.surfaceContainerHighest, child: Icon(Icons.image_outlined, color: scheme.onSurfaceVariant));
    if (!rasqMediaAllowed(context, url)) return broken();
    if (previewHidden) return RasqBlurredImage(url: url);
    return Image(image: rasqMediaImage(context, url, decodeWidth: previewSize * 2), fit: BoxFit.cover, errorBuilder: (_, _, _) => broken());
  }
}
