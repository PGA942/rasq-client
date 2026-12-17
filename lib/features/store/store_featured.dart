import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rrl_core/rrl_core.dart';
import 'package:rrl_renderer/rrl_renderer.dart';

import '../../app/router.dart';
import '../../backend/announcements_api.dart' show RasqAnnouncement;
import '../../backend/orgate_client.dart' show centralBaseUrlProvider, centralClientProvider;
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import 'store_home_screen.dart' show StoreTileRow;
import 'store_models.dart';
import 'store_providers.dart';
import 'store_tile.dart';

// ストアのホームの「おすすめ」と「ストーリー」(D-945、ユーザー指定 2026-12-17「新着の上におすすめ欄(右スワイプ可能)、
// その直下にストーリー(Play Store のように、開発者に取材した記事やポイントリワードなど)」)。中身は Central の
// `GET /store/home`(S-165、運営が置いた JSON)。

/// おすすめ 1 件: プラグインと、運営のひとこと(言語 → 文)。
class StoreFeatured {
  const StoreFeatured({required this.pluginId, this.blurb = const {}});
  final String pluginId;
  final Map<String, String> blurb;
}

enum StoreStoryKind {
  interview('interview'),
  article('article'),
  reward('reward');

  const StoreStoryKind(this.wire);
  final String wire;

  static StoreStoryKind fromWire(Object? v) => values.firstWhere((k) => k.wire == v, orElse: () => article);

  String label(AppLocalizations l) => switch (this) {
        interview => l.storeStoryKindInterview,
        article => l.storeStoryKindArticle,
        reward => l.storeStoryKindReward,
      };

  IconData get icon => switch (this) {
        interview => Icons.mic_none_rounded,
        article => Icons.article_outlined,
        reward => Icons.card_giftcard_outlined,
      };

  /// 表紙の無いときの色相。
  double get hue => switch (this) {
        interview => 268,
        article => 200,
        reward => 38,
      };
}

/// ストーリー 1 件: 開発者への取材などの記事(本文は RRL の木、お知らせと同じ描き手)。
class StoreStory {
  const StoreStory({
    required this.id,
    required this.kind,
    required this.title,
    required this.page,
    this.summary = const {},
    this.coverUrl,
    this.pluginIds = const [],
    this.publishedAt,
    this.rewardPoints,
    this.sample = false,
  });

  final String id;
  final StoreStoryKind kind;
  final Map<String, String> title;
  final Map<String, String> summary;
  final Map<String, Object?> page;
  final Uri? coverUrl;
  final List<String> pluginIds;
  final DateTime? publishedAt;

  /// ポイントリワードの量(受け取りの口は ORGATE にまだ無い。今は「準備中」で押せない)。
  final int? rewardPoints;

  /// 開発者モードの見本(配られたものではない)。
  final bool sample;

  static StoreStory? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], page = raw['page'];
    if (id is! String || id.isEmpty || id.length > 80 || page is! Map || page['t'] is! String) return null;
    final title = _texts(raw['title']);
    if (title.isEmpty) return null;
    final cover = raw['coverUrl'] is String ? Uri.tryParse(raw['coverUrl'] as String) : null;
    final points = raw['reward'] is Map ? (raw['reward'] as Map)['points'] : null;
    return StoreStory(
      id: id,
      kind: StoreStoryKind.fromWire(raw['kind']),
      title: title,
      summary: _texts(raw['summary']),
      page: page.cast<String, Object?>(),
      // 表紙は https だけ(http の画像は読まない)。
      coverUrl: cover != null && cover.scheme == 'https' ? cover : null,
      pluginIds: [for (final p in (raw['pluginIds'] is List ? raw['pluginIds'] as List : const [])) if (p is String && p.isNotEmpty) p],
      publishedAt: raw['publishedAt'] is String ? DateTime.tryParse(raw['publishedAt'] as String) : null,
      rewardPoints: points is num && points > 0 ? points.toInt() : null,
    );
  }
}

Map<String, String> _texts(Object? v) => {
      if (v is Map)
        for (final e in v.entries)
          if (e.value is String && (e.value as String).isNotEmpty) '${e.key}': e.value as String,
    };

class StoreHomeExtras {
  const StoreHomeExtras({this.featured = const [], this.stories = const []});
  final List<StoreFeatured> featured;
  final List<StoreStory> stories;

  static StoreHomeExtras fromJson(Map<String, Object?> j) => StoreHomeExtras(
        featured: [
          for (final f in (j['featured'] is List ? j['featured'] as List : const []))
            if (f is Map && f['pluginId'] is String && (f['pluginId'] as String).isNotEmpty) StoreFeatured(pluginId: f['pluginId'] as String, blurb: _texts(f['blurb'])),
        ],
        stories: [for (final s in (j['stories'] is List ? j['stories'] as List : const [])) ?StoreStory.fromJson(s)],
      );
}

