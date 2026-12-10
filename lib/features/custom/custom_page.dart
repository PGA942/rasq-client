import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rrl_core/rrl_core.dart';
import 'package:rrl_renderer/rrl_renderer.dart';

import '../../app/providers.dart';
import '../../app/rasq_links.dart';
import '../../app/router.dart';
import '../../backend/orgate_client.dart' show centralBaseUrlProvider;
import '../../backend/rasq_account.dart';
import '../../backend/redact.dart';
import '../../l10n/l10n.dart';
import '../../shell/headers.dart';
import '../../shell/third_column.dart' show fowColumnOf;
import '../child_safe/child_gate.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../child_safe/child_safe_screens.dart' show ChildSafeBlockedView;
import '../plugins/pro_media_editor_screen.dart' show SvgPaintOpener, openSvgPaintEditor;
import '../plugins/svgz.dart';
import '../plugins/slot_plugins.dart';
import '../store/rasqpkg.dart';
import '../store/store_models.dart';
import '../store/store_providers.dart';
import '../trend/example_match.dart' show pluginExamplePieces;
import 'custom_client.dart';
import 'custom_invite.dart';
import 'custom_models.dart';

/// カスタムプラグイン(ページ型、契約 v0.18 §2.13、D-357)を開く引数。ルート `/custom/<pluginId>?surface=&session=&room=&profile=`。
@immutable
class CustomPageArgs {
  const CustomPageArgs({required this.pluginId, this.version, this.surface = PluginPageDecl.surfacePage, this.sessionId, this.roomId, this.profileHandle, this.profileAccountId, this.context = const {}, this.package, this.packageSource});
  final String pluginId;
  final String? version;
  final String surface;
  final String? sessionId;
  final String? roomId;
  final String? profileHandle;
  final String? profileAccountId;

  /// `page.open` の `context` に足すもの(ルートには載せない)。Swing (D-377) は `{swingId, data, author}`。
  final Map<String, Object?> context;

  /// 未審査のプラグインを入れ物から動かす (D-379: Swing)。あれば、入っているかに関係なく同意のうえ一時的に動かす。
  final Future<Uint8List> Function()? package;

  /// そのときの登録元(`swing:<swingId>` = 制限モード + GPU)。
  final String? packageSource;

  Map<String, String> get query => {
        'version': ?version,
        if (surface != PluginPageDecl.surfacePage) 'surface': surface,
        'session': ?sessionId,
        'room': ?roomId,
        'profile': ?profileHandle,
        'profileId': ?profileAccountId,
      };

  factory CustomPageArgs.fromState(String pluginId, Map<String, String> q) => CustomPageArgs(
        pluginId: pluginId,
        version: q['version'],
        surface: q['surface'] ?? PluginPageDecl.surfacePage,
        sessionId: q['session'],
        roomId: q['room'],
        profileHandle: q['profile'],
        profileAccountId: q['profileId'],
      );

  CustomPageArgs withSession(String id) => CustomPageArgs(pluginId: pluginId, version: version, surface: surface, sessionId: id, roomId: roomId, profileHandle: profileHandle, profileAccountId: profileAccountId);
}

/// `media.editor.open` の `svg` の上限(契約 v0.22: 64 KiB。超えたら白紙から)。
const customEditorMaxSvgBytes = 64 * 1024;

/// `aspect` = `"<w>:<h>"`(1〜16 の整数)。外れたら `3:4`。
String normalizeEditorAspect(Object? aspect) {
  final m = aspect is String ? RegExp(r'^(\d{1,2}):(\d{1,2})$').firstMatch(aspect) : null;
  final w = int.tryParse(m?.group(1) ?? ''), h = int.tryParse(m?.group(2) ?? '');
  if (w == null || h == null || w < 1 || w > 16 || h < 1 || h > 16) return '3:4';
  return '$w:$h';
}

/// [blocked] = チャイルドセーフで保護者が止めている(D-451。理由は [CustomPageController.error])。
enum CustomPagePhase { resolving, needsConsent, needsInstall, loading, ready, failed, blocked }

/// 共有ページの welcome を混雑で断られたときのやり直し(Central S-116 の #12)。1 → 2 → 4 → 8 秒(それぞれ半分までの揺らぎを足す)
/// 空けて 4 回まで。それでも入れなければ「混雑」で諦める(合わせて 15〜23 秒ほど)。
const customBusyFirstDelay = Duration(seconds: 1);
const customBusyRetries = 4;

/// welcome を混雑で断られた(やり直しても入れなかった)。
class _CustomBusy implements Exception {
  const _CustomBusy();
  @override
  String toString() => appL10n.customPageBusy;
}

/// 失敗の 1 行: `StateError` は「Bad state: 」を付けずに理由の文だけ。
String _failureText(Object e) => e is StateError ? e.message : '$e';

/// 端末に登録済みのページ型プラグイン(ストアから入れた / サイドロード)。[version] があればその版を優先。
SlotPlugin? registeredPagePlugin(List<SlotPlugin> all, String pluginId, {String? version}) {
  final mine = [for (final p in all) if (p.has(SlotIds.page) && (p.id == pluginId || p.storePluginId == pluginId)) p];
  if (mine.isEmpty) return null;
  return mine.where((p) => version != null && p.storeVersion == version).firstOrNull ?? mine.last;
}

