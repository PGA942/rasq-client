import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/providers.dart';
import '../../backend/orgate_client.dart';
import '../../backend/rasq_account_page_api.dart' hide RasqNotice;
import '../../backend/rasq_collections_api.dart';
import '../../l10n/l10n.dart';
import '../child_safe/child_gate.dart' show ChildGate;
import '../child_safe/child_safe_providers.dart' show childGateProvider, childSafeSearchUsers, childSafeUserSearch, childUserSearchBlockReason;
import '../vc/astell_models.dart';

/// リストに人を足す (D-366): AsTell の作成 FOW の「フォロワーを招待」と同じ形。
/// - **SNS のフォロー中**(このアカウントがフォローしている人)と **RASQ のフォロー中**(RASQ アカウント)をアバターのチップで並べ、
///   タップで選ぶ。検索欄は SNS のユーザーと RASQ アカウントの両方を探す。
/// - RASQ ユーザーは、その人が公開ページに出している**同じ SNS のアカウント**でリストに入る(サーバーが違えばそのサーバーで引く)。
///   同じ SNS のアカウントを出していなければ選べない(理由を出す)。
/// - 足し先は [ListMemberTarget]: SNS のリスト(`addToList`)/ RASQ リスト(Central の項目)。
/// - RASQ リスト (D-903、Central S-158): RASQ アカウントは SNS のアカウントへ引き直さず**そのまま**入る(更新はその人の RASQ の投稿)。
///   SNS の検索は**ログインしているどのサーバーでも**探し、`user@host` と打てばほかのサーバーの人も引く(DM の相手探しと同じ並び。
///   サーバーのアイコンは右下、同じ @id の人が並ぶときは id の後ろにサーバー)。

/// 選んだ 1 人。SNS のユーザー([via] = その人を見つけたアカウント。id はそのサーバーのもの)か RASQ アカウント。
@immutable
class PickedMember {
  const PickedMember.sns(UserSummary this.user, this.via) : rasq = null;
  const PickedMember.rasq(AstellFollowEntry this.rasq)
      : user = null,
        via = null;
  final UserSummary? user;
  final AccountId? via;
  final AstellFollowEntry? rasq;
}

/// 足し先。[existing] はすでにいる人(SNS のユーザー id、RASQ リストは項目の key)。
abstract class ListMemberTarget {
  Set<String> get existing;

  /// RASQ アカウントをそのまま入れられるか(できなければ、同じ SNS のアカウントへ引き直す)。
  bool get acceptsRasq => false;

  /// ログインしているほかのサーバーのアカウントでも探してよいか。
  bool get anyServer => false;

  /// すでにいるか。
  bool has(MemberCandidate c, AccountId current) => c.user != null && existing.contains(c.user!.id);

  /// まとめて足す。足せた人数。
  Future<int> addAll(List<PickedMember> members);
}

/// SNS のリスト。
class SnsListMemberTarget extends ListMemberTarget {
  SnsListMemberTarget(this.session, this.listId, this.existing);
  final SnsSession session;
  final String listId;
  @override
  final Set<String> existing;

  @override
  Future<int> addAll(List<PickedMember> members) async {
    var n = 0;
    for (final m in members) {
      if (m.user == null) continue;
      await session.addToList(listId, m.user!.id);
      n++;
    }
    return n;
  }
}

/// RASQ リスト(Central の項目)。SNS の人は見つけたアカウントから見た id で、RASQ アカウントはそのまま入れる (D-903)。
class RasqListMemberTarget extends ListMemberTarget {
  RasqListMemberTarget(this.api, this.collectionId, List<RasqCollectionItem> items) : existing = {for (final i in items) i.key};
  final RasqCollectionsApi api;
  final String collectionId;
  @override
  final Set<String> existing;

  @override
  bool get acceptsRasq => true;
  @override
  bool get anyServer => true;

  @override
  bool has(MemberCandidate c, AccountId current) => existing.contains(itemOf(c.picked(current)).key);

