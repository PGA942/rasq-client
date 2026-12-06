/// プロフィールの非公開欄 (D-823): 誕生日・場所を「運営だけに見せる」にしたら、公開の欄(`PATCH /me`)は空にし、値は運営の鍵で
/// 包んだ封筒(purpose `profile-private`)で `PUT /me/private-profile` へ送る(Central S-149)。Central は中身を読めないので、
/// 編集の画面に出し直す値は**この端末の保存先**(キーチェーンなど、[SessionStorage])にだけ置く。
library;

import 'dart:convert';

import '../../session/session_storage.dart';
import '../orgate_client.dart';
import 'staff_pii_keys.dart';
import 'staff_pii_seal.dart';

/// 端末に置く非公開欄の控え(アカウントごと)。
class PrivateProfileDraft {
  const PrivateProfileDraft({this.birthday = '', this.location = '', this.birthdayPrivate = false, this.locationPrivate = false});

  final String birthday;
  final String location;
  final bool birthdayPrivate;
  final bool locationPrivate;

  bool get anyPrivate => birthdayPrivate || locationPrivate;

  /// 封筒の中身(非公開にしていない欄は空)。形は rasq-sdk-sample `docs/STAFF_PII.md` の `profile-private`。
  Map<String, Object?> get sealedFields => {'birthday': birthdayPrivate ? birthday : '', 'location': locationPrivate ? location : ''};

  Map<String, Object?> toJson() => {'birthday': birthday, 'location': location, 'birthdayPrivate': birthdayPrivate, 'locationPrivate': locationPrivate};

  factory PrivateProfileDraft.fromJson(Map<String, Object?> j) => PrivateProfileDraft(
        birthday: j['birthday'] is String ? j['birthday'] as String : '',
        location: j['location'] is String ? j['location'] as String : '',
        birthdayPrivate: j['birthdayPrivate'] == true,
        locationPrivate: j['locationPrivate'] == true,
      );

  static String _key(String accountId) => 'staffPii.privateProfile.v1:$accountId';

  static Future<PrivateProfileDraft?> read(SessionStorage storage, String accountId) async {
    final raw = await storage.read(_key(accountId));
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw);
      return j is Map<String, Object?> ? PrivateProfileDraft.fromJson(j) : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> write(SessionStorage storage, String accountId) =>
      anyPrivate ? storage.write(_key(accountId), jsonEncode(toJson())) : storage.delete(_key(accountId));
}

/// 誕生日の書式(公開の欄と同じ `YYYY-MM-DD` / `MM-DD`)。非公開の値は Central が確かめられないので、送る前にここで見る。
bool isValidPrivateBirthday(String s) => s.isEmpty || RegExp(r'^(\d{4}-)?\d{2}-\d{2}$').hasMatch(s);

/// 非公開欄を Central に合わせる。非公開の欄があれば包んで置き、無くなったら([hadSealed])封筒を消す。
/// 包めない(鍵が無い・一覧が確かめられない)ときは [StaffPiiUnavailableException] で、何も送らない。
Future<void> syncPrivateProfile({required OrgateClient client, required StaffPiiSealer? sealer, required PrivateProfileDraft next, required bool hadSealed}) async {
  if (next.anyPrivate) {
    if (sealer == null) throw const StaffPiiUnavailableException(StaffPiiUnavailable.noKeyList);
    await sealer.sendSealed(PiiPurpose.profilePrivate, next.sealedFields, (env) => client.putJson('/me/private-profile', {'envelope': env}));
  } else if (hadSealed) {
    await client.delete('/me/private-profile');
  }
}

/// Central に非公開欄の封筒があるか(`GET /me/private-profile` の `sealed`)。
Future<bool> hasSealedPrivateProfile(OrgateClient client) async => (await client.getJson('/me/private-profile'))['sealed'] == true;
