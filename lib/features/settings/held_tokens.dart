import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../backend/account_security_api.dart';
import '../../backend/notify_api.dart';
import '../../backend/orgate_client.dart';
import '../../backend/rasq_account.dart' show orgateAccountProvider;
import '../../backend/rasq_account_page_api.dart' show rasqAccountPageApiProvider;
import '../../session/central_vault_storage.dart' show SessionOp, SessionOps;
import '../../session/session_providers.dart';
import '../../session/sns_share.dart';

/// 利用者が持っているトークンの一覧と削除 (D-851)。「アクセストークンの管理」の画面の「RASQ に預けたもの」。
///
/// どこにあるか(2026-12 時点):
/// - ORGATE-Server: RASQ のログインのセッション(`/me/sessions`)・Web 版の保管庫(`/me/vault/{name}`、中身は SNS の
///   ログインの台帳)・投稿表示の預託(`/me/sns-accounts/{key}/token`)・端末間共有の包み(`/me/sns-share`)・通知のトークン
///   (`/me/notify/tokens`)。
/// - Central: 開発者の CLI 用のトークン(`/me/tokens`、S-150)。カルクレーターのチケットは、Central が出すようになったら
///   同じ口に `kind = calculator` で出る(知らない `kind` も一覧に出して消せる)。
///
/// 保管庫と預託は ORGATE の一覧の口(O-028: `GET /me/vault` = 名前だけ、`GET /me/sns-tokens` = どの SNS アカウントの分か・
/// いつ預けたかだけ)で、ほかの端末で預けたものも出す。一覧の口が無い前の ORGATE(404)では、保管庫は名前の分かっているもの
/// ([webVaultName])を読み、預託は Central のバンドル(`/me/sns-accounts`)とこの端末のアカウントの和で 1 つずつ聞く。
enum HeldTokenGroup {
  /// RASQ のログインのセッション(端末ごと)。
  rasqLogin,

  /// Web 版のログイン情報の保管庫(SNS のログインの鍵入り)。1 つの SNS アカウント = 1 行。
  webVault,

  /// 投稿表示のために預けた鍵(SNS アカウントごと)。
  postDeposit,

  /// 端末間共有で、その端末あてに包んだ鍵(端末ごと)。
  snsShare,

  /// 通知のトークン(RASQ が出す)。
  notify,

  /// Central の開発者の CLI 用のトークン。
  cli,

  /// Central が返した、アプリの知らない種類(カルクレーターのチケットなど)。
  centralOther,
}

/// 一覧の 1 行。
@immutable
class HeldToken {
  const HeldToken({
    required this.group,
    required this.id,
    this.label,
    this.detail,
    this.createdAt,
    this.lastUsedAt,
    this.expiresAt,
    this.current = false,
    this.accountKey,
    this.session,
    this.centralKind,
  });

  final HeldTokenGroup group;

  /// 消すときに使う id(グループごとに意味が違う: セッションの id / SNS アカウントのキー / 端末の id / トークンの id)。
  final String id;
  final String? label;
  final String? detail;
  final DateTime? createdAt;
  final DateTime? lastUsedAt;
  final DateTime? expiresAt;

  /// いま使っている端末のもの。消すときは確かめ、消したら該当のアカウントをログアウト扱いにする。
  final bool current;

  /// 関わる SNS アカウント(`AccountId.key`)。
  final String? accountKey;

  /// 保管庫の行: 中のログイン(SNS で失効させるのに使う)。
  final AccountSession? session;

  /// Central の行: `kind`。
  final String? centralKind;

  /// 一覧の中で一意。
  String get key => '${group.name}:${centralKind ?? ''}:$id';

  /// 消すときに SNS 側でも失効させられる見込みがある(保管庫の SNS のログインの鍵)。
  bool get snsRevocable => session != null && session!.token.isNotEmpty;
}

/// あるグループを読めなかった(サーバーが閉じている・届かない)。
@immutable
class HeldTokenProblem {
  const HeldTokenProblem(this.group, this.message);
  final HeldTokenGroup group;
  final String message;
}

@immutable
class HeldTokens {
  const HeldTokens({this.items = const [], this.problems = const []});
  final List<HeldToken> items;
  final List<HeldTokenProblem> problems;

  Iterable<HeldToken> of(HeldTokenGroup g) => items.where((t) => t.group == g);

  /// いま使っている端末のもの以外(「まとめて消す」の対象)。
  List<HeldToken> get elsewhere => [for (final t in items) if (!t.current) t];
}

