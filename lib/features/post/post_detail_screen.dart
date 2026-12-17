import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_store/rasq_store.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../../shell/third_column.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../compose/compose_target.dart';
import '../compose/composer_sheet.dart';
import 'open_link.dart' show openLinkFromPost;
import '../home/post_row.dart';
import '../home/timeline_providers.dart';
import '../settings/settings_dsl.dart';
import '../users/user_list.dart';
import '../../shell/header_account_button.dart';
import 'post_bookmark_button.dart';
import 'post_resolve.dart';
import 'reactions_screen.dart';
import 'thread_section.dart';
import 'thread_section_bar.dart';
import '../ads/timeline_ads.dart';
import '../theme/icon_theme/icon_theme_reader.dart' show iconThemeProvider;
import '../theme/icon_theme/rasq_theme_spec.dart' show RasqThemeScope, RasqThemeSpec;
import '../theme/theme_display.dart';
import '../theme/tag_themes/atmos.dart';
import '../theme/tag_themes/tag_themes.dart';

/// スレッド展開画面: ancestors → 対象投稿 → 「∨ 返信 / リアクションを表示 >」→
/// replies (thread line) → さらに表示 → 返信バー(コンポーザーは次段階).
/// キーは 投稿 id + 属するアカウント (D-155): ↓ で選んだアカウントのセッションで取る。
typedef ThreadKey = ({String id, String? account});

