import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/rai/rai_diagnostics.dart';
import 'package:rasq_client/features/rai/rai_embedding_model.dart';
import 'package:rasq_client/features/rai/rai_home_screen.dart';
import 'package:rasq_client/features/rai/rai_llm.dart';
import 'package:rasq_client/features/rai/rai_mascot_3d.dart';
import 'package:rasq_client/features/rai/rai_overlay.dart';
import 'package:rasq_client/features/rai/rai_providers.dart';
import 'package:rasq_client/features/rai/rai_widgets.dart';
import 'package:rasq_client/features/settings/developer_mode.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:three_js/three_js.dart' as three;

import 'support/fake_rai_embedding_model.dart';
import 'support/fake_rai_llm.dart';
import 'support/fakes.dart';

/// 準備の確かめで投げる LLM (D-516): Android の端末内モデル(ネイティブのライブラリ / モデルの確かめ)の失敗の代わり。
class _ThrowingRaiLlm extends FakeRaiLlm {
  @override
  Future<void> refresh() async => throw StateError('libllama.so not found (fake)');
}

class _ThrowingRaiEmbeddingModel extends FakeRaiEmbeddingModel {
  @override
  Future<void> refresh() async => throw StateError('onnxruntime init failed (fake)');
}

/// 準備が終わらない three_js の土台 (D-516): GL の初期化が失敗 / 止まった Android の代わり(onSetupComplete を呼ばない)。
/// 読み込み中の表示は three_js と同じく [loadingWidget](無ければ画面いっぱいの面 + くるくる)。
class _StuckThree extends three.ThreeJS {
  _StuckThree(Widget? loading) : super(onSetupComplete: () {}, setup: null, loadingWidget: loading);
  @override
  Widget build() => KeyedSubtree(key: const ValueKey('test.stuckThree'), child: loadingWidget ?? const ColoredBox(color: Colors.white, child: Center(child: CircularProgressIndicator())));
  @override
  void dispose() {}
}

/// 段階を知らせる three_js の土台 (D-520): GL の初期化の段階を [Rai3dHooks] で知らせ、[failAt] で投げる / 準備を終える /
/// 最初の 1 枚を描く。
class _StagedThree extends three.ThreeJS {
  _StagedThree({required super.onSetupComplete, required this.hooks, this.failAt, this.complete = false, this.drawFrame = false}) : super(setup: null, loadingWidget: const SizedBox.shrink());
  final Rai3dHooks? hooks;
  final String? failAt;
  final bool complete;
  final bool drawFrame;
  bool _started = false;

  @override
  Widget build() {
    if (!_started) {
      _started = true;
      Future(() {
        for (final stage in const ['angle init start', 'angle init done', 'texture start', 'texture done', 'renderer start']) {
          hooks?.stage(stage);
          if (stage == failAt) {
            hooks?.error(stage, StateError('glGetString returned null (fake)'), null);
            return;
          }
        }
        hooks?.stage('renderer done');
        if (!complete) return;
        onSetupComplete();
        if (drawFrame) {
          hooks?.stage('first render done');
          hooks?.firstFrame();
        }
      });
    }
    return const SizedBox.shrink(key: ValueKey('test.stagedThree'));
  }

  @override
  void dispose() {}
}

