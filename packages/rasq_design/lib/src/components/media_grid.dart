import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:rasq_models/rasq_models.dart';

import '../theme/rasq_tokens_extension.dart';
import '../tokens/colors.dart';
import '../tokens/sizes.dart';
import '../tokens/spacing.dart';
import '../platform/media_policy.dart';
import '../platform/low_resource.dart';
import '../platform/media_image.dart';
import '../l10n/design_l10n.dart';
import 'blurred_image.dart';

/// MediaGrid — layout auto-adjusts by count (1枚フル幅 / 2枚横並び / 3枚以上グリッド、
/// [maxVisible] を超える分は最後のタイルに「+N」。5 枚以上を見せるときの既定の向きは**横** (D-589): 4:3 の窓に 2 枚ずつの列を
/// 横に送る。スレッド展開など縦に全部並べたい所は [overflowAxis] を [Axis.vertical] にすると 2 列の行が続く、D-177),
/// media types may be mixed, and sensitive state is independent per tile.
///
/// Reveal state is ephemeral UI state, so it lives inside the widget
/// (emit/on scope); it is **not** business state and never reaches the store.
/// 全画面表示と揃えたいとき (D-510) は [revealed] / [onReveal] でホストが持つ(1 枚ずつ。1 枚を開いても他は開かない)。
class RasqMediaGrid extends StatefulWidget {
  const RasqMediaGrid({
    super.key,
    required this.items,
    this.onTapTile,
    this.onPlayTile,
    this.revealed,
    this.onReveal,
    this.maxVisible = 4,
    this.borderRadius = RasqSizes.radiusMd,
    this.singleAspectRatio = 16 / 9,
    this.gridAspectRatio = 1,
    this.arrangement = RasqMediaArrangement.auto,
    this.overflowAxis = Axis.horizontal,
    this.maxHeight,
    this.tileOverlay,
  });

  final List<MediaItem> items;

  /// タイルに重ねるもの([items] の番号 → 重ねるもの、null なら無し)。クッションの下 / 「+n」のタイルには重ねない。
  /// 投票の選択肢のメディアの投票ボタン (D-888) など。
  final Widget? Function(int index)? tileOverlay;

  /// Tap on a revealed tile (index into [items]).
  final ValueChanged<int>? onTapTile;

  /// 動画タイルの再生バッジ(インライン再生、D-201)。null ならバッジは飾り(タイルのタップと同じ)。
  final ValueChanged<int>? onPlayTile;

  /// 開いた(クッションを外した)タイルの [MediaItem.id]。null ならウィジェットの中で持つ。
  final Set<String>? revealed;

  /// タイルのクッションを外したとき([MediaItem.id])。[revealed] を渡すならこれも渡す。
  final ValueChanged<String>? onReveal;
  final int maxVisible;
  final double borderRadius;
  final double singleAspectRatio;
  final double gridAspectRatio;

  /// 格子の最大の高さ(null = 上限なし)。越えるぶんは枠で切る(各マスは cover なので、真ん中が残る)。
  final double? maxHeight;

  /// 並べ方 (D-580)。既定は枚数で決める今の並び。投稿者のアイコンのテーマの予約 3 ビット(並び 横 / 縦・隙間 そのまま / 詰める)で
  /// 替えるときに渡す。
  final RasqMediaArrangement arrangement;

  /// [arrangement] が [RasqMediaArrangement.auto] で 5 枚以上を見せるときの向き (D-589)。既定は横(4:3 の窓に 2 枚ずつの列を
  /// 横に送る = 横・詰めると同じ)。[Axis.vertical] は D-177 の 2 列の行。
  final Axis overflowAxis;

  @override
  State<RasqMediaGrid> createState() => _RasqMediaGridState();
}

class _RasqMediaGridState extends State<RasqMediaGrid> {
  final Set<String> _revealed = {};

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    if (rasqUltraLowResource) return _attachmentButtons(context, items);
    final radius = BorderRadius.circular(widget.borderRadius);

