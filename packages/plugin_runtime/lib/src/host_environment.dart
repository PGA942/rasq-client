import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'storage_quota.dart';

/// A synchronous HTTP request/response pair for `net.fetch`.
///
/// Synchronous because host-function v1 blocks the wasm call
/// (PROTOCOL §4.1); async host functions are the planned v2.
@immutable
class SyncFetchRequest {
  const SyncFetchRequest({required this.method, required this.url, this.headers = const {}, this.body, this.bodyBytes});
  final String method;
  final Uri url;
  final Map<String, String> headers;

  /// UTF-8 のボディ。バイナリを送るときは [bodyBytes] を使う。
  final String? body;

  /// バイナリのボディ(host-fn schema の `body: {b64}`)。multipart の
  /// メディアアップロードはプラグインが本体を組み立ててここへ載せる —
  /// ホストは中身を解釈しない。
  final Uint8List? bodyBytes;
}

@immutable
class SyncFetchResponse {
  const SyncFetchResponse({required this.status, this.headers = const {}, this.bodyText, this.bodyBytes});
  final int status;
  final Map<String, String> headers;

  /// UTF-8 として読めた応答。
  final String? bodyText;

  /// UTF-8 として読めなかった応答(画像など)。`bodyB64` として渡る。
  final Uint8List? bodyBytes;
}

typedef SyncFetch = SyncFetchResponse Function(SyncFetchRequest request);

/// `fow.open` / `fow.close` の中継先 (D-064)。検証済みの args を受け取り、
/// host-fn の value を返す(null = 既定値: open `{opened:true}` / close `{}`)。
typedef FowHostRelay = Object? Function(String fn, Map<String, Object?> args);

/// スロット契約のアプリ向けホスト関数(`toast` / `sound.play` / `clipboard.set` /
/// `url.open` / `mute.add` / `astell.share` / `composer.*.replace` /
/// `viewer.overlay.set`、D-167)の中継先。fire-and-forget で、戻りは受理 `{}`。
typedef AppFnRelay = void Function(String fn, Map<String, Object?> args);

/// Host-proxied `net.fetch` via a synchronous `curl` subprocess.
///
/// v1 stop-gap for desktop dev: it blocks the calling isolate for the whole
/// request (run plugin work off the UI isolate or accept the jank). Mobile
/// needs the async v2 boundary — this throws where `curl` is unavailable.
SyncFetchResponse curlSyncFetch(SyncFetchRequest request) {
  // バイナリはコマンドラインに載せられないので一時ファイル経由。応答も
  // バイト列で受けたいので、ステータスは -w で別ファイルへ書かせる。
  final tmp = Directory.systemTemp.createTempSync('rasq-fetch');
  try {
    final bodyFile = File('${tmp.path}/body');
    final outFile = File('${tmp.path}/out');
    if (request.bodyBytes != null) {
      bodyFile.writeAsBytesSync(request.bodyBytes!);
    } else if (request.body != null) {
      bodyFile.writeAsStringSync(request.body!);
    }
    final hasBody = request.bodyBytes != null || request.body != null;
    final args = <String>[
      '-sS',
      '--max-time', '15',
      '-X', request.method,
      for (final e in request.headers.entries) ...['-H', '${e.key}: ${e.value}'],
      if (hasBody) ...['--data-binary', '@${bodyFile.path}'],
      '-o', outFile.path,
      '-w', '%{http_code}',
      request.url.toString(),
    ];
    // nosemgrep: rasq-client-subprocess — v1 の開発用経路 (D-023 のネイティブ経路が本線)。引数は配列で渡し、シェルは通さない。-L を付けないのでリダイレクトは追わない。
    final result = Process.runSync('curl', args, stdoutEncoding: utf8, stderrEncoding: utf8);
    if (result.exitCode != 0) {
      throw ProcessException('curl', args, result.stderr.toString(), result.exitCode);
    }
    final status = int.tryParse(result.stdout.toString().trim()) ?? 0;
    final bytes = outFile.existsSync() ? outFile.readAsBytesSync() : Uint8List(0);
    try {
      return SyncFetchResponse(status: status, bodyText: utf8.decode(bytes));
    } on FormatException {
      // UTF-8 で読めない = バイナリ応答。
      return SyncFetchResponse(status: status, bodyBytes: bytes);
    }
  } finally {
    tmp.deleteSync(recursive: true);
  }
}