/// RAi が開かない(Android、D-516)の再発防止: 3D のマスコット / 端末内モデルの準備が失敗しても RAi ホームとバーは出る。
void main() {
  group('3D を使うか (raiMascot3dAllowed)', () {
    test('テストでは使わない。端末は Android も含めて 3D(2026-11-23)', () {
      expect(raiMascot3dAllowed(test: true), isFalse);
      expect(raiMascot3dAllowed(test: false), isTrue);
    });
    testWidgets('モーションの抑制のときだけ 2D', (tester) async {
      late bool on, off;
      await tester.pumpWidget(MediaQuery(data: const MediaQueryData(disableAnimations: true), child: Builder(builder: (c) {
        on = raiMascotUses3d(c, true);
        return const SizedBox();
      })));
      await tester.pumpWidget(MediaQuery(data: const MediaQueryData(), child: Builder(builder: (c) {
        off = raiMascotUses3d(c, true);
        return const SizedBox();
      })));
      expect(on, isFalse);
      expect(off, isTrue);
    });
  });

  test('3D が失敗したら 2D に切り替わり、理由が診断に残る。試し直しで戻る', () {
    final c = ProviderContainer(overrides: [raiMascot3dSupportedProvider.overrideWithValue(true)]);
    addTearDown(c.dispose);
    expect(c.read(raiMascot3dProvider), isTrue);
    c.read(raiMascot3dFallbackProvider.notifier).fail('GL init failed');
    expect(c.read(raiMascot3dProvider), isFalse);
    expect(c.read(raiDiagnosticsProvider).single.area, '3d');
    // 2 回目の失敗は上書きしない(最初の理由を残す)。
    c.read(raiMascot3dFallbackProvider.notifier).fail('again');
    expect(c.read(raiMascot3dFallbackProvider), 'GL init failed');
    c.read(raiMascot3dFallbackProvider.notifier).reset();
    expect(c.read(raiMascot3dProvider), isTrue);
  });

  test('診断は新しい 30 件だけ残す', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    for (var i = 0; i < 40; i++) {
      c.read(raiDiagnosticsProvider.notifier).add('llm', 'e$i');
    }
    final log = c.read(raiDiagnosticsProvider);
    expect(log, hasLength(RaiDiagnostics.max));
    expect(log.first.message, 'e10');
    expect(log.last.message, 'e39');
  });

  Future<ProviderContainer> pump(WidgetTester tester, {RaiLlm? llm, RaiEmbeddingModel? embedding, List<Override> extra = const [], String location = Routes.rai}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    rootBundle.clear();
    final session = fakeSession();
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [session.toJson()], 'current': session.account.key}),
    });
    final acc = session.account;
    final registry = PluginRegistry()
      ..register(FakeSnsPlugin(
        posts: (_) => [Post(id: 'p1', account: acc, author: UserSummary(id: 'u1', account: acc, displayName: 'テスター'), createdAt: DateTime(2026, 10, 20), body: 'こんにちは')],
      ));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(registry),
        raiLlmProvider.overrideWithValue(llm ?? FakeRaiLlm(phase: RaiLlmPhase.ready)),
        raiEmbeddingModelProvider.overrideWithValue(embedding ?? FakeRaiEmbeddingModel()),
        deviceRamReaderProvider.overrideWithValue(() async => (totalMb: 8192, availableMb: 4096)),
        ...extra,
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    c.read(routerProvider).go(location);
    await tester.pumpAndSettle();
    return c;
  }

  void expectRaiOpen() {
    expect(find.byType(RaiHomeScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('rai.bar')), findsOneWidget);
    expect(find.byKey(const ValueKey('rai.chat.empty')), findsOneWidget);
  }

  testWidgets('端末内 LLM / 埋め込みモデルの確かめが投げても RAi は開き、失敗は診断に残る', (tester) async {
    final c = await pump(tester, llm: _ThrowingRaiLlm(), embedding: _ThrowingRaiEmbeddingModel(), extra: [developerModeProvider.overrideWithValue(true)]);
    expectRaiOpen();
    expect(tester.takeException(), isNull);
    // バーとサイドバーの診断が状態を読む(確かめが走る)。
    c.read(raiProvider.notifier).toggleSidebar(open: true);
    await tester.pumpAndSettle();
    final areas = c.read(raiDiagnosticsProvider).map((d) => d.area).toSet();
    expect(areas, contains('llm'));
    expect(areas, contains('embedding'));
  });

  testWidgets('3D の土台を作るときに投げたら、2D の RAi に切り替えて開く', (tester) async {
    final c = await pump(tester, extra: [
      raiMascot3dSupportedProvider.overrideWithValue(true),
      raiThreeFactoryProvider.overrideWithValue(({required onSetupComplete, required setup, loadingWidget, size, settings, hooks}) => throw StateError('initOpenGLAngle: eglInitialize failed (fake)')),
    ]);
    expectRaiOpen();
    expect(tester.takeException(), isNull);
    expect(c.read(raiMascot3dFallbackProvider), contains('eglInitialize failed'));
    expect(c.read(raiMascot3dProvider), isFalse);
    // 3D の層は外れ、背景の RAi は 2D で出る。
    expect(find.byType(RaiMascot3d), findsNothing);
    expect(find.descendant(of: find.byType(RaiMascotLayer), matching: find.byType(RaiMascot)), findsOneWidget);
    expect(c.read(raiDiagnosticsProvider).map((d) => d.area), contains('3d'));
  });

  testWidgets('3D の準備が終わらない(GL の初期化が止まる)ときは、待ち時間を過ぎたら 2D に切り替える。待つ間も画面を覆わない', (tester) async {
    final c = await pump(tester, location: Routes.raiAsk, extra: [
      raiMascot3dSupportedProvider.overrideWithValue(true),
      raiThreeFactoryProvider.overrideWithValue(({required onSetupComplete, required setup, loadingWidget, size, settings, hooks}) => _StuckThree(loadingWidget)),
    ]);
    // 待っている間: RAi ホームとバーは出ている。3D の層は何も描かない(読み込み中の面で覆わない)。
    expectRaiOpen();
    expect(find.byType(RaiMascot3d), findsOneWidget);
    expect(find.byKey(const ValueKey('test.stuckThree')), findsOneWidget);
    expect(find.descendant(of: find.byType(RaiMascot3d), matching: find.byType(CircularProgressIndicator)), findsNothing);
    expect(c.read(raiMascot3dFallbackProvider), isNull);
    await tester.pump(raiMascot3dTimeout + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(c.read(raiMascot3dFallbackProvider), contains('not ready'));
    expect(find.byType(RaiMascot3d), findsNothing);
    expect(find.descendant(of: find.byType(RaiMascotLayer), matching: find.byType(RaiMascot)), findsOneWidget);
    expectRaiOpen();
    expect(tester.takeException(), isNull);
  });

  testWidgets('3D の準備の段階が診断に残り、段階の中の例外は段階の名前付きで 2D に切り替える (D-520)', (tester) async {
    final c = await pump(tester, extra: [
      raiMascot3dSupportedProvider.overrideWithValue(true),
      raiThreeFactoryProvider.overrideWithValue(({required onSetupComplete, required setup, loadingWidget, size, settings, hooks}) => _StagedThree(onSetupComplete: onSetupComplete, hooks: hooks, failAt: 'renderer start')),
    ]);
    await tester.pumpAndSettle();
    expectRaiOpen();
    expect(tester.takeException(), isNull);
    final reason = c.read(raiMascot3dFallbackProvider);
    expect(reason, startsWith('renderer start: '));
    expect(reason, contains('glGetString returned null'));
    expect(reason, contains('last stage: renderer start'));
    final log = c.read(raiDiagnosticsProvider).where((d) => d.area == '3d').map((d) => d.message).toList();
    expect(log.where((m) => m.startsWith('stage ')).map((m) => m.split(' +').first), containsAllInOrder(['stage widget created', 'stage angle init start', 'stage texture done', 'stage renderer start']));
    expect(find.byType(RaiMascot3d), findsNothing);
  });

  testWidgets('Android: 準備が終わっても最初の 1 枚が描けなければ、待ち時間で 2D に切り替え、理由に最後の段階を付ける (D-520)', (tester) async {
    final c = await pump(tester, extra: [
      raiMascot3dSupportedProvider.overrideWithValue(true),
      raiThreeFactoryProvider.overrideWithValue(({required onSetupComplete, required setup, loadingWidget, size, settings, hooks}) {
        // Android はテクスチャの解像度を抑える(テストの画面の DPR は 3)。
        expect(settings?.screenResolution, raiAndroidMaxTextureDpr);
        return _StagedThree(onSetupComplete: onSetupComplete, hooks: hooks, complete: true);
      }),
    ]);
    expect(c.read(raiMascot3dFallbackProvider), isNull);
    await tester.pump(raiMascot3dTimeout + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final reason = c.read(raiMascot3dFallbackProvider);
    expect(reason, contains('setup finished but no frame was drawn'));
    expect(reason, contains('last stage: setup complete'));
    expect(find.byType(RaiMascot3d), findsNothing);
    expectRaiOpen();
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('Android: 最初の 1 枚が描けたら準備ができた(待ち時間を過ぎても 3D のまま) (D-520)', (tester) async {
    final c = await pump(tester, extra: [
      raiMascot3dSupportedProvider.overrideWithValue(true),
      raiThreeFactoryProvider.overrideWithValue(({required onSetupComplete, required setup, loadingWidget, size, settings, hooks}) => _StagedThree(onSetupComplete: onSetupComplete, hooks: hooks, complete: true, drawFrame: true)),
    ]);
    await tester.pump(raiMascot3dTimeout + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(c.read(raiMascot3dFallbackProvider), isNull);
    expect(find.byType(RaiMascot3d), findsOneWidget);
    expect(c.read(raiDiagnosticsProvider).map((d) => d.message), contains(startsWith('stage first render done')));
    expectRaiOpen();
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('iOS / macOS は今までどおり準備の終わりで準備ができた(最初の 1 枚を待たない) (D-520)', (tester) async {
    final c = await pump(tester, extra: [
      raiMascot3dSupportedProvider.overrideWithValue(true),
      raiThreeFactoryProvider.overrideWithValue(({required onSetupComplete, required setup, loadingWidget, size, settings, hooks}) {
        expect(settings?.screenResolution, isNull);
        return _StagedThree(onSetupComplete: onSetupComplete, hooks: hooks, complete: true);
      }),
    ]);
    await tester.pump(raiMascot3dTimeout + const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(c.read(raiMascot3dFallbackProvider), isNull);
    expect(find.byType(RaiMascot3d), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('開発者モードのサイドバーに診断が出る', (tester) async {
    final c = await pump(tester, extra: [developerModeProvider.overrideWithValue(true)]);
    c.read(raiMascot3dFallbackProvider.notifier).fail('GL init failed');
    c.read(raiProvider.notifier).toggleSidebar(open: true);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rai.sidebar.diagnostics')), findsOneWidget);
    expect(find.textContaining('失敗したので 2D に切り替えました'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rai.sidebar.diagnostics.retry3d')));
    await tester.pumpAndSettle();
    expect(c.read(raiMascot3dFallbackProvider), isNull);
  });
}