    final visible = items.length > widget.maxVisible ? widget.maxVisible : items.length;
    Widget tile(int i) => _MediaTile(
          item: items[i],
          revealed: (widget.revealed ?? _revealed).contains(items[i].id),
          overflow: i == widget.maxVisible - 1 && items.length > widget.maxVisible ? items.length - widget.maxVisible : 0,
          onReveal: () {
            final id = items[i].id;
            if (widget.revealed == null) setState(() => _revealed.add(id));
            widget.onReveal?.call(id);
          },
          onTap: widget.onTapTile == null ? null : () => widget.onTapTile!(i),
          onPlay: widget.onPlayTile == null ? null : () => widget.onPlayTile!(i),
          extra: widget.tileOverlay?.call(i),
        );

    const gap = SizedBox.square(dimension: RasqSpacing.mediaGap);
    if (widget.arrangement != RasqMediaArrangement.auto && visible > 1) {
      return ClipRRect(borderRadius: radius, child: _arranged(widget.arrangement, items, visible, tile, radius: widget.borderRadius));
    }
    final Widget body = switch (visible) {
      1 => AspectRatio(aspectRatio: items.first.aspectRatio?.clamp(0.6, 2.2) ?? widget.singleAspectRatio, child: tile(0)),
      2 => AspectRatio(
          aspectRatio: widget.singleAspectRatio,
          child: Row(children: [Expanded(child: tile(0)), gap, Expanded(child: tile(1))]),
        ),
      3 => AspectRatio(
          aspectRatio: widget.singleAspectRatio,
          child: Row(children: [
            Expanded(child: tile(0)),
            gap,
            Expanded(child: Column(children: [Expanded(child: tile(1)), gap, Expanded(child: tile(2))])),
          ]),
        ),
      4 => AspectRatio(
          aspectRatio: widget.gridAspectRatio,
          child: Column(children: [
            Expanded(child: Row(children: [Expanded(child: tile(0)), gap, Expanded(child: tile(1))])),
            gap,
            Expanded(child: Row(children: [Expanded(child: tile(2)), gap, Expanded(child: tile(3))])),
          ]),
        ),
      // 5 枚以上 (D-589): 既定は横に送る(横・詰めると同じ列)。
      _ when widget.overflowAxis == Axis.horizontal => _packedColumns(items, visible, tile, key: const ValueKey('media.auto.horizontal')),
      // 縦に全部見せる (D-177): 2 列の行を枚数分(奇数なら最後は 1 枚で全幅)。
      _ => Column(children: [
          for (var r = 0; r * 2 < visible; r++) ...[
            if (r > 0) gap,
            AspectRatio(
              aspectRatio: widget.gridAspectRatio * 2,
              child: r * 2 + 1 < visible ? Row(children: [Expanded(child: tile(r * 2)), gap, Expanded(child: tile(r * 2 + 1))]) : tile(r * 2),
            ),
          ],
        ]),
    };
    final capped = widget.maxHeight == null ? body : ConstrainedBox(constraints: BoxConstraints(maxHeight: widget.maxHeight!), child: body);
    return ClipRRect(borderRadius: radius, child: capped);
  }

  Widget _attachmentButtons(BuildContext context, List<MediaItem> items) {
    final onTap = widget.onTapTile;
    if (onTap == null) return const SizedBox.shrink();
    final l10n = context.designL10n;
    return Wrap(
      spacing: RasqSpacing.xs,
      children: [
        for (final (index, item) in items.take(widget.maxVisible).indexed)
          if (rasqMediaAllowed(context, item.url))
            TextButton.icon(
              key: ValueKey('media.open.${item.id}'),
              icon: Icon(item.sensitive ? Icons.visibility_off_outlined : Icons.attach_file),
              label: Text(items.length == 1 ? l10n.designMediaReveal : '${l10n.designMediaReveal} ${index + 1}'),
              onPressed: () {
                if (item.sensitive && !(widget.revealed ?? _revealed).contains(item.id)) {
                  if (widget.revealed == null) setState(() => _revealed.add(item.id));
                  widget.onReveal?.call(item.id);
                  return;
                }
                onTap(index);
              },
            ),
      ],
    );
  }
}