  static RasqCollectionItem itemOf(PickedMember m) => m.rasq != null
      ? RasqCollectionItem.rasqMember(id: m.rasq!.id, handle: m.rasq!.handle, displayName: m.rasq!.displayName, avatarUrl: m.rasq!.avatarUrl)
      : RasqCollectionItem.member(m.user!, via: m.via!);

  @override
  Future<int> addAll(List<PickedMember> members) async {
    final detail = await api.get(collectionId, refresh: false);
    final keys = {for (final i in detail.items) i.key};
    final add = [
      for (final m in members)
        if (keys.add(itemOf(m).key)) itemOf(m),
    ];
    if (add.isEmpty) return 0;
    await api.putItems(collectionId, [for (final i in detail.items) i.toJson(), for (final i in add) i.toJson()]);
    return add.length;
  }
}

/// 候補の 1 人。SNS のユーザーならそのまま、RASQ アカウントなら選んだときに SNS のアカウントを引く。
@immutable
class MemberCandidate {
  MemberCandidate.sns(UserSummary this.user, {this.via})
      : rasq = null,
        key = via == null ? 'sns:${user.id}' : 'sns:${via.key}:${user.id}';
  MemberCandidate.rasq(AstellFollowEntry this.rasq)
      : user = null,
        via = null,
        key = 'rasq:${rasq.id}';

  final UserSummary? user;

  /// 見つけたアカウント(null = いまのアカウント)。
  final AccountId? via;
  final AstellFollowEntry? rasq;
  final String key;

  String get displayName => user?.displayName ?? rasq!.displayName;
  Uri? get avatarUrl => user != null ? user!.avatarUrl : rasq!.avatarUrl;
  String get handle => user?.account.handle ?? rasq!.handle;

  /// 同じ人か(サーバー越しに何度も見つかったとき、1 つにまとめる)。
  String get identity => user != null ? '${user!.account.kind.name}:${user!.account.handle.toLowerCase()}@${user!.account.instance.toLowerCase()}' : 'rasq:${rasq!.id}';
  String get subtitle => user != null ? appL10n.listsMemberCandidateSubtitle(user!.account.handle, user!.account.instance) : 'RASQ @${rasq!.handle}';

  PickedMember picked(AccountId current) => user != null ? PickedMember.sns(user!, via ?? current) : PickedMember.rasq(rasq!);
}

/// 並べる名前の下の id。同じ @id の人が並ぶときだけ、id の後ろにサーバーを付ける (D-903)。
String memberIdLabel(MemberCandidate c, Iterable<MemberCandidate> shown) {
  if (c.user == null) return '@${c.handle}';
  final same = shown.where((o) => o.identity != c.identity && o.user != null && o.handle.toLowerCase() == c.handle.toLowerCase());
  return same.isEmpty ? '@${c.handle}' : '@${c.handle}@${c.user!.account.instance}';
}

/// RASQ アカウント → そのセッションの SNS で見えるユーザー。同じ SNS のアカウントを公開していなければ null と理由。
Future<({UserSummary? user, String? reason})> resolveRasqMember(RasqAccountPageApi api, SnsSession session, AstellFollowEntry who) async {
  final profile = await api.profile(who.handle);
  final kind = session.account.kind.name;
  final links = [for (final l in profile.snsAccounts) if (l.kind == kind) l]
    // 同じサーバーのものを先に、確認済みを先に。
    ..sort((a, b) {
      final sa = a.instance == session.account.instance ? 0 : 1;
      final sb = b.instance == session.account.instance ? 0 : 1;
      return sa != sb ? sa - sb : (a.verified == b.verified ? 0 : (a.verified ? -1 : 1));
    });
  if (links.isEmpty) return (user: null, reason: appL10n.listsMemberNotPublished(who.displayName));
  for (final l in links) {
    try {
      final p = await session.userByHandle(l.handle, host: l.instance == session.account.instance ? null : l.instance);
      if (p != null) return (user: p.summary, reason: null);
    } catch (_) {}
  }
  return (user: null, reason: appL10n.listsMemberSnsNotFound(who.displayName));
}