/// 1 件を消した結果。
@immutable
class RevokeOutcome {
  const RevokeOutcome({this.snsRevoked = false, this.snsUnsupported = false, this.loggedOutAccountKeys = const {}, this.signedOutRasq = false});

  /// SNS 側でも失効させた。
  final bool snsRevoked;

  /// SNS 側の失効を試みたが、その SNS / サーバーが API で受けなかった(SNS の設定で消してもらう)。
  final bool snsUnsupported;

  /// この端末でログアウト扱いにした SNS アカウント。
  final Set<String> loggedOutAccountKeys;

  /// RASQ のアカウントからログアウトした(この端末のログインのセッションを消した)。
  final bool signedOutRasq;
}

/// 一覧と削除の下の層(テストで差し替える)。
abstract class HeldTokensBackend {
  Future<HeldTokens> load();

  /// [t] を消す。[alsoOnSns] = SNS 側でも失効させる(できるものだけ)。この端末のログアウトは呼ぶ側([HeldTokensController])。
  Future<RevokeOutcome> revoke(HeldToken t, {bool alsoOnSns = true});
}

/// 本番の下の層。
class LiveHeldTokensBackend implements HeldTokensBackend {
  LiveHeldTokensBackend(this.ref);
  final Ref ref;

  OrgateClient? get _orgate => ref.read(orgateClientProvider);
  OrgateClient? get _central => ref.read(centralClientProvider);

  @override
  Future<HeldTokens> load() async {
    final items = <HeldToken>[];
    final problems = <HeldTokenProblem>[];
    // 画面がまだ読んでいなくても、この端末のログインと比べられるように待つ。
    final local = (await ref.read(sessionsProvider.future)).allSessions;
    final localTokens = {for (final s in local) if (s.token.isNotEmpty) s.token};
    final localKeys = {for (final s in local) s.account.key};

    Future<void> guard(HeldTokenGroup g, Future<List<HeldToken>> Function() read) async {
      try {
        items.addAll(await read());
      } on OrgateException catch (e) {
        // 501 / 404 = そのサーバーではまだ・もう無い口(一覧に出さないだけ)。
        if (e.code.code == '501' || e.code.code == '404') return;
        problems.add(HeldTokenProblem(g, e.message));
      } catch (e) {
        problems.add(HeldTokenProblem(g, '$e'));
      }
    }

    final sec = ref.read(accountSecurityApiProvider);
    final notify = ref.read(notifyApiProvider);
    final orgate = _orgate;
    final central = _central;
    final localNotifyId = ref.read(notifyStoreProvider).value?.localTokenId;
    await Future.wait([
      if (sec != null)
        guard(HeldTokenGroup.rasqLogin, () async => [
              for (final s in await sec.sessions())
                HeldToken(group: HeldTokenGroup.rasqLogin, id: s.sessionId, label: s.label ?? s.deviceId, detail: s.userAgent, createdAt: s.createdAt, lastUsedAt: s.lastUsedAt, expiresAt: s.expiresAt, current: s.current),
            ]),
      if (orgate != null) guard(HeldTokenGroup.webVault, () => readWebVaultAll(orgate, localTokens: localTokens)),
      if (orgate != null)
        guard(HeldTokenGroup.postDeposit, () async {
          final listed = await listDeposits(orgate);
          if (listed != null) return listed;
          final keys = {...localKeys};
          if (central != null) {
            try {
              keys.addAll(await linkedAccountKeys(central));
            } on OrgateException catch (_) {
              // バンドルが読めなければ、この端末のアカウントだけ。
            }
          }
          return readDeposits(orgate, keys);
        }),
      guard(HeldTokenGroup.snsShare, () async {
        final status = ref.read(snsShareProvider).status;
        if (status == null || status.mode != SnsShareMode.on) return const [];
        return [
          for (final d in status.devices)
            if (d.approved || d.requested)
              HeldToken(group: HeldTokenGroup.snsShare, id: d.deviceId, label: d.name, lastUsedAt: d.lastUsedAt, current: d.current, detail: d.approved ? null : 'requested'),
        ];
      }),
      if (notify != null)
        guard(HeldTokenGroup.notify, () async => [
              for (final t in await notify.tokens())
                HeldToken(group: HeldTokenGroup.notify, id: t.id, label: t.label, detail: t.scopes.join(', '), createdAt: t.createdAt, lastUsedAt: t.lastUsedAt, current: t.id == localNotifyId),
            ]),
      if (central != null) guard(HeldTokenGroup.cli, () => readCentralTokens(central)),
    ]);
    items.sort((a, b) => a.group.index != b.group.index ? a.group.index.compareTo(b.group.index) : (b.current ? 1 : 0) - (a.current ? 1 : 0));
    return HeldTokens(items: items, problems: problems);
  }

