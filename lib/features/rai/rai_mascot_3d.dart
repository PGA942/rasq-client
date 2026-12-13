// three_js の BufferAttribute / Object3D は dynamic 型の API なので、このファイルだけ dynamic 呼び出しを許す。
// ignore_for_file: avoid_dynamic_calls
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_angle/flutter_angle.dart' show AngleOptions, FlutterAngleTexture;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:three_js/three_js.dart' as three;

import '../../platform/web_gl_bindings.dart';
import 'rai_diagnostics.dart';
import 'rai_face.dart';
import 'rai_motion.dart';
import 'rai_pack.dart';
import 'rai_space.dart';

/// RAi の 3D 描画 (D-191): three_js(flutter_angle)で `assets/models/rai.glb` を透過背景に描き、
/// glb のクリップ(idle / run_* / accident)を [RaiMascot3dController] の計画どおりに再生する。
/// LLM の推論中は [RaiMascot3dController.paused] でミキサーを止める。
///
/// テスト(FLUTTER_TEST)と WebGL が使えない環境では、2D の painter に落ちる([raiMascot3dProvider])。
// Web 版 (D-300 → D-303 → D-304): three_js の土台 (flutter_angle) は、Web では `gles_bindings.js`(index.html で読み込む。
// `web/vendor/flutter_angle/`)の関数を呼ぶ。**読み込まれていないと最初のフレームが返らず、アプリごと起動しなくなる**ので、
// あるときだけ 3D、無ければ 2D([RaiMascot] の painter)。`Platform` は Web では触れないので、先に kIsWeb を見る。
//
// Android (D-516): 3D の土台 flutter_angle は Android では ANGLE(arm64-v8a だけ同梱)/ 端末の GLES を切り替えて使い、
// 実機で RAi が開かなくなった(初期化が失敗 / 止まると、three_js の読み込み中の表示 = 画面いっぱいの不透明な面が
// RAi のバーとホームの上に残る)。
// どの端末でも、3D が失敗したら [raiMascot3dFallbackProvider] に理由を残して 2D に切り替える。
//
// Android の 3D (D-520): 実機(Adreno 730)で ANGLE の初期化とテクスチャ(画面いっぱい 1078x2354)は通ったのに、20 秒たっても
// 準備が終わらなかった(Dart の例外のログも無し)。three_js の準備の流れを [RaiThreeJS] で段階ごとに記録し(`RAi diag [3d]: stage …`)、
// 例外はゾーンで拾って段階の名前付きで 2D に切り替える。直したこと: ①Android は ANGLE ではなく端末の GLES で描く
// (flutter_angle 0.4.2 の `EGL.eglMakeCurrent` は 1000 未満の EGLSurface を「壊れた値」とみなして 4x4 の pbuffer に差し替える。
// ANGLE の EGLSurface は小さな番号(実機のログで 0x2)なので、描画は pbuffer に行き、`eglSwapBuffers(0x2)` は current でない面で
// 失敗する = 一枚も出ない)。②Android のテクスチャの解像度を 1.5 倍までに(画面いっぱいなので DPR 2.75 だと 1078x2354)。
// ③glb の読み込み / 表情シートに段階ごとの待ち時間。表情シートは Android では準備を待たせない(後から貼る)。
// ④Android の「準備ができた」は最初の 1 枚を描けたとき(準備が終わっても描けなければ見張りで 2D)。
final raiMascot3dProvider = Provider<bool>((ref) => ref.watch(raiMascot3dSupportedProvider) && ref.watch(raiMascot3dFallbackProvider) == null);

/// この端末で 3D を使ってよいか(失敗の切り替えは含まない)。
final raiMascot3dSupportedProvider = Provider<bool>((ref) {
  if (kIsWeb) return webGlBindingsLoaded();
  return raiMascot3dAllowed(test: Platform.environment.containsKey('FLUTTER_TEST'));
});

/// 端末(Web 以外)で 3D を使うか。テストでは使わない。Android も 3D(ユーザー指定 2026-11-23。D-516 で既定を 2D にしていた。
/// 初期化に失敗したら [RaiMascot3dFallback] で 2D に落ちる)。「モーションの抑制」のときの 2D は描く側
/// ([raiMascotUses3d]、MediaQuery.disableAnimations)で決める。
bool raiMascot3dAllowed({required bool test}) => !test;

/// この場所で 3D の RAi を描くか: 使える端末で、モーションの抑制(アプリの設定 / 端末の設定)がオフのとき。
bool raiMascotUses3d(BuildContext context, bool supported) => supported && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

/// 3D の初期化が失敗したら理由を持つ (D-516)。null = 失敗していない。持っている間は 2D で描く(このセッションの間)。
class RaiMascot3dFallback extends Notifier<String?> {
  @override
  String? build() => null;

  void fail(String reason) {
    if (!ref.mounted || state != null) return;
    ref.read(raiDiagnosticsProvider.notifier).add('3d', reason);
    state = reason;
  }

  /// 試し直す(開発者モードの診断から)。
  void reset() => state = null;
}

final raiMascot3dFallbackProvider = NotifierProvider<RaiMascot3dFallback, String?>(RaiMascot3dFallback.new);

/// 3D が出るまで待つ長さ (D-516)。過ぎたら失敗とみなして 2D に切り替える(GL の初期化の例外は three_js の中で
/// 握られず、こちらには届かないため)。
const raiMascot3dTimeout = Duration(seconds: 20);

/// glb を読んで組み立てるまでの待ち時間 (D-520)。過ぎたら `glb … did not finish` で 2D に切り替える。
const raiMascot3dGlbTimeout = Duration(seconds: 15);

/// 表情シートを作るまでの待ち時間 (D-520)。過ぎたら表情なし(黒い面のまま)で続ける。
const raiMascot3dFaceTimeout = Duration(seconds: 10);

/// Android のテクスチャの解像度の上限 (D-520): 空間モードは画面いっぱいのテクスチャなので、端末の DPR(2.75 など)のままだと
/// 1078x2354 になる。RAi は画面の一部(〜300px)にしか描かないので 1.5 倍で足りる。
const raiAndroidMaxTextureDpr = 1.5;

