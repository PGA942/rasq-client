import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;

import '../../app/providers.dart';
import '../../backend/rasq_consent.dart' show RasqAgeBand;
import '../../session/session_storage.dart' show SessionStorage;
import '../search/search_cdn.dart';
import '../settings/anti_carry.dart';
import 'showcase_genres.dart';

/// ログインのあとのオンボーディング (D-831〜D-835)。**入れてから最初のログインのあと**、機能の紹介 (D-471) の前に 1 度だけ出す
/// ([OnboardingPersonalizeScreen]、`/onboarding-personalize`)。ページは出せるものだけ、この順:
///
/// 1. **Anti-Carry Mode を有効にするか**(D-832): ログインした SNS アカウントごとに入 / 切。既定はアカウントの条件で決める
///    ([antiCarryDefaultOn] / [antiCarryDefaultLevel])。
/// 2. **好きなジャンルを選ぶ**(D-834): 「SNS サービスを探す」の履歴 (D-553) が無いときだけ。選んだジャンルは端末に残し
///    ([favoriteGenresProvider])、おすすめのコミュニティの並びと、探す画面の「好きなジャンルから探す」に使う。
/// 3. **おすすめのコミュニティ**(D-833): 検索の CDN (D-620) が有効で、ログインしたアカウントのサーバーを通すときだけ。
///    CDN からそのサーバーのトレンドのハッシュタグを読み、好きなジャンルに当たるものを先に並べる。
///
/// 2 と 3 には「スキップ」(選んだものを残さずに次へ)。1 は「次へ」で確定する(FOW と同じ: 押すまでは何も変えない)。

// ───────────────────────── 年齢・地域(① で入れたもの) ─────────────────────────

/// ① で入れた年齢と地域(D-832 の既定に使う)。**端末の中だけ**に残す(サーバーへは送らない。作るときに ORGATE へ送ったもの)。
@immutable
class OnboardingProfile {
  const OnboardingProfile({this.age, this.region});
  final RasqAgeBand? age;

  /// 住んでいる地域(`JP` / `US-CA`)。
  final String? region;

  static const storageKey = 'onboarding.profile.v1';

  String encode() => jsonEncode({'age': ?age?.wire, 'region': ?region});

  factory OnboardingProfile.parse(String? raw) {
    if (raw == null) return const OnboardingProfile();
    try {
      final j = jsonDecode(raw);
      if (j is Map) {
        return OnboardingProfile(
          age: RasqAgeBand.values.where((a) => a.wire == j['age']).firstOrNull,
          region: j['region'] is String && (j['region'] as String).isNotEmpty ? j['region'] as String : null,
        );
      }
    } catch (_) {}
    return const OnboardingProfile();
  }
}

class OnboardingProfileStore extends AsyncNotifier<OnboardingProfile> {
  @override
  Future<OnboardingProfile> build() async {
    try {
      return OnboardingProfile.parse(await ref.read(sessionStorageProvider).read(OnboardingProfile.storageKey));
    } catch (_) {
      return const OnboardingProfile();
    }
  }

  /// ② の「同意して登録する」で作れたとき。
  Future<void> save({required RasqAgeBand age, String? region}) async {
    final next = OnboardingProfile(age: age, region: region);
    state = AsyncData(next);
    try {
      await ref.read(sessionStorageProvider).write(OnboardingProfile.storageKey, next.encode());
    } catch (e) {
      debugPrint('onboarding profile: $e');
    }
  }
}

final onboardingProfileProvider = AsyncNotifierProvider<OnboardingProfileStore, OnboardingProfile>(OnboardingProfileStore.new);

// ───────────────────────── Anti-Carry Mode の既定 (D-832) ─────────────────────────

/// そのアカウントで既定を入にするか: Anti-Carry Mode の載っているサーバー([antiCarryServers]、この文化が多いところ)なら入。
/// ほかのサーバーは切(入れることはできる)。
bool antiCarryDefaultOn(AccountId account) => const AntiCarry().onServer(account);

/// 入れたときの段階の既定。18 歳未満(① の年齢 / 見守り中)は強、住んでいる地域が日本の外なら弱(文化の定型は日本語なので、
/// 初心者を持ち上げる bot だけ)、ほか(日本 / 分からない)は中。
int antiCarryDefaultLevel({RasqAgeBand? age, String? region, bool supervised = false}) {
  if (supervised || (age?.needsGuardian ?? false)) return 3;
  final r = region?.trim().toUpperCase();
  if (r != null && r.isNotEmpty && r != 'JP' && !r.startsWith('JP-')) return 1;
  return 2;
}