/// 添付メディアの並べ方 (D-580、アイコンのテーマの予約 3 ビット。仮組みの「閲覧する」の見本と同じ)。
enum RasqMediaArrangement {
  /// 枚数で決める(今までどおり)。
  auto,

  /// 横・そのまま: 1 行に同じ高さで、形はそのまま。横に送る。
  horizontal,

  /// 横・詰める: 4:3 の窓に 2 + 2 + 1 の列、横に送る。
  horizontalPacked,

  /// 縦・そのまま: 2 列の 4:3 の枠に、形を保って真ん中に。
  vertical,

  /// 縦・詰める: 2 列に隙間なく積む(形はそのまま)。
  verticalPacked;

  /// 予約 3 ビットの「縦」「詰める」から。
  static RasqMediaArrangement of({required bool vertical, required bool packed}) =>
      vertical ? (packed ? verticalPacked : RasqMediaArrangement.vertical) : (packed ? horizontalPacked : horizontal);

  /// 横に送る並びか (D-589)。既定([auto])も横。横に送る並びでは 4 枚までの制限を既定では掛けない(送れば全部見える)。
  bool get horizontalAxis => this == auto || this == horizontal || this == horizontalPacked;
}

/// 4:3 の窓に 2 枚ずつの列を横に送る(横・詰める、D-580 / 既定の 5 枚以上、D-589)。2 枚なら 1 枚ずつの 2 列。
/// 3 列以上あるときは、次の列が少し覗くように列を細くする(送れることが分かるように)。
Widget _packedColumns(List<MediaItem> items, int visible, Widget Function(int) tile, {required Key key}) {
  const g = RasqSpacing.mediaGap;
  final cols = <List<int>>[
    if (visible == 2) ...[[0], [1]] else
      for (var a = 0; a < visible; a += 2) [a, if (a + 1 < visible) a + 1],
  ];
  return AspectRatio(
    key: key,
    aspectRatio: 4 / 3,
    child: LayoutBuilder(builder: (context, c) {
      final colW = (c.maxWidth - g) / (cols.length > 2 ? 2.25 : 2);
      return ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cols.length,
        separatorBuilder: (_, _) => const SizedBox(width: g),
        itemBuilder: (_, k) {
          final col = cols[k];
          return SizedBox(
            width: colW,
            // 1 枚の列(2 枚のとき・奇数の最後)は列の高さいっぱい。
            child: col.length == 2 ? Column(children: [Expanded(child: tile(col[0])), const SizedBox(height: g), Expanded(child: tile(col[1]))]) : tile(col[0]),
          );
        },
      );
    }),
  );
}

/// 横に並べる(詰めない)ときの高さ (D-759、ユーザー指定 2026-11-29「横方向複数枚表示時の画像高を今の 1.3 倍ぐらい」: 160 → 208)。
const double kRasqMediaStripHeight = 208;

