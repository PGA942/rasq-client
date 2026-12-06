import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;

import '../../app/providers.dart';
import '../../app/router.dart' show Routes;
import '../../l10n/l10n.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../search/search_cdn.dart' show SearchCdnInfo, searchCdnInfoProvider;
import '../settings/anti_carry.dart';
import '../settings/settings_dsl.dart' show settingsAreaProvider;
import 'discover_history.dart';
import 'onboarding_demo_art.dart';
import 'onboarding_personalize.dart';
import 'onboarding_steps.dart' show OnboardingFrame, OnboardingStepHeader;
import 'showcase_genres.dart';

/// ログインのあとのオンボーディングのページ (D-831〜D-835、流れは `onboarding_personalize.dart` の先頭)。
/// 出せるページが無ければ、すぐ閉じる。閉じると機能の紹介 (D-471) へ続く。
enum OnboardingPersonalizeStep { antiCarry, genres, communities }

class OnboardingPersonalizeScreen extends ConsumerStatefulWidget {
  const OnboardingPersonalizeScreen({super.key});

  @override
  ConsumerState<OnboardingPersonalizeScreen> createState() => _OnboardingPersonalizeScreenState();
}

class _OnboardingPersonalizeScreenState extends ConsumerState<OnboardingPersonalizeScreen> {
  List<OnboardingPersonalizeStep>? _steps;
  int _index = 0;
  bool _busy = false;

  /// Anti-Carry: アカウントごとの入 / 切と段階(「次へ」まで設定は変えない)。
  final Map<String, bool> _antiCarry = {};
  int? _level;

  /// 選んでいるジャンル。
  final Set<String> _genres = {};

  @override
  void initState() {
    super.initState();
    // 開いたら印を立てる(途中で閉じても二度は出さない。開く前に積み直しで消えたときは、印が無いので出し直す)。
    unawaited(markOnboardingPersonalizeShown(ref.read(sessionStorageProvider)));
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    await ref.read(discoverHistoryProvider.notifier).ready;
    await ref.read(favoriteGenresProvider.notifier).ready;
    try {
      await ref.read(sessionsProvider.future);
    } catch (_) {}
    SearchCdnInfo? cdn;
    try {
      cdn = await ref.read(searchCdnInfoProvider.future).timeout(const Duration(seconds: 12));
    } catch (_) {}
    if (!mounted) return;
    final sessions = ref.read(sessionsProvider).value?.sessions ?? const <AccountSession>[];
    final steps = [
      if (sessions.isNotEmpty) OnboardingPersonalizeStep.antiCarry,
      // 好きなジャンル: 「SNS サービスを探す」の履歴が無いとき (D-834)。
      if (ref.read(discoverHistoryProvider).isEmpty) OnboardingPersonalizeStep.genres,
      // おすすめのコミュニティ: CDN が有効で、ログインしたアカウントのサーバーを通すとき (D-833)。
      if (communityCdnAccounts(cdn, sessions).isNotEmpty) OnboardingPersonalizeStep.communities,
    ];
    if (steps.isEmpty) return _close();
    final profile = await ref.read(onboardingProfileProvider.future).catchError((_) => const OnboardingProfile());
    if (!mounted) return;
    setState(() {
      _steps = steps;
      for (final s in sessions) {
        _antiCarry[s.account.key] = antiCarryDefaultOn(s.account);
      }
      _level = antiCarryDefaultLevel(age: profile.age, region: profile.region, supervised: ref.read(childGateProvider).supervised);
      _genres.addAll(ref.read(favoriteGenresProvider));
    });
  }

