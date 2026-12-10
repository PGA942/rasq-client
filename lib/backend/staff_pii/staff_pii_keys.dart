/// 運営の公開鍵の一覧を取って確かめ、個人情報を包んで送る (D-822)。仕様は rasq-sdk-sample `docs/STAFF_PII.md`、口は
/// Central S-149 の `GET /staff-pii-keys`。
///
/// - 一覧 `{doc, sig, signer}` は、**アプリに焼き込んだ署名の鍵**([staffPiiRootKeys])で確かめる。Central の設定は信じない
///   (Central の配信を乗っ取られても、運営の鍵をすり替えられないように)。
/// - 受け入れた一覧の `seq` を接続先(Central の origin)ごとに覚え、それより古い一覧は断る(巻き戻し)。
/// - 送った封筒が `409 pii_key_retired`(鍵の世代が替わった)なら、一覧を取り直して 1 度だけ包み直す。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../session/session_providers.dart';
import '../../session/session_storage.dart';
import '../orgate_client.dart';
import 'staff_pii_seal.dart';

/// アプリに焼き込む運営の署名の鍵(Ed25519 の公開鍵、標準の base64)。運営が Judge で作り、紙の控えだけに秘密鍵を残したもの。
/// Central の `CENTRAL_STAFF_PII_ROOT_KEYS` と同じ値。入れ替えの間は新旧を 2 つ並べる (D-880)。
const List<String> staffPiiBuiltInRootKeys = [
  // 本番(2026-12-10、signer 765d95ec7e6e59b0)
  'FKRT+x0ByeqrVmmzkS6Bi/4Y+sgKMlHa3tGn498mznw=',
];

/// 組み立てのときに足す署名の鍵: `--dart-define=RASQ_PII_ROOT_KEYS=<base64>,<base64>`(開発・検証の Central 用)。
const String _rootKeysDefine = String.fromEnvironment('RASQ_PII_ROOT_KEYS');

/// 焼き込んだ署名の鍵の一覧。32 バイトにならないものは捨てる。
List<Uint8List> staffPiiRootKeys({String define = _rootKeysDefine, List<String> builtIn = staffPiiBuiltInRootKeys}) => [
      for (final s in [...builtIn, ...define.split(',')])
        if (s.trim().isNotEmpty)
          if (_b64(s.trim()) case final k? when k.length == 32) k,
    ];

Uint8List? _b64(String s) {
  try {
    return base64.decode(s);
  } on FormatException {
    return null;
  }
}

/// 包めない理由(画面に出し分ける)。
enum StaffPiiUnavailable {
  /// アプリに署名の鍵が焼き込まれていない。
  noRootKeys,

  /// Central にまだ運営の鍵の一覧が無い(`404` / `503 pii_keys_unavailable`)。
  noKeyList,

  /// 一覧の署名・中身・seq が合わない(すり替え・巻き戻しの疑い)。
  badKeyList,
}

class StaffPiiUnavailableException implements Exception {
  const StaffPiiUnavailableException(this.reason, [this.detail]);
  final StaffPiiUnavailable reason;
  final String? detail;
  /// 画面に出す 1 行。
  String get userMessage => switch (reason) {
        StaffPiiUnavailable.noRootKeys => appL10n.staffPiiErrorNoRootKeys,
        StaffPiiUnavailable.noKeyList => appL10n.staffPiiErrorNoKeyList,
        StaffPiiUnavailable.badKeyList => appL10n.staffPiiErrorBadKeyList,
      };

  @override
  String toString() => 'StaffPiiUnavailableException: ${reason.name}${detail == null ? '' : ' ($detail)'}';
}

/// 運営あての封筒を作る。1 つの Central に 1 つ。
class StaffPiiSealer {
  StaffPiiSealer({required this.client, required this.storage, required this.roots});

  final OrgateClient client;
  final SessionStorage storage;
  final List<Uint8List> roots;
  StaffPiiKeyList? _cached;

  String get _seqKey => 'staffPii.seq.v1:${client.baseUrl.origin}';

  /// 確かめた一覧。[refresh] で取り直す。
  Future<StaffPiiKeyList> keys({bool refresh = false}) async {
    if (!refresh && _cached != null) return _cached!;
    if (roots.isEmpty) throw const StaffPiiUnavailableException(StaffPiiUnavailable.noRootKeys);
    final Map<String, Object?> signed;
    try {
      signed = await client.getJson('/staff-pii-keys');
    } on OrgateException catch (e) {
      if (e.serverCode == 'pii_keys_unavailable') throw const StaffPiiUnavailableException(StaffPiiUnavailable.noKeyList);
      rethrow;
    }
    final minSeq = int.tryParse(await storage.read(_seqKey) ?? '') ?? 0;
    final StaffPiiKeyList list;
    try {
      list = await verifyStaffPiiKeyList(signed, roots, minSeq: minSeq);
    } on PiiSealException catch (e) {
      throw StaffPiiUnavailableException(StaffPiiUnavailable.badKeyList, e.message);
    }
    if (list.seq > minSeq) await storage.write(_seqKey, '${list.seq}');
    return _cached = list;
  }

  /// [plaintext] を [purpose] で包んだ封筒。
  Future<Map<String, Object>> seal(String purpose, Map<String, Object?> plaintext, {bool refresh = false}) async =>
      piiSealJson((await keys(refresh: refresh)).currentPublicKey, purpose, plaintext);

  /// 包んで [send] に渡す。鍵の世代が替わっていた(`409 pii_key_retired`)ら、一覧を取り直して 1 度だけ包み直す。
  Future<T> sendSealed<T>(String purpose, Map<String, Object?> plaintext, Future<T> Function(Map<String, Object> envelope) send) async {
    try {
      return await send(await seal(purpose, plaintext));
    } on OrgateException catch (e) {
      if (e.serverCode != 'pii_key_retired' && e.serverCode != 'pii_key_unknown') rethrow;
      return send(await seal(purpose, plaintext, refresh: true));
    }
  }
}

/// いまの Central の [StaffPiiSealer]。Central に繋がっていなければ null。
final staffPiiSealerProvider = Provider<StaffPiiSealer?>((ref) {
  final client = ref.watch(centralClientProvider);
  if (client == null) return null;
  return StaffPiiSealer(client: client, storage: ref.watch(sessionStorageProvider), roots: staffPiiRootKeys());
});

/// 任意の連絡先 [contact](通報・異議申立て、D-824)。空なら包まずに `null` を、書いてあれば `{"contact": …}` を [purpose] で包んだ
/// 封筒を [send] に渡す。包めない(Central が無い・鍵が無い)ときは送らずに [StaffPiiUnavailableException]。
Future<T> sendWithOptionalContact<T>(StaffPiiSealer? sealer, String purpose, String contact, Future<T> Function(Map<String, Object>? envelope) send) async {
  final c = contact.trim();
  if (c.isEmpty) return send(null);
  if (sealer == null) throw const StaffPiiUnavailableException(StaffPiiUnavailable.noKeyList);
  return sealer.sendSealed(purpose, {'contact': c}, send);
}

/// 例外を画面の 1 行に(包めない理由は訳した文、ほかはそのまま)。
String staffPiiErrorText(Object e) => e is StaffPiiUnavailableException ? e.userMessage : '$e';