/// オンボーディングで選んだ入 / 切を設定に書く(D-832)。前に選んだほかのアカウントは残す。入れたアカウントがあって、段階が
/// まだオフなら [level] にする(段階はアカウントをまたいで 1 つ、設定のページで変えられる)。
Future<void> applyAntiCarryChoices(SettingsWriter set, Map<String, Object?> current, Map<String, bool> choices, {required int level}) async {
  final merged = {...AntiCarry.accountsFrom(current[antiCarryAccountsKey]), ...choices};
  await set(antiCarryAccountsKey, merged);
  final chosen = int.tryParse('${current['level'] ?? 0}') ?? 0;
  if (chosen <= 0 && choices.values.any((v) => v)) await set('level', '${level.clamp(1, 3)}');
}

typedef SettingsWriter = Future<void> Function(String key, Object? value);

// ───────────────────────── 好きなジャンル (D-834) ─────────────────────────

/// 好きなジャンル(`ShowcaseGenre.id` の並び)。**端末の中だけ**。
class FavoriteGenres extends Notifier<List<String>> {
  static const storageKey = 'onboarding.genres.v1';
  Future<void>? _restored;

  @override
  List<String> build() {
    _restored = _restore();
    return const [];
  }

  Future<void> get ready => _restored ?? Future.value();

  Future<void> _restore() async {
    try {
      final raw = await ref.read(sessionStorageProvider).read(storageKey);
      if (raw == null) return;
      final known = {for (final g in showcaseGenres) g.id};
      state = [for (final id in jsonDecode(raw) as List) if (known.contains('$id')) '$id'];
    } catch (_) {}
  }

  Future<void> set(Iterable<String> ids) async {
    await ready;
    final known = {for (final g in showcaseGenres) g.id};
    final next = <String>{for (final id in ids) if (known.contains(id)) id}.toList();
    state = next;
    try {
      await ref.read(sessionStorageProvider).write(storageKey, jsonEncode(next));
    } catch (e) {
      debugPrint('favorite genres: $e');
    }
  }
}

final favoriteGenresProvider = NotifierProvider<FavoriteGenres, List<String>>(FavoriteGenres.new);

/// id の並び → ジャンル(知らない id は落とす)。
List<ShowcaseGenre> genresOf(Iterable<String> ids) => [for (final id in ids) ?showcaseGenres.where((g) => g.id == id).firstOrNull];

/// ハッシュタグがどのジャンルに当たるか(語の辞書)。英字の語は、3 文字以上で頭が同じ(`cat` → `cats`)か、4 文字以上で中に
/// 含むときだけ(`art` が `start` に当たらないように)。2 文字以下の英字の語(`pc` / `ai`)は全体が同じときだけ。
ShowcaseGenre? genreOfTag(String tag, Iterable<ShowcaseGenre> genres) {
  final t = tag.toLowerCase().replaceFirst('#', '');
  if (t.isEmpty) return null;
  for (final g in genres) {
    for (final raw in g.words) {
      final w = raw.toLowerCase();
      final ascii = RegExp(r'^[\x00-\x7f]+$').hasMatch(w);
      if (t == w || (ascii ? (w.length >= 3 && t.startsWith(w)) || (w.length >= 4 && t.contains(w)) : t.contains(w))) return g;
    }
  }
  return null;
}

// ───────────────────────── おすすめのコミュニティ (D-833) ─────────────────────────

/// おすすめのコミュニティ 1 つ = そのサーバーのトレンドのハッシュタグ(CDN から)。
@immutable
class RecommendedCommunity {
  const RecommendedCommunity({required this.tag, required this.host, required this.account, this.people = 0, this.genre});
  final String tag;
  final String host;

  /// 開くときに使うアカウント(このサーバーでログインしたもの)。
  final AccountId account;

  /// 話題にしている人の数(分からなければ 0)。
  final int people;

  /// 当たった好きなジャンル(無ければ null)。
  final ShowcaseGenre? genre;
}

/// CDN が通す、ログインしたアカウント(サーバーごとに 1 つ。トレンドの口のある Misskey / Mastodon だけ)。
/// CDN が未設定 / 読めない / 知らない取り決めなら空 = おすすめのコミュニティは出さない。
List<AccountSession> communityCdnAccounts(SearchCdnInfo? info, Iterable<AccountSession> sessions) {
  if (info == null) return const [];
  final seen = <String>{};
  return [
    for (final s in sessions)
      if ((s.account.kind == SnsKind.misskey || s.account.kind == SnsKind.mastodon) && info.covers(s.account.kind.name, s.account.instance) && seen.add('${s.account.kind.name}:${s.account.instance.toLowerCase()}')) s,
  ];
}