/// 開いているページ 1 つ: プラグインを用意し(登録済み、なければ同意のうえ一時的に)、共有セッションがあれば WS に入り、
/// `page.open` → 描画。`page.render` / `shared.*` を受け、サーバーの変化を `page.event` で渡す。
class CustomPageController extends ChangeNotifier implements PluginPageSink {
  CustomPageController(this.container, this.args, {this.size = const Size(400, 700)});
  final ProviderContainer container;
  final CustomPageArgs args;
  Size size;

  CustomPagePhase phase = CustomPagePhase.resolving;
  String? error;
  RrlNode? root;
  String? title;
  SlotPlugin? plugin;
  bool temporary = false;
  StorePluginDetail? detail;

  CustomSession? session;
  final vars = <String, CustomVar>{};
  final participants = <CustomParticipant>[];
  CustomParticipant? me;

  /// サーバーが決めた役割(welcome の `me.role`。ルームのオーナー / モデレーターも owner、S-048)。
  String? role;

  /// セッションが閉じられた(ページは最後の表示のまま)。
  String? closedReason;

  /// サーバーの断り(一時的な案内)。
  String? notice;

  CustomConnection? _conn;
  StreamSubscription<Map<String, Object?>>? _sub;

  /// Central の時計との差(welcome の `now` − 端末の時刻、ミリ秒。契約 v0.22 / D-465)。
  int _clockOffset = 0;

  /// いまの時刻(エポックミリ秒)。wasm は `SystemTime::now` でトラップするので、`page.open` / `page.event` / RRL のイベントに載せる。
  /// 共有セッションに入っていれば Central の時計に合わせる(期限 `expiresAt` と比べられるように)。
  int get nowMs => DateTime.now().millisecondsSinceEpoch + _clockOffset;

  /// やり直すまでの待ち方(テストで差し替える)。
  Future<void> Function(Duration) delay = Future<void>.delayed;
  final _random = math.Random();

  /// `media.editor.open` の開き方(画面が渡す。無ければ開けない = `editCancelled`)。
  SvgPaintOpener? editorOpener;
  VoidCallback? _closeEditor;
  int _editorSeq = 0;
  late final String token = 'page-${args.pluginId}-${DateTime.now().microsecondsSinceEpoch}';
  bool _disposed = false;
  ProviderSubscription<ChildGate>? _gateSub;

  SlotPluginsNotifier get _slots => container.read(slotPluginsProvider.notifier);
  ChildGate get _gate => container.read(childGateProvider);

  /// 一時的に動かす前の関所 (D-451): ゲストのコードを動かす前は、ストアの説明(名前 / 説明)で確かめる。中身が分からなければ null。
  List<String>? get _detailPieces => detail == null ? null : pluginExamplePieces(name: detail!.name, description: detail!.description, slots: const [SlotIds.page]);

  /// 保護者が止めた (D-451): ページを閉じ(`page.close`)、一時的なものは捨て、共有セッションから抜けて、理由を出す。
  void _block(String reason) {
    final p = plugin;
    if (p != null) {
      _slots.pageClose(p, token, reason: 'childSafe');
      if (temporary) _slots.disposeTemporary(p);
    }
    plugin = null;
    temporary = false;
    _sub?.cancel();
    _sub = null;
    _conn?.close();
    _conn = null;
    _set(() {
      phase = CustomPagePhase.blocked;
      error = reason;
      root = null;
    });
  }

  /// 開いている間に保護者の制限が変わったら、確かめ直す (D-451)。
  void _watchGate() {
    _gateSub ??= container.listen<ChildGate>(childGateProvider, (_, gate) {
      if (_disposed || phase == CustomPagePhase.blocked) return;
      final p = plugin;
      final reason = p != null ? _slots.pageBlockReason(p) : gate.pluginPageBlockReason(args.pluginId, text: _detailPieces);
      if (reason != null) _block(reason);
    });
  }
  PluginPageDecl? get decl => plugin?.manifest.page;

  @override
  bool get hasSession => session != null && closedReason == null && _conn != null;

  void _set(void Function() f) {
    if (_disposed) return;
    f();
    notifyListeners();
  }