/// Android のテクスチャの解像度 (D-520)。端末の DPR が上限より小さければそのまま。
double raiAndroidTextureDpr(double deviceDpr) => math.min(deviceDpr, raiAndroidMaxTextureDpr);

/// 「準備ができた」を最初の 1 枚が描けたときにするか (D-520)。Android だけ(iOS / macOS は今までどおり準備の終わり)。
bool raiMascot3dReadyOnFirstFrame(TargetPlatform platform) => platform == TargetPlatform.android;

/// three_js の準備の段階を [RaiMascot3d] に知らせる口 (D-520)。
class Rai3dHooks {
  const Rai3dHooks({required this.stage, required this.error, required this.firstFrame});

  /// 段階に着いた(`angle init start` / `texture done` / `renderer done` / `first render done` …)。
  final void Function(String stage, [String? detail]) stage;

  /// 例外(どの段階か、three_js の Future の中で投げられたものも含む)。
  final void Function(String stage, Object error, StackTrace? stack) error;

  /// 最初の 1 枚をテクスチャに出せた。
  final void Function() firstFrame;
}

/// three_js の描画の土台を作る関数 (D-516)。テストは作るときの失敗 / 準備の終わらない土台に差し替える。
typedef RaiThreeFactory = three.ThreeJS Function({required void Function() onSetupComplete, required Future<void> Function() setup, Widget? loadingWidget, Size? size, three.Settings? settings, Rai3dHooks? hooks});

final raiThreeFactoryProvider = Provider<RaiThreeFactory>(
  (_) => ({required onSetupComplete, required setup, loadingWidget, size, settings, hooks}) =>
      RaiThreeJS(onSetupComplete: onSetupComplete, setup: setup, loadingWidget: loadingWidget, size: size, settings: settings, hooks: hooks, deviceGles: !kIsWeb && Platform.isAndroid),
);

/// three_js の `ThreeJS` に段階の記録と例外の受け口を足したもの (D-520)。
///
/// three_js_angle_renderer 0.0.1 の `ThreeJS.initSize` は `Future.delayed(() => initPlatformState())` を待たずに捨てるので、
/// その中(flutter_angle の初期化 → テクスチャ → `getContext` → `initRenderer` → `setup` → Ticker → `onSetupComplete`)の
/// 例外は誰にも届かない。ここでは同じ流れを段階ごとに記録し、ゾーン([runZonedGuarded])で包んで例外を [Rai3dHooks.error] へ渡す。
/// 描画ループ(`animate`)の例外も拾う(three_js は投げると `_updating` が戻らず、二度と描かない)。
class RaiThreeJS extends three.ThreeJS {
  RaiThreeJS({required super.onSetupComplete, required super.setup, super.loadingWidget, super.size, super.settings, this.hooks, this.deviceGles = false});

  final Rai3dHooks? hooks;

  /// Android: ANGLE ではなく端末の GLES で描く(flutter_angle の `init(useAngle: false)` → `initOpenGL` / `createTexture`)。
  /// ANGLE の EGLSurface は小さな番号(0x2 など)で、flutter_angle 0.4.2 の `eglMakeCurrent` が 1000 未満の値を壊れた値と
  /// みなして 4x4 の pbuffer に差し替えるため、ANGLE では一枚も出ない(lib/desktop/lib_egl.dart の `isInvalidSurface`)。
  final bool deviceGles;

  bool _firstFrame = false;
  bool _errored = false;

  /// 準備の今の段階(例外の報告に付ける)。
  String _stage = 'init';

  void _mark(String stage, [String? detail]) {
    _stage = stage;
    hooks?.stage(stage, detail);
  }

  void _error(Object e, StackTrace? st) {
    debugPrint('RAi 3D: error at $_stage: $e');
    if (_errored) return;
    _errored = true;
    hooks?.error(_stage, e, st);
  }

  @override
  Future<void> initPlatformState() {
    final done = Completer<void>();
    // three_js / flutter_angle の中で待たれずに投げられた Future の例外も、このゾーンで受ける。
    runZonedGuarded(() async {
      await _initPlatformState();
      if (!done.isCompleted) done.complete();
    }, (e, st) {
      _error(e, st);
      if (!done.isCompleted) done.complete();
    });
    return done.future;
  }

  /// `ThreeJS.initPlatformState` と同じ流れ(段階の記録と、Android の端末の GLES を足した)。
  Future<void> _initPlatformState() async {
    if (texture == null) {
      final a = angle;
      if (a == null) throw StateError('flutter_angle is not available');
      _mark('angle init start', deviceGles ? 'device GLES' : 'default');
      if (deviceGles) {
        await a.init(false, false);
      } else {
        await a.init();
      }
      _mark('angle init done');
      final w = width.toInt(), h = height.toInt();
      _mark('texture start', '${w}x$h @${dpr.toStringAsFixed(2)} = ${(w * dpr).toInt()}x${(h * dpr).toInt()}px');
      texture = await a.createTexture(
        AngleOptions(width: w, height: h, dpr: dpr, alpha: settings.alpha, antialias: settings.antialias, customRenderer: !settings.useSourceTexture, useSurfaceProducer: settings.useSurfaceProducer),
      );
      _mark('texture done', 'id=${texture?.textureId}');
    }
    _mark('gl context start');
    gl ??= texture!.getContext();
    _mark('gl context done');
    await initScene();
  }

  @override
  void initRenderer() {
    _mark('renderer start');
    super.initRenderer();
    _mark('renderer done');
  }

  @override
  Future<void> initScene() async {
    await super.initScene();
    _mark('render loop started');
  }

  @override
  Future<void> render([three.Scene? scene, three.Camera? camera, FlutterAngleTexture? texture, double? dt]) async {
    if (_firstFrame) return super.render(scene, camera, texture, dt);
    _mark('first render start');
    await super.render(scene, camera, texture, dt);
    _firstFrame = true;
    _mark('first render done');
    _stage = 'render loop';
    hooks?.firstFrame();
  }

  @override
  Future<void> animate(Duration duration) async {
    if (_errored) return;
    try {
      await super.animate(duration);
    } catch (e, st) {
      _error(e, st);
    }
  }
}

