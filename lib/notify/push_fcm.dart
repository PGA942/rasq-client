import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/router.dart';
import '../backend/notify_api.dart';
import '../backend/rasq_account.dart';
import '../features/swing/p2p/swing_p2p.dart';
import 'local_notifier.dart';
import '../l10n/l10n.dart';

/// Android と iOS のプッシュ通知 (D-449、iOS は D-864): Firebase Cloud Messaging で受ける(iOS は FCM が APNs へ中継、ORGATE O-030)。
///
/// - 送る側は ORGATE(`ORGATE_PUSH_MODE=fcm`、FCM HTTP v1)。端末は今までどおり `PUT /me/notify/devices` で登録し、
///   `pushToken` にダミーの代わりに **FCM の登録トークン**を入れる(トークンが変われば登録し直す)。
/// - Firebase の設定は `google-services.json` / gradle のプラグインを使わず、ビルド時の `--dart-define` で渡す
///   (`RASQ_FCM_API_KEY` / `RASQ_FCM_APP_ID_ANDROID` / `RASQ_FCM_SENDER_ID` / `RASQ_FCM_PROJECT_ID`、iOS は
///   `RASQ_FCM_APP_ID_IOS` と任意の `RASQ_FCM_IOS_BUNDLE_ID`)。どれかが無ければ使わない
///   (今までどおりダミーのトークン = 受信箱だけ)。デスクトップ / Web はまだ使わない。
/// - iOS で届くには、Xcode の Signing & Capabilities で Push Notifications を足し(`aps-environment`。無料の
///   開発チームでは付けられないので、ここでは入れていない)、Firebase のプロジェクトに APNs の認証キーを登録する。
///   どちらかが無ければ APNs のトークンが取れず、ダミーのトークン(受信箱だけ)に倒れる。
/// - アプリを開いている間に届いたものは、端末の通知(チャンネル `rasq_default`)で出す(FCM は前面では出さない)。
///   通知を押すと通知のページへ。

/// ビルド時の Firebase の設定(Android / iOS)。揃っていなければ null。ほかの端末も null。
FirebaseOptions? fcmOptionsFromEnvironment(TargetPlatform platform) {
  const apiKey = String.fromEnvironment('RASQ_FCM_API_KEY');
  const sender = String.fromEnvironment('RASQ_FCM_SENDER_ID');
  const project = String.fromEnvironment('RASQ_FCM_PROJECT_ID');
  const iosBundle = String.fromEnvironment('RASQ_FCM_IOS_BUNDLE_ID');
  final appId = switch (platform) {
    TargetPlatform.android => const String.fromEnvironment('RASQ_FCM_APP_ID_ANDROID'),
    TargetPlatform.iOS => const String.fromEnvironment('RASQ_FCM_APP_ID_IOS'),
    _ => '',
  };
  return fcmOptionsFrom(apiKey: apiKey, appId: appId, senderId: sender, projectId: project, iosBundleId: platform == TargetPlatform.iOS ? iosBundle : '');
}

/// 値から組む(テスト用に分けた)。どれかが空なら null。
FirebaseOptions? fcmOptionsFrom({required String apiKey, required String appId, required String senderId, required String projectId, String iosBundleId = ''}) {
  if (apiKey.isEmpty || appId.isEmpty || senderId.isEmpty || projectId.isEmpty) return null;
  return FirebaseOptions(apiKey: apiKey, appId: appId, messagingSenderId: senderId, projectId: projectId, iosBundleId: iosBundleId.isEmpty ? null : iosBundleId);
}

/// プッシュの受け口(テストで差し替える)。
abstract interface class PushMessaging {
  /// 端末の登録トークン(取れなければ null)。初めてなら通知の権限も頼む。
  Future<String?> token();
  Stream<String> get tokenRefresh;

  /// アプリを開いている間に届いた通知(見出し / 本文 / data)。
  Stream<({String title, String body, Map<String, String> data})> get foreground;

  /// 通知を押してアプリが開いた / 前面に来た。
  Stream<Map<String, String>> get opened;
}

/// Android の通知チャンネル(ORGATE が `android.notification.channel_id` に入れる)。
const pushChannelId = 'rasq_default';

class FcmPushMessaging implements PushMessaging {
  FcmPushMessaging(this.options);
  final FirebaseOptions options;
  Future<FirebaseMessaging?>? _ready;

  Future<FirebaseMessaging?> _init() => _ready ??= () async {
        try {
          await Firebase.initializeApp(options: options);
          // 背景で届いた通知が使うチャンネルを先に作っておく。
          await FlutterLocalNotificationsPlugin()
              .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
              ?.createNotificationChannel(AndroidNotificationChannel(pushChannelId, appL10n.notifyPushChannelName, description: appL10n.notifyPushChannelDescription, importance: Importance.high));
          return FirebaseMessaging.instance;
        } catch (e) {
          debugPrint('fcm: unavailable: $e');
          return null;
        }
      }();