  Future<void> start() async {
    _watchGate();
    var p = registeredPagePlugin(container.read(slotPluginsProvider), args.pluginId, version: args.version);
    // インストール済みなのに起動直後でまだ登録が済んでいない。少し待つ。
    if (p == null && container.read(installedPluginsProvider).any((x) => x.id == args.pluginId)) {
      for (var i = 0; i < 30 && p == null && !_disposed; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        p = registeredPagePlugin(container.read(slotPluginsProvider), args.pluginId, version: args.version);
      }
    }
    if (_disposed) return;
    // 未審査の入れ物 (D-379): 入っているものは使わず、同意のうえ入れ物のものを一時的に動かす。
    // チャイルドセーフ (D-451): 同意を聞く前に止める(中身はまだ分からないので id で)。
    if (args.package != null) {
      if (_gate.pluginPageBlockReason(args.pluginId) case final blocked?) return _block(blocked);
      _set(() => phase = CustomPagePhase.needsConsent);
      return;
    }
    if (p != null) {
      // 入れているもの: 保護者が許したものだけ(スロットの一覧 [slotPluginsForProvider] と同じ規則)。
      if (_slots.pageBlockReason(p) case final blocked?) return _block(blocked);
      plugin = p;
      return _open();
    }
    try {
      detail = await container.read(storeClientProvider).plugin(args.pluginId);
    } catch (_) {}
    if (_disposed) return;
    // 一時的に動かす前 (D-451): ストアの説明で確かめる(止めているものは同意も聞かない)。
    if (args.sessionId != null) {
      if (_gate.pluginPageBlockReason(args.pluginId, text: _detailPieces) case final blocked?) return _block(blocked);
    }
    // 共有セッションの参加者はインストールせずに使える(同意のうえ一時的に)。それ以外はインストールしてから。
    _set(() => phase = args.sessionId != null ? CustomPagePhase.needsConsent : CustomPagePhase.needsInstall);
  }

  /// 同意 → ストアから(セッション経由で)取り、登録簿に入れずに動かす。
  Future<void> acceptTemporary() async {
    final sessionId = args.sessionId;
    final package = args.package;
    if (sessionId == null && package == null) return;
    // 同意のあいだに保護者が止めたかもしれない (D-451): 取りに行く前にもう 1 度。
    if (_gate.pluginPageBlockReason(args.pluginId, text: package == null ? _detailPieces : null) case final blocked?) return _block(blocked);
    _set(() => phase = CustomPagePhase.loading);
    String? childBlocked;
    try {
      final bytes = package != null ? await package() : await container.read(storeClientProvider).sessionPackage(args.pluginId, sessionId!, version: args.version);
      final source = package != null ? (args.packageSource ?? 'swing:${args.pluginId}') : storeSlotSource(args.pluginId, args.version ?? detail?.version ?? '0.0.0');
      // ゲストのコードを動かす前(配布物の目次の id)と、宣言どおりに起動し直す前(名乗った id と中身)に関所を通す (D-451)。
      final p = await _slots.register(source, bytes: bytes, persist: false, temporary: true, admit: (id, text) => childBlocked ??= container.read(childGateProvider).pluginPageBlockReason(id, text: text));
      if (_disposed) {
        if (p != null) _slots.disposeTemporary(p);
        return;
      }
      if (childBlocked case final blocked?) return _block(blocked);
      if (p == null) throw StateError(container.read(slotPluginsNoticeProvider) ?? appL10n.customPageLoadFailed);
      if (!p.has(SlotIds.page)) {
        _slots.disposeTemporary(p);
        throw StateError(appL10n.customPageNotPagePlugin(p.manifest.name));
      }
      plugin = p;
      temporary = true;
      await _open();
    } catch (e) {
      _set(() {
        phase = CustomPagePhase.failed;
        error = _failureText(e);
      });
    }
  }

  Future<void> _open() async {
    final p = plugin!;
    // 入れているもの / 一時的なもの、どちらもここを通る (D-451)。
    if (_slots.pageBlockReason(p) case final blocked?) return _block(blocked);
    _set(() => phase = CustomPagePhase.loading);
    final account = container.read(orgateAccountProvider).value;
    me = account == null ? const CustomParticipant(accountId: 'me', handle: 'me', displayName: 'あなた') : CustomParticipant(accountId: account.id, handle: account.handle, displayName: account.displayName); // l10n-ignore(プラグインへ渡す自分の表示名の既定)
    final sessionId = args.sessionId;
    if (sessionId != null) {
      if (p.manifest.page?.isShared != true) {
        _set(() {
          phase = CustomPagePhase.failed;
          error = appL10n.customPageSoloPlugin(p.manifest.name);
        });
        return;
      }
      try {
        await _enter(sessionId, p);
      } catch (e) {
        _leave();
        _set(() {
          phase = CustomPagePhase.failed;
          error = appL10n.customPageJoinFailed(redactSecrets(_failureText(e)));
        });
        return;
      }
    }
    if (_disposed || plugin == null) return; // 入るあいだに止められた / 閉じた
    final r = await _slots.pageOpen(p, token: token, sink: this, args: _openArgs());
    if (plugin == null || phase == CustomPagePhase.blocked) return; // 開くあいだに保護者が止めた
    if (_slots.pageBlockReason(p) case final blocked?) return _block(blocked);
    _set(() {
      if (r.error != null || r.root == null) {
        phase = CustomPagePhase.failed;
        error = r.error ?? appL10n.customPageNoPage;
      } else {
        phase = CustomPagePhase.ready;
        root = r.root;
        title = r.title;
      }
    });
  }

  /// `page.open` の args(token は口が足す)。
  Map<String, Object?> _openArgs() => {
        'surface': args.surface,
        'context': {'roomId': ?args.roomId, 'profileHandle': ?args.profileHandle, 'profileAccountId': ?args.profileAccountId, ...args.context},
        'me': me!.toJson(),
        if (session != null) 'session': _sessionJson(),
        'size': {'width': size.width.round(), 'height': size.height.round()},
        'now': nowMs,
        // v0.23 (D-472): このホストが話す契約の版(プラグインが svgz の画像を描けるかを見分ける)。
        'contract': rasqHostContract,
      };