Widget _arranged(RasqMediaArrangement a, List<MediaItem> items, int visible, Widget Function(int) tile, {double radius = 0}) {
  const g = RasqSpacing.mediaGap;
  double ratio(int i) => (items[i].aspectRatio ?? 1).clamp(0.4, 2.5);
  switch (a) {
    case RasqMediaArrangement.horizontal:
      return SizedBox(
        key: const ValueKey('media.arranged.horizontal'),
        height: kRasqMediaStripHeight,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: visible,
          separatorBuilder: (_, _) => const SizedBox(width: g),
          itemBuilder: (_, i) => SizedBox(width: kRasqMediaStripHeight * ratio(i), child: tile(i)),
        ),
      );
    case RasqMediaArrangement.horizontalPacked:
      return _packedColumns(items, visible, tile, key: const ValueKey('media.arranged.horizontalPacked'));
    case RasqMediaArrangement.vertical:
      return Column(key: const ValueKey('media.arranged.vertical'), children: [
        for (var r = 0; r * 2 < visible; r++) ...[
          if (r > 0) const SizedBox(height: g),
          Row(children: [
            for (final i in [r * 2, r * 2 + 1]) ...[
              if (i == r * 2 + 1) const SizedBox(width: g),
              Expanded(
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: i < visible ? Center(child: AspectRatio(aspectRatio: ratio(i), child: tile(i))) : const SizedBox.shrink(),
                ),
              ),
            ],
          ]),
        ],
      ]);
    case RasqMediaArrangement.verticalPacked:
    case RasqMediaArrangement.auto:
      // 2 列に、短い方の列へ順に積む(石垣)。
      final cols = [<int>[], <int>[]];
      final heights = [0.0, 0.0];
      for (var i = 0; i < visible; i++) {
        final c = heights[0] <= heights[1] ? 0 : 1;
        cols[c].add(i);
        heights[c] += 1 / ratio(i);
      }
      // 列の下端が揃わないとき (2026-11-18 ユーザー指定): 短いほうの列の下の角が、外側の角丸から外れて尖って見える。
      // 列ごとに下の 2 つの角を丸める(揃っていれば外側の ClipRRect だけ = 今までどおり)。
      return LayoutBuilder(key: const ValueKey('media.arranged.verticalPacked'), builder: (context, c) {
        final colW = (c.maxWidth - g) / 2;
        double px(List<int> col) => col.fold(0.0, (h, i) => h + colW / ratio(i)) + g * (col.length - 1).clamp(0, col.length);
        final ragged = (px(cols[0]) - px(cols[1])).abs() > 0.5;
        final bottom = BorderRadius.vertical(bottom: Radius.circular(ragged ? radius : 0));
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (k, col) in cols.indexed) ...[
            if (k == 1) const SizedBox(width: g),
            Expanded(
              child: ClipRRect(
                key: ValueKey('media.packedColumn.$k.${ragged ? 'rounded' : 'flat'}'),
                borderRadius: bottom,
                child: Column(children: [
                  for (final (j, i) in col.indexed) ...[
                    if (j > 0) const SizedBox(height: g),
                    AspectRatio(aspectRatio: ratio(i), child: tile(i)),
                  ],
                ]),
              ),
            ),
          ],
        ]);
      });
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile({required this.item, required this.revealed, required this.overflow, required this.onReveal, this.onTap, this.onPlay, this.extra});
  final VoidCallback? onPlay;
  final Widget? extra;

  final MediaItem item;
  final bool revealed;
  final int overflow;
  final VoidCallback onReveal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hidden = item.sensitive && !revealed;

    // プラグインの面では、その権限で読めない URL は読まない (D-407)。
    final thumb = item.thumbnailUrl ?? item.url;
    Widget content = switch (item.type) {
      MediaType.image || MediaType.gif || MediaType.video when !rasqMediaAllowed(context, thumb) =>
        ColoredBox(color: scheme.surfaceContainerHighest, child: Icon(Icons.broken_image_outlined, color: scheme.onSurfaceVariant)),
      // 隠しているあいだは、最初の 1 コマを縮めたぼけた絵だけ (D-648。動く GIF は復号時の縮小が効かないので、縮小の指定だけに頼らない)。
      MediaType.image || MediaType.gif || MediaType.video when hidden => RasqBlurredImage(url: thumb),
      // タイルの幅の 2 倍でデコードする(D-550)。覆って敷くので、横長の絵(16:9 まで)でも高さが足りるように 2 倍にする。
      // 低リソースモード (D-827) で絵の大きさが分かれば、タイルを覆うぶんだけ([rasqMediaCoverWidth])。
      MediaType.image || MediaType.gif || MediaType.video => LayoutBuilder(
          builder: (context, c) => Image(
            image: rasqMediaImage(context, thumb, decodeWidth: rasqMediaCoverWidth(item, c, low: RasqLowResourceScope.of(context))),
            fit: BoxFit.cover,
            filterQuality: FilterQuality.low,
            errorBuilder: (_, _, _) => ColoredBox(color: scheme.surfaceContainerHighest, child: Icon(Icons.broken_image_outlined, color: scheme.onSurfaceVariant)),
          ),
        ),
      // ファイル (D-841): 種類ごとのアイコン(音声 / 表 / PDF)。開くと全画面のビューワーで表示(再生)する。
      MediaType.file => ColoredBox(
          color: scheme.surfaceContainer,
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(
                key: ValueKey('media.file.${item.fileKind.name}.${item.id}'),
                switch (item.fileKind) {
                  MediaFileKind.audio => Icons.music_note_outlined,
                  MediaFileKind.csv => Icons.table_chart_outlined,
                  MediaFileKind.pdf => Icons.picture_as_pdf_outlined,
                  MediaFileKind.other => Icons.insert_drive_file_outlined,
                },
                color: scheme.onSurfaceVariant,
                size: 32,
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(item.fileName ?? item.url.pathSegments.lastOrNull ?? 'file', maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
              ),
            ]),
          ),
        ),
    };

    final overlays = <Widget>[Positioned.fill(child: content)];

    // 音声 (D-842): 右上の ▶ でその場の再生バー(タイルのタップは全画面)。
    if (item.fileKind == MediaFileKind.audio && onPlay != null && !hidden) {
      overlays.add(Positioned(
        right: 6,
        top: 6,
        child: Semantics(
          button: true,
          label: context.designL10n.designMediaPlay,
          child: GestureDetector(key: ValueKey('media.play.${item.id}'), onTap: onPlay, child: Icon(Icons.play_circle_fill, color: scheme.primary, size: 32)),
        ),
      ));
    }
    if (item.type == MediaType.video) {
      overlays.add(Center(
        child: onPlay == null
            ? const Icon(Icons.play_circle_fill, color: RasqColors.white, size: 48)
            : Semantics(button: true, label: context.designL10n.designMediaPlay, child: GestureDetector(key: ValueKey('media.play.${item.id}'), onTap: onPlay, child: const Icon(Icons.play_circle_fill, color: RasqColors.white, size: 48))),
      ));
      if (item.duration != null) {
        overlays.add(Positioned(right: 6, bottom: 6, child: _Chip(_fmt(item.duration!))));
      }
    }
    if (item.type == MediaType.gif) {
      overlays.add(const Positioned(left: 6, bottom: 6, child: _Chip('GIF')));
    }
    if (item.alt != null && item.alt!.isNotEmpty) {
      overlays.add(const Positioned(left: 6, top: 6, child: _Chip('ALT')));
    }
    if (extra != null && !hidden && overflow == 0) overlays.add(Positioned.fill(child: extra!));
    if (overflow > 0) {
      overlays.add(Positioned.fill(
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.45),
          child: Center(child: Text('+$overflow', style: const TextStyle(color: RasqColors.white, fontSize: 24, fontWeight: FontWeight.w700))),
        ),
      ));
    }

    if (hidden) overlays.add(Positioned.fill(child: RasqSensitiveCushion(key: ValueKey('media.cushion.${item.id}'), onReveal: onReveal, backdropBlur: false)));

    return Semantics(
      label: item.alt ?? (item.type == MediaType.file ? item.fileName : null),
      image: item.type != MediaType.file,
      button: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: hidden ? onReveal : onTap,
        child: Stack(fit: StackFit.expand, children: overlays),
      ),
    );
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(d.inHours > 0 ? 2 : 1, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }
}