final threadProvider = FutureProvider.autoDispose.family<Thread, ThreadKey>((ref, k) async {
  final s = ref.watch(sessionForAccountProvider(k.account));
  if (s == null) throw StateError('not logged in');
  final t = await s.thread(k.id);
  // Seed action states for every post in the thread so buttons show real counts.
  final all = [...t.ancestors, t.post, ...t.descendants];
  final states = await s.actionStates(all);
  final store = ref.read(actionStateProvider.notifier);
  // 投稿ごとのアイコン(リアクション済みの絵文字)も渡す (D-281)。宣言した (`iconPerPost`) アクションだけ。
  final perPost = {for (final a in s.actions) if (a.iconPerPost) a.id};
  store.applyAll(keepKnownBookmarks(store, s, {
    for (final p in all)
      for (final e in (states[p.id] ?? const <String, ActionResult>{}).entries)
        (postKey: p.key, actionId: e.key): ActionState(done: e.value.done, count: e.value.count, iconUrl: perPost.contains(e.key) ? e.value.icon?.url : null, iconText: perPost.contains(e.key) ? e.value.icon?.text : null),
  }));
  return t;
});

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.postId, this.initial});
  final String postId;

  /// Post passed from the list for instant first paint.
  final Post? initial;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  /// 返信欄の並び順/表示種類 (D-070)。**キャッシュに残す** — KV
  /// `threadReplies.v1`(設定 DSL と同じ規約)に保存し、全スレッドで共有。
  static const _kvArea = threadRepliesKvArea;
  /// ヘッダーのアカウントのボタン (D-411 → D-415) で別のアカウントに切り替えたときの、そのアカウントでの投稿(null = 開いたまま)。
  /// 画面の外([postAccountSwitchProvider])に置く (D-723): カラムを移ると画面が作り直されるので、前は元のアカウントに戻っていた。
  Post? get _as => ref.read(postAccountSwitchProvider)[_switchKey];
  String get _switchKey => widget.initial?.key ?? 'id:${widget.postId}';
  bool _resolving = false;
  String get postId => _as?.id ?? widget.postId;
  Post? get initial => _as ?? widget.initial;

  /// この画面を展開するアカウント (D-155): 開いた投稿が属するアカウント(ヘッダーのボタンで切り替えたらそのアカウント、D-411 / D-415)。
  String? get acct => initial?.account.key;

  /// ヘッダーのボタンでアカウントを選んだ (D-411 / D-415): そのアカウントで同じ投稿を引き直し([resolvePostOn])、スレッドを読み直す。
  /// 見つからなければメッセージを出して、いまのアカウントのまま。
  Future<void> _switchAccount(Post shown, AccountId target) async {
    final original = widget.initial ?? shown;
    if (original.account == target) {
      _applySwitch(null);
      return;
    }
    setState(() => _resolving = true);
    final found = await ref.read(postResolverProvider)(original, target);
    if (!mounted) return;
    setState(() => _resolving = false);
    if (found == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.l10n.postDetailNotFoundOnAccount('$target'))));
      return;
    }
    _applySwitch(found);
  }

  Uri? _originUrl(Post post) {
    final url = post.url;
    if (url == null || !{'http', 'https'}.contains(url.scheme) || url.host.isEmpty || url.userInfo.isNotEmpty) return null;
    return url.authority.toLowerCase() == post.account.instance.toLowerCase() ? null : url;
  }

  String? _originHost(Post post) {
    final host = _originUrl(post)?.authority ?? post.author.account.instance;
    if (host.isEmpty || host.toLowerCase() == post.account.instance.toLowerCase()) return null;
    return host;
  }

  Future<void> _readOnOrigin(BuildContext context, Post post, String host) async {
    if (_resolving) return;
    setState(() => _resolving = true);
    try {
      var source = post;
      if (_originUrl(source) == null) {
        // Older cached copies from the WASM plugin can lack their canonical URL.
        final viewer = ref.read(usableSessionsProvider).where((s) => s.account == post.account).firstOrNull;
        if (viewer != null) {
          final session = ref.read(pluginRegistryProvider).session(viewer);
          source = await session.post(post.id);
          if (!context.mounted) return;
        }
      }
      final url = _originUrl(source);
      final authority = url?.authority ?? host;
      final there = ref.read(usableSessionsProvider).where((s) => s.account.instance.toLowerCase() == authority.toLowerCase()).firstOrNull;
      if (there != null) {
        Post? found;
        try {
          found = await ref.read(postResolverProvider)(source, there.account);
        } catch (e) {
          debugPrint('readOnOrigin(account $authority): $e');
        }
        if (!context.mounted) return;
        if (found != null) {
          _applySwitch(found);
          return;
        }
      }
      if (url != null) {
        await openLinkFromPost(context, url);
        return;
      }
    } catch (e) {
      debugPrint('readOnOrigin($host): $e');
    } finally {
      if (mounted) setState(() => _resolving = false);
    }
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(context.l10n.postDetailNotFoundOnAccount(host))),
    );
  }

  void _applySwitch(Post? post) {
    // 常駐の返信コンポーザーは前のアカウントの投稿に向いているので閉じて、新しいアカウントの投稿で置き直す。
    ref.read(overlayManagerProvider).close(composerFowId);
    ref.read(postAccountSwitchProvider.notifier).set(_switchKey, post);
    setState(() => _composerDismissed = false);
  }
  ThreadKey get threadKey => (id: postId, account: acct);

  /// 常駐返信 stick (D-050): 元の返信タイルの代わりに、ページを開いたら
  /// 縮小状態の stick コンポーザーを置く(ページ遷移で自動消滅 D-048)。
  /// このページへ**戻ってきた**ときも、コンポーザーが無ければ置き直す。
  bool _composerScheduled = false;
  bool _composerDismissed = false; // ✕ で閉じた(このページ滞在中は再表示しない)
  void _ensureReplyComposer(Post target) {
    if (_composerDismissed || _composerScheduled || ref.read(overlayManagerProvider).contains(composerFowId)) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return; // 最前面のときだけ
    _composerScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!mounted) return;
        // 出すカラム: 返信コンポーザーをほかのカラムへ動かしていれば、そのカラム(ユーザー指定 2026-11-23)。
        final page = fowColumnOf(context);
        await showComposer(
          ref,
          ComposeReply(target),
          resident: true,
          column: lastReplyComposerColumn ?? page,
          onPosted: (_) => ref.invalidate(threadProvider(threadKey)),
          onClosedInColumn: (c) => lastReplyComposerColumn = c == page ? null : c,
        );
        // ページが最前面のまま閉じた = ユーザーの ✕(遷移で消えた場合は除外)。
        // 遷移直後はナビゲーターが未反映のことがあるので 1 フレーム待つ。
        if (!mounted) return;
        await WidgetsBinding.instance.endOfFrame;
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) _composerDismissed = true;
      } finally {
        _composerScheduled = false;
      }
    });
  }

  /// つまめるバー (D-651) と、iOS の上端タップで先頭へ戻る動きの両方が使う。
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // 既読: 詳細を開いた投稿は既読扱い → TL では省略表示になる.
    final key = initial?.key;
    if (key != null) WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(readStateProvider.notifier).markRead(key));
  }

  @override
  Widget build(BuildContext context) {
    // 切り替えたアカウント (D-723): ほかのカラムの同じ画面と同じものを見る。
    ref.watch(postAccountSwitchProvider.select((m) => m[_switchKey]));
    final me = ref.watch(currentUserProvider);
    final session = ref.watch(sessionForAccountProvider(acct));
    final thread = ref.watch(threadProvider(threadKey));
    final manager = ref.watch(overlayManagerProvider);
    final actions = session?.actions ?? const <ActionDescriptor>[];

    Future<void> perform(Post p, ActionDescriptor a, {Map<String, Object?> args = const {}}) {
      // 返信ボタン (D-096): ✕ で消した常駐返信コンポーザーを呼び戻す
      // (開いていれば何もしない — _ensureReplyComposer 側が多重を弾く)。
      if (a.genreTag == 'Reply') {
        setState(() => _composerDismissed = false); // 再表示を許可 → build が置き直す
        return Future.value();
      }
      return ref.read(timelineProvider(TimelineKind.home).notifier).perform(p, a, args: args);
    }

    final replyTarget = thread.value?.post ?? initial;
    // D-967 (ユーザー指摘 2026-12-17「スレッドページの右カラムでアカウントを変えられない & 表示が現在のアカウントではなくなる」):
    // サイドバーなどでアカウントを切り替えたら、開いているスレッドもそのアカウントで引き直す(第3カラムに残っていると、前の
    // アカウントのまま読み続けていた)。見つからなければ、ヘッダーのボタンと同じくメッセージを出して、いまのまま。
    ref.listen<AccountId?>(currentAccountProvider, (prev, next) {
      final shown = thread.value?.post ?? initial;
      if (next == null || prev == next || shown == null || shown.account == next || _resolving) return;
      if (ref.read(sessionsProvider).value?.bundleView ?? false) return;
      unawaited(_switchAccount(shown, next));
    });
    // チャイルドセーフ (D-307): 見せない投稿 / 見守りの時間に詳細を開かせない設定なら、中身も返信欄も出さない。
    final gate = ref.watch(childGateProvider);
    final childBlocked = gate.postDetailBlockReason(replyTarget);
    if (childBlocked != null) {
      return Scaffold(
        appBar: RasqPageHeader(title: context.l10n.postDetailTitle, leadingAvatar: me),
        body: RasqEmptyView(key: const ValueKey('childSafe.postHidden'), title: context.l10n.childSafePostHidden, hint: childBlocked == context.l10n.childSafePostHidden ? context.l10n.childSafeScreensBlockedHint : childBlocked),
      );
    }
    if (replyTarget != null) _ensureReplyComposer(replyTarget);

    // 保存済みの並び順/表示種類 (D-070)。リアクション欄は Misskey のみ —
    // 他 SNS では返信に縮退する。
    final saved = ref.watch(settingsAreaProvider(_kvArea)).value ?? const <String, Object?>{};
    final order = ThreadSortOrder.values.asNameMap()[saved['order']] ?? ThreadSortOrder.none;
    final misskey = (initial?.account.kind ?? ref.watch(currentAccountProvider)?.kind) == SnsKind.misskey;
    var mode = ThreadSectionMode.values.asNameMap()[saved['mode']] ?? ThreadSectionMode.replies;
    if (mode == ThreadSectionMode.reactions && !misskey) mode = ThreadSectionMode.replies;

    _ThreadBody body(Post post, List<Post> ancestors, List<Post> descendants, {bool loading = false}) => _ThreadBody(
          post: post,
          ancestors: ancestors,
          descendants: descendants,
          actions: actions,
          onAction: perform,
          loading: loading,
          order: order,
          mode: mode,
          onSortTap: (r) => _sort(manager, r, mode: mode, current: order),
          onModeTap: (r) => _switchMode(manager, r, current: mode, misskey: misskey),
          onShowReactions: () => context.pushReactions(post),
          // ↓ で別アカウントのコピーを選んだら、そのアカウントでスレッドを開き直す (D-155)。
          onActAs: (alt) => context.pushPost(alt),
          repostedBy: initial?.repostedBy,
        );

    // どのアカウントで読んでいるか (D-415、D-411 の左下に浮かべたタイルをヘッダーへ移した): 戻る < の右の丸いアイコン。
    // タップでその場にアカウントの選択(開いたアカウントに印)。選ぶと投稿を引き直す。
    final viewing = initial?.account ?? ref.watch(currentAccountProvider);
    final accountButton = replyTarget == null
        ? null
        : HeaderAccountButton(
            key: const ValueKey('post.accountButton'),
            id: 'post.account',
            account: viewing,
            size: RasqSizes.avatarSm,
            busy: _resolving,
            marked: [?widget.initial?.account],
            markLabel: context.l10n.postDetailOpenedAccount,
            onPick: (a) => _switchAccount(replyTarget, a),
          );
    final content = thread.when(
        loading: () => initial == null ? const RasqLoading() : body(initial!, const [], const [], loading: true),
        error: (e, _) {
          final code = e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e');
          if (code.code == '404') {
            return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(context.l10n.postDetailNotFound, style: RasqTypography.title)));
          }
          return RasqErrorView(code: code, onRetry: () => ref.invalidate(threadProvider(threadKey)), retryLabel: context.l10n.postReload);
        },
        data: (t) => body(t.post, gate.filterPosts(t.ancestors), gate.filterPosts(t.descendants)),
      );
    final pageTheme = _pageTheme(thread.value, gate.filterPosts);
    return ThemedSurface(
      spec: pageTheme?.spec,
      followBrightness: ref.watch(themeFollowBrightnessProvider),
      child: PrimaryScrollController(controller: _scroll, child: Scaffold(
        appBar: RasqPageHeader(
          title: context.l10n.postDetailTitle,
          leadingAvatar: accountButton == null ? me : null,
          leading: accountButton,
          actions: [
            // 元のサーバーで読む (2026-11-26): 投稿が、読んでいるアカウントのサーバーの外にあるとき。そのサーバーのアカウントを
            // 持っていれば、そのアカウントで引き直す(リアクションもそのサーバーで)。無ければ元の投稿をアプリの中の Web で開く。
            if (replyTarget != null && _originHost(replyTarget) != null)
              RasqIconButton(
                key: const ValueKey('post.readOnOrigin'),
                icon: Icons.travel_explore,
                size: 20,
                tooltip: context.l10n.postDetailReadOnOrigin(_originHost(replyTarget)!),
                onPressed: () => _readOnOrigin(context, replyTarget, _originHost(replyTarget)!),
              ),
            if (replyTarget != null) PostBookmarkButton(post: replyTarget, session: session),
            // 増設アクションバー (D-906): ヘッダーの … の左に詰めて。開いた投稿のアカウントの構成。
            if (replyTarget != null && actions.isNotEmpty) PostRow(key: ValueKey('post.headerExtraBar.${replyTarget.key}'), post: replyTarget, actions: actions, onAction: (a, {args = const {}}) => perform(replyTarget, a, args: args), extraBar: PostExtraBarMode.only),
          ],
          onMore: pageTheme == null ? null : () => _themeMenu(context, manager, pageTheme),
        ),
        body: content,
      )),
    );
  }

  /// このページのテーマ (D-587): スレッドの根(無ければ開いた投稿)に RASQ Atmos のスレッドのテーマがあればそれ、
  /// 無ければ根の投稿の作者のアイコンに埋め込まれたテーマ。どちらも設定(出す範囲・着せ替えとの優先・ミュート)を見る。
  ({ThemeOrigin origin, RasqThemeSpec spec})? _pageTheme(Thread? t, List<Post> Function(List<Post>) filter) {
    final post = t?.post ?? initial;
    if (post == null) return null;
    final ancestors = t == null ? const <Post>[] : filter(t.ancestors);
    final root = ancestors.isEmpty ? post : ancestors.first;
    final author = (viewer: root.account, userId: root.author.id);
    final atmos = [ref.watchAtmos(root), if (ancestors.isNotEmpty) ref.watchAtmos(post)].nonNulls.where((e) => e.thread).firstOrNull;
    if (atmos != null) {
      final spec = atmos.spec.copyWith(scope: RasqThemeScope.thread(root.key));
      if (watchThemeVisible(ref, origin: ThemeOrigin.atmos, spec: spec, author: author)) return (origin: ThemeOrigin.atmos, spec: spec);
    }
    final avatar = root.author.avatarUrl;
    final icon = avatar == null ? null : ref.watch(iconThemeProvider(avatar.toString())).value;
    if (icon != null && watchThemeVisible(ref, origin: ThemeOrigin.icon, spec: icon, author: author)) return (origin: ThemeOrigin.icon, spec: icon);
    return null;
  }

  /// 「…」: テーマを出しているときだけ「このテーマを表示しない」(値でミュート。解除は設定のミュートしたテーマ)。
  Future<void> _themeMenu(BuildContext context, OverlayManager manager, ({ThemeOrigin origin, RasqThemeSpec spec}) theme) async {
    final box = context.findRenderObject() as RenderBox?;
    final anchor = box == null ? const Rect.fromLTWH(0, 80, 1, 1) : Rect.fromLTWH(box.size.width - 48, 56, 40, 40);
    final pick = await manager.showDropdown<String>(id: 'post.menu', anchor: anchor, items: [
      RasqDropdownItem(context.l10n.themeMuteThis, 'muteTheme', destructive: true),
    ]);
    if (pick == 'muteTheme') await muteTheme(ref, theme.spec, theme.origin);
  }

  /// 短押し: 並び順 (D-070)。関連順(SigLIP)/リアクション数/キーワード順
  /// (GLiNER)/デフォルト。リノート欄ではリアクション数を無効化(ユーザー
  /// リストに数が無い — 関連/キーワードはプロフィールからソート)。
  Future<void> _sort(OverlayManager manager, Rect rect, {required ThreadSectionMode mode, required ThreadSortOrder current}) async {
    final o = await manager.showDropdown<ThreadSortOrder>(id: 'sort.thread', anchor: rect, dense: true, items: [
      for (final s in ThreadSortOrder.values)
        RasqDropdownItem(s.label, s, checked: s == current, enabled: !(mode == ThreadSectionMode.renotes && s == ThreadSortOrder.reactions)),
    ]);
    if (o != null) await ref.read(settingsAreaProvider(_kvArea).notifier).set('order', o.name);
  }

  /// 長押し: 欄の切り替え (D-070)。引用(リノート)/返信/リアクション
  /// (Misskey のみ表示)/共有(引用ノート)。
  Future<void> _switchMode(OverlayManager manager, Rect rect, {required ThreadSectionMode current, required bool misskey}) async {
    final m = await manager.showDropdown<ThreadSectionMode>(id: 'thread.mode', anchor: rect, dense: true, items: [
      for (final x in ThreadSectionMode.values)
        if (x != ThreadSectionMode.reactions || misskey) RasqDropdownItem(x.label, x, checked: x == current),
    ]);
    if (m != null) await ref.read(settingsAreaProvider(_kvArea).notifier).set('mode', m.name);
  }
}

