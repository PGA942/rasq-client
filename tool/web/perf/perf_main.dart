// Web 版の重さを測る入口 (D-826)。本物の RasqApp を、端末の中だけの SNS(画像の多い TL を無限に返す)で動かす。
//
//   python3 tool/web/perf/assets.py <置き場>             # 画像を作る
//   python3 tool/web/perf/serve.py <置き場> 9301 9302    # 9301 = CORS あり / 9302 = CORS なし(<img> に落ちる)
//   flutter build web --release -t tool/web/perf/perf_main.dart
//   node tool/web/perf/measure.mjs build/web …           # ヘッドレス Chrome でスクロールして数字を取る
//
// URL の引数: media=<画像の基底 URL>、noimg=1(画像なし)、static=1(動く絵文字を止まった絵に)、lowres=1|0(低リソースモード)。
// 数字は `window.rasqPerf()`(フレーム時間・画像キャッシュ)で読む。
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/material.dart' hide Page;
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/recording_mode.dart';
import 'package:rasq_client/backend/orgate_client.dart';
import 'package:rasq_client/features/onboarding/feature_tour.dart';
import 'package:rasq_client/features/settings/low_resource_mode.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:sns_misskey/sns_misskey.dart' show MisskeyPlugin, MisskeySession;

const _pluginId = 'rasq.perf.sns';
const _account = AccountId(kind: SnsKind.misskey, instance: 'misskey.rasq.test', handle: 'perf');

final _q = Uri.base.queryParameters;
final _media = _q['media'] ?? 'http://127.0.0.1:9301/';
final _noImages = _q['noimg'] == '1';
final _staticEmoji = _q['static'] == '1';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _installProbe();
  final now = DateTime.now();
  final session = AccountSession(account: _account, pluginId: _pluginId, token: 'local-perf', createdAt: now, displayName: 'perf');
  final container = ProviderContainer(overrides: [
    recordingModeProvider.overrideWithValue(true),
    sessionStorageProvider.overrideWith((_) => MemorySessionStorage({
          SessionsNotifier.storageKey: jsonEncode({'sessions': [session.toJson()], 'current': _account.key}),
        })),
    pluginRegistryProvider.overrideWith((_) => PluginRegistry()..register(_PerfPlugin(now))),
    orgateBaseUrlProvider.overrideWithValue(null),
    centralBaseUrlProvider.overrideWithValue(null),
    featureTourInstallMarkerProvider.overrideWithValue(const _NoTour()),
    if (_q['lowres'] case final v? when v == '1' || v == '0') lowResourceDeviceDefaultProvider.overrideWithValue(v == '1'),
  ]);
  runApp(UncontrolledProviderScope(container: container, child: const RasqApp()));
}

/// フレーム時間を集めて JS へ出す。
void _installProbe() {
  final build = <int>[], raster = <int>[], total = <int>[];
  SchedulerBinding.instance.addTimingsCallback((List<FrameTiming> ts) {
    for (final t in ts) {
      build.add(t.buildDuration.inMicroseconds);
      raster.add(t.rasterDuration.inMicroseconds);
      total.add(t.totalSpan.inMicroseconds);
    }
  });
  globalContext.setProperty(
    'rasqPerf'.toJS,
    ((JSBoolean reset) {
      final cache = PaintingBinding.instance.imageCache;
      final out = {
        'frames': build.length,
        'build': build,
        'raster': raster,
        'total': total,
        'imageCacheBytes': cache.currentSizeBytes,
        'imageCacheCount': cache.currentSize,
        'imageCacheLive': cache.liveImageCount,
        'imageCacheMaxBytes': cache.maximumSizeBytes,
        'postsServed': _PerfSession.served,
      };
      if (reset.toDart) {
        build.clear();
        raster.clear();
        total.clear();
      }
      return jsonEncode(out).toJS;
    }).toJS,
  );
}

class _NoTour implements FeatureTourInstallMarker {
  const _NoTour();
  @override
  Future<bool?> checkAndMark(SessionStorage storage) async => false;
}

class _PerfPlugin extends SnsPlugin {
  _PerfPlugin(this.now);
  final DateTime now;