  /// 開き直しているところ(重ねて呼ばない)。
  Future<void>? _reopening;

  /// 同じプラグインのページを後から開かれていたら(このページはもうプラグインに覚えられていない)、同じ token で
  /// `page.open` し直す (D-468)。セッションの値は手元に持っているので、そのときの値で描き直す。
  /// 呼ぶのは、このページがまた触られたとき([onRrlEvent])と、また見えたとき(画面が呼ぶ)。
  Future<void> reopenIfSuperseded() {
    final p = plugin;
    if (_disposed || p == null || phase != CustomPagePhase.ready || me == null || _slots.isCurrentPage(p, token)) return Future.value();
    return _reopening ??= () async {
      try {
        final r = await _slots.pageOpen(p, token: token, sink: this, args: _openArgs());
        if (_disposed || plugin != p || phase != CustomPagePhase.ready) return;
        if (r.root != null) render(r.root!, r.title);
      } finally {
        _reopening = null;
      }
    }();
  }

  Map<String, Object?> _sessionJson() => {
        'id': session!.id,
        'scope': session!.scope,
        'role': role ?? (session!.ownerAccountId != null && session!.ownerAccountId == me?.accountId ? 'owner' : 'member'),
        // v0.22: 持ち主だけが書ける設定(`@<ownerAccountId>.…`)を参加者が引けるように。
        'ownerAccountId': ?session!.ownerAccountId,
        'participants': [for (final x in participants) x.toJson()],
        'vars': {for (final e in vars.entries) e.key: e.value.toJson()},
      };

  /// セッションが [p] のものか (セキュリティ確認 2026-10-09 の [2])。Central はこのユーザーが入れるかだけを見ていて、
  /// ホストがどのプラグインを動かしているかは知らない。ストアの id(サイドロードは名乗った id)で比べる。
  static bool sessionBelongsTo(CustomSession s, SlotPlugin p) => s.pluginId.isNotEmpty && s.pluginId == (p.storePluginId ?? p.id);

  /// WS を切る(受け取った値はそのまま)。
  void _disconnect() {
    _sub?.cancel();
    _sub = null;
    _conn?.close();
    _conn = null;
  }

  /// 共有セッションから抜け、受け取ったものを捨てる(プラグインへは渡さない)。
  void _leave() {
    _disconnect();
    session = null;
    role = null;
    vars.clear();
    participants.clear();
  }

  /// [_join] し、welcome を混雑で断られたら(Central S-116 の #12)間を空けてやり直す。[customBusyRetries] 回やり直しても
  /// 断られたら [_CustomBusy]。待つあいだに閉じた / 止められたら、何もせずに戻る(呼んだ側が確かめる)。
  Future<void> _enter(String sessionId, SlotPlugin p) async {
    for (var attempt = 0;; attempt++) {
      try {
        return await _join(sessionId, p);
      } on _CustomBusy {
        _disconnect();
        if (attempt >= customBusyRetries) rethrow;
      }
      final wait = customBusyFirstDelay * (1 << attempt);
      await delay(wait + wait * (_random.nextDouble() / 2));
      if (_disposed || plugin != p) return;
    }
  }

  /// [p] のセッションに入る。welcome のセッションが別のプラグインのものなら、`page.open` と共有の口
  /// ([shared]) の前に閉じて失敗にする(参加者 / 値はプラグインへ渡さない)。
  Future<void> _join(String sessionId, SlotPlugin p) async {
    final client = container.read(customSessionClientProvider);
    final conn = await client.connect(sessionId);
    _conn = conn;
    final welcome = Completer<void>();
    var busy = false;
    _sub = conn.messages.listen((m) {
      // 混んでいて断られた(このあとサーバーが閉じる)。切れたことにはせず、やり直す側へ返す。
      if (!welcome.isCompleted && m['type'] == 'error' && isCustomServerBusy(m['message'])) {
        busy = true;
        welcome.completeError(const _CustomBusy());
        return;
      }
      if (m['type'] == 'welcome') {
        final s = m['session'];
        final next = s is Map ? CustomSession.fromJson(s.cast<String, Object?>()) : null;
        if (next == null || !sessionBelongsTo(next, p)) {
          // 別のプラグインのセッション(または名乗りが無い): 値を受け取らずに抜ける。開いた後に来ても同じ。
          if (!welcome.isCompleted) {
            welcome.completeError(StateError(appL10n.customPageWrongSession(p.manifest.name)));
          } else if (_conn == conn) {
            _leave();
            _set(() => notice = appL10n.customPageLeftWrongSession(p.manifest.name));
          }
          return;
        }
        session = next;
        if (m['now'] case final num n) _clockOffset = n.toInt() - DateTime.now().millisecondsSinceEpoch;
        if (m['me'] is Map) {
          me = CustomParticipant.fromJson((m['me'] as Map).cast<String, Object?>());
          role = (m['me'] as Map)['role'] as String?;
        }
        participants
          ..clear()
          ..addAll([for (final x in (m['participants'] as List? ?? const [])) if (x is Map) CustomParticipant.fromJson(x.cast<String, Object?>())]);
        vars
          ..clear()
          ..addAll({for (final e in ((m['vars'] as Map?) ?? const {}).entries) '${e.key}': CustomVar.fromJson((e.value as Map).cast<String, Object?>())});
        if (!welcome.isCompleted) welcome.complete();
        notifyListeners();
        return;
      }
      _onMessage(m);
    }, onError: (Object e) {
      if (busy) return;
      if (!welcome.isCompleted) welcome.completeError(e);
      _set(() => notice = appL10n.customPageDisconnectedWithError(redactSecrets(_failureText(e))));
    }, onDone: () {
      if (busy) return;
      if (!welcome.isCompleted) welcome.completeError(StateError(appL10n.customPageDisconnected));
      if (closedReason == null) _set(() => notice = appL10n.customPageDisconnected);
    });
    await welcome.future.timeout(const Duration(seconds: 10));
  }

