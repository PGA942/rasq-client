import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/child_safe/child_gate.dart';
import '../features/child_safe/child_safe_providers.dart' show childGateProvider, childSafeProvider;
import '../features/compose/compose_providers.dart' show ComposerInitialFile;
import '../features/compose/compose_target.dart';
import '../features/compose/composer_sheet.dart' show showComposerWith;
import '../features/plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../l10n/l10n.dart';
import 'providers.dart';
import 'router.dart';

/// **ほかのアプリからの共有** (D-698): 端末の共有シートの「RASQ」から来た文字・画像・動画を入れて、新しい投稿のコンポーザーを開く
/// (投稿は画面で押すまでしない)。
///
/// - **Android**: `ACTION_SEND` / `ACTION_SEND_MULTIPLE`(文字・画像・動画)。`ShareInBridge.kt` がファイルをアプリのキャッシュへ写し、
///   チャンネル `rasq/share_in` で渡す(起動のもとになった共有は `take` で受ける)。
/// - **iOS**: 共有の拡張 `RasqShare` が文字と URL を `rasq://share#text=…` にしてアプリを開く([shareInInbox] が受ける)。
///   画像・動画は、まだ受けない(拡張とアプリのあいだでファイルを渡す App Group が要る)。
/// - ログインと保存した状態を読み終えてから開く。ログインしていない / 見守りで投稿を止めている → 開かず理由を出す。
@immutable
class SharedIn {
  const SharedIn({this.text, this.files = const []});
  final String? text;
  final List<SharedInFile> files;

  bool get isEmpty => (text == null || text!.trim().isEmpty) && files.isEmpty;

  static SharedIn? fromMap(Object? m) {
    if (m is! Map) return null;
    final s = SharedIn(
      text: m['text'] is String ? m['text'] as String : null,
      files: [
        for (final f in (m['files'] as List? ?? const []))
          if (f is Map && f['path'] is String) SharedInFile(path: f['path'] as String, mimeType: f['mimeType'] as String?, name: f['name'] as String? ?? (f['path'] as String).split('/').last),
      ],
    );
    return s.isEmpty ? null : s;
  }
}

@immutable
class SharedInFile {
  const SharedInFile({required this.path, required this.name, this.mimeType});
  final String path;
  final String name;
  final String? mimeType;
}

const shareLinkHost = 'share';

/// `rasq://share#text=…` か。
bool isShareInLink(Uri uri) => uri.scheme == 'rasq' && uri.host == shareLinkHost;

/// `rasq://share#text=…` → 共有。長すぎる文字は切る(拡張でも切っている)。
SharedIn? sharedInFromLink(Uri uri) {
  if (!isShareInLink(uri)) return null;
  Map<String, String> q;
  try {
    q = Uri.splitQueryString(uri.fragment);
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  }
  var text = q['text']?.trim();
  if (text == null || text.isEmpty) return null;
  if (text.length > 8000) text = text.substring(0, 8000);
  return SharedIn(text: text);
}

/// 受けた共有の受け箱(端末の口 → [ShareInRunner])。ルーターより先に受ける iOS のリンクもここへ。
class ShareInInbox {
  final _controller = StreamController<SharedIn>.broadcast();
  final List<SharedIn> _waiting = [];
  bool _listening = false;

  Stream<SharedIn> get stream => _controller.stream;

  void deliver(SharedIn s) {
    if (_listening) {
      _controller.add(s);
    } else {
      _waiting.add(s);
    }
  }

  /// リンクを受ける。共有のリンクでなければ false。
  bool deliverLink(Uri uri) {
    if (!isShareInLink(uri)) return false;
    final s = sharedInFromLink(uri);
    if (s != null) deliver(s);
    return true;
  }

  /// 聞き始める(待たせていたものを渡す)。
  List<SharedIn> listen() {
    _listening = true;
    final w = List<SharedIn>.of(_waiting);
    _waiting.clear();
    return w;
  }
}