  @override
  SnsKind get kind => _account.kind;
  @override
  List<String> get settingsPages => MisskeyPlugin().settingsPages;
  @override
  PluginManifest get manifest => PluginManifest(id: _pluginId, name: 'Perf SNS', version: '1.0.0', kind: PluginKind.sns, supportedSns: [kind], actions: MisskeySession.defaultActions);
  @override
  SnsSession open(AccountSession session) => _PerfSession(now);
  @override
  Future<AuthFlow> beginAuth(String host, {Uri? callback}) async => throw UnsupportedError('perf');
  @override
  Future<ServerInfo> inspectServer(String host) async => ServerInfo(host: _account.instance, name: manifest.name, software: 'misskey');
}

/// 決まった形の投稿を無限に返す(TL ごとに別の投稿、20 件ずつ)。
/// 4 件に 1 件は画像 1〜4 枚(1600x1200 の JPEG)、半分は動く絵文字(GIF 16 枚)、アバターは 60 人で使い回す。
class _PerfSession extends SnsSessionBase {
  _PerfSession(this.now);
  final DateTime now;

  @override
  AccountId get account => _account;
  @override
  String get pluginId => _pluginId;
  @override
  List<ActionDescriptor> get actions => MisskeySession.defaultActions;
  @override
  List<TimelineKind> get timelines => const [TimelineKind.home, TimelineKind.local, TimelineKind.social, TimelineKind.global];

  Uri? _img(String path) => _noImages ? null : Uri.parse('$_media$path');

  UserSummary _user(int i) => UserSummary(id: 'u$i', account: _account, displayName: 'ユーザー $i', avatarUrl: _img('avatar/$i.jpg'));

  Post _post(String tl, int n) {
    final h = (n * 2654435761 + tl.hashCode) & 0x7fffffff;
    final withMedia = h % 4 == 0;
    final emoji = h % 2 == 0;
    final e1 = h % 30, e2 = (h ~/ 30) % 30;
    final ext = _staticEmoji ? 'png' : 'gif';
    return Post(
      id: '$tl-$n',
      account: _account,
      author: _user(h % 60),
      createdAt: now.subtract(Duration(minutes: n)),
      body: emoji ? '投稿 $n :e$e1: いろいろ書いた本文 :e$e2: 続き。長めの文で折り返しを作る。$tl' : '投稿 $n。画像と文字の多い TL の重さを測る。$tl',
      bodyFormat: 'mfm',
      emojis: emoji && !_noImages ? {'e$e1': _img('emoji/$e1.$ext')!, 'e$e2': _img('emoji/$e2.$ext')!} : const {},
      media: withMedia && !_noImages
          ? [
              for (var k = 0; k < 1 + h % 4; k++)
                MediaItem(id: 'm$n-$k', type: MediaType.image, url: _img('media/${(n * 4 + k) % 400}.jpg')!, width: 1600, height: 1200),
            ]
          : const [],
      counts: {'replies': h % 5, 'reposts': h % 7, 'reactions': h % 11},
      reactions: {'👍': 1 + h % 5},
      visibility: 'public',
    );
  }

  /// 返した投稿の数(TL が抱えている投稿の目安)。
  static int served = 0;

  @override
  Future<Page<Post>> timeline(TimelineKind kind, {String? cursor, int limit = 20}) async {
    final from = int.tryParse(cursor ?? '') ?? 0;
    served += limit;
    await Future<void>.delayed(const Duration(milliseconds: 30));
    return Page(items: [for (var n = from; n < from + limit; n++) _post(kind.id, n)], nextCursor: from + limit < 4000 ? '${from + limit}' : null);
  }

  @override
  Future<UserSummary> me() async => UserSummary(id: 'perf', account: account, displayName: 'perf');
  @override
  Future<UserProfile> user(String id) async => UserProfile(summary: _user(int.tryParse(id.substring(1)) ?? 0));
  @override
  Future<Post> post(String id) async {
    final i = id.lastIndexOf('-');
    return _post(id.substring(0, i), int.parse(id.substring(i + 1)));
  }

  @override
  Future<Thread> thread(String id) async => Thread(post: await post(id));
  @override
  Future<Page<NotificationItem>> notifications({String? cursor, int limit = 20}) async => const Page(items: []);
  @override
  Future<Map<String, Object?>> settingsRead(String area) async => const {};
  @override
  Future<Uri?> emojiUrl(String shortcode) async => null;
}