  void _event(Map<String, Object?> e) {
    final p = plugin;
    if (p != null && phase == CustomPagePhase.ready) _slots.pageEvent(p, token, {...e, 'now': nowMs});
  }

  void _onMessage(Map<String, Object?> m) {
    switch (m['type']) {
      case 'var':
        final key = '${m['key']}';
        final rev = (m['rev'] as num?)?.toInt() ?? 0;
        final expiresAt = (m['expiresAt'] as num?)?.toInt();
        if (m['value'] == null) {
          vars.remove(key);
        } else {
          vars[key] = CustomVar(value: m['value'], rev: rev, by: m['by'] as String?, expiresAt: expiresAt);
        }
        // v0.22: 期限と、書いた人が消したのでないときの理由(expired / evicted / removedByOwner)。
        _event({'type': 'var', 'key': key, 'value': m['value'], 'rev': rev, 'by': m['by'], 'expiresAt': ?expiresAt, 'reason': ?(m['reason'] as String?)});
      case 'call':
        _event({'type': 'call', 'fn': m['fn'], 'args': m['args'], 'from': m['from']});
      case 'joined':
        final x = m['participant'];
        if (x is Map) {
          final who = CustomParticipant.fromJson(x.cast<String, Object?>());
          participants
            ..removeWhere((e) => e.accountId == who.accountId)
            ..add(who);
          _event({'type': 'joined', 'participant': who.toJson()});
        }
      case 'left':
        participants.removeWhere((e) => e.accountId == m['accountId']);
        _event({'type': 'left', 'accountId': m['accountId']});
      case 'conflict':
        final key = '${m['key']}';
        final rev = (m['rev'] as num?)?.toInt() ?? 0;
        if (m['value'] != null) vars[key] = CustomVar(value: m['value'], rev: rev);
        _event({'type': 'conflict', 'key': key, 'value': m['value'], 'rev': rev});
      case 'closed':
        // モデレーターを外されて切られた: セッションは続いているので、閉じたことにせずに入り直す。
        if (m['reason'] == 'moderator_removed') {
          unawaited(_rejoin());
          return;
        }
        closedReason = '${m['reason'] ?? 'closed'}';
        _event({'type': 'closed', 'reason': closedReason});
      case 'error':
        notice = '${m['message'] ?? appL10n.customPageError}';
      default:
        return;
    }
    notifyListeners();
  }

  /// 入り直しているところ(重ねて呼ばない)。
  bool _rejoining = false;

  /// ルームのモデレーターを外されて切られた(Central S-116 の #6: `closed {reason: "moderator_removed"}`)。
  /// 古い立場(owner)はすぐ捨て、つなぎ直していまの立場で入り直し、同じ token で `page.open` し直す(`session.role` が変わる)。
  /// エラーにはしない。入れなければ(ルームにいない = 403 など)、そこで閉じたことにして理由を出す。
  Future<void> _rejoin() async {
    final p = plugin;
    final id = session?.id ?? args.sessionId;
    if (_rejoining || p == null || id == null) return;
    _rejoining = true;
    _disconnect();
    _set(() => role = null);
    try {
      try {
        await _enter(id, p);
      } catch (e) {
        if (_disposed || plugin != p) return;
        _disconnect();
        _set(() {
          closedReason = 'moderator_removed';
          notice = appL10n.customPageJoinFailed(redactSecrets(_failureText(e)));
        });
        _event({'type': 'closed', 'reason': closedReason});
        return;
      }
      if (_disposed || plugin != p || phase != CustomPagePhase.ready) return;
      final r = await _slots.pageOpen(p, token: token, sink: this, args: _openArgs());
      if (_disposed || plugin != p || phase != CustomPagePhase.ready) return;
      if (r.root != null) render(r.root!, r.title);
    } finally {
      _rejoining = false;
    }
  }

  // ── PluginPageSink ──

  /// `page.end` の受け手(Swing の画面が次へ進む、D-377)。
  VoidCallback? onEnd;

  @override
  void end() => onEnd?.call();

  /// Swing の「全画面から縮小」(v0.19): ページを止める / 戻す。
  void pause() => _event({'type': 'paused'});
  void resume() => _event({'type': 'resumed'});

  @override
  void render(RrlNode root, String? title) => _set(() {
        this.root = root;
        if (title != null) this.title = title;
      });