class _ThreadBody extends ConsumerWidget {
  const _ThreadBody({required this.post, required this.ancestors, required this.descendants, required this.actions, required this.onAction, this.loading = false, this.order = ThreadSortOrder.none, this.mode = ThreadSectionMode.replies, this.onSortTap, this.onModeTap, this.onShowReactions, this.onActAs, this.repostedBy});
  final Post post;
  final List<Post> ancestors;
  final List<Post> descendants;
  final List<ActionDescriptor> actions;
  final Future<void> Function(Post, ActionDescriptor, {Map<String, Object?> args}) onAction;
  final bool loading;
  final ThreadSortOrder order;
  final ThreadSectionMode mode;
  final ValueChanged<Rect>? onSortTap;
  final ValueChanged<Rect>? onModeTap;
  final VoidCallback? onShowReactions;

  /// ↓ で別アカウントのコピーを選んだ (D-155)。
  final ValueChanged<Post>? onActAs;

  /// 開いた投稿のリノートの人(リノートを開いたとき)。スレッドは中身の投稿で読み直すので、ここから出し続ける。
  final UserSummary? repostedBy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 返信欄は**リプライだけ** (D-071、Twitter 寄せ): Misskey の
    // notes/children は引用リノートも混ざって返る — 引用は「共有(引用
    // ノート)」欄で見るので、ここでは replyTo を持つものに絞る。
    final replies = sortThreadPosts([for (final d in descendants) if (d.replyToId != null || d.replyTo != null) d], order, post);
    // RASQ Atmos (D-584、既定は無効): スレッドの根(無ければ表示中の投稿)のハッシュタグに、スレッドだけのテーマが配られていれば、
    // この画面の表示だけに付ける(ほかの画面・TL には付けない)。
    final atmos = [ref.watchAtmos(ancestors.isEmpty ? post : ancestors.first), if (ancestors.isNotEmpty) ref.watchAtmos(post)].nonNulls.where((e) => e.thread).firstOrNull;
    final scroll = PrimaryScrollController.of(context);
    final replyAction = actions.where((a) => a.genreTag == 'Reply').firstOrNull;
    // 返信の数 (D-649): 読めたスレッドの中の返信と、SNS が返す返信の数(まだ読んでいない返信)の多いほう。
    int replyCountOf(Post d) => [
          replies.where((x) => (x.replyToId ?? x.replyTo?.id) == d.id).length,
          d.counts['reply'] ?? 0,
          if (replyAction != null) ref.watch(actionStateOfProvider((postKey: d.key, actionId: replyAction.id))).count ?? 0,
        ].reduce(math.max);
    final list = ListView(controller: scroll, physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
      if (atmos != null) TagThemeBanner(entry: atmos, caption: context.l10n.atmosThreadCaption, followBrightness: ref.watch(themeFollowBrightnessProvider)),
      // 1 つ前の投稿(ancestors)は省略タイル (D-069: ワイヤーフレーム p.5
      // 「1件の添付リンク」の形)でスレッド線を繋ぐ。タップでその場でふつうの形に (D-650)。
      for (final (i, a) in ancestors.indexed) ThreadParentRow(key: ValueKey('threadAncestor.${a.key}'), post: a, actions: actions, lineAbove: i > 0),
      // スレッド展開はインラインフレームモード (D-156): 引用は小表示。
      // メイン投稿は添付を全部並べる(5 枚目以降も、D-177)。
      // リノートを開いたとき (D-111): スレッドは中身の投稿で読み直すので、リノートの行は開いたリノートの人を出し続ける。
      PostRow(post: post, actions: actions, onAction: (d, {args = const {}}) => onAction(post, d, args: args), showReplyParent: ancestors.isEmpty, onActAs: onActAs, compactQuote: true, showAllMedia: true, selectableBody: true, liveEmbeds: true, inThread: true, threadAbove: ancestors.isNotEmpty, repostedBy: post.repostedBy ?? repostedBy, extraBar: PostExtraBarMode.hidden),
      // 返信欄の上の帯は、RASQ の投稿の詳細と共通の部品 (D-292)。
      ThreadSectionBar(
        label: mode.shortLabel,
        order: order,
        onSortTap: onSortTap,
        onModeTap: onModeTap,
        trailing: TextButton(onPressed: onShowReactions, child: Row(mainAxisSize: MainAxisSize.min, children: [Text(context.l10n.postDetailShowReactions), const Icon(Icons.chevron_right, size: 18)])),
      ),
      if (loading) const RasqLoading(),
      if (mode == ThreadSectionMode.replies) ...[
        // 返信の木 (ユーザー指定 2026-11-23): 返信が 1 件ならそのまま続けて読み込み、2 件以上なら直下に「さらに表示」
        // (アイコンの下の線は点線)。上に並べるのは、表示中の投稿への返信と、親がこのスレッドに無い返信。
        // 返信の間の広告 (D-438)。
        ...withTimelineAds(ref, [for (final d in replies) if (!_hasParentIn(d, replies)) d], scope: 'thread', [
          for (final d in replies)
            if (!_hasParentIn(d, replies))
              ThreadReplyTree(
                key: ValueKey('threadReply.${d.key}'),
                post: d,
                root: post,
                all: replies,
                actions: actions,
                onAction: onAction,
                countOf: replyCountOf,
              ),
        ]),
      ] else
        _ModeSection(mode: mode, post: post, order: order, actions: actions),
    ]);
    // 色と背景はページ全体に付ける(PostDetailScreen の ThemedSurface、D-587)。ここはプロモーションの帯だけ。
    return RasqSlideBar(controller: scroll, child: list);
  }
}