final shareInInbox = ShareInInbox();

/// 起動のときに 1 回: iOS の `rasq://share` を**ルーターより先に**受け(いまの画面のまま)、Android のチャンネルを聞く。
void installShareInListener() {
  WidgetsBinding.instance.addObserver(_ShareLinkObserver());
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) unawaited(_listenAndroid());
}

class _ShareLinkObserver with WidgetsBindingObserver {
  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async => shareInInbox.deliverLink(routeInformation.uri);
}

const _channel = MethodChannel('rasq/share_in');

Future<void> _listenAndroid() async {
  _channel.setMethodCallHandler((call) async {
    if (call.method == 'shared') {
      final s = SharedIn.fromMap(call.arguments);
      if (s != null) shareInInbox.deliver(s);
    }
    return null;
  });
  try {
    final first = await _channel.invokeMethod<List<Object?>>('take');
    for (final m in first ?? const []) {
      final s = SharedIn.fromMap(m);
      if (s != null) shareInInbox.deliver(s);
    }
  } on MissingPluginException {
    // テストなど、端末の口が無い。
  } on PlatformException catch (e) {
    debugPrint('share in: take failed: $e');
  }
}

/// 共有 → 開けるか。[blocked] = 開かずに出す理由。
@visibleForTesting
String? shareInBlockedReason({required bool loggedIn, required ChildGate gate}) {
  if (gate.locked) return appL10n.appNavShortcutGuardianPending;
  if (!loggedIn) return appL10n.appNavShortcutLoginHint;
  return gate.blockedMessage('post');
}

/// 受けた共有を開く。起動時に 1 回 watch する([RasqApp])。
final shareInProvider = Provider<ShareInRunner>((ref) {
  final runner = ShareInRunner(ref);
  final sub = shareInInbox.stream.listen(runner.handle);
  for (final s in shareInInbox.listen()) {
    runner.handle(s);
  }
  ref.listen(sessionsProvider, (_, _) => runner._drain());
  ref.listen(rasqAccountsProvider, (_, _) => runner._drain());
  ref.listen(childSafeProvider, (_, _) => runner._drain());
  ref.onDispose(() {
    runner._disposed = true;
    unawaited(sub.cancel());
  });
  return runner;
});

class ShareInRunner {
  ShareInRunner(this._ref);
  final Ref _ref;
  SharedIn? _pending;
  bool _disposed = false;

  /// 最後に受けたものだけを開く。
  void handle(SharedIn s) {
    if (_disposed) return;
    _pending = s;
    _drain();
  }

  bool get _ready => !_ref.read(sessionsProvider).isLoading && !_ref.read(rasqAccountsProvider).isLoading && !_ref.read(childSafeProvider).isLoading;

  void _drain() {
    if (_pending == null || _disposed || !_ready) return;
    final s = _pending!;
    _pending = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) unawaited(_open(s));
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _open(SharedIn s) async {
    final blocked = shareInBlockedReason(loggedIn: _ref.read(sessionsProvider).value?.isLoggedIn ?? false, gate: _ref.read(childGateProvider));
    if (blocked != null) {
      _ref.read(rootMessengerKeyProvider).currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(blocked)));
      return;
    }
    final files = <ComposerInitialFile>[];
    for (final f in s.files) {
      try {
        files.add(ComposerInitialFile(bytes: await File(f.path).readAsBytes(), name: f.name, mimeType: f.mimeType));
      } catch (e) {
        debugPrint('share in: read ${f.name} failed: $e');
      }
    }
    if (_disposed) return;
    // ＋ の「投稿」と同じ(いまのアカウント)。コンポーザーは FOW なので、いまの画面の上に開く。
    unawaited(showComposerWith(const ComposeNormal(), manager: _ref.read(overlayManagerProvider), router: _ref.read(routerProvider), initialText: s.text, initialFiles: files.isEmpty ? null : files));
  }
}