/// Misskey `api/hashtags/trend` の応答 → コミュニティ。
List<RecommendedCommunity> parseMisskeyTrend(Object? body, AccountId account) => [
      for (final e in body as List? ?? const [])
        if (e is Map && e['tag'] is String && (e['tag'] as String).isNotEmpty)
          RecommendedCommunity(tag: e['tag'] as String, host: account.instance, account: account, people: (e['usersCount'] as num?)?.toInt() ?? 0),
    ];

/// Mastodon `api/v1/trends/tags` の応答 → コミュニティ(人の数は直近の日の `accounts`)。
List<RecommendedCommunity> parseMastodonTrend(Object? body, AccountId account) => [
      for (final e in body as List? ?? const [])
        if (e is Map && e['name'] is String && (e['name'] as String).isNotEmpty)
          RecommendedCommunity(
            tag: e['name'] as String,
            host: account.instance,
            account: account,
            people: [for (final h in e['history'] as List? ?? const []) if (h is Map) int.tryParse('${h['accounts']}') ?? 0].firstOrNull ?? 0,
          ),
    ];

/// 並べる: 好きなジャンルに当たるもの → 人の多い順。同じタグ(大小文字は区別しない)は 1 つ。
List<RecommendedCommunity> rankCommunities(Iterable<RecommendedCommunity> all, List<ShowcaseGenre> favorites, {int max = 12}) {
  final seen = <String>{};
  final out = [
    for (final c in all)
      if (seen.add(c.tag.toLowerCase())) RecommendedCommunity(tag: c.tag, host: c.host, account: c.account, people: c.people, genre: genreOfTag(c.tag, favorites)),
  ];
  out.sort((a, b) {
    final g = (b.genre != null ? 1 : 0) - (a.genre != null ? 1 : 0);
    return g != 0 ? g : b.people - a.people;
  });
  return out.take(max).toList();
}

/// おすすめのコミュニティ(CDN が有効でないなら空)。
final recommendedCommunitiesProvider = FutureProvider.autoDispose<List<RecommendedCommunity>>((ref) async {
  SearchCdnInfo? info;
  try {
    info = await ref.watch(searchCdnInfoProvider.future);
  } catch (_) {}
  final sessions = ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[];
  final accounts = communityCdnAccounts(info, sessions);
  if (info == null || accounts.isEmpty) return const [];
  final client = ref.watch(searchCdnHttpProvider);
  final favorites = genresOf(ref.watch(favoriteGenresProvider));
  final all = <RecommendedCommunity>[];
  for (final s in accounts) {
    final a = s.account;
    try {
      if (a.kind == SnsKind.misskey) {
        final res = await client
            .post(info.base.resolve('/misskey/${a.instance}/api/hashtags/trend'), headers: const {'content-type': 'application/json'}, body: '{}')
            .timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) all.addAll(parseMisskeyTrend(jsonDecode(utf8.decode(res.bodyBytes)), a));
      } else {
        final res = await client.get(info.base.resolve('/mastodon/${a.instance}/api/v1/trends/tags?limit=20')).timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) all.addAll(parseMastodonTrend(jsonDecode(utf8.decode(res.bodyBytes)), a));
      }
    } catch (e) {
      debugPrint('recommended communities (${a.instance}): $e');
    }
  }
  return rankCommunities(all, favorites);
});

// ───────────────────────── いつ出すか ─────────────────────────

/// 出したかの端末の印(ページが開いたら `done`。入れ直しで消えなくても、ツアーの `pending` が立たなければ出さない)。
const onboardingPersonalizeKey = 'onboarding.personalize.v1';

Future<bool> onboardingPersonalizeShown(SessionStorage storage) async {
  try {
    return await storage.read(onboardingPersonalizeKey) != null;
  } catch (_) {
    return true;
  }
}

Future<void> markOnboardingPersonalizeShown(SessionStorage storage) async {
  try {
    await storage.write(onboardingPersonalizeKey, 'done');
  } catch (e) {
    debugPrint('onboarding personalize: $e');
  }
}

/// 差し替え口(テスト): false = 出さない(機能の紹介だけを見るテスト)。
final onboardingPersonalizeEnabledProvider = Provider<bool>((ref) => true);