/// Serves a plugin's host-function calls (`rasq.hostfn/1` request JSON →
/// response JSON) per `schema/host-fn.schema.json`.
///
/// Backends are injectable so tests run hermetically. Unknown fns answer
/// `C01`; wired-but-unavailable ones answer `B01`/`E01` — never an exception
/// across the wasm boundary.
class RasqHostEnvironment {
  RasqHostEnvironment({
    Map<String, Object?>? storage,
    this.fetch,
    this.nativeFetch = false,
    this.onAlert,
    this.onLog,
    this.onFow,
    this.fowPermissions = const {'widget'},
    this.onAppFn,
    this.appFns = const {},
    this.permissions = const {},
    this.fetchHosts = const {},
    this.webHosts = const {},
    this.instanceAllowed = false,
    this.gpuCompute = false,
    this.onStorageWrite,
    PluginStorageQuota? storageQuota,
    String? instanceHost,
  })  : storage = storage ?? {},
        storageQuota = storageQuota ?? PluginStorageQuota(),
        _instanceHost = instanceHost?.trim().toLowerCase() {
    this.storageQuota.seed(this.storage);
  }

  /// アプリ向けホスト関数の中継 (D-167)。null → E01。
  AppFnRelay? onAppFn;

  /// `storage.set` / `storage.delete` の写しをホストへ (D-422)。`(ns, key, value)`(delete は value = null)。
  /// Bluesky の取り直した `{accessJwt, refreshJwt}`(`safe` の `session:<did>`)を、ホストが持つセッションのトークンへ戻すのに使う。
  final void Function(String ns, String key, Object? value)? onStorageWrite;

  /// 許可されたアプリ向けホスト関数名(スロット登録時にマニフェストの
  /// permissions / slots から決める)。範囲外は E01。
  final Set<String> appFns;

  /// マニフェストが宣言した権限 (D-004)。宣言の無い権限を要する host-fn は
  /// E01 で拒否する。既定は空集合 = 全拒否: 権限ゲートの既定値が「許可」だと、
  /// 新しい呼び出し元が指定を忘れた時点で黙って強制が外れるため。
  final Set<String> permissions;

  /// マニフェスト `network.hosts` (schema v0.12): `net.fetch` が繋いでよい先。
  /// 完全一致 / `*.example.com` / `*`。既定は空集合 = どこにも繋げない。
  /// `network` 権限があっても、ここが空で [instanceHost] も無ければ全部 E01。
  final Set<String> fetchHosts;

  /// マニフェスト `web.hosts`(契約 v0.27、D-634): `web.open` / `web.navigate` で開いてよいドメイン。
  /// 完全一致 / `*.example.com`。`*`(どこでも)は Web カラムでは認めない。既定は空集合 = どこも開けない。
  final Set<String> webHosts;

  /// この環境が出した Web カラムの id(`web.navigate` / `web.close` はこれだけ受ける)。
  final Set<String> _webSurfaces = {};
  int _webSeq = 0;

  /// マニフェスト `network.instance`: セッションのインスタンスへ繋いでよいか。
  /// 偽なら [grantInstance] は何もしない(宣言していない権限を、呼び出し側の
  /// 都合で後から足せないようにする)。
  final bool instanceAllowed;

  String? _instanceHost;

  /// 今のセッションに与えられているインスタンスのホスト(小文字)。
  String? get instanceHost => _instanceHost;

  /// セッションのインスタンス(ホストが `args.host` に渡すもの)を許可する。
  /// [instanceAllowed] が偽なら無視。戻りは実際に変わったか。
  bool grantInstance(String? host) {
    if (!instanceAllowed) return false;
    final h = host?.trim().toLowerCase();
    final next = (h == null || h.isEmpty) ? null : h;
    if (next == _instanceHost) return false;
    _instanceHost = next;
    return true;
  }

  /// ランタイムのネイティブ経路へ渡す集合(宣言 + インスタンス)。
  /// Dart 側のゲート ([fetchHostPermitted]) と Rust 側 (`rasq_wasm_set_fetch_hosts`)
  /// は同じ規則で判定するので、この集合を渡せば両経路の判定が揃う。
  Set<String> get effectiveFetchHosts => {...fetchHosts, ?_instanceHost};