  @override
  Future<String?> token() async {
    final m = await _init();
    if (m == null) return null;
    try {
      final perm = await m.requestPermission();
      if (perm.authorizationStatus == AuthorizationStatus.denied) return null;
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        // iOS は APNs のトークンが先に要る(届くまで少しかかる。取れなければ Push Notifications の権限や APNs の鍵が無い)。
        String? apns;
        for (var i = 0; i < 10 && apns == null; i++) {
          apns = await m.getAPNSToken();
          if (apns == null) await Future<void>.delayed(const Duration(milliseconds: 500));
        }
        if (apns == null) {
          debugPrint('fcm: no APNs token (Push Notifications capability / APNs key?)');
          return null;
        }
      }
      return await m.getToken();
    } catch (e) {
      debugPrint('fcm: token: $e');
      return null;
    }
  }

  @override
  Stream<String> get tokenRefresh => Stream.fromFuture(_init()).asyncExpand((m) => m?.onTokenRefresh ?? const Stream<String>.empty());

  @override
  Stream<({String title, String body, Map<String, String> data})> get foreground => Stream.fromFuture(_init()).asyncExpand((m) => m == null
      ? const Stream.empty()
      : FirebaseMessaging.onMessage.map((r) => (title: r.notification?.title ?? r.data['title']?.toString() ?? 'RASQ', body: r.notification?.body ?? r.data['body']?.toString() ?? '', data: {for (final e in r.data.entries) e.key: '${e.value}'})));

  @override
  Stream<Map<String, String>> get opened => Stream.fromFuture(_init()).asyncExpand((m) async* {
        if (m == null) return;
        final first = await m.getInitialMessage();
        if (first != null) yield {for (final e in first.data.entries) e.key: '${e.value}'};
        yield* FirebaseMessaging.onMessageOpenedApp.map((r) => {for (final e in r.data.entries) e.key: '${e.value}'});
      });
}

/// この端末のプッシュの受け口。Android / iOS で Firebase の設定があるときだけ。
final pushMessagingProvider = Provider<PushMessaging?>((ref) {
  if (kIsWeb) return null;
  final options = fcmOptionsFromEnvironment(defaultTargetPlatform);
  return options == null ? null : FcmPushMessaging(options);
});

/// プッシュの端末トークン: FCM が使えればその登録トークン、無ければダミー(受信箱だけ)。
Future<String> pushTokenFor(PushMessaging? push) async => await push?.token() ?? dummyPushToken();

/// 通知のペイロードの印(端末の通知を押したら通知のページへ)。
const pushNotificationPayload = 'rasq.push';

/// 起動したら繋いでおく: トークンが変われば登録し直す / 前面で届いたら端末の通知 / 押したら通知のページ。
final pushBridgeProvider = Provider<void>((ref) {
  final push = ref.watch(pushMessagingProvider);
  if (push == null) return;
  final subs = <StreamSubscription<Object?>>[
    push.tokenRefresh.listen((t) async {
      // 通知を受けると決めた端末(通知トークンを持っている)だけ登録し直す。
      final state = ref.read(notifyStoreProvider).value;
      final deviceId = ref.read(orgateAccountProvider.notifier).deviceId;
      final api = ref.read(notifyApiProvider);
      if (state == null || !state.hasLocalToken || deviceId == null || api == null) return;
      try {
        await api.registerDevice(deviceId: deviceId, platform: notifyPlatform(), pushToken: t, tokenId: state.localTokenId);
      } catch (e) {
        debugPrint('fcm: re-register: $e');
      }
    }),
    push.foreground.listen((m) {
      // データだけのプッシュ (D-549 / ORGATE O-025): 通報の写しの求め。画面には出さない。
      if (m.data['kind'] == 'swing.evidence_request') {
        final id = m.data['swingId'], hash = m.data['manifestSha256'];
        if (id != null && hash != null) unawaited(ref.read(swingP2pProvider)?.answerEvidenceRequest(id, manifestSha256: hash));
        return;
      }
      unawaited(ref.read(localNotifierProvider).show(id: (m.data['id'] ?? '${m.title}${m.body}').hashCode & 0x7fffffff, title: m.title, body: m.body, payload: pushNotificationPayload));
    }),
    push.opened.listen((_) => unawaited(ref.read(routerProvider).push(Routes.notifications))),
  ];
  ref.onDispose(() {
    for (final s in subs) {
      unawaited(s.cancel());
    }
  });
});