/// 足す人を選ぶ FOW。足したら人数を返す(やめたら null)。
Future<int?> showListMemberPicker(WidgetRef ref, {required SnsSession session, required ListMemberTarget target, String? title}) async {
  final manager = ref.read(overlayManagerProvider);
  final picked = ValueNotifier<Map<String, PickedMember>>({});
  final canAdd = ValueNotifier(false);
  picked.addListener(() => canAdd.value = picked.value.isNotEmpty);
  final ok = await manager.showBottomSheet<bool>(
    id: 'lists.members.add',
    title: title ?? appL10n.listsAddMembers,
    confirmText: appL10n.listsPickerConfirm,
    confirmEnabled: canAdd,
    builder: (_) => _PickerBody(session: session, target: target, picked: picked),
  );
  if (ok != true || picked.value.isEmpty) return null;
  final n = await target.addAll(picked.value.values.toList());
  return n;
}

class _PickerBody extends ConsumerStatefulWidget {
  const _PickerBody({required this.session, required this.target, required this.picked});
  final SnsSession session;
  final ListMemberTarget target;
  final ValueNotifier<Map<String, PickedMember>> picked;

  @override
  ConsumerState<_PickerBody> createState() => _PickerBodyState();
}

class _PickerBodyState extends ConsumerState<_PickerBody> {
  final _query = TextEditingController();
  Timer? _debounce;
  List<UserSummary> _snsFollowing = const [];
  List<AstellFollowEntry> _rasqFollowing = const [];
  List<MemberCandidate> _snsHits = const [];
  List<AstellFollowEntry> _rasqHits = const [];
  bool _loading = true;

  /// RASQ の候補 → 引いた SNS のユーザー(選んだ印)/ 選べない理由。
  final _resolved = <String, UserSummary>{};
  final _unavailable = <String, String>{};
  final _resolving = <String>{};

  RasqAccountPageApi? get _api => ref.read(rasqAccountPageApiProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = widget.session;
    try {
      final me = await s.me();
      _snsFollowing = (await s.following(me.id, limit: 40)).items;
    } catch (_) {}
    try {
      final c = ref.read(centralClientProvider);
      if (c != null) _rasqFollowing = [for (final e in await c.getList('/me/following')) if (e is Map) AstellFollowEntry.fromJson(e.cast<String, Object?>())];
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _search(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final text = q.trim();
      if (text.isEmpty) {
        if (mounted) {
          setState(() {
            _snsHits = const [];
            _rasqHits = const [];
          });
        }
        return;
      }
      List<AstellFollowEntry> rasq = const [];
      // 見守りでユーザーの検索を止めていれば、SNS も RASQ も探さない(呼ぶ直前と結果のあとに今の許可を見る。#24)。
      ChildGate gate() => ref.read(childGateProvider);
      final sns = await _searchSns(gate, text);
      try {
        final api = _api;
        if (api != null) rasq = [for (final a in await childSafeUserSearch(gate, () => api.searchAccounts(text))) AstellFollowEntry(id: a.id, handle: a.handle, displayName: a.displayName, avatarUrl: a.avatarUrl)];
      } catch (_) {}
      if (mounted && _query.text.trim() == text) {
        setState(() {
          _snsHits = sns;
          _rasqHits = rasq;
        });
      }
    });
  }

  /// SNS の人を探す。RASQ リストは、ログインしているどのサーバーでも探し(同じ人は 1 つに)、`user@host` はほかのサーバーから引く (D-903)。
  Future<List<MemberCandidate>> _searchSns(ChildGate Function() gate, String text) async {
    final current = widget.session;
    final sessions = <SnsSession>[
      current,
      if (widget.target.anyServer)
        for (final s in ref.read(sessionsProvider).value?.sessions ?? const <AccountSession>[])
          if (s.account.key != current.account.key && s.account.kind != SnsKind.other) ?ref.read(sessionForAccountProvider(s.account.key)),
    ];
    final out = <MemberCandidate>[];
    final seen = <String>{};
    void add(UserSummary u, SnsSession via) {
      final c = MemberCandidate.sns(u, via: via.account.key == current.account.key ? null : via.account);
      if (seen.add(c.identity)) out.add(c);
    }

    // `user@host` / `@user@host`: そのサーバーの人をいまのアカウントから引く。
    final remote = RegExp(r'^@?([A-Za-z0-9_.-]+)@([A-Za-z0-9.-]+\.[A-Za-z]{2,})$').firstMatch(text);
    if (remote != null && widget.target.anyServer) {
      try {
        if (childUserSearchBlockReason(gate()) == null) {
          final p = await current.userByHandle(remote.group(1)!, host: remote.group(2)!.toLowerCase() == current.account.instance.toLowerCase() ? null : remote.group(2));
          if (p != null) add(p.summary, current);
        }
      } catch (_) {}
    }
    final results = await Future.wait([
      for (final s in sessions) childSafeSearchUsers(gate, s, text, limit: 12).then((r) => (s, r), onError: (Object _) => (s, const <UserSummary>[])),
    ]);
    for (final (s, users) in results) {
      for (final u in users) {
        add(u, s);
      }
    }
    return out;
  }