  /// ランタイム内でネイティブ `net.fetch` を短絡してよいか (D-023)。
  /// `network` 権限が無ければ false。短絡された呼び出しは Dart の
  /// ディスパッチャを通らないので、ここで止めないとゲートごと迂回される。
  bool get nativeFetchEnabled => nativeFetch && permissions.contains(RasqPermissions.network);

  /// 埋込側が `gpu.compute` (D-081) を開けてよいと判断したか。ストアの審査を通った
  /// プラグイン(サイドロードは dev 画面での付与)だけが真を渡す。既定は偽 = 閉。
  /// 実際に開けるかは [gpuComputeEnabled](`gpu_ml` の宣言も要る)。
  final bool gpuCompute;

  /// ランタイムの `gpu.compute` を開けてよいか(`RasqWasmPlugin.fromBytes(gpuCompute:)`)。
  /// [gpuCompute] が真で、かつマニフェストが `gpu_ml` を宣言しているときだけ真。
  /// `gpu.compute` はランタイム内(wgpu)で短絡されて Dart のディスパッチャを通らないので、
  /// ここで止めないと `gpu_ml` の宣言も審査も無いプラグインが GPU に触れる。
  bool get gpuComputeEnabled => gpuCompute && permissions.contains(RasqPermissions.gpuMl);

  /// Serve `net.fetch` inside the wasm runtime (blocking rustls HTTP —
  /// mobile-capable, D-023). Takes precedence over [fetch]; the runtime
  /// short-circuits before the Dart dispatcher sees the call.
  final bool nativeFetch;

  /// `storage.*` backing map (the app injects secure-storage-backed maps
  /// per plugin namespace later; D-004 `storage.safe`).
  final Map<String, Object?> storage;

  /// `storage.set` のキー数・キーの長さ・値の大きさ・合計の予算 (D-546、セキュリティ確認 2026-10-21 の #2)。
  /// 制限モード (`storage.safe` だけ) でも全権でも同じ予算で、`safe` / `unsafe` を合わせて数える。
  /// [storage] を外から書き換えると数がずれるので、書き込みは `storage.*` を通すこと。
  final PluginStorageQuota storageQuota;

  /// `net.fetch` backend; null → B01 network unreachable.
  final SyncFetch? fetch;

  /// `alert` backend: returns confirmed?. Default: log + true.
  final bool Function(String title, String message)? onAlert;

  final void Function(String message)? onLog;

  /// `fow.open` / `fow.close` の中継先 (D-064)。null → E01(未配線)。
  /// コントローラが後から差すため mutable(同期コントローラは `load()` で
  /// 自分の写像を、ワーカーは isolate 間ポートへの送信を差す)。
  FowHostRelay? onFow;

  /// マニフェストで許可された FOW type(`widget` / `interstitial` /
  /// `system`)。範囲外の `spec.type` は E01(D-004 の権限モデル)。
  final Set<String> fowPermissions;

  /// Entry point handed to `RasqWasmPlugin.fromBytes(hostFn: …)`.
  String dispatch(String requestJson) {
    Map<String, dynamic> req;
    try {
      req = jsonDecode(requestJson) as Map<String, dynamic>;
    } catch (e) {
      return jsonEncode({'ok': false, 'error': {'code': 'D01', 'message': 'bad hostfn request: $e'}});
    }
    final callId = req['callId'];
    final fn = req['fn'] as String? ?? '';
    final args = (req['args'] as Map?)?.cast<String, Object?>() ?? const {};
    onLog?.call('hostFn: $fn');
    try {
      final value = _invoke(fn, args);
      return jsonEncode({'callId': callId, 'ok': true, 'value': value});
    } on _HostFnError catch (e) {
      return jsonEncode({'callId': callId, 'ok': false, 'error': {'code': e.code, 'message': e.message}});
    } catch (e) {
      return jsonEncode({'callId': callId, 'ok': false, 'error': {'code': 'F00', 'message': '$e'}});
    }
  }