/// センシティブ / CW のメディアに被せるクッション (D-510): ぼかし + 「センシティブな可能性のあるメディアです」+ 表示するボタン。
/// タイル(RasqMediaGrid)と全画面表示で同じもの。メディアの上に `Positioned.fill` で重ねる(背面をぼかす)。
/// [onReveal] が null なら外せない面(セーフモード / 見守り中で出さないメディア): 文言だけで、ボタンは無い。
class RasqSensitiveCushion extends StatelessWidget {
  const RasqSensitiveCushion({super.key, this.onReveal, this.large = false, this.backdropBlur = true});
  final VoidCallback? onReveal;

  /// 背面をぼかすか。タイムラインのタイルは false(下の絵をもともとぼけた小さいデコードで出す。背面のぼかしは
  /// スクロール中に重い、D-550)。全画面表示は true。
  final bool backdropBlur;

  /// 全画面表示向け(文字とボタンを大きく)。
  final bool large;

  @override
  Widget build(BuildContext context) {
    final tokens = RasqTokens.of(context);
    final l = context.designL10n;
    final locked = onReveal == null;
    Widget blur(Widget child) => backdropBlur ? BackdropFilter(filter: ImageFilter.blur(sigmaX: large ? 32 : 16, sigmaY: large ? 32 : 16), child: child) : child;
    final cushion = ClipRect(
      child: blur(
        ColoredBox(
          color: tokens.sensitiveOverlay,
          child: Stack(children: [
            Center(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (large) Icon(locked ? Icons.visibility_off_outlined : Icons.warning_amber_rounded, color: RasqColors.white, size: 40),
                  if (large) const SizedBox(height: 8),
                  Text(locked ? l.designMediaHidden : l.designMediaSensitive, textAlign: TextAlign.center, style: TextStyle(color: RasqColors.white, fontSize: large ? 15 : 12, fontWeight: FontWeight.w600)),
                  if (large && !locked) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: onReveal,
                      icon: const Icon(Icons.visibility, color: RasqColors.white),
                      label: Text(l.designMediaReveal, style: const TextStyle(color: RasqColors.white)),
                      style: OutlinedButton.styleFrom(side: const BorderSide(color: RasqColors.white), minimumSize: const Size(RasqSizes.minTap, RasqSizes.minTap)),
                    ),
                  ],
                ]),
              ),
            ),
            if (!large && !locked)
              Positioned(
                right: 4,
                bottom: 4,
                child: IconButton(
                  onPressed: onReveal,
                  icon: const Icon(Icons.visibility, color: RasqColors.white),
                  tooltip: l.designMediaReveal,
                  constraints: const BoxConstraints(minWidth: RasqSizes.minTap, minHeight: RasqSizes.minTap),
                ),
              ),
          ]),
        ),
      ),
    );
    // 全画面表示では面のどこを押しても開く(タイルはタイルの GestureDetector が開く)。
    return large && !locked ? GestureDetector(behavior: HitTestBehavior.opaque, onTap: onReveal, child: cushion) : cushion;
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(4)),
        child: Text(label, style: const TextStyle(color: RasqColors.white, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

/// タイル([c])を覆って敷く絵をデコードする幅(論理ピクセル、null = 縮めない)。ふだんはタイルの幅の 2 倍 (D-550)。
/// 低リソースモード (D-827) で絵の大きさ([MediaItem.width] / [MediaItem.height])が分かれば、覆うのにちょうどの幅
/// (横長の絵は高さで決まる)。元より大きくは広げない([ResizeImage] は既定で拡大しない)。
double? rasqMediaCoverWidth(MediaItem item, BoxConstraints c, {required bool low}) {
  if (!c.hasBoundedWidth) return null;
  final iw = item.width, ih = item.height;
  if (low && iw != null && ih != null && iw > 0 && ih > 0 && c.hasBoundedHeight) {
    return iw * math.max(c.maxWidth / iw, c.maxHeight / ih);
  }
  return c.maxWidth * 2;
}