/// 親がこのスレッドの返信の中にあるか(あれば、親の下の木に描く)。
bool _hasParentIn(Post d, List<Post> replies) {
  final parent = d.replyToId ?? d.replyTo?.id;
  return parent != null && replies.any((x) => x.id == parent);
}

/// 返信の木 (ユーザー指定 2026-11-23「スレッドの『さらに表示』は返信が 2 個以上ある場合のみスレッド直下に付随して出現(返信の
/// アイコン下の線は点線)、そうでない場合はそのまま返信も読み込む」)。
///
/// - 返信が 1 件: その返信を続けて描く(スレッドに無ければ、その投稿のスレッドを読んで出す)。
/// - 2 件以上: すぐ下に「さらに表示」。押すとその場に広げる(スレッドに無いぶんは読んで出す)。広げる前の線は点線。
/// 深くなりすぎないよう、続けて読み込むのは [maxDepth] 段まで(その先は「さらに表示」)。
class ThreadReplyTree extends ConsumerStatefulWidget {
  const ThreadReplyTree({super.key, required this.post, required this.root, required this.all, required this.actions, required this.onAction, required this.countOf, this.depth = 0});
  final Post post;
  final Post root;
  final List<Post> all;
  final List<ActionDescriptor> actions;
  final Future<void> Function(Post, ActionDescriptor, {Map<String, Object?> args}) onAction;
  final int Function(Post) countOf;
  final int depth;