  Object? _invoke(String fn, Map<String, Object?> args) {
    switch (fn) {
      case RasqHostFns.storageGet:
        _requireStorage(args);
        return {'value': storage[_storageKey(args)]};
      case RasqHostFns.storageSet:
        _requireStorage(args);
        // 予算 (D-546) は保存と写し (onStorageWrite) より前に見る。断った書き込みは何も変えず、写しも出さない。
        final over = storageQuota.trySet(_storageKey(args), '${args['key']}', args['value']);
        if (over != null) throw _HostFnError('E02', over);
        storage[_storageKey(args)] = args['value'];
        onStorageWrite?.call(_storageNs(args), '${args['key']}', args['value']);
        return const <String, Object?>{};
      case RasqHostFns.storageDelete:
        _requireStorage(args);
        storage.remove(_storageKey(args));
        storageQuota.remove(_storageKey(args));
        onStorageWrite?.call(_storageNs(args), '${args['key']}', null);
        return const <String, Object?>{};
      case RasqHostFns.netFetch:
        if (!permissions.contains(RasqPermissions.network)) {
          throw _HostFnError('E01', 'network not permitted');
        }
        final fetcher = fetch;
        if (fetcher == null) throw _HostFnError('B01', 'network backend not available');
        final url = Uri.tryParse('${args['url']}');
        if (url == null || !(url.isScheme('https') || url.isScheme('http'))) {
          throw _HostFnError('B03', 'bad url: ${args['url']}');
        }
        // 宣言した先だけ (schema v0.12)。ここで止めないと `network` 権限が
        // 「どこへでも」の意味になり、審査で接続先を見る意味が無くなる。
        if (!fetchHostPermitted(url.host, effectiveFetchHosts)) {
          throw _HostFnError('E01', 'host not permitted: ${url.host}');
        }
        final SyncFetchResponse res;
        try {
          // ボディは UTF-8 文字列か、バイナリの base64 (`{b64}`)。
          final rawBody = args['body'];
          Uint8List? bodyBytes;
          if (rawBody is Map && rawBody['b64'] is String) {
            try {
              bodyBytes = base64Decode(rawBody['b64'] as String);
            } catch (e) {
              throw _HostFnError('D01', 'bad body base64: $e');
            }
          }
          res = fetcher(SyncFetchRequest(
            method: '${args['method'] ?? 'GET'}',
            url: url,
            headers: (args['headers'] as Map?)?.cast<String, String>() ?? const {},
            body: rawBody is String ? rawBody : null,
            bodyBytes: bodyBytes,
          ));
        } catch (e) {
          if (e is _HostFnError) rethrow;
          throw _HostFnError('B01', 'fetch failed: $e');
        }
        return {
          'status': res.status,
          'headers': res.headers,
          'bodyText': res.bodyText,
          if (res.bodyBytes != null) 'bodyB64': base64Encode(res.bodyBytes!),
        };
      case RasqHostFns.alert:
        final confirmed = onAlert?.call('${args['title'] ?? ''}', '${args['message'] ?? ''}') ?? true;
        return {'confirmed': confirmed};
      case RasqHostFns.mlInfer:
        // Placement resolution (device onnx/llama vs server Triton/vLLM) is
        // M4+ work — the interface is fixed (model-manifest.schema.json).
        throw _HostFnError('E01', 'ml.infer backend not wired yet (model: ${args['model']})');
      case RasqHostFns.fowOpen:
        final relay = onFow;
        if (relay == null) throw _HostFnError('E01', 'fow backend not wired');
        final id = args['id'];
        if (id is! String || id.isEmpty) throw _HostFnError('D01', 'fow.open: id required');
        if (args['root'] is! Map) throw _HostFnError('D01', 'fow.open: root required');
        final type = '${((args['spec'] as Map?) ?? const {})['type'] ?? ''}';
        if (!const {'widget', 'interstitial', 'system'}.contains(type)) {
          throw _HostFnError('D01', 'fow.open: bad spec.type "$type"');
        }
        if (!fowPermissions.contains(type)) throw _HostFnError('E01', 'fow.$type not permitted');
        return relay(fn, args) ?? const {'opened': true};
      case RasqHostFns.fowClose:
        final relay = onFow;
        if (relay == null) throw _HostFnError('E01', 'fow backend not wired');
        final id = args['id'];
        if (id is! String || id.isEmpty) throw _HostFnError('D01', 'fow.close: id required');
        return relay(fn, args) ?? const <String, Object?>{};
      case RasqHostFns.gpuCompute:
        // gpu.compute (D-081) はランタイム内(wgpu)で短絡処理される(門は
        // [gpuComputeEnabled] → `rasq_wasm_set_gpu_compute`、閉なら E01 もランタイムが返す)。
        // ここへ来るのは旧ランタイムのみ。プラグインはクラウド
        // カルクレーター(ml.infer)へフォールバックする規約。
        throw _HostFnError('E01', 'gpu.compute requires the native runtime (fall back to ml.infer)');
      case RasqHostFns.wasmCall:
        // ライブラリ(`lib`、契約 v0.32)はランタイムの中で答える(ここへ来るのは登録していない名前を
        // 古いランタイムが回したときか、子プラグイン `plugin` の呼び出し)。子プラグインはまだ配線していない。
        if (args['lib'] != null) throw _HostFnError('E02', 'wasm.call: lib ${args['lib']} is not bundled with this plugin');
        throw _HostFnError('E01', 'wasm.call: child plugin calls are not wired yet');
      case RasqHostFns.mediaRenderBegin || RasqHostFns.mediaRenderFrame || RasqHostFns.mediaRenderFinish:
        // ランタイム内(wgpu → 埋込側のエンコーダー)で短絡される。ここへ来るのは旧ランタイムのみ。
        throw _HostFnError('E01', '$fn requires the native runtime');
      case RasqHostFns.storeRead || RasqHostFns.geometryLookup:
        throw _HostFnError('E01', '$fn not wired yet');
      case RasqHostFns.webOpen || RasqHostFns.webNavigate || RasqHostFns.webClose:
        return _web(fn, args);
      case RasqHostFns.webRead || RasqHostFns.ocrRead:
        return _read(fn, args);
      case RasqHostFns.webFill:
        return _fill(args);
      case RasqHostFns.toast ||
            RasqHostFns.soundPlay ||
            RasqHostFns.clipboardSet ||
            RasqHostFns.urlOpen ||
            RasqHostFns.muteAdd ||
            RasqHostFns.astellShare ||
            RasqHostFns.composerMediaReplace ||
            RasqHostFns.composerMediaPreview ||
            RasqHostFns.composerTextReplace ||
            RasqHostFns.viewerOverlaySet ||
            RasqHostFns.composerOpen ||
            RasqHostFns.composerMediaOverlay ||
            RasqHostFns.pageRender ||
            RasqHostFns.pageEnd ||
            RasqHostFns.sharedSet ||
            RasqHostFns.sharedOp ||
            RasqHostFns.sharedCall ||
            RasqHostFns.mediaEditorOpen:
        // スロット契約 (D-167): 権限内ならアプリへ fire-and-forget で中継。
        final relay = onAppFn;
        if (relay == null) throw _HostFnError('E01', '$fn not wired');
        if (!appFns.contains(fn)) throw _HostFnError('E01', '$fn not permitted');
        if (fn == RasqHostFns.urlOpen) {
          final u = Uri.tryParse('${args['url']}');
          if (u == null || !(u.isScheme('https') || u.isScheme('http'))) throw _HostFnError('B03', 'url.open: http(s) only');
        }
        if ((fn == RasqHostFns.composerMediaReplace || fn == RasqHostFns.composerMediaPreview || fn == RasqHostFns.composerTextReplace || fn == RasqHostFns.viewerOverlaySet || fn == RasqHostFns.composerOpen || fn == RasqHostFns.composerMediaOverlay ||
                fn == RasqHostFns.pageRender || fn == RasqHostFns.pageEnd || fn == RasqHostFns.sharedSet || fn == RasqHostFns.sharedOp || fn == RasqHostFns.sharedCall || fn == RasqHostFns.mediaEditorOpen) &&
            args['token'] is! String) {
          throw _HostFnError('D01', '$fn: token required');
        }
        relay(fn, args);
        return const <String, Object?>{};
      default:
        throw _HostFnError('C01', 'unknown host fn: $fn');
    }
  }