  @override
  void shared(String fn, Map<String, Object?> a) {
    final conn = _conn;
    // 確かめたセッション(このプラグインのもの)に入っているときだけ (セキュリティ確認 2026-10-09 の [2])。
    if (conn == null || session == null) return;
    switch (fn) {
      case 'shared.set':
        conn.send({'type': 'set', 'key': a['key'], 'value': a['value'], if (a['ifRev'] is num) 'ifRev': a['ifRev'], if (a['ttl'] is num) 'ttl': (a['ttl'] as num).toInt()});
      case 'shared.op':
        conn.send({'type': 'op', 'key': a['key'], 'op': a['op'], 'value': a['value'], if (a['ttl'] is num) 'ttl': (a['ttl'] as num).toInt()});
      case 'shared.call':
        conn.send({'type': 'call', 'fn': a['fn'], 'args': a['args']});
    }
  }

  /// `media.editor.open`(v0.22、D-465): メディア編集画面を SVG モードで開き、保存で `edited {svg, width, height}`、
  /// 閉じたら `editCancelled`。開いている間の 2 度目は前のものを閉じて(それには `editCancelled`)開き直す。
  /// v0.23 (D-472): `edited` に zstd で縮めた `svgz`(標準の base64)と `svgzEncoding: "zstd"` も付ける。`svg` は
  /// `data:image/svg+xml;zstd;base64,…` も受ける(続きから描く。展開は編集画面の [SvgLite])。
  @override
  void mediaEditor(Map<String, Object?> a) {
    final open = editorOpener;
    if (_disposed || plugin == null || phase != CustomPagePhase.ready) return;
    final svgArg = a['svg'];
    final svg = svgArg is String && utf8.encode(svgArg).length <= customEditorMaxSvgBytes ? svgArg : null;
    if (open == null || (a['format'] != null && a['format'] != 'svg')) {
      _event({'type': 'editCancelled'});
      return;
    }
    _closeEditor?.call();
    final seq = ++_editorSeq;
    final h = open(aspect: normalizeEditorAspect(a['aspect']), svg: svg, title: a['title'] is String ? a['title'] as String : null);
    _closeEditor = h.close;
    unawaited(h.result.then((r) {
      if (seq == _editorSeq) _closeEditor = null;
      if (_disposed) return;
      if (r == null) return _event({'type': 'editCancelled'});
      final svgz = encodeSvgz(r.svg, container.read(svgzCompressProvider));
      _event({'type': 'edited', 'svg': r.svg, 'width': r.width, 'height': r.height, 'svgz': ?svgz, if (svgz != null) 'svgzEncoding': svgzEncoding});
    }));
  }

  /// RRL のイベント → プラグインの関数(`{token, nodeId, kind, now, ...payload}`)。
  void onRrlEvent(String nodeId, String kind, {String? fn, Map<String, Object?> payload = const {}}) {
    final p = plugin;
    if (p == null || fn == null) return;
    // 保護者が止めたプラグインには渡さない (D-451)。
    if (_slots.pageBlockReason(p) case final blocked?) return _block(blocked);
    // 後から同じプラグインのページを開かれていたら、開き直してから渡す (D-468。古い token の出来事はプラグインが捨てる)。
    if (!_slots.isCurrentPage(p, token)) {
      unawaited(reopenIfSuperseded().then((_) {
        if (!_disposed && plugin == p) p.value(fn, {'token': token, 'nodeId': nodeId, 'kind': kind, 'now': nowMs, ...payload});
      }));
      return;
    }
    p.value(fn, {'token': token, 'nodeId': nodeId, 'kind': kind, 'now': nowMs, ...payload});
  }

  void resized(Size next) {
    if ((next.width - size.width).abs() < 1 && (next.height - size.height).abs() < 1) return;
    size = next;
    _event({'type': 'resized', 'size': {'width': next.width.round(), 'height': next.height.round()}});
  }

  void dismissNotice() => _set(() => notice = null);

  @override
  void dispose() {
    _disposed = true;
    _gateSub?.close();
    // ページを閉じたら編集画面も閉じる(結果はもう渡さない)。
    _closeEditor?.call();
    _closeEditor = null;
    final p = plugin;
    if (p != null) {
      _slots.pageClose(p, token);
      if (temporary) _slots.disposeTemporary(p);
    }
    _sub?.cancel();
    _conn?.close();
    super.dispose();
  }
}

/// カスタムプラグインのページ (D-357)。ヘッダー(名前・参加者・…)と戻るはホスト、中身はプラグインの RRL。
class CustomPageScreen extends ConsumerStatefulWidget {
  const CustomPageScreen({super.key, required this.args, this.onPreviewSettled});
  final CustomPageArgs args;
  final VoidCallback? onPreviewSettled;

  @override
  ConsumerState<CustomPageScreen> createState() => _CustomPageScreenState();
}

class _CustomPageScreenState extends ConsumerState<CustomPageScreen> {
  CustomPageController? _c;