  static const maxDepth = 4;

  @override
  ConsumerState<ThreadReplyTree> createState() => _ThreadReplyTreeState();
}

class _ThreadReplyTreeState extends ConsumerState<ThreadReplyTree> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.post;
    final count = widget.countOf(d);
    final known = [for (final x in widget.all) if ((x.replyToId ?? x.replyTo?.id) == d.id) x];
    final auto = count == 1 && widget.depth < ThreadReplyTree.maxDepth;
    final open = auto || _expanded;
    // スレッドに無い返信は、その投稿のスレッドを読んで足す(開くときだけ)。
    final loaded = open && known.length < count ? ref.watch(threadProvider((id: d.id, account: d.account.key))) : null;
    final kids = [
      ...known,
      for (final x in loaded?.value?.descendants ?? const <Post>[])
        if ((x.replyToId ?? x.replyTo?.id) == d.id && !known.any((k) => k.id == x.id)) x,
    ];
    final scheme = Theme.of(context).colorScheme;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // 直接の返信は親(表示中の投稿)が見えているので省略タイルは出さない(孫返信など別の親のものだけ、D-069)。木の中の返信は親が真上にある。
      PostRow(
        post: d,
        actions: widget.actions,
        onAction: (x, {args = const {}}) => widget.onAction(d, x, args: args),
        onTap: () => context.pushPost(d),
        showReplyParent: widget.depth == 0 && (d.replyToId ?? d.replyTo?.id) != widget.root.id && !_inThread(d),
        compactQuote: true,
        inThread: true,
        threadAbove: true,
        threadBelow: count > 0,
        threadBelowDashed: count >= 2 && !open,
      ),
      if (count >= 2 && !open)
        Padding(
          padding: const EdgeInsets.only(left: RasqSpacing.page + RasqSizes.avatarLg + RasqSpacing.md),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: ValueKey('threadReply.more.${d.key}'),
              onPressed: () => setState(() => _expanded = true),
              child: Text(context.l10n.postDetailShowMore, style: TextStyle(color: scheme.primary)),
            ),
          ),
        ),
      const Divider(),
      if (open) ...[
        for (final k in kids)
          ThreadReplyTree(key: ValueKey('threadReply.${k.key}'), post: k, root: widget.root, all: widget.all, actions: widget.actions, onAction: widget.onAction, countOf: widget.countOf, depth: widget.depth + 1),
        if (loaded != null && loaded.isLoading) const Padding(padding: EdgeInsets.all(RasqSpacing.sm), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))),
      ],
    ]);
  }

  bool _inThread(Post d) => widget.all.any((x) => x.id == (d.replyToId ?? d.replyTo?.id));
}