  /// Web カラム (契約 v0.27 §2.15、D-634)。権限 `web.open` + アプリ側の許可 ([appFns]) + `web.hosts` のドメインの https だけ。
  /// `web.open` はここで Web カラムの id を決めて返し、アプリへは `surface` を足して fire-and-forget で中継する
  /// (開くのは UI 側で非同期。fow.open の `{opened: true}` と同じ「受理」)。
  Map<String, Object?> _web(String fn, Map<String, Object?> args) {
    final relay = onAppFn;
    if (relay == null) throw _HostFnError('E01', '$fn not wired');
    if (!appFns.contains(fn) || !permissions.contains(RasqPermissions.webOpen)) throw _HostFnError('E01', '$fn not permitted');
    if (fn != RasqHostFns.webOpen) {
      final surface = args['surface'];
      if (surface is! String || !_webSurfaces.contains(surface)) throw _HostFnError('D01', '$fn: unknown surface');
      if (fn == RasqHostFns.webClose) {
        _webSurfaces.remove(surface);
        relay(fn, {'surface': surface});
        return const {};
      }
    } else if (args['token'] is! String) {
      throw _HostFnError('D01', '$fn: token required');
    }
    final url = webUrlPermitted('${args['url'] ?? ''}', webHosts);
    if (url == null) throw _HostFnError('E01', '$fn: url not permitted (https + manifest web.hosts only)');
    if (fn == RasqHostFns.webNavigate) {
      relay(fn, {'surface': args['surface'], 'url': '$url'});
      return const {};
    }
    // 1 つのプラグインが同時に開けるのは 1 つ(2 度目は前のカラムを差し替える)。
    final surface = 'web-${++_webSeq}';
    _webSurfaces
      ..clear()
      ..add(surface);
    relay(fn, {'token': args['token'], 'url': '$url', 'surface': surface, if (args['title'] is String) 'title': args['title']});
    return {'surface': surface};
  }

