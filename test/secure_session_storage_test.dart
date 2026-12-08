import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/session/session_storage.dart';

/// 中身をメモリに持ち、[failRead] のキーは読むと投げる(Web 版で鍵が替わって復号できない値の代わり)。
/// 読み書きが重なったら [overlapped] を立てる。
class _FakeSecureStorage extends FlutterSecureStorage {
  _FakeSecureStorage({this.failRead = const {}});
  final Set<String> failRead;
  final Map<String, String> data = {};
  final List<String> deleted = [];
  bool _busy = false;
  bool overlapped = false;

  Future<T> _op<T>(T Function() f) async {
    if (_busy) overlapped = true;
    _busy = true;
    await Future<void>.delayed(const Duration(milliseconds: 2));
    try {
      return f();
    } finally {
      _busy = false;
    }
  }

  @override
  Future<String?> read({required String key, AppleOptions? iOptions, AndroidOptions? aOptions, LinuxOptions? lOptions, WebOptions? webOptions, AppleOptions? mOptions, WindowsOptions? wOptions}) =>
      _op(() {
        if (failRead.contains(key)) throw StateError('OperationError');
        return data[key];
      });

  @override
  Future<void> write({required String key, required String? value, AppleOptions? iOptions, AndroidOptions? aOptions, LinuxOptions? lOptions, WebOptions? webOptions, AppleOptions? mOptions, WindowsOptions? wOptions}) =>
      _op(() {
        if (value == null) {
          data.remove(key);
        } else {
          data[key] = value;
        }
      });

  @override
  Future<void> delete({required String key, AppleOptions? iOptions, AndroidOptions? aOptions, LinuxOptions? lOptions, WebOptions? webOptions, AppleOptions? mOptions, WindowsOptions? wOptions}) =>
      _op(() {
        deleted.add(key);
        data.remove(key);
      });
}

void main() {
  test('D-870: an unreadable value reads as missing and is dropped', () async {
    final fake = _FakeSecureStorage(failRead: {'rasq.orgate.device.v1'});
    fake.data['rasq.orgate.device.v1'] = 'iv.data';
    final s = SecureSessionStorage(fake);
    expect(await s.read('rasq.orgate.device.v1'), isNull);
    expect(fake.deleted, ['rasq.orgate.device.v1']);
    expect(fake.data.containsKey('rasq.orgate.device.v1'), isFalse);
  });

  test('D-870: reads and writes never overlap, even across instances', () async {
    final fake = _FakeSecureStorage();
    final a = SecureSessionStorage(fake);
    final b = SecureSessionStorage(fake);
    await Future.wait([
      a.write('onboarding.install.v1', 'x'),
      b.write('rasq.orgate.device.v1', '{"deviceId":"d"}'),
      a.write('onboarding.featureTour.v1', '{}'),
      b.read('rasq.orgate.device.v1'),
      a.delete('trend.restrictions.v1'),
    ]);
    expect(fake.overlapped, isFalse);
    expect(await a.read('rasq.orgate.device.v1'), '{"deviceId":"d"}');
  });

  test('D-870: a failed read does not block the queue', () async {
    final fake = _FakeSecureStorage(failRead: {'k'});
    final s = SecureSessionStorage(fake);
    expect(await s.read('k'), isNull);
    await s.write('k2', 'v');
    expect(await s.read('k2'), 'v');
  });
}