/// 返信以外の欄 (D-070): 引用(リノートした人)/ リアクション / 共有(引用
/// ノート)。外側の ListView に埋め込むため shrinkWrap 系で描く。
class _ModeSection extends ConsumerStatefulWidget {
  const _ModeSection({required this.mode, required this.post, required this.order, required this.actions});
  final ThreadSectionMode mode;
  final Post post;
  final ThreadSortOrder order;
  final List<ActionDescriptor> actions;

  @override
  ConsumerState<_ModeSection> createState() => _ModeSectionState();
}

class _ModeSectionState extends ConsumerState<_ModeSection> {
  final Set<String> _open = {}; // リアクション欄の展開状態

  @override
  Widget build(BuildContext context) {
    final post = widget.post;
    switch (widget.mode) {
      case ThreadSectionMode.renotes:
        final page = ref.watch(repostersProvider((id: post.id, account: post.account.key)));
        return page.when(
          loading: () => const RasqLoading(),
          error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e')),
          data: (p) => p.items.isEmpty
              ? RasqEmptyView(title: context.l10n.postRenotesEmpty)
              : UserList(users: sortThreadUsers(p.items, widget.order, post), shrinkWrap: true, account: post.account.key),
        );
      case ThreadSectionMode.reactions:
        return ReactionSections(
          post: post,
          order: widget.order == ThreadSortOrder.reactions ? RasqSortOrder.reactionsDesc : RasqSortOrder.defaultOrder,
          open: _open,
          onToggle: (t) => setState(() => _open.contains(t) ? _open.remove(t) : _open.add(t)),
          shrinkWrap: true,
        );
      case ThreadSectionMode.quotes:
        final page = ref.watch(threadQuotesProvider((id: post.id, account: post.account.key)));
        return page.when(
          loading: () => const RasqLoading(),
          error: (e, _) => RasqErrorView(code: e is SnsApiException ? e.code : ErrorCode.internalServerError.copyWith(message: '$e')),
          data: (list) {
            if (list.isEmpty) return RasqEmptyView(title: context.l10n.postQuotesEmpty);
            final sorted = sortThreadPosts(list, widget.order, post);
            return Column(children: [
              for (final q in sorted) ...[
                PostRow(post: q, actions: widget.actions, onAction: (a, {args = const {}}) => ref.read(timelineProvider(TimelineKind.home).notifier).perform(q, a, args: args), onTap: () => context.pushPost(q), inThread: true),
                const Divider(),
              ],
            ]);
          },
        );
      case ThreadSectionMode.replies:
        return const SizedBox.shrink(); // 呼び出し側が処理
    }
  }
}

/// 投稿の詳細で切り替えたアカウント (D-723): 開いた投稿の key → そのアカウントでの投稿。画面の外に置くので、ページがカラムを
/// 移っても(作り直されても)切り替えたまま。アプリを閉じるまで、新しいものから 100 件。
class PostAccountSwitch extends Notifier<Map<String, Post>> {
  @override
  Map<String, Post> build() => const {};

  void set(String key, Post? post) {
    final next = {...state}..remove(key);
    if (post != null) next[key] = post;
    while (next.length > 100) {
      next.remove(next.keys.first);
    }
    state = next;
  }
}

final postAccountSwitchProvider = NotifierProvider<PostAccountSwitch, Map<String, Post>>(PostAccountSwitch.new);