  void _close() {
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  OnboardingPersonalizeStep get _step => _steps![_index];

  Future<void> _next({bool skip = false}) async {
    setState(() => _busy = true);
    try {
      switch (_step) {
        case OnboardingPersonalizeStep.antiCarry:
          final store = ref.read(settingsAreaProvider(antiCarryArea).notifier);
          final current = await ref.read(settingsAreaProvider(antiCarryArea).future).catchError((_) => const <String, Object?>{});
          await applyAntiCarryChoices(store.set, current, Map.of(_antiCarry), level: _level ?? 2);
        case OnboardingPersonalizeStep.genres:
          if (!skip) await ref.read(favoriteGenresProvider.notifier).set(_genres);
        case OnboardingPersonalizeStep.communities:
          break;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    if (_index + 1 >= _steps!.length) return _close();
    setState(() => _index++);
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    if (steps == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }
    final l = context.l10n;
    final last = _index + 1 >= steps.length;
    final (title, description) = switch (_step) {
      OnboardingPersonalizeStep.antiCarry => (l.onboardingPersonalizeAntiCarryTitle, l.onboardingPersonalizeAntiCarryDescription),
      OnboardingPersonalizeStep.genres => (l.onboardingPersonalizeGenresTitle, l.onboardingPersonalizeGenresDescription),
      OnboardingPersonalizeStep.communities => (l.onboardingPersonalizeCommunitiesTitle, l.onboardingPersonalizeCommunitiesDescription),
    };
    final canSkip = _step != OnboardingPersonalizeStep.antiCarry;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index > 0) setState(() => _index--);
      },
      child: OnboardingFrame(
        builder: (context, narrow) => Column(key: ValueKey('onb.personalize.${_step.name}'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          OnboardingStepHeader(
            step: _index + 1,
            total: steps.length,
            title: title,
            description: description,
            onBack: _index > 0 && !_busy ? () => setState(() => _index--) : null,
          ),
          Expanded(
            child: switch (_step) {
              OnboardingPersonalizeStep.antiCarry => _AntiCarryPage(
                  choices: _antiCarry,
                  level: _level ?? 2,
                  onChanged: (key, v) => setState(() => _antiCarry[key] = v),
                  onLevel: (v) => setState(() => _level = v),
                ),
              OnboardingPersonalizeStep.genres => _GenresPage(
                  selected: _genres,
                  onToggle: (id) => setState(() => _genres.contains(id) ? _genres.remove(id) : _genres.add(id)),
                ),
              OnboardingPersonalizeStep.communities => const _CommunitiesPage(),
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.md),
            child: Row(children: [
              if (canSkip) ...[
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('onb.personalize.skip'),
                    onPressed: _busy ? null : () => _next(skip: true),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                    child: Text(l.onboardingPersonalizeSkip),
                  ),
                ),
                const SizedBox(width: RasqSpacing.sm),
              ],
              Expanded(
                child: FilledButton(
                  key: const ValueKey('onb.personalize.next'),
                  onPressed: _busy ? null : () => _next(),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                  child: Text(last ? l.onboardingPersonalizeDone : l.onboardingPersonalizeNext),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// ① Anti-Carry Mode: ログインしたアカウントごとに入 / 切、入れたときの段階 (D-832)。
class _AntiCarryPage extends ConsumerWidget {
  const _AntiCarryPage({required this.choices, required this.level, required this.onChanged, required this.onLevel});
  final Map<String, bool> choices;
  final int level;
  final void Function(String key, bool value) onChanged;
  final ValueChanged<int> onLevel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final caption = RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant);
    final sessions = ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[];
    final anyOn = choices.values.any((v) => v);
    return ListView(key: const ValueKey('onb.antiCarry.list'), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm),
        child: Text(l.onboardingPersonalizeAntiCarryExplain, style: caption),
      ),
      RasqSectionHeader(title: l.onboardingPersonalizeAntiCarryAccounts),
      for (final s in sessions)
        RasqListTile(
          key: ValueKey('onb.antiCarry.${s.account.key}'),
          leading: RasqAvatar(imageUrl: s.avatarUrl, size: 32, fallbackLabel: s.displayName ?? s.account.handle),
          title: s.displayName?.isNotEmpty ?? false ? s.displayName! : '@${s.account.handle}',
          subtitle: '@${s.account.handle}@${s.account.instance}\n${antiCarryDefaultOn(s.account) ? l.onboardingPersonalizeAntiCarryOnServer : l.onboardingPersonalizeAntiCarryOtherServer}',
          chevron: false,
          onTap: () => onChanged(s.account.key, !(choices[s.account.key] ?? false)),
          trailing: Switch(value: choices[s.account.key] ?? false, onChanged: (v) => onChanged(s.account.key, v)),
        ),
      RasqSectionHeader(title: l.onboardingPersonalizeAntiCarryLevel),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
        child: SegmentedButton<int>(
          key: const ValueKey('onb.antiCarry.level'),
          segments: [
            ButtonSegment(value: 1, label: Text(l.onboardingPersonalizeAntiCarryLevelWeak)),
            ButtonSegment(value: 2, label: Text(l.onboardingPersonalizeAntiCarryLevelMedium)),
            ButtonSegment(value: 3, label: Text(l.onboardingPersonalizeAntiCarryLevelStrong)),
          ],
          selected: {level},
          onSelectionChanged: anyOn ? (v) => onLevel(v.first) : null,
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.md),
        child: Text(l.onboardingPersonalizeAntiCarryLater, style: caption),
      ),
    ]);
  }
}

/// ② 好きなジャンル: 絵つきのタイルを選ぶ (D-834)。
class _GenresPage extends StatelessWidget {
  const _GenresPage({required this.selected, required this.onToggle});
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, c) {
      final columns = c.maxWidth >= 480 ? 3 : 2;
      return GridView.count(
        key: const ValueKey('onb.genres.grid'),
        crossAxisCount: columns,
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.md),
        mainAxisSpacing: RasqSpacing.sm,
        crossAxisSpacing: RasqSpacing.sm,
        childAspectRatio: 1.6,
        children: [
          for (final g in showcaseGenres)
            Semantics(
              button: true,
              selected: selected.contains(g.id),
              child: InkWell(
                key: ValueKey('onb.genre.${g.id}'),
                borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
                onTap: () => onToggle(g.id),
                child: OnboardingArtTile(
                  asset: onboardingGenreArt(g.id),
                  label: g.label,
                  selected: selected.contains(g.id),
                  accent: scheme.primary,
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// 絵の上に名前を載せたタイル(ジャンル / コミュニティ)。絵が読めなければ色だけ。
class OnboardingArtTile extends StatelessWidget {
  const OnboardingArtTile({super.key, required this.asset, required this.label, this.sublabel, this.selected = false, required this.accent});
  final String asset;
  final String label;
  final String? sublabel;
  final bool selected;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(RasqSizes.radiusMd), border: Border.all(color: selected ? accent : scheme.outlineVariant, width: selected ? 3 : 1)),
        child: Stack(fit: StackFit.expand, children: [
          Image.asset(asset, fit: BoxFit.cover, cacheWidth: 360, errorBuilder: (_, _, _) => ColoredBox(color: scheme.surfaceContainerHighest)),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0xAA000000)]))),
          Positioned(
            left: RasqSpacing.sm,
            right: RasqSpacing.sm,
            bottom: RasqSpacing.xs,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: RasqTypography.listTile.copyWith(color: Colors.white, fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis),
              if (sublabel != null) Text(sublabel!, style: RasqTypography.caption.copyWith(color: Colors.white70), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
          if (selected) Positioned(top: RasqSpacing.xs, right: RasqSpacing.xs, child: Icon(Icons.check_circle, color: accent, size: 22)),
        ]),
      ),
    );
  }
}

/// ③ おすすめのコミュニティ: CDN から読んだ、そのサーバーのトレンドのハッシュタグ (D-833)。押すとタグのページ。
class _CommunitiesPage extends ConsumerWidget {
  const _CommunitiesPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final l = context.l10n;
    final communities = ref.watch(recommendedCommunitiesProvider);
    final items = communities.value ?? const <RecommendedCommunity>[];
    if (communities.isLoading && items.isEmpty) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(RasqSpacing.page),
        child: Text(l.onboardingPersonalizeCommunitiesEmpty, key: const ValueKey('onb.communities.empty'), style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
      );
    }
    return ListView.separated(
      key: const ValueKey('onb.communities.list'),
      padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.md),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: RasqSpacing.sm),
      itemBuilder: (context, i) {
        final c = items[i];
        final sub = [
          c.host,
          if (c.people > 0) l.onboardingPersonalizeCommunitiesPeople(c.people),
          if (c.genre != null) l.onboardingPersonalizeCommunitiesGenre(c.genre!.label),
        ].join(' · ');
        return SizedBox(
          height: 88,
          child: InkWell(
            key: ValueKey('onb.community.${c.tag}'),
            borderRadius: BorderRadius.circular(RasqSizes.radiusMd),
            onTap: () => context.push(Uri(path: '/trend/${c.tag}', queryParameters: {'account': c.account.key}).toString()),
            child: OnboardingArtTile(asset: c.genre != null ? onboardingGenreArt(c.genre!.id) : onboardingBannerArt(i), label: '#${c.tag}', sublabel: sub, accent: scheme.primary),
          ),
        );
      },
    );
  }
}