/// `GET /store/home`。サーバーにつないでいない / 取れない = 空(おすすめはトレンドで埋める、ストーリーは出さない)。
final storeHomeExtrasProvider = FutureProvider<StoreHomeExtras>((ref) async {
  if (ref.watch(centralBaseUrlProvider) == null) return const StoreHomeExtras();
  final client = ref.watch(centralClientProvider);
  if (client == null) return const StoreHomeExtras();
  try {
    return StoreHomeExtras.fromJson(await client.withToken(() => null).getJson('/store/home'));
  } catch (e) {
    debugPrint('store home extras: $e');
    return const StoreHomeExtras();
  }
});

String _localized(BuildContext context, Map<String, String> texts) => RasqAnnouncement.localized(texts, Localizations.localeOf(context).toLanguageTag());

/// 開発者モードだけの見本のストーリー(Central の `docs/examples/store_home.sample.json` と同じ作り、あちらも下書き)。
StoreStory sampleStoreStory(AppLocalizations l, String tag) => StoreStory(
      id: 'sample-interview',
      kind: StoreStoryKind.interview,
      sample: true,
      title: {tag: l.storeStorySampleTitle},
      summary: {tag: l.storeStorySampleSummary},
      page: {
        't': 'Column',
        'c': [
          {
            't': 'Text',
            'p': {'text': l.storeStorySampleBody},
          },
        ],
      },
    );

/// おすすめのカルーセル: 1 枚ずつ横にスワイプ(右隣が少し見える)。下に点。
class StoreFeaturedCarousel extends StatefulWidget {
  const StoreFeaturedCarousel({super.key, required this.items, required this.title, this.wide = false});

  /// カードと運営のひとこと(無ければ説明)。
  final List<(StorePluginCard, String?)> items;
  final String title;
  final bool wide;

  @override
  State<StoreFeaturedCarousel> createState() => _StoreFeaturedCarouselState();
}

class _StoreFeaturedCarouselState extends State<StoreFeaturedCarousel> {
  late PageController _pages = PageController(viewportFraction: widget.wide ? 0.62 : 0.88);
  int _index = 0;

  @override
  void didUpdateWidget(StoreFeaturedCarousel old) {
    super.didUpdateWidget(old);
    if (old.wide != widget.wide) {
      _pages.dispose();
      _pages = PageController(viewportFraction: widget.wide ? 0.62 : 0.88, initialPage: _index);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = widget.items;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RasqSectionHeader(title: widget.title, topMargin: RasqSpacing.sm),
      SizedBox(
        height: widget.wide ? 220 : 184,
        child: PageView.builder(
          key: const ValueKey('store.home.featured.pages'),
          controller: _pages,
          padEnds: false,
          itemCount: items.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (context, i) => Padding(
            padding: EdgeInsets.only(left: i == 0 ? RasqSpacing.page : RasqSpacing.xs, right: i == items.length - 1 ? RasqSpacing.page : RasqSpacing.xs),
            child: _FeaturedCard(card: items[i].$1, blurb: items[i].$2),
          ),
        ),
      ),
      if (items.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: RasqSpacing.xs),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < items.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _index ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(color: i == _index ? scheme.primary : scheme.outlineVariant, borderRadius: BorderRadius.circular(3)),
              ),
          ]),
        ),
    ]);
  }
}

class _FeaturedCard extends ConsumerWidget {
  const _FeaturedCard({required this.card, this.blurb});
  final StorePluginCard card;
  final String? blurb;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final style = ref.watch(storeTileStyleProvider);
    final look = storeTileLook(card.pluginType, scheme, style);
    final image = card.tilePreviews.firstOrNull;
    // 絵があれば絵の上に暗いぼかし + 白い字、無ければ面の色 + いつもの字。
    final onImage = image != null;
    final ink = onImage ? Colors.white : scheme.onSurface;
    final muted = onImage ? Colors.white70 : scheme.onSurfaceVariant;
    return Material(
      key: ValueKey('store.featured.${card.id}'),
      color: look.color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: look.side),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.storePlugin(card.id)),
        child: Stack(fit: StackFit.expand, children: [
          if (image != null) ...[
            storeTileImage(style, Image.network(webHtmlElementStrategy: rasqWebImageStrategy, '$image', fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: look.color))),
            const DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xB0000000)], stops: [0.35, 1])),
            ),
          ] else
            Positioned(
              right: -18,
              top: -18,
              child: Icon(Icons.extension_outlined, size: 140, color: scheme.onSurface.withValues(alpha: 0.06)),
            ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 12,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              storeTileImage(style, StorePluginIcon(url: card.iconUrl, type: card.pluginType, size: 48)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(card.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.title.copyWith(color: ink, fontWeight: FontWeight.w800)),
                  if ((blurb ?? card.summary).isNotEmpty)
                    Text(blurb ?? card.summary, key: ValueKey('store.featured.blurb.${card.id}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: RasqTypography.bodySmall.copyWith(color: muted, height: 1.3)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// ストーリーの横の列(おすすめの直下)。
class StoreStoryRow extends StatelessWidget {
  const StoreStoryRow({super.key, required this.stories});
  final List<StoreStory> stories;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        RasqSectionHeader(title: context.l10n.storeHomeStories, topMargin: RasqSpacing.sm),
        SizedBox(
          height: 212,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
            itemCount: stories.length,
            separatorBuilder: (_, _) => const SizedBox(width: RasqSpacing.sm),
            itemBuilder: (context, i) => _StoryCard(story: stories[i]),
          ),
        ),
      ]);
}

class _StoryCover extends StatelessWidget {
  const _StoryCover({required this.story});
  final StoreStory story;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = HSLColor.fromAHSL(1, story.kind.hue, 0.55, dark ? 0.32 : 0.8).toColor();
    final fallback = DecoratedBox(
      decoration: BoxDecoration(gradient: LinearGradient(colors: [base, HSLColor.fromColor(base).withHue((story.kind.hue + 40) % 360).toColor()])),
      child: Center(child: Icon(story.kind.icon, size: 44, color: Colors.white.withValues(alpha: 0.85))),
    );
    final url = story.coverUrl;
    return url == null ? fallback : Image.network(webHtmlElementStrategy: rasqWebImageStrategy, '$url', fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback);
  }
}

