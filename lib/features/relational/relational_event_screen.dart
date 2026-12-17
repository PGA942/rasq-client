import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../../session/session_providers.dart';
import '../../shell/headers.dart';
import '../../text/post_excerpt.dart';
import '../clips/virtual_index.dart';
import '../home/post_row.dart';
import '../home/timeline_providers.dart';
import 'relational_engine.dart';
import 'relational_providers.dart';
import '../../l10n/l10n.dart';

/// リレーショナルページ / クリップページ共通のヘッダーブロック
/// (リレーショナルページのデザイン.png 準拠):
/// GroupAvatar + 「◯◯+N人」+ **実在語の見出し(太字 1 行)** +
/// 詳しい要約(最大 3 行、生成できたときだけ)+ キーワードチップ。
class EventStyleHeader extends StatelessWidget {
  const EventStyleHeader({super.key, required this.members, required this.title, this.caption, this.headline, this.summary, this.chips = const [], this.description});

  final List<UserSummary> members;
  final String title;

  /// 件数・参加人数など(タイトル右の小さい文字)。
  final String? caption;

  /// 実在語の見出し(仮想目次と同じラベル抽出)。
  final String? headline;

  /// ASTell の詳しい要約(3 行。null = 非表示)。
  final String? summary;

  /// キーワードチップ(実在語)。
  final List<String> chips;

  /// クリップの説明文など(要約とは別枠)。
  final String? description;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, RasqSpacing.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (members.isNotEmpty) ...[
            RasqGroupAvatar(users: members, size: RasqSizes.avatarMd, overflowCount: members.length > 3 ? members.length - 3 : null),
            const SizedBox(width: RasqSpacing.md),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: RasqTypography.displayName),
              if (caption != null) Text(caption!, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
            ]),
          ),
        ]),
        if (headline != null) Padding(padding: const EdgeInsets.only(top: RasqSpacing.sm), child: Text(headline!, style: RasqTypography.displayName.copyWith(fontSize: 17), maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (description != null && description!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(description!, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant))),
        if (summary != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(summary!, style: RasqTypography.bodySmall, maxLines: 3, overflow: TextOverflow.ellipsis)),
        if (chips.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: RelationalLabelLinks(labels: chips, spacing: RasqSpacing.md, style: RasqTypography.bodySmall),
          ),
      ]),
    );
  }
}

/// リレーショナルページ (D-037): 会話イベントの個別ページ。
/// タイルからの遷移で開き、ヘッダー(見出し・3行要約・チップ)+ 投稿列。
class RelationalEventScreen extends ConsumerWidget {
  const RelationalEventScreen({super.key, required this.event});
  final ConversationEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 最新のエンジン結果に同じイベントがあればそちらを表示(浮上を反映)。
    final live = ref.watch(conversationEventsProvider).value?.where((e) => e.id == event.id).firstOrNull ?? event;
    // チャイルドセーフ (D-407、指摘 #26 / #27): 開いている間に保護者の方針が変わっても、表示の直前で掛け直す。
    // ROOT が見せないものならページごと出さない。見せない投稿は見出し / チップ / メンバー / 要約にも使わない。
    final posts = childSafeEventPosts(ref.watch(childGateProvider), live);
    if (posts == null) {
      return Scaffold(
        appBar: RasqPageHeader(title: context.l10n.relationalPostTitle),
        body: RasqEmptyView(key: const ValueKey('childSafe.eventHidden'), title: context.l10n.childSafePostHidden, hint: context.l10n.childSafeScreensBlockedHint),
      );
    }
    final filtered = posts.length != live.posts.length;
    final session = ref.watch(currentSnsSessionProvider);
    final actions = session?.actions ?? const <ActionDescriptor>[];
    final selfKey = ref.watch(currentUserProvider).key;
    final members = eventMembersOf(posts);
    final avatars = [for (final u in members) if (u.key != selfKey) u];
    final summary = filtered ? null : ref.watch(eventSummaryProvider(live.id)).value;
    final others = members.length - 1;
    // CW の中身は見出し / キーワードに出さない (D-653)。
    final labelSource = postsForLabels(posts);

    return Scaffold(
      appBar: RasqPageHeader(title: context.l10n.relationalPostTitle),
      body: ListView(children: [
        EventStyleHeader(
          members: avatars.isEmpty ? members : avatars,
          title: others > 0 ? context.l10n.relationalEventTitle(live.root.author.displayName, others) : live.root.author.displayName,
          caption: context.l10n.relationalEventCaption(posts.length, members.length),
          headline: sharedHeadline(labelSource) ?? live.root.excerpt(context.l10n).split('\n').first,
          summary: summary,
          chips: topSharedLabels(labelSource),
        ),
        const Divider(),
        for (final p in posts) ...[
          PostRow(
            post: p,
            actions: actions,
            onAction: (a, {args = const {}}) => ref.read(timelineProvider(TimelineKind.home).notifier).perform(p, a, args: args),
            // アカウント選択 (D-110): ↓ で切り替えたコピーで実行。
            actionsFor: (shown) => (a, {args = const {}}) => ref.read(timelineProvider(TimelineKind.home).notifier).perform(shown, a, args: args),
            onTap: () => context.pushPost(p),
          ),
          const Divider(),
        ],
      ]),
    );
  }
}

/// 関連 TL の青い文字(共通の話題、D-972、ユーザー指定 2026-12-17「関連 TL の青文字も検索へ飛べるように」): 押すとその言葉で検索
/// (検索欄で確定したときと同じ画面、#タグは # を外して)。
class RelationalLabelLinks extends StatelessWidget {
  const RelationalLabelLinks({super.key, required this.labels, required this.spacing, required this.style});
  final List<String> labels;
  final double spacing;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final link = RasqTokens.of(context).link;
    return Wrap(spacing: spacing, children: [
      for (final t in labels)
        Semantics(
          link: true,
          child: InkWell(
            key: ValueKey('relational.label.$t'),
            borderRadius: BorderRadius.circular(4),
            onTap: () {
              final q = t.trim().replaceFirst(RegExp(r'^#'), '');
              if (q.isNotEmpty) context.pushTrend(q);
            },
            child: Text(t, style: style.copyWith(color: link)),
          ),
        ),
    ]);
  }
}