/// 「SNS サービスを探す」の好きなジャンル (D-834): 探す履歴が無いときは「好きなジャンルを選択」(選ぶとすぐ残す)、選んだ
/// ジャンルがあれば、その名前で「有力なユーザーから探す」を開くボタン。
class DiscoverGenresSection extends ConsumerWidget {
  const DiscoverGenresSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final noHistory = ref.watch(discoverHistoryProvider).isEmpty;
    final favorites = ref.watch(favoriteGenresProvider);
    if (!noHistory && favorites.isEmpty) return const SizedBox.shrink();
    final store = ref.read(favoriteGenresProvider.notifier);
    final chosen = genresOf(favorites);
    return Column(key: const ValueKey('discover.genres'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(height: RasqSpacing.md),
      Text(noHistory ? l.onboardingPersonalizeGenresTitle : l.onboardingPersonalizeDiscoverByGenre, style: RasqTypography.listTile.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: RasqSpacing.xs),
      if (noHistory) ...[
        Text(l.onboardingPersonalizeDiscoverGenresCaption, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: RasqSpacing.xs),
        Wrap(spacing: RasqSpacing.xs, runSpacing: RasqSpacing.xs, children: [
          for (final g in showcaseGenres)
            FilterChip(
              key: ValueKey('discover.genre.${g.id}'),
              avatar: CircleAvatar(backgroundImage: AssetImage(onboardingGenreArt(g.id))),
              label: Text(g.label),
              selected: favorites.contains(g.id),
              onSelected: (on) => store.set(on ? [...favorites, g.id] : [for (final x in favorites) if (x != g.id) x]),
            ),
        ]),
      ] else
        Wrap(spacing: RasqSpacing.xs, runSpacing: RasqSpacing.xs, children: [
          for (final g in chosen)
            ActionChip(
              key: ValueKey('discover.genre.${g.id}'),
              avatar: CircleAvatar(backgroundImage: AssetImage(onboardingGenreArt(g.id))),
              label: Text(g.label),
              onPressed: () => context.push(Uri(path: Routes.snsDiscoverPeople, queryParameters: {'q': g.label}).toString()),
            ),
        ]),
      if (noHistory && chosen.isNotEmpty) ...[
        const SizedBox(height: RasqSpacing.sm),
        OutlinedButton.icon(
          key: const ValueKey('discover.genres.search'),
          onPressed: () => context.push(Uri(path: Routes.snsDiscoverPeople, queryParameters: {'q': [for (final g in chosen) g.label].join(' ')}).toString()),
          icon: const Icon(Icons.person_search, size: 18),
          label: Text(l.onboardingPersonalizeDiscoverGenresSearch),
        ),
      ],
    ]);
  }
}
