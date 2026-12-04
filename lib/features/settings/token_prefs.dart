import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import 'settings_dsl.dart' show settingsAreaProvider;

/// アクセストークンの使い方 (D-617 / D-618)。設定の領域 `tokens`。
///
/// - `separate`: **RASQ 向けに別の鍵を使う**モード。切(既定)= アカウントページの投稿・RASQ リストに、ログインの鍵をそのまま
///   預ける(プロフィール編集のスイッチは 1 つ)。入 = 権限を読むだけに絞った**別の鍵**を別の連携で取って預ける
///   (ログインの鍵は端末から出ない)。
/// - `introSeen`: 2 つのやり方の説明(初めて関連の項目を触ったときに一度だけ)を見たか。
/// - `separateKeys`: 別の鍵を預けた SNS アカウント(`AccountId.key` → 預けた時刻)。管理の画面が「どちらの鍵か」を出すのに使う
///   (サーバーはどちらの鍵かを区別しない)。
const tokenPrefsArea = 'tokens';
const tokenSeparateKey = 'separate';
const tokenIntroSeenKey = 'introSeen';
const tokenSeparateKeyNamesKey = 'separateKeyNames';
const tokenSeparateKeysKey = 'separateKeys';

final tokenSeparateModeProvider = Provider<bool>((ref) => ref.watch(settingsAreaProvider(tokenPrefsArea)).value?[tokenSeparateKey] == true);

/// 別の鍵を預けた SNS アカウント(キー → 預けた時刻)。
final separateKeysProvider = Provider<Map<String, DateTime>>((ref) {
  final raw = ref.watch(settingsAreaProvider(tokenPrefsArea)).value?[tokenSeparateKeysKey];
  final out = <String, DateTime>{};
  if (raw is Map) {
    for (final e in raw.entries) {
      final at = DateTime.tryParse('${e.value}');
      if (e.key is String && at != null) out[e.key as String] = at;
    }
  }
  return out;
});

Future<void> setTokenSeparateMode(WidgetRef ref, bool v) => ref.read(settingsAreaProvider(tokenPrefsArea).notifier).set(tokenSeparateKey, v);

final separateKeyNamesProvider = Provider<Map<String, String>>((ref) {
  final raw = ref.watch(settingsAreaProvider(tokenPrefsArea)).value?[tokenSeparateKeyNamesKey];
  return raw is Map
      ? {for (final e in raw.entries) if (e.key is String && e.value is String) e.key as String: e.value as String}
      : const {};
});

/// 別の鍵を預けた / 外したことを控える。
Future<void> recordSeparateKey(WidgetRef ref, String accountKey, {required bool deposited}) =>
    writeSeparateKey(ProviderScope.containerOf(ref.context, listen: false), accountKey, deposited: deposited);

Future<void> writeSeparateKey(ProviderContainer container, String accountKey, {required bool deposited, String? tokenName}) async {
  final area = settingsAreaProvider(tokenPrefsArea);
  await container.read(area.future);
  final saved = container.read(area).requireValue;
  final keys = Map<String, Object?>.from(saved[tokenSeparateKeysKey] as Map? ?? const {});
  final names = Map<String, Object?>.from(saved[tokenSeparateKeyNamesKey] as Map? ?? const {});
  deposited ? keys[accountKey] = DateTime.now().toUtc().toIso8601String() : keys.remove(accountKey);
  if (deposited && tokenName != null) {
    names[accountKey] = tokenName;
  } else {
    names.remove(accountKey);
  }
  await container.read(area.notifier).replaceAll({
    ...saved,
    tokenSeparateKeysKey: keys,
    tokenSeparateKeyNamesKey: names,
  });
}

/// 関連の項目を初めて触ったとき (D-618): 2 つのやり方(ログインの鍵をそのまま / 別の鍵)を説明し、選んでもらう(一度だけ)。
/// 戻り値 = その時点のモード(別の鍵なら true)。見たことがあれば何も出さず、いまのモードを返す。
Future<bool> ensureTokenIntro(WidgetRef ref) async {
  final area = await ref.read(settingsAreaProvider(tokenPrefsArea).future);
  final current = area[tokenSeparateKey] == true;
  if (area[tokenIntroSeenKey] == true) return current;
  final l10n = appL10n;
  final separate = await ref.read(overlayManagerProvider).showAlert(
        id: 'tokens.intro',
        title: l10n.settingsTokensIntroTitle,
        message: l10n.settingsTokensIntroMessage,
        confirmText: l10n.settingsTokensIntroSeparate,
        cancelText: l10n.settingsTokensIntroSame,
      );
  final store = ref.read(settingsAreaProvider(tokenPrefsArea).notifier);
  await store.set(tokenIntroSeenKey, true);
  await store.set(tokenSeparateKey, separate);
  return separate;
}