  int _readSeq = 0;

  /// 文字を読む口 (契約 v0.27 §2.16、rasq-client D-640 / D-641)。受け付けて `{requestId}` をすぐ返し、アプリへ中継する
  /// (答えは後から `ocr.result` / `web.event {type: read}` の call で届く。host-fn v1 は同期なので待てない)。
  /// - `ocr.read`: 権限 `ocr`。`media.bytesB64` + 画像の `mimeType`、20 MiB まで(超えたら D01)。
  /// - `web.read`: 権限 `web.read`(と `web.open`)、自分が開いた Web カラムの surface、`prompt` は 160 字まで。
  Map<String, Object?> _read(String fn, Map<String, Object?> args) {
    final relay = onAppFn;
    if (relay == null) throw _HostFnError('E01', '$fn not wired');
    if (!appFns.contains(fn)) throw _HostFnError('E01', '$fn not permitted');
    final requestId = 'read-${++_readSeq}';
    if (fn == RasqHostFns.ocrRead) {
      if (!permissions.contains(RasqPermissions.ocr)) throw _HostFnError('E01', 'ocr not permitted');
      final media = args['media'];
      final b64 = media is Map ? media['bytesB64'] : null;
      final mime = media is Map ? '${media['mimeType'] ?? ''}' : '';
      if (b64 is! String || b64.isEmpty || !const {'image/png', 'image/jpeg', 'image/webp', 'image/heic'}.contains(mime)) throw _HostFnError('D01', 'ocr.read: media {bytesB64, mimeType} required');
      if (b64.length > 20 * 1024 * 1024 * 4 ~/ 3 + 4) throw _HostFnError('D01', 'ocr.read: image too large (20 MiB)');
      relay(fn, {'requestId': requestId, 'bytesB64': b64, 'mimeType': mime, 'langs': [for (final l in (args['langs'] as List? ?? const [])) if (l is String) l]});
      return {'requestId': requestId};
    }
    if (!permissions.contains(RasqPermissions.webRead) || !permissions.contains(RasqPermissions.webOpen)) throw _HostFnError('E01', 'web.read not permitted');
    final surface = args['surface'];
    if (surface is! String || !_webSurfaces.contains(surface)) throw _HostFnError('D01', 'web.read: unknown surface');
    final prompt = '${args['prompt'] ?? ''}'.trim();
    if (prompt.isEmpty || prompt.runes.length > 160) throw _HostFnError('D01', 'web.read: prompt (1-160 chars) required');
    relay(fn, {'requestId': requestId, 'surface': surface, 'prompt': prompt, if (args['region'] is Map) 'region': args['region']});
    return {'requestId': requestId};
  }

  /// surface → 最後に `web.fill` を受け付けた時刻(1 つのページで 1 秒に 1 回まで)。
  final Map<String, DateTime> _lastFill = {};

