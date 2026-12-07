import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Key/value secret storage abstraction (tokens never leave the device).
abstract class SessionStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// RASQ アカウントにログインする前の SNS のセッションを、ログインした先とは別に持っている保存先 (D-461。Web 版の保管庫
/// `CentralVaultSessionStorage`: ログイン前のぶんはメモリにだけある)。
abstract interface class PreLoginSessionsHolder {
  /// 既存の RASQ アカウントへのログインの直前に呼ぶ: ログイン前のぶんのうち [keep](`AccountId.key`)だけを残し、ほかは
  /// 捨てる。残したぶんだけが、ログインした先の保管庫へ預けられる(本人が「加える」を選んだもの)。
  void keepPreLogin(Set<String> keep);
}

class SecureSessionStorage implements SessionStorage {
  SecureSessionStorage([FlutterSecureStorage? storage])
      : _s = storage ??
            const FlutterSecureStorage(
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
              // macOS: the data-protection keychain needs the keychain-access-groups
              // entitlement (= development-certificate signing). Use the legacy
              // file keychain so locally signed dev builds work out of the box.
              mOptions: MacOsOptions(accessibility: KeychainAccessibility.first_unlock_this_device, usesDataProtectionKeychain: false),
            );
  final FlutterSecureStorage _s;

  /// すべての読み書きを 1 本の列に並べる (D-870)。Web 版(flutter_secure_storage_web)は、暗号の鍵がまだ無いときに
  /// 読み書きのたびに鍵を作って localStorage に置く(await を挟む)。初めて開いたときに書き込みが重なると、それぞれが
  /// 別の鍵を作り、最後の鍵だけが残って、先に書いた値は二度と復号できなくなった(2026-12-08、apps.rasq.io)。
  /// インスタンスをまたいで(保存先は同じ)並べるので static。
  static Future<void> _tail = Future<void>.value();

  static Future<T> _serial<T>(Future<T> Function() op) {
    final run = _tail.then((_) => op());
    _tail = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  /// 読めない値(上の取り合いで鍵が替わったもの)は、無いものとして扱い、消す (D-870)。Web 版は復号の失敗を
  /// `on Exception` でしか拾わず、ブラウザの `OperationError`(Dart の Exception ではない)がそのまま投げられて、
  /// 起動が止まったり、登録のボタンが黙って戻ったりしていた。二度と読めない値なので、残しておいても使い道は無い。
  @override
  Future<String?> read(String key) => _serial(() async {
        try {
          return await _s.read(key: key);
        } catch (e) {
          debugPrint('secure storage: "$key" is unreadable, dropping it: $e');
          try {
            await _s.delete(key: key);
          } catch (_) {}
          return null;
        }
      });
  @override
  Future<void> write(String key, String value) => _serial(() => _s.write(key: key, value: value));
  @override
  Future<void> delete(String key) => _serial(() => _s.delete(key: key));
}

/// In-memory storage for tests / previews.
class MemorySessionStorage implements SessionStorage {
  MemorySessionStorage([Map<String, String>? seed]) : _m = {...?seed};
  final Map<String, String> _m;

  /// テスト用: 保存済みキー一覧。
  Iterable<String> get keys => _m.keys;
  @override
  Future<String?> read(String key) async => _m[key];
  @override
  Future<void> write(String key, String value) async => _m[key] = value;
  @override
  Future<void> delete(String key) async => _m.remove(key);
}