  @override
  Future<RevokeOutcome> revoke(HeldToken t, {bool alsoOnSns = true}) async {
    switch (t.group) {
      case HeldTokenGroup.rasqLogin:
        await ref.read(accountSecurityApiProvider)!.revokeSession(t.id);
        return const RevokeOutcome();
      case HeldTokenGroup.webVault:
        var sns = (revoked: false, unsupported: false);
        if (alsoOnSns && t.session != null) sns = await revokeOnSns(ref.read(pluginRegistryProvider), t.session!);
        if (t.accountKey != null) {
          await removeFromWebVault(_orgate!, t.accountKey!);
        } else {
          // SNS のログインの台帳ではない名前(アプリの知らない預かりもの): 名前ごと消す。
          await _orgate!.delete('/me/vault/${Uri.encodeComponent(t.id)}');
        }
        return RevokeOutcome(snsRevoked: sns.revoked, snsUnsupported: sns.unsupported);
      case HeldTokenGroup.postDeposit:
        // 預けた鍵は ORGATE が持っていて、アプリは中身を受け取れない。SNS 側の失効は ORGATE の仕事(未対応)。
        await ref.read(rasqAccountPageApiProvider)!.withdrawToken(t.id);
        return const RevokeOutcome();
      case HeldTokenGroup.snsShare:
        final status = ref.read(snsShareProvider).status;
        final device = status?.devices.where((d) => d.deviceId == t.id).firstOrNull;
        if (device != null) await ref.read(snsShareProvider.notifier).removeDevice(device);
        return const RevokeOutcome();
      case HeldTokenGroup.notify:
        await ref.read(notifyStoreProvider.notifier).revoke(t.id);
        return const RevokeOutcome();
      case HeldTokenGroup.cli:
      case HeldTokenGroup.centralOther:
        await _central!.delete('/me/tokens/${Uri.encodeComponent(t.centralKind ?? 'cli')}/${Uri.encodeComponent(t.id)}');
        return const RevokeOutcome();
    }
  }
}

/// Central のバンドルにある SNS アカウントのキー。
Future<Set<String>> linkedAccountKeys(OrgateClient central) async =>
    {for (final e in await central.getList('/me/sns-accounts')) if (e is Map && e['accountKey'] is String) e['accountKey'] as String};

/// 投稿表示の預託の一覧 (ORGATE O-028 `GET /me/sns-tokens`)。トークンは返らない。口の無い前の ORGATE なら null。
Future<List<HeldToken>?> listDeposits(OrgateClient orgate) async {
  final Map<String, Object?> j;
  try {
    j = await orgate.getJson('/me/sns-tokens');
  } on OrgateException catch (e) {
    if (e.code.code == '404' || e.code.code == '405') return null;
    rethrow;
  }
  return [
    for (final e in j['items'] as List? ?? const [])
      if (e is Map && e['accountKey'] is String)
        HeldToken(
          group: HeldTokenGroup.postDeposit,
          id: e['accountKey'] as String,
          accountKey: e['accountKey'] as String,
          label: _accountLabel(e['accountKey'] as String),
          createdAt: DateTime.tryParse('${e['depositedAt'] ?? ''}'),
          lastUsedAt: DateTime.tryParse('${e['lastFetchAt'] ?? ''}'),
          detail: e['collectionsAllowed'] == true ? 'collections' : null,
        ),
  ];
}

/// 投稿表示の預託: [keys] の SNS アカウントのうち、鍵を預けているもの(一覧の口が無い前の ORGATE 向け)。
Future<List<HeldToken>> readDeposits(OrgateClient orgate, Iterable<String> keys) async {
  final out = <HeldToken>[];
  for (final k in keys) {
    final Map<String, Object?> j;
    try {
      j = await orgate.getJson('/me/sns-accounts/${Uri.encodeComponent(k)}/token');
    } on OrgateException catch (e) {
      if (e.code.code == '404') continue;
      rethrow;
    }
    if (j['hasToken'] != true) continue;
    out.add(HeldToken(
      group: HeldTokenGroup.postDeposit,
      id: k,
      accountKey: k,
      label: _accountLabel(k),
      lastUsedAt: DateTime.tryParse('${j['lastFetchAt'] ?? ''}'),
      detail: j['collectionsAllowed'] == true ? 'collections' : null,
    ));
  }
  return out;
}