class _KindChip extends StatelessWidget {
  const _KindChip({required this.story});
  final StoreStory story;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(story.kind.icon, size: 14, color: scheme.primary),
      const SizedBox(width: 4),
      Text(story.sample ? '${story.kind.label(l)} · ${l.storeStorySample}' : story.kind.label(l), style: RasqTypography.caption.copyWith(color: scheme.primary, fontWeight: FontWeight.w700)),
    ]);
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({required this.story});
  final StoreStory story;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = _localized(context, story.summary);
    return SizedBox(
      width: 264,
      child: Material(
        key: ValueKey('store.story.${story.id}'),
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(Routes.storeStory(story.id), extra: story),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(height: 112, child: _StoryCover(story: story)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _KindChip(story: story),
                  const SizedBox(height: 2),
                  Text(_localized(context, story.title), maxLines: 2, overflow: TextOverflow.ellipsis, style: RasqTypography.body.copyWith(fontWeight: FontWeight.w700, height: 1.25)),
                  if (summary.isNotEmpty) Text(summary, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// ストーリーのページ: 表紙 + 題 + 本文(RRL)+ 記事のプラグイン + (リワードなら)受け取りのボタン(準備中)。
/// [story] が無い(リンクから直に開いた)ときは `GET /store/home` から探す。
class StoreStoryScreen extends ConsumerWidget {
  const StoreStoryScreen({super.key, required this.id, this.story});
  final String id;
  final StoreStory? story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final found = story ?? ref.watch(storeHomeExtrasProvider).value?.stories.where((s) => s.id == id).firstOrNull;
    final loading = story == null && ref.watch(storeHomeExtrasProvider).isLoading;
    return Scaffold(
      appBar: RasqPageHeader(title: found?.kind.label(l) ?? l.storeHomeStories, showMore: false),
      body: found == null
          ? (loading ? const RasqLoading() : RasqEmptyView(title: l.storeHomeStories))
          : _StoryBody(story: found),
    );
  }
}

class _StoryBody extends ConsumerWidget {
  const _StoryBody({required this.story});
  final StoreStory story;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    RrlNode? node;
    try {
      node = RrlNode.fromJson(story.page);
    } catch (e) {
      debugPrint('store story ${story.id}: $e');
    }
    final summary = _localized(context, story.summary);
    final plugins = [for (final id in story.pluginIds) ?ref.watch(storePluginProvider(id)).value];
    final installed = {for (final p in ref.watch(installedPluginsProvider)) p.id: p.version};
    final at = story.publishedAt?.toLocal();
    return ListView(key: ValueKey('store.story.page.${story.id}'), padding: const EdgeInsets.only(bottom: RasqSpacing.xl), children: [
      AspectRatio(aspectRatio: 2, child: _StoryCover(story: story)),
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _KindChip(story: story),
          const SizedBox(height: 4),
          Text(_localized(context, story.title), style: RasqTypography.title.copyWith(fontSize: 22, fontWeight: FontWeight.w800, height: 1.3)),
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(summary, style: RasqTypography.body.copyWith(color: scheme.onSurfaceVariant)),
          ],
          if (at != null) ...[
            const SizedBox(height: 4),
            Text(MaterialLocalizations.of(context).formatMediumDate(at), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
          ],
          const SizedBox(height: RasqSpacing.md),
          if (node == null)
            Text(l.notificationsAnnouncementBroken)
          else
            RrlRenderer(node: node, host: RrlHost(instanceScope: 'store.story:${story.id}', scope: RrlScope(const {}))),
          if (story.kind == StoreStoryKind.reward && story.rewardPoints != null) ...[
            const SizedBox(height: RasqSpacing.md),
            // 受け取りの口(ORGATE)ができるまでは押せない。
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(key: const ValueKey('store.story.reward'), onPressed: null, icon: const Icon(Icons.card_giftcard_outlined), label: Text(l.storeStoryRewardSoon(story.rewardPoints!))),
            ),
          ],
        ]),
      ),
      if (plugins.isNotEmpty) StoreTileRow(key: const ValueKey('store.story.plugins'), title: l.storeStoryPlugins, cards: plugins, installed: installed),
    ]);
  }
}
