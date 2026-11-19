import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../app/navigation.dart';
import '../../l10n/l10n.dart';
import '../../session/session_providers.dart';
import '../servers/server_badge.dart' show ServerIcon;

/// 検索欄の「最近の人」(D-608): 検索のタイムライン(トレンド TL)から**アクションした**人
/// (その人の投稿へのリアクション・返信・リノート・引用など、ユーザーの一覧からのフォロー)。開いただけでは入れない。
/// 端末に控える(新しい順、[max] 人まで、同じ人は 1 人)。検索ホームの検索欄を開くと、アイコンと名前を横に並べる。
@immutable
class RecentSearchUser {
  const RecentSearchUser({required this.user, this.via});

  final UserSummary user;

  /// その人を引いたアカウント(`AccountId.key`、D-469)。ページもそのアカウントで開く。
  final String? via;

  Map<String, Object?> toJson() => {
        'id': user.id,
        'kind': user.account.kind.name,
        'instance': user.account.instance,
        'handle': user.account.handle,
        'name': user.displayName,
        if (user.avatarUrl != null) 'avatar': '${user.avatarUrl}',
        'via': ?via,
      };

  static RecentSearchUser? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], instance = j['instance'], handle = j['handle'];
    final kind = SnsKind.values.where((k) => k.name == j['kind']).firstOrNull;
    if (id is! String || id.isEmpty || instance is! String || handle is! String || kind == null) return null;
    final avatar = j['avatar'];
    return RecentSearchUser(
      user: UserSummary(
        id: id,
        account: AccountId(kind: kind, instance: instance, handle: handle),
        displayName: j['name'] is String ? j['name'] as String : handle,
        avatarUrl: avatar is String ? Uri.tryParse(avatar) : null,
      ),
      via: j['via'] is String ? j['via'] as String : null,
    );
  }
}

class RecentSearchUsers extends Notifier<List<RecentSearchUser>> {
  static const storageKey = 'search.recentUsers.v1';
  static const max = 12;
  Future<void>? _restored;

  @override
  List<RecentSearchUser> build() {
    _restored = _restore();
    return const [];
  }

  Future<void> get ready => _restored ?? Future.value();

  Future<void> _restore() async {
    try {
      final raw = await ref.read(sessionStorageProvider).read(storageKey);
      if (raw == null) return;
      state = [for (final e in jsonDecode(raw) as List) RecentSearchUser.fromJson(e)].whereType<RecentSearchUser>().toList();
    } catch (_) {}
  }

  Future<void> _persist(List<RecentSearchUser> next) async {
    state = next;
    await ref.read(sessionStorageProvider).write(storageKey, jsonEncode([for (final e in next) e.toJson()]));
  }

  /// [user] にアクションした([via] = そのとき使ったアカウント)。いちばん前へ。
  Future<void> record(UserSummary user, {String? via}) async {
    await ready;
    await _persist([RecentSearchUser(user: user, via: via), for (final e in state) if (e.user.key != user.key) e].take(max).toList());
  }

  Future<void> remove(UserSummary user) async {
    await ready;
    await _persist([for (final e in state) if (e.user.key != user.key) e]);
  }

  Future<void> clear() async {
    await ready;
    await _persist(const []);
  }
}

final recentSearchUsersProvider = NotifierProvider<RecentSearchUsers, List<RecentSearchUser>>(RecentSearchUsers.new);

/// 検索のタイムラインの範囲 (D-608): この中の投稿の行([PostRow])とユーザーの一覧([UserList])は、アクションしたら
/// その人を「最近の人」に入れる。トレンド TL([TrendScreen])の中身を包む。
class SearchActionScope extends InheritedWidget {
  const SearchActionScope({super.key, required this.onAction, required super.child});

  /// アクションした人と、使ったアカウント(`AccountId.key`)。
  final void Function(UserSummary user, String? via) onAction;

  static void Function(UserSummary user, String? via)? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<SearchActionScope>()?.onAction;

  @override
  bool updateShouldNotify(SearchActionScope oldWidget) => false;
}

/// 検索欄の中の「最近の人」の列 (D-608): アイコン(右上に ×、右下にサーバーのアイコン)+ 名前 + アカウント名。横に送れる。
/// 押すとその人のページ。誰もいなければ何も出さない。
class RecentSearchUsersRow extends ConsumerWidget {
  const RecentSearchUsersRow({super.key, this.onOpen});

  /// 人を押した(検索欄を閉じるなど)。
  final VoidCallback? onOpen;

  static const double _avatar = 48;
  static const double _width = 72;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final users = ref.watch(recentSearchUsersProvider);
    if (users.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      key: const ValueKey('search.recentUsers'),
      height: 100,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemCount: users.length,
        separatorBuilder: (_, _) => const SizedBox(width: RasqSpacing.xs),
        itemBuilder: (context, i) {
          final e = users[i];
          final u = e.user;
          return SizedBox(
            key: ValueKey('search.recentUser.${u.key}'),
            width: _width,
            child: InkWell(
              borderRadius: BorderRadius.circular(RasqSizes.radiusSm),
              onTap: () {
                onOpen?.call();
                context.pushUser(u, account: e.via);
              },
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    width: _avatar + 12,
                    height: _avatar + 4,
                    child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                      RasqAvatar(imageUrl: u.avatarUrl, size: _avatar, fallbackLabel: u.displayName),
                      // 右下: その人のサーバー。
                      Positioned(
                        right: 2,
                        bottom: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(5), border: Border.all(color: scheme.surface, width: 1.5)),
                          child: ServerIcon(account: u.account, size: 16),
                        ),
                      ),
                      // 右上: 一覧から外す。
                      Positioned(
                        right: 0,
                        top: -4,
                        child: Semantics(
                          button: true,
                          label: context.l10n.searchRecentUserRemove(u.displayName),
                          child: GestureDetector(
                            key: ValueKey('search.recentUser.remove.${u.key}'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => ref.read(recentSearchUsersProvider.notifier).remove(u),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(color: scheme.onSurfaceVariant, shape: BoxShape.circle, border: Border.all(color: scheme.surface, width: 1.5)),
                              child: Icon(Icons.close, size: 12, color: scheme.surface),
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 4),
                  Text(u.displayName, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: RasqTypography.caption.copyWith(fontWeight: FontWeight.w700)),
                  Text('@${u.handle}', maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: RasqTypography.caption.copyWith(fontSize: 10, color: scheme.onSurfaceVariant)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}
