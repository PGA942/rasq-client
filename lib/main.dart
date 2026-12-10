import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:rasq_design/rasq_design.dart' show rasqUltraLowResource, registerRasqBrandLicenses, setRasqUltraLowResourceOnDevice;
import 'package:sns_misskey/sns_misskey.dart';

import 'app/app_host.dart';
import 'app/error_journal.dart';
import 'app/share_in.dart' show installShareInListener;
import 'backend/oauth_return.dart' show installOAuthReturnListener;
import 'features/onboarding/onboarding_demo_art.dart' show registerOnboardingDemoArtLicense;
import 'features/settings/low_resource_mode.dart';
import 'features/settings/nsfw_check.dart' show registerNsfwModelLicense;
import 'features/post/open_link.dart' show captureOpenLinkFragment;
import 'features/settings/email_link_screen.dart' show captureEmailLinkFragment;
import 'features/plugins/svgz.dart' show installSvgzDecoder;
import 'platform/device_overrides.dart';
import 'session/session_storage.dart';

/// Dev-only connectivity probe: `flutter run --dart-define=RASQ_PROBE=misskey.io`
/// prints the result of `/api/meta` from inside the real app sandbox and exits.
const _probeHost = String.fromEnvironment('RASQ_PROBE');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // バグレポート (D-570): 起動ごとに最初の例外と直近の数件を端末に残す(前の受け手もそのまま呼ぶ = 動きは変えない)。
  // ほかの初期化で落ちても残るように、いちばん先に。
  ErrorJournalRecorder.installDefault();
  // Web 版 (D-456): `#/…` でなく path の URL(Central が `/app/` の下を index.html に落とす、rasq-central S-092)。
  // Central のページのチップ(`/app/astell/<code>` / `/app/rasq/<handle>` / `/app/custom/invite/<code>`)がそのまま場所になる。
  // 端末では何もしない。
  // 共有リンクの `#` の後ろ (D-646) は、path の URL にすると失われるので先に控える。
  captureOpenLinkFragment();
  captureEmailLinkFragment();
  usePathUrlStrategy();
  if (kDebugMode && _probeHost.isNotEmpty) await _probe(_probeHost);
  // 電話 / タブレットのアプリの極低リソースモード (D-876): 設定を先に読む(プロバイダーと端末の上書きの組み方が変わる)。
  if (!kIsWeb) setRasqUltraLowResourceOnDevice(await readDeviceUltraLowResource(SecureSessionStorage()));
  if (rasqUltraLowResource) applyLowResourceImageCache(true);
  await prepareDeviceRuntime();
  // 落書きの zstd の SVG(契約 v0.23、D-472)を RRL の Image / 編集画面で読めるように。
  installSvgzDecoder();
  // SNS のロゴの出典 (D-555) を「ライセンス」の一覧に。
  registerRasqBrandLicenses();
  registerNsfwModelLicense();
  // オンボーディングの絵の出典 (D-831)。
  registerOnboardingDemoArtLicense();
  // Mastodon の連携の戻り (D-593): rasq://oauth のリンクはルーターより先に受け(ログイン画面のまま受領証だけを渡す)、
  // Web 版は Central の戻りページからの知らせを聞く。ルーターの監視より先に足す(先に足したものから順に聞かれる)。
  installOAuthReturnListener();
  installShareInListener();
  runApp(ProviderScope(
    // 端末だけの実装(端末内モデルなど)。Web 版では空 (D-295)。
    overrides: deviceOverrides(),
    child: const RasqAppHost(),
  ));
}

Future<void> _probe(String host) async {
  final sw = Stopwatch()..start();
  try {
    final info = await MisskeyPlugin().inspectServer(host);
    debugPrint('RASQ_PROBE OK ${sw.elapsedMilliseconds}ms: ${info.name} v${info.version}');
  } catch (e) {
    debugPrint('RASQ_PROBE FAIL ${sw.elapsedMilliseconds}ms: $e');
  }
  try {
    final storage = SecureSessionStorage();
    await storage.write('rasq.probe', 'ok');
    final v = await storage.read('rasq.probe');
    await storage.delete('rasq.probe');
    debugPrint('RASQ_PROBE secure storage: ${v == 'ok' ? 'OK' : 'MISMATCH($v)'}');
  } catch (e) {
    debugPrint('RASQ_PROBE secure storage FAIL: $e');
  }
}