/// RAi のマスコット(3D / 2D の代わりの絵)を画面に描かない (D-466)。位置・大きさ・腕・向きの計算
/// ([RaiMascot3dController])と、指す部品の枠はそのまま。rasq-central のホームページのシーン(tool/preview/homescenes_test.dart)は
/// 画面のコマの上にページ側の 3D の RAi を重ねるので、撮るときだけ true に上書きする。アプリでは常に false。
final raiMascotHiddenProvider = Provider<bool>((_) => false);

/// 3D 側へ渡す状態: 静止時の腕、移動中の計画と進み具合、一時停止。
class RaiMascot3dController extends ChangeNotifier {
  RaiArm _arm = RaiArm.none;
  RaiMotionPlan? _plan;
  double _progress = 0;
  bool _paused = false;
  /// ヨー(ラジアン、正 = 左を向く)。描画は毎フレーム読むので通知しない。
  double yaw = 0;

  /// 空間の中の位置(モデルの中心、D-197)。描画は毎フレーム読む。
  RaiVec3 world = const RaiVec3(0, 0, -10);

  /// 旋回(ヨー = 縦軸まわり、ラジアン、D-218 → D-219: チャットの背景でゆっくり回る)。描画ループが
  /// [spinSpeed](rad/s)で進めて [yaw] に足す(Flutter 側のティッカーを使わない: テストの pumpAndSettle が止まらない)。
  double spin = 0;
  double spinSpeed = 0;

  /// 1 回だけ再生するクリップ (D-218: 失敗時の accident など)。終わったら待機に戻る。
  String? oneShot;
  int oneShotSeq = 0;
  void playOnce(String clip) {
    oneShot = clip;
    oneShotSeq++;
    notifyListeners();
  }

  /// 表情 (D-211): シートの枠番号([RaiFace])。変わったら通知する。
  int _face = RaiFace.eyes;
  int get face => _face;
  set face(int v) {
    if (_face == v) return;
    _face = v;
    notifyListeners();
  }

  /// 2D の代替描画用: 画面上の位置と見かけの大きさ。
  Offset screenPos = Offset.zero;
  double sizePx = raiPointSize;

  /// 空間モードの見え方(1 = 通常、0.35 = スタンバイの薄い表示、0 = 隠す)。変わったら通知する。
  double _opacity = 1;
  double get opacity => _opacity;
  set opacity(double v) {
    if ((_opacity - v).abs() < 1e-6) return;
    _opacity = v;
    notifyListeners();
  }

  /// 毎フレームの位置 / 向き。通知もする(較正枠など画面側の追従用、D-202。3D は毎フレーム読むので軽い)。
  void setFrame({required RaiVec3 world, required double yaw, required Offset screenPos, required double sizePx}) {
    this.world = world;
    this.yaw = yaw;
    this.screenPos = screenPos;
    this.sizePx = sizePx;
    notifyListeners();
  }

  RaiArm get arm => _arm;
  RaiMotionPlan? get plan => _plan;
  double get progress => _progress;
  bool get paused => _paused;

  /// 到着後 / 静止の腕。
  void idle(RaiArm arm) {
    _arm = arm;
    _plan = null;
    _progress = 0;
    notifyListeners();
  }

  void start(RaiMotionPlan plan) {
    _plan = plan;
    _progress = 0;
    notifyListeners();
  }

  void advance(double progress) {
    _progress = progress.clamp(0, 1);
    notifyListeners();
  }

  void finish() {
    final p = _plan;
    if (p != null) _arm = p.armTo;
    _plan = null;
    _progress = 0;
    notifyListeners();
  }

  set paused(bool v) {
    if (_paused == v) return;
    _paused = v;
    notifyListeners();
  }

  /// いま再生すべきクリップ(移動中は計画の段、静止は idle 系)。
  String get clip => _plan == null ? raiIdleClip(_arm) : _plan!.at(_progress).clip;
  bool get loop => _plan == null ? true : _plan!.at(_progress).loop;
}

class RaiMascot3d extends ConsumerStatefulWidget {
  const RaiMascot3d({super.key, required this.size, this.controller, this.asset = 'assets/models/rai.glb', this.outline, this.opacity = 1}) : projector = null;

  /// 空間モード (D-197): 画面いっぱいの固定ウィジェット。カメラは原点で −Z を向き、モデルは
  /// [RaiMascot3dController.world] の位置(中心)に毎フレーム置かれる。
  const RaiMascot3d.scene({super.key, required RaiMascot3dController this.controller, required RaiProjector this.projector, this.asset = 'assets/models/rai.glb', this.outline, this.opacity = 1}) : size = 0;
  final double size;
  final RaiMascot3dController? controller;
  final RaiProjector? projector;
  final String asset;
  bool get isScene => projector != null;

  /// ダークモードの縁取り色(null なら縁取り無し)。
  final Color? outline;
  final double opacity;

  /// 描画は固定解像度で行い、表示サイズは拡縮で合わせる(サイズが毎フレーム変わってもテクスチャを作り直さない)。
  static const renderWidth = 400.0;
  static const renderHeight = 500.0;

  @override
  ConsumerState<RaiMascot3d> createState() => _RaiMascot3dState();
}

class _RaiMascot3dState extends ConsumerState<RaiMascot3d> {
  late three.ThreeJS _three;

  /// 土台を作れたか (D-516: 作るときに投げたら破棄もしない)。
  bool _created = false;

  /// 描くのを止めているか (D-550): 見えない(不透明度 0)/ アプリが裏にあるあいだは、three_js の描画ループを止める。
  /// 前は隠しても全画面のテクスチャを毎 vsync(120Hz)描き続けていた。消えた姿を 1 回描いてから止める([_clearPending])。
  bool _appActive = true;
  bool _clearPending = false;
  AppLifecycleListener? _life;

  void _updateRendering() {
    if (!_created) return;
    try {
      _three.isVisibleOnScreen = _appActive && (_ctrl.opacity > 0.001 || _clearPending);
    } catch (_) {}
  }
  three.AnimationMixer? _mixer;
  three.Group? _root;

  /// 表情 (D-211): 頭の前面(`Screen`)の材質と、枠ごとのテクスチャ。
  three.MeshStandardMaterial? _screen;
  RaiFaceSheet? _sheet;
  final _faceTextures = <int, three.Texture>{};
  int? _shownFace;
  final _actions = <String, three.AnimationAction>{};
  three.AnimationAction? _current;
  String? _currentName;
  bool _failed = false;
  bool _ready = false;

