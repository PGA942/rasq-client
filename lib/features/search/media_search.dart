import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import 'search_cdn.dart';

/// 検索欄の + (D-620): フッターの上に、添付するメディアの種類を選ぶ FOW。選んだらファイルを選び、添付にする。
const searchMediaFowId = 'search.media.types';

Future<void> pickSearchMedia(WidgetRef ref) async {
  final manager = ref.read(overlayManagerProvider);
  final types = ref.read(searchMediaTypesProvider);
  if (types.isEmpty) return;
  final l10n = appL10n;
  final type = await manager.showFow<SearchMediaType>(
    id: searchMediaFowId,
    spec: FowSpec(
      type: FowPanelType.widget,
      title: l10n.searchMediaPickTitle,
      cancelText: l10n.searchSettingsCancel,
      closeOnOutsideTap: true,
      dockAboveFooter: true,
      initialHeightFactor: 0.4,
      minHeightFactor: 0.25,
      maxHeightFactor: 0.7,
    ),
    semanticsLabel: l10n.searchMediaPickTitle,
    builder: (ctx, handle) => SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (final t in types)
          RasqListTile(
            key: ValueKey('search.media.type.${t.type}'),
            leading: Icon(t.icon),
            title: t.label,
            subtitle: t.pluginId == null ? null : ctx.l10n.searchMediaByPlugin,
            chevron: false,
            onTap: () => handle.close(result: t),
          ),
      ]),
    ),
  );
  if (type == null) return;
  final picked = await ref.read(searchMediaPickerProvider)(type);
  if (picked != null) ref.read(searchAttachmentProvider.notifier).set(picked);
}

/// 添付の行(検索欄が広がった所): 種類・名前・大きさ、外す ×、探す。
class SearchAttachmentRow extends ConsumerWidget {
  const SearchAttachmentRow({super.key, required this.attachment, required this.onSearch});
  final SearchAttachment attachment;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final kb = (attachment.bytes.length / 1024).ceil();
    return Padding(
      key: const ValueKey('search.media.attachment'),
      padding: const EdgeInsets.fromLTRB(RasqSpacing.md, 0, RasqSpacing.xs, RasqSpacing.xs),
      child: Row(children: [
        Icon(attachment.type.icon, size: 18, color: scheme.primary),
        const SizedBox(width: RasqSpacing.sm),
        Expanded(child: Text('${attachment.type.label} · ${attachment.name} · $kb KB', maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption)),
        TextButton(key: const ValueKey('search.media.search'), onPressed: onSearch, child: Text(context.l10n.searchMediaSearch)),
        RasqIconButton(
          key: const ValueKey('search.media.remove'),
          icon: Icons.close,
          size: 18,
          tooltip: context.l10n.searchMediaRemove,
          onPressed: () => ref.read(searchAttachmentProvider.notifier).set(null),
        ),
      ]),
    );
  }
}

/// 添付で探す: 結果の画面へ。
void openMediaSearch(BuildContext context, SearchAttachment attachment, String text) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => MediaSearchScreen(attachment: attachment, text: text)));
}

/// メディアで探した結果 (D-620): 似ている順。サムネイル・写し・作者・どの SNS か。押すと元の投稿を開く。
class MediaSearchScreen extends ConsumerStatefulWidget {
  const MediaSearchScreen({super.key, required this.attachment, this.text = ''});
  final SearchAttachment attachment;
  final String text;

  @override
  ConsumerState<MediaSearchScreen> createState() => _MediaSearchScreenState();
}

class _MediaSearchScreenState extends ConsumerState<MediaSearchScreen> {
  late Future<List<MediaSearchHit>> _hits = runMediaSearch(ref, widget.attachment, text: widget.text);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: RasqPageHeader(title: l.searchMediaResultsTitle),
      body: FutureBuilder<List<MediaSearchHit>>(
        future: _hits,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const RasqLoading();
          if (snap.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                RasqEmptyView(key: const ValueKey('search.media.error'), title: l.searchMediaErrorTitle, hint: '${snap.error}'),
                TextButton(onPressed: () => setState(() => _hits = runMediaSearch(ref, widget.attachment, text: widget.text)), child: Text(l.searchMediaRetry)),
              ]),
            );
          }
          final hits = snap.data ?? const [];
          if (hits.isEmpty) return RasqEmptyView(key: const ValueKey('search.media.empty'), title: l.searchMediaEmpty);
          return ListView.separated(
            itemCount: hits.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (context, i) {
              return MediaSearchHitTile(hit: hits[i], fallbackIcon: widget.attachment.type.icon);
            },
          );
        },
      ),
    );
  }
}

/// A single result from a configured search CDN.
class MediaSearchHitTile extends StatelessWidget {
  const MediaSearchHitTile({super.key, required this.hit, required this.fallbackIcon});

  final MediaSearchHit hit;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final h = hit;
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final thumb = h.thumbnailUrl ?? h.mediaUrl;
    return InkWell(
      key: ValueKey('search.media.hit.${h.kind}:${h.host}:${h.id}'),
      onTap: h.url == null ? null : () => launchUrl(h.url!, mode: LaunchMode.externalApplication),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
            child: SizedBox(
              width: 72,
              height: 72,
              child: thumb == null
                  ? ColoredBox(color: scheme.surfaceContainerHighest, child: Icon(fallbackIcon))
                  : Image.network(thumb.toString(), fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: scheme.surfaceContainerHighest, child: Icon(fallbackIcon))),
            ),
          ),
          const SizedBox(width: RasqSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h.text ?? '', maxLines: 3, overflow: TextOverflow.ellipsis, style: RasqTypography.body),
              const SizedBox(height: 2),
              Text(
                [if (h.authorName != null) h.authorName!, if (h.authorHandle != null) '@${h.authorHandle}', h.host].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant),
              ),
            ]),
          ),
          Text(l.searchMediaScore((h.score * 100).round()), style: RasqTypography.caption.copyWith(color: scheme.primary)),
        ]),
      ),
    );
  }
}