  /// このページの画面がいちばん上にある(戻ってきたかを見る、D-468)。
  bool _routeCurrent = true;
  bool _previewSettled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 上に重ねた画面(同じプラグインの Swing など)から戻ってきたら、後から開かれたページに取られていれば開き直す (D-468)。
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    final back = current && !_routeCurrent;
    _routeCurrent = current;
    if (_c != null) {
      if (back) unawaited(_c!.reopenIfSuperseded());
      return;
    }
    final size = MediaQuery.sizeOf(context);
    _c = CustomPageController(ProviderScope.containerOf(context), widget.args, size: size)
      ..addListener(_changed)
      // 落書き (D-465): 広い画面は隣のカラム、狭い画面は全画面で開く。
      ..editorOpener = ({required aspect, svg, title}) => openSvgPaintEditor(context, aspect: aspect, svg: svg, title: title);
    unawaited(_c!.start());
    _reportPreview();
  }

  void _changed() {
    if (mounted) {
      setState(() {});
      _reportPreview();
    }
  }

  void _reportPreview() {
    final callback = widget.onPreviewSettled;
    final phase = _c!.phase;
    if (callback == null || _previewSettled || phase == CustomPagePhase.loading || phase == CustomPagePhase.resolving) return;
    _previewSettled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) callback();
    });
  }

  @override
  void dispose() {
    _c?.removeListener(_changed);
    _c?.dispose();
    super.dispose();
  }

  Future<void> _menu(BuildContext anchorCtx) async {
    final c = _c!;
    final s = c.session;
    final d = c.decl;
    final box = anchorCtx.findRenderObject() as RenderBox?;
    final anchor = box == null ? const Rect.fromLTWH(0, 0, 1, 1) : box.localToGlobal(Offset.zero) & box.size;
    final isOwner = s != null && (c.role == 'owner' || (s.ownerAccountId != null && s.ownerAccountId == c.me?.accountId));
    // 招待 (D-424): Swing で送る。セッションが無ければ Swing のセッションを作り、link / profile のセッションならそこへ招く
    // (ルーム / Swing のセッションはそこにいる人だけのもの)。
    final invitable = d != null && d.isShared && !c.temporary && c.plugin?.storePluginId != null && (s == null || s.scopeKind == 'link' || s.scopeKind == 'profile');
    final l10n = context.l10n;
    final pick = await ref.read(overlayManagerProvider).showDropdown<String>(id: 'custom.page.menu', anchor: anchor, tetherAnchorChild: const Icon(Icons.more_horiz, size: 22), items: [
      if (invitable) RasqDropdownItem(l10n.customPageMenuInvite, 'invite'),
      if (s?.inviteCode != null) RasqDropdownItem(l10n.customPageMenuCopyCode, 'copy'),
      // 招待リンク (D-456): Central のページから Web クライアント / アプリで開ける。
      if (s?.inviteCode != null && ref.read(centralBaseUrlProvider) != null) RasqDropdownItem(l10n.customPageMenuCopyLink, 'copyLink'),
      if (s != null) RasqDropdownItem(l10n.customPageMenuParticipants(c.participants.length), 'people'),
      if (isOwner) RasqDropdownItem(l10n.customPageMenuCloseSession, 'close', destructive: true),
      RasqDropdownItem(l10n.customPageViewInStore, 'store'),
    ]);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    switch (pick) {
      case 'invite':
        final name = c.title ?? d?.title ?? c.plugin?.manifest.name ?? widget.args.pluginId;
        final swing = await showCustomSwingInvite(ref, pluginId: widget.args.pluginId, title: name, version: c.plugin?.storeVersion, sessionId: s?.id, column: fowColumnOf(context));
        if (swing == null || !mounted) return;
        final n = swing.notified ?? 0;
        messenger?.showSnackBar(SnackBar(content: Text(n > 0 ? l10n.customInvitedBySwingNotified(n) : l10n.customInvitedBySwing)));
        // Swing のセッションを作ったら、自分もそこに入り直す(見た人と同じページ)。
        final joined = swing.plugin?.sessionId;
        if (s == null && joined != null) context.pushReplacement(Routes.customPage(widget.args.pluginId, widget.args.withSession(joined).query));
      case 'copy':
        await Clipboard.setData(ClipboardData(text: s!.inviteCode!));
        messenger?.showSnackBar(SnackBar(content: Text(l10n.customPageCodeCopied(s.inviteCode!))));
      case 'copyLink':
        final central = ref.read(centralBaseUrlProvider);
        if (central == null) return;
        await Clipboard.setData(ClipboardData(text: centralCustomInviteUrl(central, s!.inviteCode!)));
        messenger?.showSnackBar(SnackBar(content: Text(l10n.customPageLinkCopied)));
      case 'people':
        await ref.read(overlayManagerProvider).showAlert(
              id: 'custom.page.people',
              title: l10n.customPageParticipants,
              message: [for (final p in c.participants) '${p.displayName ?? p.handle} (@${p.handle})'].join('\n'),
              confirmText: l10n.customClose,
            );
      case 'close':
        final ok = await ref.read(overlayManagerProvider).showAlert(id: 'custom.page.closeConfirm', title: l10n.customPageCloseConfirmTitle, message: l10n.customPageCloseConfirmMessage, confirmText: l10n.customClose, cancelText: l10n.customCancel, destructive: true);
        if (ok) {
          try {
            await ref.read(customSessionClientProvider).close(s!.id);
          } catch (e) {
            messenger?.showSnackBar(SnackBar(content: Text(l10n.customPageCloseFailed('$e'))));
          }
        }
      case 'store':
        if (mounted) context.push(Routes.storePlugin(widget.args.pluginId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c!;
    final scheme = Theme.of(context).colorScheme;
    final name = c.title ?? c.decl?.title ?? c.plugin?.manifest.name ?? c.detail?.name ?? widget.args.pluginId;
    return Scaffold(
      appBar: RasqPageHeader(
        title: name,
        showMore: false,
        actions: [
          if (c.session != null)
            Padding(
              padding: const EdgeInsets.only(right: RasqSpacing.xs),
              child: Chip(
                key: const ValueKey('custom.page.participants'),
                avatar: const Icon(Icons.people_outline, size: 16),
                label: Text('${c.participants.length}'),
                visualDensity: VisualDensity.compact,
              ),
            ),
          if (widget.onPreviewSettled == null)
            Builder(builder: (bctx) => RasqIconButton(key: const ValueKey('custom.page.more'), icon: Icons.more_horiz, tooltip: context.l10n.customMenu, onPressed: () => _menu(bctx))),
        ],
      ),
      body: LayoutBuilder(builder: (ctx, box) {
        WidgetsBinding.instance.addPostFrameCallback((_) => c.resized(Size(box.maxWidth, box.maxHeight)));
        return Column(children: [
          if (c.closedReason != null)
            _Banner(key: const ValueKey('custom.page.closed'), icon: Icons.stop_circle_outlined, text: context.l10n.customPageClosedBanner, color: scheme.errorContainer),
          if (c.notice != null) _Banner(icon: Icons.info_outline, text: c.notice!, color: scheme.secondaryContainer, onClose: c.dismissNotice),
          Expanded(child: widget.onPreviewSettled == null
              ? _body(c, scheme)
              : ExcludeFocus(child: IgnorePointer(child: _body(c, scheme)))),
        ]);
      }),
    );
  }

  Widget _body(CustomPageController c, ColorScheme scheme) {
    switch (c.phase) {
      case CustomPagePhase.resolving || CustomPagePhase.loading:
        return const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5)));
      case CustomPagePhase.needsConsent:
        final d = c.detail;
        return ListView(padding: const EdgeInsets.all(RasqSpacing.page), children: [
          Text(d?.name ?? widget.args.pluginId, style: RasqTypography.title),
          const SizedBox(height: RasqSpacing.xs),
          Text(context.l10n.customPageConsentBody, style: RasqTypography.body.copyWith(color: scheme.onSurfaceVariant)),
          if (d != null && d.safety.permissions.isNotEmpty) ...[
            const SizedBox(height: RasqSpacing.md),
            Text(context.l10n.customPageConsentPermissions, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
            for (final p in d.safety.permissions) ListTile(dense: true, contentPadding: EdgeInsets.zero, leading: const Icon(Icons.shield_outlined, size: 18), title: Text(p.permission), subtitle: p.reason.isEmpty ? null : Text(p.reason)),
          ],
          const SizedBox(height: RasqSpacing.lg),
          FilledButton(key: const ValueKey('custom.consent.accept'), onPressed: c.acceptTemporary, child: Text(context.l10n.customPageConsentAccept)),
          TextButton(onPressed: () => context.pop(), child: Text(context.l10n.customPageConsentDecline)),
        ]);
      case CustomPagePhase.needsInstall:
        return RasqEmptyView(
          key: const ValueKey('custom.page.needsInstall'),
          title: context.l10n.customPageNotInstalled,
          hint: context.l10n.customPageNotInstalledHint,
          action: FilledButton(onPressed: () => context.push(Routes.storePlugin(widget.args.pluginId)), child: Text(context.l10n.customPageViewInStore)),
        );
      case CustomPagePhase.failed:
        return RasqEmptyView(key: const ValueKey('custom.page.failed'), title: context.l10n.customPageOpenFailed, hint: c.error);
      case CustomPagePhase.blocked:
        return ChildSafeBlockedView(message: c.error ?? childSafeBlockedText);
      case CustomPagePhase.ready:
        final p = c.plugin!;
        final controller = p.runtime.view;
        return SingleChildScrollView(
          key: const ValueKey('custom.page.body'),
          padding: const EdgeInsets.all(RasqSpacing.page),
          child: RrlRenderer(
            node: c.root!,
            host: RrlHost(
              instanceScope: controller.document?.scope ?? p.id,
              scope: RrlScope({}),
              geometry: controller.geometry,
              mediaPolicy: p.mediaPolicy,
              onEvent: c.onRrlEvent,
            ),
          ),
        );
    }
  }
}

class _Banner extends StatelessWidget {
  const _Banner({super.key, required this.icon, required this.text, required this.color, this.onClose});
  final IconData icon;
  final String text;
  final Color color;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.xs),
          child: Row(children: [
            RasqSkinIcon(icon, size: 18),
            const SizedBox(width: RasqSpacing.xs),
            Expanded(child: Text(text, style: RasqTypography.caption)),
            if (onClose != null) IconButton(icon: const Icon(Icons.close, size: 16), onPressed: onClose, visualDensity: VisualDensity.compact),
          ]),
        ),
      );
}