  bool _selected(MemberCandidate c) => widget.picked.value.containsKey(c.key);

  Future<void> _toggle(MemberCandidate c) async {
    final picked = {...widget.picked.value};
    if (picked.containsKey(c.key)) {
      picked.remove(c.key);
      widget.picked.value = picked;
      setState(() {});
      return;
    }
    if (c.user != null || widget.target.acceptsRasq) {
      picked[c.key] = c.picked(widget.session.account);
      widget.picked.value = picked;
      setState(() {});
      return;
    }
    // RASQ アカウント(SNS のリスト): この SNS のアカウントを引いてから選ぶ。
    final who = c.rasq!;
    final done = _resolved[who.id];
    if (done != null) {
      widget.picked.value = {...widget.picked.value, c.key: PickedMember.sns(done, widget.session.account)};
      setState(() {});
      return;
    }
    final api = _api;
    if (api == null || _unavailable.containsKey(who.id)) {
      _explain(_unavailable[who.id] ?? context.l10n.listsPickerNoServer);
      return;
    }
    setState(() => _resolving.add(who.id));
    final r = await resolveRasqMember(api, widget.session, who).catchError((Object e) => (user: null, reason: appL10n.listsPickerLookupFailed));
    if (!mounted) return;
    setState(() {
      _resolving.remove(who.id);
      if (r.user != null) {
        _resolved[who.id] = r.user!;
        widget.picked.value = {...widget.picked.value, c.key: PickedMember.sns(r.user!, widget.session.account)};
      } else {
        _unavailable[who.id] = r.reason ?? context.l10n.listsPickerUnavailable;
      }
    });
    if (r.user == null) _explain(r.reason ?? context.l10n.listsPickerUnavailable);
  }