  /// 出るまでの見張り (D-516)。[raiMascot3dTimeout] までに準備が終わらなければ失敗にする。
  Timer? _watchdog;

  /// 準備の段階の記録 (D-520): `RAi diag [3d]: stage …`。見張りの理由に最後の段階を付ける。
  /// initState / build の中からも呼ばれる(プロバイダーは組み立て中に変えられない)ので、記録は microtask で。
  late final Rai3dStages _stages = Rai3dStages((m) {
    scheduleMicrotask(() {
      if (mounted) {
        ref.read(raiDiagnosticsProvider.notifier).add('3d', m);
      } else {
        debugPrint('RAi diag [3d]: $m (unmounted)');
      }
    });
  });

  /// 「準備ができた」を最初の 1 枚が描けたときにする (D-520、Android)。
  final bool _readyOnFirstFrame = !kIsWeb && raiMascot3dReadyOnFirstFrame(defaultTargetPlatform);
  bool _setupComplete = false;

  /// 3D を諦めて 2D に切り替える (D-516)。理由は [raiMascot3dFallbackProvider] と診断に残す。
  /// build の中からも呼ばれるので、状態の変更は次のフレームで。
  void _fail(String reason) {
    _watchdog?.cancel();
    debugPrint('RAi 3D: falling back to 2D: $reason');
    if (_failed) return;
    _failed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {});
      ref.read(raiMascot3dFallbackProvider.notifier).fail(reason);
    });
    // 次のフレームを必ず起こす (D-520): 見張り / 準備の例外は描画の外(タイマー / Future)で起き、画面が止まっていると
    // 切り替えがフレームを待ったままになる。
    WidgetsBinding.instance.scheduleFrame();
  }

  /// 描画ループ 1 周ごとに増える (D-215): Flutter 側に再合成させるためのカウンター。実機(macOS)では
  /// スタンバイのように Flutter の木が動かないと、ANGLE のテクスチャの新しい絵が画面に出なかった
  /// (RAi ホームを開いた直後は中央の RAi が出ず、サイドバーなどで再描画が起きると出た)。
  final _frame = ValueNotifier<int>(0);
  late final RaiMascot3dController _fallback = RaiMascot3dController();
  RaiMascot3dController get _ctrl => widget.controller ?? _fallback;

  /// 生きている three_js のインスタンス数 (D-202)。flutter_angle は ANGLE のコンテキストを共有するので、
  /// 2 つ目を作ると 1 つ目のビューポートが壊れ(モデルが左下に縮んで出る)、破棄で EGL が落ちる。
  /// 小さいアイコンは 2D([RaiMascot.flat])で描くこと。
  static int liveInstances = 0;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onStateChange: (s) {
      _appActive = s == AppLifecycleState.resumed;
      _updateRendering();
    });
    if (kIsWeb && !webGlBindingsLoaded()) {
      // 念のため (D-303): 橋渡しの JS が無い Web で直に作られても、アプリを道連れにしない(場所だけ空ける)。
      _failed = true;
      return;
    }
    liveInstances++;
    if (liveInstances > 1) {
      // どこに 2 つ目ができたかをログに残す (D-211: 実機で再発したので祖先を数段出す)。
      final chain = <String>[];
      context.visitAncestorElements((e) {
        chain.add(e.widget.runtimeType.toString());
        return chain.length < 12;
      });
      debugPrint('RAi 3D: $liveInstances three_js instances alive — the shared ANGLE context distorts the scene (D-202). scene=${widget.isScene} under: ${chain.join(' < ')}');
    }
    final proj = widget.projector;
    _stages.mark('widget created', '${widget.isScene ? 'scene' : 'icon'} platform=${defaultTargetPlatform.name}');
    // 準備が終わらない(GL の初期化の例外は three_js の中の Future.delayed で捨てられる)ときの見張り (D-516)。
    // 理由には最後に着いた段階を付ける (D-520)。
    _watchdog = Timer(raiMascot3dTimeout, () {
      if (mounted && !_ready && !_failed) {
        final what = _setupComplete ? 'setup finished but no frame was drawn' : 'GL / glb init did not finish';
        _fail('not ready after ${raiMascot3dTimeout.inSeconds}s ($what; ${_stages.summary})');
      }
    });
    try {
      _three = ref.read(raiThreeFactoryProvider)(
        onSetupComplete: () {
          _setupComplete = true;
          _stages.mark('setup complete');
          if (_readyOnFirstFrame) return; // Android は最初の 1 枚を待つ (D-520)
          _watchdog?.cancel();
          if (mounted && !_failed) setState(() => _ready = true);
        },
        hooks: Rai3dHooks(
          stage: _stages.mark,
          error: (stage, e, st) {
            if (st != null) debugPrint('RAi 3D: $stage failed: $e\n$st');
            if (mounted) _fail('$stage: $e (${_stages.summary})');
          },
          firstFrame: () {
            if (!_readyOnFirstFrame) return;
            _watchdog?.cancel();
            if (mounted && !_failed && !_ready) setState(() => _ready = true);
          },
        ),
        setup: _setup,
        // 読み込み中は何も出さない (D-516): 既定は画面いっぱいの不透明な面(canvasColor)+ くるくるで、空間モードでは
        // RAi のバーとホームの上に被さる。初期化が失敗すると、それが残り続けて RAi が開かないように見えた(Android)。
        loadingWidget: const SizedBox.shrink(),
        // 空間モード (D-198): サイズは three_js に任せる(MediaQuery の大きさ。固定サイズだとウィンドウの
        // アスペクト比が変わったときにテクスチャが引き伸ばされ、位置も向きもずれる)。リサイズ時は
        // three_js がテクスチャとカメラの aspect を更新する。
        size: proj == null ? const Size(RaiMascot3d.renderWidth, RaiMascot3d.renderHeight) : null,
        // Android はテクスチャの解像度を抑える (D-520、[raiAndroidTextureDpr])。iOS / macOS は端末の DPR のまま(null)。
        settings: three.Settings(alpha: true, clearAlpha: 0, clearColor: 0x000000, animate: true, antialias: true, enableShadowMap: false, screenResolution: _androidDpr()),
      );
      _created = true;
    } catch (e) {
      _fail('create: $e');
    }
    _ctrl.addListener(_sync);
  }

  @override
  void didUpdateWidget(covariant RaiMascot3d old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      (old.controller ?? _fallback).removeListener(_sync);
      _ctrl.addListener(_sync);
    }
  }

  @override
  void dispose() {
    if (_failed && kIsWeb) {
      _fallback.dispose();
      _frame.dispose();
      super.dispose();
      return;
    }
    liveInstances--;
    _life?.dispose();
    _watchdog?.cancel();
    _oneShotTimer?.cancel();
    _ctrl.removeListener(_sync);
    _fallback.dispose();
    _frame.dispose();
    // flutter_angle の破棄は EGL の状態次第で例外を投げる(実機: eglMakeCurrent の null check、D-202)。
    // 破棄の失敗でフレームを落とさない。
    try {
      if (_created) _three.dispose();
    } catch (e) {
      debugPrint('RAi 3D: dispose failed: $e');
    }
    super.dispose();
  }

  /// Android のテクスチャの解像度 (D-520)。Android 以外(Web を含む)は null(three_js が端末の DPR を使う)。
  double? _androidDpr() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    return raiAndroidTextureDpr(view?.devicePixelRatio ?? raiAndroidMaxTextureDpr);
  }

  /// 表情シートを作る (D-211)。待ち時間付き (D-520): 止まったら表情なしで続ける。
  Future<void> _loadFaceSheet() async {
    try {
      final sheet = await raiStage(_stages, 'face sheet', RaiFaceSheet.load, timeout: raiMascot3dFaceTimeout, detail: (s) => '${s.frames.length} frames');
      if (!mounted || _failed) return;
      _sheet = sheet;
      if (sheet.frames.isNotEmpty && _screen != null) {
        // 貼るときは白を掛ける(黒い baseColor のままだと真っ黒)。
        _screen!.color.setRGB(1, 1, 1);
        _screen!.needsUpdate = true;
      }
      _shownFace = null;
      _applyFace(_ctrl.face);
    } catch (e) {
      _stages.mark('face sheet failed', '$e');
    }
  }

  /// いま組み立てているパック (D-916)。null = いつもの RAi。
  RaiPack? _pack;
  bool _packLoaded = false;

  /// 明かり(パックで強さを変える)。
  final _lights = <three.Light>[];

  /// パックのまわりの物 (D-916): RAi の位置に付いて回る台([RaiPackAttach.stage])と、空間の決まった位置の物。
  three.Group? _stage;
  final _worldObjects = <three.Object3D>[];
  final _objectMixers = <three.AnimationMixer>[];

  /// 組み立て直しの順番(途中で別のパックに変わったら古い組み立てを捨てる)。
  int _loadSeq = 0;

  Future<void> _setup() async {
    // 見張りで諦めたあとに準備が追いついたときは何もしない (D-516)。
    if (!mounted || _failed) return;
    try {
      _stages.mark('setup start', '${_three.width.toStringAsFixed(0)}x${_three.height.toStringAsFixed(0)} @${_three.dpr.toStringAsFixed(2)}');
      _three.scene = three.Scene();
      final proj = widget.projector;
      _three.camera = three.PerspectiveCamera(proj?.fovDeg ?? 28, _three.width / _three.height, 0.05, 200);
      // 金属部分(腕 / コマ)が暗く沈まないよう、環境光を強めに + キー / フィル / リム。強さはパックで変えられる (D-916)。
      final ambient = three.AmbientLight(0xffffff, 1.4);
      _three.scene.add(ambient);
      final key = three.DirectionalLight(0xffffff, 1.8);
      key.position.setValues(1.5, 3, 4);
      _three.scene.add(key);
      final fill = three.DirectionalLight(0xdfe8ff, 0.9);
      fill.position.setValues(-2.5, 1, 2.5);
      _three.scene.add(fill);
      final rim = three.DirectionalLight(0xffffff, 1.0);
      rim.position.setValues(0, 2, -3);
      _three.scene.add(rim);
      _lights.addAll([ambient, key, fill, rim]);
      _stages.mark('scene / camera done');
      // パック (D-916): 読めなければいつもの RAi。
      RaiPack? pack;
      try {
        pack = await ref.read(raiActivePackProvider.future).timeout(const Duration(seconds: 5));
      } catch (e) {
        _stages.mark('pack failed', '$e');
      }
      if (!mounted || _failed) return;
      await _loadModel(pack, first: true);
      if (!mounted || _failed) return;
      _three.addAnimationEvent((dt) {
        // three_js は event が例外を投げると描画ループが止まる(`_updating` が戻らない、D-201)。
        // ミキサーが壊れても位置だけは動かし続ける。
        try {
          if (!_ctrl.paused) _mixer?.update(dt);
        } catch (e) {
          debugPrint('RAi 3D: animation mixer failed, disabling clips: $e');
          _mixer = null;
        }
        try {
          for (final m in _objectMixers) {
            m.update(dt);
          }
        } catch (e) {
          debugPrint('RAi 3D: pack object mixer failed: $e');
          _objectMixers.clear();
        }
        try {
          final r = _root;
          if (r == null) return;
          if (_ctrl.spinSpeed != 0) {
            _ctrl.spin = (_ctrl.spin + dt * _ctrl.spinSpeed) % (2 * math.pi);
          }
          r.rotation.y = _ctrl.yaw + _ctrl.spin;
          if (proj != null) {
            final w = _ctrl.world;
            r.position.setValues(w.x, w.y, w.z);
            _stage?.position.setValues(w.x, w.y, w.z);
          }
        } catch (e) {
          debugPrint('RAi 3D: frame update failed: $e');
        }
        // 見えているあいだは Flutter にも 1 フレーム描かせる (D-215)。
        if (widget.isScene && _ready && _ctrl.opacity > 0) _frame.value++;
        // 消えた姿を描き終えたら、描画ループを止める (D-550)。
        if (_clearPending) {
          _clearPending = false;
          _updateRendering();
        }
      });
      _stages.mark('setup done');
    } catch (e) {
      debugPrint('RAi 3D: $e');
      if (mounted) _fail('setup: $e (${_stages.summary})');
    }
  }

  /// glb を読む: パックのファイル、無ければアプリの RAi。
  Future<Uint8List> _modelBytes(RaiPack? pack) async {
    final path = pack?.model;
    if (pack != null && path != null) {
      final b = await ref.read(raiPackStoreProvider).read(pack.id, path);
      if (b != null) return b;
      _stages.mark('pack model missing', path);
    }
    return (await rootBundle.load(widget.asset)).buffer.asUint8List();
  }

  /// モデル(とパックの物)を組み立てる。パックが変わったら、前の物を外して組み立て直す (D-916)。
  /// 最初の組み立て([first])の失敗は 3D を諦める理由、組み立て直しの失敗はいつもの RAi に戻す。
  Future<void> _loadModel(RaiPack? pack, {bool first = false}) async {
    final seq = ++_loadSeq;
    final proj = widget.projector;
    try {
      // glb は rootBundle / パックの置き場からバイト列で読み、three_js の GLTFLoader に渡す (D-520: 読み込みと組み立てを別の段階として記録する)。
      final bytes = await raiStage(_stages, 'glb bytes', () => _modelBytes(pack), timeout: raiMascot3dGlbTimeout, detail: (b) => '${b.length} bytes');
      final gltf = await raiStage(_stages, 'glb parse', () => three.GLTFLoader().fromBytes(bytes), timeout: raiMascot3dGlbTimeout, detail: (g) => g == null ? 'null' : '${g.animations?.length ?? 0} clips');
      if (!mounted || _failed || seq != _loadSeq) return;
      if (gltf == null) throw StateError('glb を読めません'); // l10n-ignore
      _unloadModel();
      _pack = pack;
      _packLoaded = true;
      final li = pack?.lights ?? const RaiPackLights();
      for (final (i, v) in [li.ambient, li.key, li.fill, li.rim].indexed) {
        if (i < _lights.length) _lights[i].intensity = v;
      }
      final screenName = pack == null ? 'Screen' : pack.screen;
      final model = gltf.scene;
      final materials = <three.Material>[];
      // 環境マップ無しの metalness=1 は真っ黒に見えるので、金属材質は少し下げて粗さを上げる(パックが止めたら、そのまま)。
      model.traverse((o) {
        if (o is three.Mesh) {
          final m = o.material;
          if (m != null) materials.add(m);
          if (m is three.MeshStandardMaterial) {
            if (pack?.keepMaterials != true) {
              if (m.metalness > 0.4) m.metalness = 0.4;
              if (m.roughness < 0.45) m.roughness = 0.45;
            }
            // 頭の前面 (D-211): 表情のテクスチャを貼る相手。
            if (screenName != null && (o.name == screenName || m.name == screenName)) {
              _screen = m;
              _remapScreenUv(o);
            }
          }
        }
      });
      _materials.addAll(materials);
      // 表情シート (D-211): 読めなければ表情は変えない(黒い面のまま)。Android は準備を待たせない (D-520: 画像の切り出し
      // (toImage / toByteData)が止まる端末でも 3D を出す)。iOS / macOS は今までどおり待つ(待ち時間付き)。
      if (_sheet != null) {
        if (_sheet!.frames.isNotEmpty && _screen != null) {
          _screen!.color.setRGB(1, 1, 1);
          _screen!.needsUpdate = true;
        }
        _shownFace = null;
        unawaited(_applyFace(_ctrl.face));
      } else if (_readyOnFirstFrame || !first) {
        unawaited(_loadFaceSheet());
      } else {
        await _loadFaceSheet();
      }
      // 高さ 1 に正規化して足元を原点へ(モデルの寸法に依らずカメラに収める)。パックの大きさ / ずれ / 向きを掛ける (D-916)。
      final box = three.BoundingBox().setFromObject(model);
      final h = (box.max.y - box.min.y).abs();
      final s = (pack?.normalize == false || h == 0 ? 1.0 : 1.0 / h) * (pack?.scale ?? 1);
      model.scale.setValues(s, s, s);
      // 中心が原点に来るように(空間モードでは中心 = world、待機モードでは足元基準でカメラに収める)。
      final cy = proj == null ? 0.0 : 0.5;
      final off = pack?.offset ?? const [0.0, 0.0, 0.0];
      model.position.setValues(-(box.min.x + box.max.x) / 2 * s + off[0], -box.min.y * s - cy + off[1], -(box.min.z + box.max.z) / 2 * s + off[2]);
      if (pack != null && pack.yawDeg != 0) model.rotation.y += pack.yawDeg * math.pi / 180;
      final root = three.Group()..add(model);
      _root = root;
      _three.scene.add(root);
      final stage = three.Group();
      _stage = stage;
      _three.scene.add(stage);
      if (proj == null) {
        final cam = pack?.camera ?? const RaiPackCamera();
        if (_three.camera is three.PerspectiveCamera) {
          (_three.camera as three.PerspectiveCamera)
            ..fov = cam.fov
            ..updateProjectionMatrix();
        }
        _three.camera.position.setValues(cam.position[0], cam.position[1], cam.position[2]);
        _three.camera.lookAt(three.Vector3(cam.target[0], cam.target[1], cam.target[2]));
      } else {
        _three.camera.position.setValues(0, 0, 0);
        _three.camera.lookAt(three.Vector3(0, 0, -1));
        final w = _ctrl.world;
        root.position.setValues(w.x, w.y, w.z);
        stage.position.setValues(w.x, w.y, w.z);
      }
      final mixer = three.AnimationMixer(model);
      for (final c in (gltf.animations ?? const []).cast<three.AnimationClip>()) {
        final a = mixer.clipAction(c);
        if (a != null) _actions[c.name] = a;
      }
      _mixer = mixer;
      if (pack != null) await _loadObjects(pack, seq, root: root, stage: stage);
      // いまの見え方を材質へ (D-216)。
      _shownOpacity = _ctrl.opacity;
      _applyOpacity(_ctrl.opacity);
      _stages.mark('model / mixer done', '${_actions.length} actions${pack == null ? '' : ' pack=${pack.id}'}');
      _sync();
    } catch (e) {
      if (first || pack == null) rethrow;
      // パックの組み立て直しに失敗したら、いつもの RAi に戻す。
      _stages.mark('pack load failed', '$e');
      if (mounted && seq == _loadSeq) await _loadModel(null);
    }
  }

  /// パックのまわりの 3D の物を置く (D-916)。読めない物は飛ばす。
  Future<void> _loadObjects(RaiPack pack, int seq, {required three.Group root, required three.Group stage}) async {
    final store = ref.read(raiPackStoreProvider);
    for (final o in pack.objects) {
      final path = o.model;
      if (path == null) continue;
      try {
        final bytes = await store.read(pack.id, path);
        if (bytes == null) continue;
        final gltf = await three.GLTFLoader().fromBytes(bytes).timeout(raiMascot3dGlbTimeout);
        if (!mounted || seq != _loadSeq || gltf == null) return;
        final obj = gltf.scene;
        if (o.size case final size?) {
          final box = three.BoundingBox().setFromObject(obj);
          final h = (box.max.y - box.min.y).abs();
          if (h > 0) obj.scale.setValues(size / h, size / h, size / h);
        }
        obj.position.setValues(o.position[0], o.position[1], o.position[2]);
        const d = math.pi / 180;
        obj.rotation.set(o.rotation[0] * d, o.rotation[1] * d, o.rotation[2] * d);
        obj.traverse((x) {
          if (x is three.Mesh && x.material != null) _materials.add(x.material!);
        });
        final clips = (gltf.animations ?? const []).cast<three.AnimationClip>();
        final clip = o.clip == null ? clips.firstOrNull : clips.where((c) => c.name == o.clip).firstOrNull;
        if (clip != null) {
          final m = three.AnimationMixer(obj);
          m.clipAction(clip)
            ?..setLoop(three.LoopRepeat, double.infinity)
            ..play();
          _objectMixers.add(m);
        }
        switch (o.attach) {
          case RaiPackAttach.body:
            root.add(obj);
          case RaiPackAttach.world when widget.isScene:
            _three.scene.add(obj);
            _worldObjects.add(obj);
          case _:
            stage.add(obj);
        }
      } catch (e) {
        _stages.mark('pack object failed', '$path: $e');
      }
    }
  }

  /// 組み立てた物を外す(パックの組み立て直しの前)。
  void _unloadModel() {
    try {
      if (_root != null) _three.scene.remove(_root!);
      if (_stage != null) _three.scene.remove(_stage!);
      for (final o in _worldObjects) {
        _three.scene.remove(o);
      }
    } catch (e) {
      debugPrint('RAi 3D: unload failed: $e');
    }
    _root = null;
    _stage = null;
    _worldObjects.clear();
    _objectMixers.clear();
    _materials.clear();
    _actions.clear();
    _mixer = null;
    _current = null;
    _currentName = null;
    _screen = null;
    _faceTextures.clear();
    _shownFace = null;
  }

  /// 選んだパックが変わったら組み立て直す (D-916)。
  void _onPack(RaiPack? pack) {
    if (!_packLoaded || _failed || pack?.id == _pack?.id) return;
    unawaited(_loadModel(pack));
  }

  /// コントローラーの状態 → クリップの切り替え(クロスフェード)。
  double _shownOpacity = 1;

  /// 空間モードの見え方 (D-216): Flutter の `Opacity` でテクスチャを包むと、実機(macOS)では最初から半透明で
  /// 出した RAi(ホームのスタンバイ)が一度も描かれなかった(一度不透明で描かれたあとは出る)。
  /// 材質側で掛ける: 0 = モデルを非表示、1 未満 = 透明化。
  final _materials = <three.Material>[];

  void _applyOpacity(double v) {
    final r = _root;
    if (r == null) return;
    try {
      r.visible = v > 0.001;
      for (final m in _materials) {
        m.transparent = v < 0.999;
        m.opacity = v.clamp(0.0, 1.0);
        m.needsUpdate = true;
      }
    } catch (e) {
      debugPrint('RAi 3D: opacity failed: $e');
    }
  }

  void _sync() {
    if (widget.isScene && (_ctrl.opacity - _shownOpacity).abs() > 1e-6) {
      _shownOpacity = _ctrl.opacity;
      _applyOpacity(_ctrl.opacity);
      // 隠したら 1 回だけ描いて(消えた姿)止める / 出したら描き直す (D-550)。
      _clearPending = _ctrl.opacity <= 0.001;
      _updateRendering();
    }
    if (_ctrl.face != _shownFace) _applyFace(_ctrl.face);
    final mixer = _mixer;
    if (mixer == null) return;
    // 1 回だけのクリップ (D-218): 再生して、長さぶん経ったら待機へ戻す。
    if (_ctrl.oneShotSeq != _shownOneShot) {
      _shownOneShot = _ctrl.oneShotSeq;
      final onceName = _ctrl.oneShot == null ? null : raiResolveClip(_ctrl.oneShot!, _actions.keys.toSet(), _pack?.clips ?? const {});
      final once = onceName == null ? null : _actions[onceName];
      if (once != null) {
        try {
          _playClip(once, loop: false);
          _currentName = 'once:${_ctrl.oneShot}';
          _oneShotTimer?.cancel();
          _oneShotTimer = Timer(Duration(milliseconds: (once.clip.duration * 1000).round().clamp(300, 8000)), () {
            if (!mounted) return;
            _currentName = null;
            _sync();
          });
          return;
        } catch (e) {
          debugPrint('RAi 3D: one-shot ${_ctrl.oneShot} failed: $e');
        }
      }
    }
    if (_currentName != null && _currentName!.startsWith('once:')) return; // 再生中は切り替えない
    final name = _ctrl.clip;
    if (name == _currentName) return;
    // パックのクリップの割り当て (D-916)。無い動きは近い動き → idle。
    final resolved = raiResolveClip(name, _actions.keys.toSet(), _pack?.clips ?? const {}) ?? raiResolveClip(_ctrl.plan?.idleClip ?? 'idle', _actions.keys.toSet(), _pack?.clips ?? const {});
    final next = resolved == null ? null : _actions[resolved];
    if (next == null) return;
    try {
      _playClip(next);
    } catch (e) {
      debugPrint('RAi 3D: clip $name failed: $e');
    }
    _currentName = name;
  }

  /// `Screen` の UV を貼り直す (D-212): 元の UV はアトラス風で前面が一部にしか当たらず、表情が細い縦線にしか
  /// 見えなかった。前面(z が最大の面)の頂点は位置から u = 左→右、v = 上→下(glTF は左上原点、flipY=false)に
  /// 割り当て、側面 / 背面は枠の黒い隅 (0.01, 0.01) へ。
  void _remapScreenUv(three.Mesh mesh) {
    try {
      final g = mesh.geometry;
      if (g == null) return;
      final pos = g.getAttributeFromString('position');
      final uv = g.getAttributeFromString('uv');
      if (pos == null || uv == null) return;
      var minX = double.infinity, maxX = -double.infinity, minY = double.infinity, maxY = -double.infinity, maxZ = -double.infinity;
      final count = pos.count as int;
      for (var i = 0; i < count; i++) {
        final x = (pos.getX(i) as num).toDouble(), y = (pos.getY(i) as num).toDouble(), z = (pos.getZ(i) as num).toDouble();
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        if (z > maxZ) maxZ = z;
      }
      final w = (maxX - minX).abs() < 1e-6 ? 1.0 : maxX - minX;
      final h = (maxY - minY).abs() < 1e-6 ? 1.0 : maxY - minY;
      for (var i = 0; i < count; i++) {
        final z = (pos.getZ(i) as num).toDouble();
        if ((maxZ - z).abs() < 1e-4) {
          uv.setXY(i, (((pos.getX(i) as num).toDouble() - minX) / w).clamp(0.0, 1.0), ((maxY - (pos.getY(i) as num).toDouble()) / h).clamp(0.0, 1.0));
        } else {
          uv.setXY(i, 0.01, 0.01);
        }
      }
      uv.needsUpdate = true;
    } catch (e) {
      debugPrint('RAi 3D: screen uv remap failed: $e');
    }
  }

  /// 表情の枠を貼る (D-211)。テクスチャは枠ごとに 1 回だけ作る。
  Future<void> _applyFace(int frame) async {
    final sheet = _sheet;
    final screen = _screen;
    if (sheet == null || screen == null || frame < 0 || frame >= sheet.frames.length) return;
    _shownFace = frame;
    try {
      var tex = _faceTextures[frame];
      if (tex == null) {
        final img = await three.ImageLoader().fromBytes(sheet.frames[frame]);
        if (img == null || !mounted) return;
        tex = three.Texture()
          ..image = img
          ..flipY = false
          ..needsUpdate = true;
        _faceTextures[frame] = tex;
      }
      if (_shownFace != frame) return; // その間に変わった
      screen.map = tex;
      screen.needsUpdate = true;
    } catch (e) {
      debugPrint('RAi 3D: face $frame failed: $e');
    }
  }

  Timer? _oneShotTimer;
  int _shownOneShot = 0;

  void _playClip(three.AnimationAction next, {bool? loop}) {
    final l = loop ?? _ctrl.loop;
    next
      ..reset()
      ..setLoop(l ? three.LoopRepeat : three.LoopOnce, l ? double.infinity : 1)
      ..clampWhenFinished = true
      ..enabled = true
      ..play();
    final prev = _current;
    if (prev != null && prev != next) {
      next.crossFadeFrom(prev, 0.15);
    }
    _current = next;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(raiActivePackProvider, (_, next) {
      if (next.hasValue) _onPack(next.value);
    });
    if (_failed) return const SizedBox.shrink();
    try {
      return _build3d(context);
    } catch (e) {
      // 描画の組み立ての失敗で RAi の層ごと落とさない (D-516)。
      _fail('build: $e');
      return const SizedBox.shrink();
    }
  }

  Widget _build3d(BuildContext context) {
    final tex = _three.texture;
    final outline = widget.outline;
    // 縁取り (D-192): 同じテクスチャを一色に塗って 8 方向へずらし、本体の下に敷く。Web 版 (D-300) には Texture が無いので、縁取りなしで出す。
    Widget copy() => Transform.scale(scaleY: defaultTargetPlatform == TargetPlatform.android ? 1 : -1, child: Texture(textureId: tex!.textureId));
    final scene = SizedBox(
      width: RaiMascot3d.renderWidth,
      height: RaiMascot3d.renderHeight,
      child: Stack(fit: StackFit.expand, children: [
        if (!kIsWeb && outline != null && tex != null && _ready)
          for (final d in const [Offset(-3, 0), Offset(3, 0), Offset(0, -3), Offset(0, 3), Offset(-2, -2), Offset(2, -2), Offset(-2, 2), Offset(2, 2)])
            Transform.translate(offset: d, child: ColorFiltered(colorFilter: ColorFilter.mode(outline, BlendMode.srcIn), child: copy())),
        _three.build(),
      ]),
    );
    if (widget.isScene) {
      // 見え方は材質側 (D-216): テクスチャは常にそのまま合成する(Opacity で包まない)。
      return SizedBox.expand(
        // 描画ループごとに再描画を要求する(中身は描かない、D-215)。
        child: CustomPaint(
          foregroundPainter: _RepaintTick(_frame),
          child: Stack(fit: StackFit.expand, children: [
            if (!kIsWeb && outline != null && tex != null && _ready)
              for (final d in const [Offset(-3, 0), Offset(3, 0), Offset(0, -3), Offset(0, 3), Offset(-2, -2), Offset(2, -2), Offset(-2, 2), Offset(2, 2)])
                Transform.translate(offset: d, child: ColorFiltered(colorFilter: ColorFilter.mode(outline, BlendMode.srcIn), child: copy())),
            _three.build(),
          ]),
        ),
      );
    }
    return SizedBox(
      width: widget.size,
      height: widget.size * 1.25,
      child: Opacity(
        opacity: _ready ? widget.opacity : 0,
        child: FittedBox(fit: BoxFit.contain, child: scene),
      ),
    );
  }
}

/// 何も描かないが [repaint] のたびに markNeedsPaint される (D-215): 外部テクスチャの新しいフレームを合成させる。
class _RepaintTick extends CustomPainter {
  _RepaintTick(Listenable repaint) : super(repaint: repaint);
  @override
  void paint(Canvas canvas, Size size) {}
  @override
  bool shouldRepaint(_RepaintTick old) => false;
}