/// 保管庫の全部 (ORGATE O-028 `GET /me/vault` = 名前だけ)。SNS のログインの台帳([webVaultName])は中を読んで SNS アカウントごとに、
/// アプリの知らない名前は名前ごとに 1 行。一覧の口が無い前の ORGATE なら、台帳だけを読む。
Future<List<HeldToken>> readWebVaultAll(OrgateClient orgate, {Set<String> localTokens = const {}}) async {
  final List<({String name, DateTime? at})> names;
  try {
    final j = await orgate.getJson('/me/vault');
    names = [
      for (final e in j['items'] as List? ?? const [])
        if (e is Map && e['name'] is String) (name: e['name'] as String, at: DateTime.tryParse('${e['updatedAt'] ?? ''}')),
    ];
  } on OrgateException catch (e) {
    if (e.code.code == '404' || e.code.code == '405') return readWebVault(orgate, localTokens: localTokens);
    rethrow;
  }
  return [
    for (final n in names)
      if (n.name == webVaultName) ...await readWebVault(orgate, localTokens: localTokens) else HeldToken(group: HeldTokenGroup.webVault, id: n.name, label: n.name, createdAt: n.at),
  ];
}

/// Web 版の保管庫: SNS のログインの台帳を読み、ログイン中のアカウントを 1 行ずつ。[localTokens] と同じ鍵の行は
/// 「この端末のもの」(Web 版で開いている、または端末間共有で同じ鍵を持っている)。
Future<List<HeldToken>> readWebVault(OrgateClient orgate, {Set<String> localTokens = const {}}) async {
  final Map<String, Object?> j;
  try {
    j = await orgate.getJson('/me/vault/$webVaultName');
  } on OrgateException catch (e) {
    if (e.code.code == '404') return const [];
    rethrow;
  }
  final value = j['value'];
  if (value is! String) return const [];
  final ops = SessionOps.parse(value);
  return [
    for (final e in ops.ops.entries)
      if (e.value.session case final raw?)
        if (_session(raw) case final s?)
          HeldToken(
            group: HeldTokenGroup.webVault,
            id: e.key,
            accountKey: e.key,
            label: '${s.account}',
            createdAt: e.value.at.millisecondsSinceEpoch == 0 ? null : e.value.at,
            session: s,
            current: localTokens.contains(s.token),
          ),
  ];
}

/// 保管庫から [accountKey] のログインを外す: 台帳に「ログアウト」を書く(消すだけだと、古い一覧を持った Web 版のタブが
/// 次の保存で書き戻す。ログアウトの記録なら、ほかのタブにもログアウトとして伝わる)。
Future<void> removeFromWebVault(OrgateClient orgate, String accountKey, {DateTime? now}) async {
  final Map<String, Object?> j;
  try {
    j = await orgate.getJson('/me/vault/$webVaultName');
  } on OrgateException catch (e) {
    if (e.code.code == '404') return;
    rethrow;
  }
  final value = j['value'];
  if (value is! String) return;
  final ops = SessionOps.parse(value);
  if (ops.ops[accountKey]?.session == null) return;
  final at = (now ?? DateTime.now()).toUtc();
  final next = SessionOps(ops: {...ops.ops, accountKey: SessionOp(at: at)}, current: ops.current == accountKey ? null : ops.current, bundle: ops.bundle);
  await orgate.putJson('/me/vault/$webVaultName', {'value': next.encode()});
}

/// 保管庫の名前(Web 版が SNS のログインを預ける所)。
const webVaultName = SessionsNotifier.storageKey;

/// Central の `/me/tokens` (S-150)。
Future<List<HeldToken>> readCentralTokens(OrgateClient central) async {
  final j = await central.getJson('/me/tokens');
  return [
    for (final e in j['items'] as List? ?? const [])
      if (e is Map && e['id'] is String)
        HeldToken(
          group: e['kind'] == 'cli' ? HeldTokenGroup.cli : HeldTokenGroup.centralOther,
          centralKind: '${e['kind'] ?? ''}',
          id: e['id'] as String,
          label: e['label'] as String?,
          createdAt: DateTime.tryParse('${e['createdAt'] ?? ''}'),
          lastUsedAt: DateTime.tryParse('${e['lastUsedAt'] ?? ''}'),
          expiresAt: DateTime.tryParse('${e['expiresAt'] ?? ''}'),
        ),
  ];
}