  void _explain(String message) {
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _row(String label, List<MemberCandidate> items, {Key? key}) {
    final visible = [for (final c in items) if (!widget.target.has(c, widget.session.account)) c];
    return Column(key: key, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0), child: Text(label, style: RasqTypography.caption)),
      if (visible.isEmpty)
        RasqCaption(context.l10n.listsPickerNone)
      else
        SizedBox(
          height: RasqSizes.avatarXl + 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.xs),
            children: [
              for (final c in visible) ...[
                _MemberChip(
                  key: ValueKey('lists.members.chip.${c.key}'),
                  candidate: c,
                  idLabel: memberIdLabel(c, visible),
                  selected: _selected(c),
                  busy: c.rasq != null && _resolving.contains(c.rasq!.id),
                  unavailable: c.rasq != null && _unavailable.containsKey(c.rasq!.id),
                  onTap: () => _toggle(c),
                ),
                const SizedBox(width: RasqSpacing.md),
              ],
            ],
          ),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // ユーザーの検索を止めているか (#24)。止めたら、出ている結果も出さない(フォロー中から選ぶのは検索ではないので残す)。
    final searchBlocked = childUserSearchBlockReason(ref.watch(childGateProvider));
    final searching = _query.text.trim().isNotEmpty && searchBlocked == null;
    final count = widget.picked.value.length;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: RasqSpacing.lg),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          child: searchBlocked != null
              ? Text(searchBlocked, key: const ValueKey('lists.members.searchBlocked'), style: RasqTypography.bodySmall)
              : RasqInput(key: const ValueKey('lists.members.search'), controller: _query, hintText: l10n.listsPickerSearchHint, onChanged: (v) {
            setState(() {});
            _search(v);
          }),
        ),
        if (_loading) const Padding(padding: EdgeInsets.all(RasqSpacing.page), child: RasqLoading()),
        if (!_loading && searching) ...[
          _row(l10n.listsPickerSnsUsers, _snsHits, key: const ValueKey('lists.members.snsHits')),
          _row(l10n.listsPickerRasqUsers, [for (final a in _rasqHits) MemberCandidate.rasq(a)], key: const ValueKey('lists.members.rasqHits')),
        ],
        if (!_loading && !searching) ...[
          _row(l10n.listsPickerSnsFollowing, [for (final u in _snsFollowing) MemberCandidate.sns(u)], key: const ValueKey('lists.members.sns')),
          _row(l10n.listsPickerRasqFollowing, [for (final a in _rasqFollowing) MemberCandidate.rasq(a)], key: const ValueKey('lists.members.rasq')),
        ],
        if (!widget.target.acceptsRasq)
          RasqNotice(
            text: l10n.listsPickerRasqNotice,
            detail: l10n.listsPickerRasqNoticeDetail('GET /accounts/{handle}'),
          )
        else
          RasqNotice(key: const ValueKey('lists.members.rasqDirect'), text: l10n.listsPickerRasqDirectNotice),
        if (count > 0) Padding(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, 0), child: Text(l10n.listsPickerSelectedCount(count), key: const ValueKey('lists.members.count'), style: RasqTypography.bodySmall)),
      ]),
    );
  }
}

/// アバター + 名前のチップ(AsTell の招待と同じ見た目)。RASQ アカウントには小さな印。
class _MemberChip extends StatelessWidget {
  const _MemberChip({super.key, required this.candidate, required this.idLabel, required this.selected, required this.onTap, this.busy = false, this.unavailable = false});
  final MemberCandidate candidate;

  /// 名前の下の id(同じ @id が並ぶときはサーバー付き)。
  final String idLabel;
  final bool selected;
  final bool busy;
  final bool unavailable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Tooltip(
        message: '${c.displayName} ${c.subtitle}',
        child: Opacity(
          opacity: unavailable ? 0.4 : 1,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(
                width: RasqSizes.avatarXl,
                height: RasqSizes.avatarXl,
                foregroundDecoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? RasqColors.link : Colors.transparent, width: 2.5)),
                child: RasqAvatar(imageUrl: c.avatarUrl, size: RasqSizes.avatarXl, fallbackLabel: c.displayName),
              ),
              if (busy) const Positioned.fill(child: Padding(padding: EdgeInsets.all(10), child: CircularProgressIndicator(strokeWidth: 2))),
              if (selected)
                const Positioned(right: -2, top: -2, child: CircleAvatar(radius: 9, backgroundColor: RasqColors.link, child: Icon(Icons.check, size: 12, color: Colors.white))),
              // 右下にサービス / インスタンスのアイコン (D-369 → D-903 で右下へ。DM の相手探しと同じ並び): SNS のユーザーはそのサーバー、RASQ は RASQ。
              Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                  key: ValueKey('lists.members.badge.${c.key}'),
                  padding: const EdgeInsets.all(1.5),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, shape: BoxShape.circle),
                  child: ClipOval(
                    child: c.user != null
                        ? RasqSnsPill(account: c.user!.account, showLabel: false, dotSize: 16)
                        : RasqBrandIcon(size: 16, semanticsLabel: context.l10n.listsPickerRasqBadgeSemantics),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: 2),
            SizedBox(width: RasqSizes.avatarXl + 16, child: Text(c.displayName, style: RasqTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center)),
            SizedBox(
              width: RasqSizes.avatarXl + 16,
              child: Text(idLabel,
                  key: ValueKey('lists.members.id.${c.key}'),
                  style: RasqTypography.caption.copyWith(fontSize: 10, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center),
            ),
          ]),
        ),
      ),
    );
  }
}