  /// 入力欄に書き込む (契約 v0.28 §2.17、rasq-client D-642)。権限 `web.fill` + `web.open`、自分の Web カラム、20 欄・20,000 字・
  /// セレクター 256 字まで、1 つのページで 1 秒に 1 回まで(超えたら D01)。受け付けて `{requestId}` を返し、アプリへ中継する
  /// (書き込むのはページの中で非同期。今のページが書き込んでよいドメインかはアプリが見る)。
  Map<String, Object?> _fill(Map<String, Object?> args) {
    final relay = onAppFn;
    if (relay == null) throw _HostFnError('E01', 'web.fill not wired');
    if (!appFns.contains(RasqHostFns.webFill) || !permissions.contains(RasqPermissions.webFill) || !permissions.contains(RasqPermissions.webOpen)) throw _HostFnError('E01', 'web.fill not permitted');
    final surface = args['surface'];
    if (surface is! String || !_webSurfaces.contains(surface)) throw _HostFnError('D01', 'web.fill: unknown surface');
    final raw = args['fields'];
    if (raw is! List || raw.isEmpty || raw.length > 20) throw _HostFnError('D01', 'web.fill: 1-20 fields');
    var total = 0;
    final fields = <Map<String, String>>[];
    for (final f in raw) {
      if (f is! Map || f['selector'] is! String || f['value'] is! String) throw _HostFnError('D01', 'web.fill: {selector, value} strings');
      final sel = f['selector'] as String, value = f['value'] as String;
      if (sel.isEmpty || sel.length > 256) throw _HostFnError('D01', 'web.fill: selector 1-256 chars');
      total += value.length;
      fields.add({'selector': sel, 'value': value});
    }
    if (total > 20000) throw _HostFnError('D01', 'web.fill: 20,000 chars at most');
    final now = DateTime.now();
    final last = _lastFill[surface];
    if (last != null && now.difference(last) < const Duration(seconds: 1)) throw _HostFnError('D01', 'web.fill: once a second per page');
    _lastFill[surface] = now;
    final requestId = 'fill-${++_readSeq}';
    relay(RasqHostFns.webFill, {'requestId': requestId, 'surface': surface, 'fields': fields});
    return {'requestId': requestId};
  }

  /// `storage.*` は名前空間ごとに別権限 (`storage.safe` / `storage.unsafe`)。
  void _requireStorage(Map<String, Object?> args) {
    final ns = _storageNs(args);
    if (!permissions.contains(RasqPermissions.storageFor(ns))) {
      throw _HostFnError('E01', 'storage.$ns not permitted');
    }
  }

  static String _storageNs(Map<String, Object?> args) => '${args['ns'] ?? 'safe'}';

  static String _storageKey(Map<String, Object?> args) => '${_storageNs(args)}:${args['key']}';
}

/// `host` が許可パターンのどれかに当たるか。
///
/// パターンは 3 種類だけ(Rust 側 `rasq_wasm_runtime_core::host_permitted` と
/// 同じ規則。片方を変えるならもう片方も変えること):
/// - `example.com`   … 完全一致
/// - `*.example.com` … サブドメイン(1 段以上)。apex は別に書く
/// - `*`             … どこでも。開発用の面だけが使う値で、審査では旗になる
///
/// 大文字小文字は区別しない。空のホスト(`https://` だけ等)は常に不許可。
bool fetchHostPermitted(String host, Set<String> patterns) {
  final h = host.trim().toLowerCase();
  if (h.isEmpty) return false;
  for (final raw in patterns) {
    final p = raw.trim().toLowerCase();
    if (p == '*') return true;
    if (p.startsWith('*.')) {
      final suffix = p.substring(2);
      if (h.length > suffix.length + 1 && h.endsWith('.$suffix')) return true;
    } else if (h == p) {
      return true;
    }
  }
  return false;
}

/// Web カラム (契約 v0.27 §2.15) で開いてよい URL か。`https` で、ホストが [patterns](`web.hosts`)にあること。
/// `*`(どこでも)は Web カラムでは効かない(`net.fetch` の開発用の `*` とは違う)。ユーザー名・パスワードの入った URL も断る。
/// 開いてよければ正規化した [Uri]、だめなら null。
Uri? webUrlPermitted(String raw, Set<String> patterns) {
  final u = Uri.tryParse(raw.trim());
  if (u == null || !u.isScheme('https') || u.host.isEmpty || u.userInfo.isNotEmpty) return null;
  final narrowed = {for (final p in patterns) if (p.trim() != '*') p};
  return fetchHostPermitted(u.host, narrowed) ? u : null;
}

class _HostFnError implements Exception {
  _HostFnError(this.code, this.message);
  final String code;
  final String message;
}