/// [s] の鍵を SNS で失効させる(プラグインが [SnsAppTokenSession] を持っていれば)。この端末のセッションとは別に開く
/// (登録簿の共有のセッションは使わない。同じアカウントでもこの端末の鍵と違うことがある)。
Future<({bool revoked, bool unsupported})> revokeOnSns(PluginRegistry registry, AccountSession s) async {
  final plugin = registry.plugin(s.pluginId) ?? registry.pluginFor(s.account.kind);
  if (plugin == null) return (revoked: false, unsupported: true);
  final session = plugin.open(s);
  try {
    if (session is! SnsAppTokenSession) return (revoked: false, unsupported: true);
    await (session as SnsAppTokenSession).revokeOwnToken();
    return (revoked: true, unsupported: false);
  } on UnsupportedError {
    return (revoked: false, unsupported: true);
  } finally {
    unawaited(session.close());
  }
}

AccountSession? _session(Map<String, Object?> raw) {
  try {
    return AccountSession.fromJson(raw);
  } catch (_) {
    return null;
  }
}

String _accountLabel(String key) {
  final parts = key.split(':');
  return parts.length >= 3 ? '@${parts.sublist(2).join(':')}@${parts[1]}' : key;
}

final heldTokensBackendProvider = Provider<HeldTokensBackend>((ref) => LiveHeldTokensBackend(ref));

/// 一覧。画面を開くたびに読む。
final heldTokensProvider = FutureProvider.autoDispose<HeldTokens>((ref) => ref.watch(heldTokensBackendProvider).load());

/// 消す操作(この端末のログアウト扱いも含む)。画面から呼ぶ。
class HeldTokensController {
  HeldTokensController(this.ref);
  final WidgetRef ref;

  /// [t] を消す。この端末のものなら、消したあと該当のアカウントをログアウト扱いにする:
  /// RASQ のログイン → RASQ のアカウントからログアウト、保管庫の SNS の鍵 → その SNS アカウントをこの端末からも外す。
  Future<RevokeOutcome> revoke(HeldToken t, {bool alsoOnSns = true}) async {
    final out = await ref.read(heldTokensBackendProvider).revoke(t, alsoOnSns: alsoOnSns);
    var signedOut = false;
    final loggedOut = <String>{};
    if (t.current) {
      switch (t.group) {
        case HeldTokenGroup.rasqLogin:
          await ref.read(orgateAccountProvider.notifier).signOut();
          signedOut = true;
        case HeldTokenGroup.webVault when out.snsRevoked:
          final key = t.accountKey;
          final local = (await ref.read(sessionsProvider.future)).allSessions.where((s) => s.account.key == key).firstOrNull;
          if (local != null) {
            await ref.read(sessionsProvider.notifier).remove(local.account);
            loggedOut.add(local.account.key);
          }
        default:
          break;
      }
    }
    return RevokeOutcome(snsRevoked: out.snsRevoked, snsUnsupported: out.snsUnsupported, loggedOutAccountKeys: {...out.loggedOutAccountKeys, ...loggedOut}, signedOutRasq: signedOut || out.signedOutRasq);
  }

  /// この端末のもの以外をまとめて消す。戻り = (消した数, 失敗した数, SNS で失効できなかった数)。
  Future<({int revoked, int failed, int snsUnsupported})> revokeElsewhere(HeldTokens all, {bool alsoOnSns = true}) async {
    var revoked = 0, failed = 0, unsupported = 0;
    for (final t in all.elsewhere) {
      try {
        final r = await ref.read(heldTokensBackendProvider).revoke(t, alsoOnSns: alsoOnSns);
        revoked++;
        if (r.snsUnsupported) unsupported++;
      } catch (e) {
        debugPrint('held tokens: revoke ${t.key} failed: $e');
        failed++;
      }
    }
    return (revoked: revoked, failed: failed, snsUnsupported: unsupported);
  }
}

/// 保管庫の中身を、テストで作るための補助。
@visibleForTesting
String encodeVaultForTest(Map<String, AccountSession?> ops, {DateTime? at}) => SessionOps(
      ops: {for (final e in ops.entries) e.key: SessionOp(at: at ?? DateTime.utc(2026, 12, 1), session: e.value == null ? null : jsonDecode(jsonEncode(e.value!.toJson())) as Map<String, Object?>)},
    ).encode();
