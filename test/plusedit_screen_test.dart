import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_screen.dart';
import 'package:rasq_client/features/rai/rai_embedding_model.dart';
import 'package:rasq_client/features/rai/rai_functions.dart';
import 'package:rasq_client/features/rai/rai_llm.dart';
import 'package:rasq_client/features/rai/rai_providers.dart';
import 'package:rasq_client/features/rai/rai_reference_providers.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';

import 'support/fake_rai_embedding_model.dart';
import 'support/fake_rai_llm.dart';

// D-713: PlusEdit モードの画面(タイムライン・選ぶ・音声の分離・長押しで動かす・効果)。
void main() {
  Future<void> pump(WidgetTester tester, PlusEditProject p, List<String> shown, {FakeRaiLlm? llm}) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final manager = OverlayManager();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        overlayManagerProvider.overrideWithValue(manager),
        if (llm != null) ...[
          raiLlmProvider.overrideWithValue(llm),
          raiEmbeddingModelProvider.overrideWithValue(FakeRaiEmbeddingModel()),
          deviceRamReaderProvider.overrideWithValue(() async => (totalMb: 8192, availableMb: 4096)),
        ],
      ],
      child: MaterialApp(
        theme: RasqTheme.light(),
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OverlayHost(
          manager: manager,
          child: PlusEditScreen(project: p, preview: (_, top, _) {
            shown.add(top?.id ?? '-');
            return const ColoredBox(color: Colors.black);
          }),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder panelScroll() => find.descendant(of: find.byKey(const ValueKey('exedit.panel')), matching: find.byType(Scrollable)).first;

  /// 道具の種類を選ぶ (D-733)。
  Future<void> genre(WidgetTester tester, String label) async {
    // D-756: 道具を出していれば × で種類の並びに戻してから選ぶ。
    if (find.byKey(const ValueKey('exedit.genres')).evaluate().isEmpty) {
      await tester.tap(find.byKey(const ValueKey('exedit.tools.close')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  /// FOW の中を送って、見えるところへ(作られていても画面の外のことがある)。
  Future<void> reveal(WidgetTester tester, Finder f, {double delta = 200}) async {
    await tester.scrollUntilVisible(f, delta, scrollable: panelScroll());
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }

  const v1 = PlusEditObject(id: 'v1', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/tmp/v1.mp4', name: 'v1.mp4', sourceLength: Duration(seconds: 4));
  const v2 = PlusEditObject(id: 'v2', kind: PlusEditKind.video, layer: 1, start: Duration(seconds: 1), length: Duration(seconds: 2), path: '/tmp/v2.mp4', name: 'v2.mp4');

  testWidgets('レイヤーの番号とオブジェクト。見本はいまの位置でいちばん上の動画', (tester) async {
    final shown = <String>[];
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1, v2]), shown);
    expect(find.text('レイヤー1'), findsOneWidget);
    expect(find.text('レイヤー4'), findsOneWidget);
    expect(find.byKey(const ValueKey('exedit.object.v1')), findsOneWidget);
    expect(shown.last, 'v1', reason: '0 秒は v1 だけ');
    // 1.5 秒の所を押すと、上のレイヤーの v2。
    final tl = tester.getTopLeft(find.byKey(const ValueKey('exedit.timeline')));
    await tester.tapAt(tl + const Offset(90, 4));
    await tester.pumpAndSettle();
    expect(shown.last, 'v2');
  });

  testWidgets('2本指で拡大し、3本指で指の下とは別の選択済みオブジェクトを動かす', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1, v2]), []);
    final timeline = find.byKey(const ValueKey('exedit.timeline'));
    final bar = find.byKey(const ValueKey('exedit.object.v1'));
    final preview = tester.getTopLeft(timeline) + const Offset(0, -140);
    final before = tester.getSize(bar).width;
    final a = await tester.startGesture(preview + const Offset(80, 0));
    final b = await tester.startGesture(preview + const Offset(180, 0));
    await b.moveBy(const Offset(50, 0));
    await b.up();
    await a.up();
    await tester.pumpAndSettle();
    expect(tester.getSize(bar).width, closeTo(before * 1.5, 1));

    await tester.tap(bar);
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final from = tester.getTopLeft(bar);
    final fingers = [
      for (final dx in [80.0, 120.0, 160.0])
        await tester.startGesture(preview + Offset(dx, 0)),
    ];
    for (final finger in fingers) {
      await finger.moveBy(const Offset(90, 88));
    }
    for (final finger in fingers.reversed) {
      await finger.up();
    }
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(bar) - from, const Offset(90, 88));
  });

  testWidgets('RAi は編集中のプロジェクトを読み、検証済みの編集をタイムラインに反映する', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1, v2]), []);
    final editor = find.byType(PlusEditScreen);
    final container = ProviderScope.containerOf(tester.element(editor));
    final runner = container.read(Provider(RaiFunctionRunner.new));
    final timeline = await runner.run(const RaiFunctionCall(name: 'exedit.get'));
    expect(timeline.fetched, isTrue);
    expect(timeline.text, contains('id=v2'));
    final bar = find.byKey(const ValueKey('exedit.object.v2'));
    final from = tester.getTopLeft(bar);
    final result = await runner.run(const RaiFunctionCall(
      name: 'exedit.move',
      args: {'id': 'v2', 'at_ms': '2000', 'layer': '3'},
    ));
    expect(result.ok, isTrue);
    expect(raiIsMutating('exedit.move'), isTrue);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(bar) - from, const Offset(60, 44));

    final invalid = await runner.run(const RaiFunctionCall(
      name: 'exedit.move',
      args: {'id': 'v2', 'at_ms': '2000', 'layer': '1'},
    ));
    expect(invalid.ok, isFalse, reason: 'レイヤー1にあるオブジェクトと重なる');
  });

  testWidgets('PlusEdit 上の RAi でオブジェクトを読んだあと、承認ボタンで移動する', (tester) async {
    rootBundle.clear();
    final llm = FakeRaiLlm(phase: RaiLlmPhase.ready);
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1, v2]), [], llm: llm);
    final container = ProviderScope.containerOf(tester.element(find.byType(PlusEditScreen)));
    await tester.runAsync(() => container.read(raiReferenceProvider.future));
    await tester.pumpAndSettle();
    final raiButton = find.byKey(const ValueKey('exedit.rai'));
    expect(
      find.descendant(of: raiButton, matching: find.byWidgetPredicate(
        (widget) => widget is Image && widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == 'assets/images/rai_icon.png',
      )),
      findsOneWidget,
    );
    await tester.tap(raiButton);
    await tester.pumpAndSettle();
    llm.replies.addAll([
      'PlusEditで編集中の動画を移動する',
      '',
      'タイムラインを確認します [[call:exedit.get]]',
      '2秒の位置へ移動します [[call:exedit.move|id=v2|at_ms=2000|layer=3]]',
    ]);
    final bar = find.byKey(const ValueKey('exedit.object.v2'));
    final from = tester.getTopLeft(bar);
    await tester.enterText(find.byKey(const ValueKey('rai.input')), 'zzzz qqqq');
    await tester.tap(find.byKey(const ValueKey('rai.ask')));
    await tester.pumpAndSettle();
    expect(llm.systems.last, contains('exedit.move'));
    expect(tester.getTopLeft(bar), from);
    final held = container.read(raiProvider).log.first.approval;
    expect(held, isNotNull);
    await tester.tap(find.byKey(ValueKey('rai.chat.approve.$held')));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(bar) - from, const Offset(60, 44));
  });

  testWidgets('D-962: RAi で置く・値を変える・消す・音声の自動配置', (tester) async {
    const a = PlusEditObject(id: 'a1', kind: PlusEditKind.audio, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/tmp/a1.m4a', name: 'a1.m4a', sourceLength: Duration(seconds: 4));
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [a]), []);
    final container = ProviderScope.containerOf(tester.element(find.byType(PlusEditScreen)));
    final runner = container.read(Provider(RaiFunctionRunner.new));
    final objects = find.byWidgetPredicate((w) => w.key is ValueKey<String> && RegExp(r'^exedit\.object\.[^.]+$').hasMatch((w.key! as ValueKey<String>).value));
    for (final name in ['exedit.add', 'exedit.delete', 'exedit.set', 'exedit.audioLayout']) {
      expect(raiIsMutating(name), isTrue, reason: name);
    }
    final added = await runner.run(const RaiFunctionCall(name: 'exedit.add', args: {'kind': 'shape', 'shape': 'star', 'at_ms': '1000'}));
    expect(added.ok, isTrue);
    final id = RegExp(r'id=(\S+)').firstMatch(added.text)!.group(1)!;
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('exedit.object.$id')), findsOneWidget);
    expect((await runner.run(RaiFunctionCall(name: 'exedit.set', args: {'id': id, 'key': 'param.sides', 'value': '7'}))).ok, isTrue);
    expect((await runner.run(RaiFunctionCall(name: 'exedit.set', args: {'id': id, 'key': 'path', 'value': '1'}))).ok, isFalse);
    final got = await runner.run(const RaiFunctionCall(name: 'exedit.get'));
    expect(got.text, contains('shape=star'));
    expect((await runner.run(RaiFunctionCall(name: 'exedit.delete', args: {'id': id}))).ok, isTrue);
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('exedit.object.$id')), findsNothing);
    expect(objects, findsOneWidget);
    expect((await runner.run(const RaiFunctionCall(name: 'exedit.audioLayout'))).ok, isTrue);
    await tester.pumpAndSettle();
    expect(objects, findsNWidgets(4), reason: '音声 + アイコン・波形・シークバー');
    expect((await runner.run(const RaiFunctionCall(name: 'exedit.audioLayout'))).ok, isFalse, reason: '2 回目は何もしない');
    await tester.pumpAndSettle();
  });

  testWidgets('選ぶと帯から効果の FOW、音声を分離すると音声のオブジェクトができて閉じる', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]), []);
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('exedit.opacity')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('exedit.splitAudio')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.splitAudio')), findsNothing);
    expect(find.byKey(const ValueKey('exedit.panel')), findsNothing, reason: '分離で確定して閉じる');
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exedit.object.o')), findsOneWidget);
  });

  testWidgets('長押しして動かす: 横で時間、縦でレイヤー', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1, v2]), []);
    final bar = find.byKey(const ValueKey('exedit.object.v2'));
    final g = await tester.startGesture(tester.getCenter(bar));
    await tester.pump(const Duration(milliseconds: 600));
    await g.moveBy(const Offset(120, 44 * 2));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    final left = tester.getTopLeft(find.byKey(const ValueKey('exedit.object.v2')));
    final tl = tester.getTopLeft(find.byKey(const ValueKey('exedit.timeline')));
    expect(left.dx - tl.dx, closeTo(180, 2), reason: '1 秒 = 60px から 2 秒分右へ → 3 秒');
    expect(left.dy - tl.dy, closeTo(24 + 3 * 44 + 4, 2), reason: 'レイヤー2 → レイヤー4');
  });

  testWidgets('フィルタを足すと、動画の上のレイヤーに色の補正のパネル', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]), []);
    expect(find.byKey(const ValueKey('exedit.addFilter')), findsNothing, reason: '道具は種類ごと(最初は種類の並び、D-756)');
    await genre(tester, 'オブジェクト');
    await tester.tap(find.byKey(const ValueKey('exedit.addFilter')));
    await tester.pumpAndSettle();
    final added = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exedit.object.o'));
    expect(added, findsOneWidget);
    await tester.tap(added);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.brightness')), findsOneWidget);
    expect(find.text('色の補正'), findsWidgets);
  });

  testWidgets('FOW のキャンセルで開いたときに戻す / OK でそのまま。閉じたあとも選んだまま、右のハンドルで長さ', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]), []);
    double opacity() => tester.widget<Slider>(find.byKey(const ValueKey('exedit.opacity'))).value;
    Future<void> open() async {
      await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
      await tester.pumpAndSettle();
    }

    await open();
    await tester.drag(find.byKey(const ValueKey('exedit.opacity')), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(opacity(), lessThan(0.5));
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    await open();
    expect(opacity(), 1, reason: 'キャンセルで戻る');
    await tester.drag(find.byKey(const ValueKey('exedit.opacity')), const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await open();
    expect(opacity(), lessThan(0.5), reason: 'OK でそのまま');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    // 閉じたあとも選んだまま: 右のハンドルで 1 秒短く。
    double width() => tester.getSize(find.byKey(const ValueKey('exedit.object.v1'))).width;
    final w0 = width();
    await tester.drag(find.byKey(const ValueKey('exedit.handle.end.v1')), const Offset(-60, 0));
    await tester.pumpAndSettle();
    expect(width(), closeTo(w0 - 60, 4));
  });

  testWidgets('図形を足すと扇形の効果つき: 見出しは「扇形(図形)」で扇形のパラメーターは上に。効果を足し、開く角度をトランジションで変化させる。グループはレイヤーの数', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]), []);
    await genre(tester, 'オブジェクト');
    await tester.tap(find.byKey(const ValueKey('exedit.addShape')));
    await tester.pumpAndSettle();
    final shape = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exedit.object.o'));
    await tester.tap(shape);
    await tester.pumpAndSettle();
    expect(find.text('扇形(図形)'), findsOneWidget);
    expect(find.text('開く角度(度)'), findsOneWidget, reason: '扇形のパラメーターはノードでなく上に');
    // 効果を足す: ノイズ。
    await reveal(tester, find.byKey(const ValueKey('exedit.addEffect')), delta: 200);
    await tester.tap(find.byKey(const ValueKey('exedit.addEffect')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exedit.pick.noise')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('粒の大きさ'), delta: -200);
    expect(find.text('粒の大きさ'), findsOneWidget, reason: '足した効果のノードは開いておく');
    // 開く角度: 値のボタン(灰の点、90)→ トランジションの FOW で加速度移動 → 終わり 180。
    final angle = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.endsWith('.angle.value'));
    await reveal(tester, angle, delta: -200);
    expect(find.descendant(of: angle, matching: find.text('90.0')), findsOneWidget);
    await tester.tap(angle);
    await tester.pumpAndSettle();
    expect(find.text('直線移動'), findsOneWidget);
    expect(find.text('だんだん速く変わります'), findsOneWidget, reason: 'トランジションの説明');
    await tester.tap(find.text('加速度移動'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const ValueKey('exedit.value.curveButton')), matching: find.text('加速度移動')), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('exedit.value.to')), '180');
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: angle, matching: find.text('90.0→180.0')), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exedit.addGroup')));
    await tester.pumpAndSettle();
    final groups = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exedit.object.o'));
    await tester.tap(groups.last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.groupLayers')), findsOneWidget);
  });
}
