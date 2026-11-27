import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_client/features/media/exedit/exedit_model.dart';
import 'package:rasq_client/features/media/exedit/exedit_screen.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';

// D-713: ExEdit モードの画面(タイムライン・選ぶ・音声の分離・長押しで動かす・効果)。
void main() {
  Future<void> pump(WidgetTester tester, ExEditProject p, List<String> shown) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final manager = OverlayManager();
    await tester.pumpWidget(ProviderScope(
      overrides: [overlayManagerProvider.overrideWithValue(manager)],
      child: MaterialApp(
        theme: RasqTheme.light(),
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OverlayHost(
          manager: manager,
          child: ExEditScreen(project: p, preview: (_, top, _) {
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
    await tester.tap(find.byKey(const ValueKey('exedit.genre')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  /// FOW の中を送って、見えるところへ(作られていても画面の外のことがある)。
  Future<void> reveal(WidgetTester tester, Finder f, {double delta = 200}) async {
    await tester.scrollUntilVisible(f, delta, scrollable: panelScroll());
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }

  const v1 = ExEditObject(id: 'v1', kind: ExEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/tmp/v1.mp4', name: 'v1.mp4', sourceLength: Duration(seconds: 4));
  const v2 = ExEditObject(id: 'v2', kind: ExEditKind.video, layer: 1, start: Duration(seconds: 1), length: Duration(seconds: 2), path: '/tmp/v2.mp4', name: 'v2.mp4');

  testWidgets('レイヤーの番号とオブジェクト。見本はいまの位置でいちばん上の動画', (tester) async {
    final shown = <String>[];
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1, v2]), shown);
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

  testWidgets('選ぶと帯から効果の FOW、音声を分離すると音声のオブジェクトができて閉じる', (tester) async {
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1]), []);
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
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1, v2]), []);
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
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1]), []);
    expect(find.byKey(const ValueKey('exedit.addFilter')), findsNothing, reason: '道具は種類ごと(最初は素材)');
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
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1]), []);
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

  testWidgets('図形を足すと扇形の効果つき、FOW で効果を足し、パラメーターを変化させる(終わりとカーブ)。グループはレイヤーの数', (tester) async {
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1]), []);
    await genre(tester, 'オブジェクト');
    await tester.tap(find.byKey(const ValueKey('exedit.addShape')));
    await tester.pumpAndSettle();
    final shape = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exedit.object.o'));
    await tester.tap(shape);
    await tester.pumpAndSettle();
    expect(find.text('扇形'), findsWidgets);
    expect(find.text('開く角度(度)'), findsOneWidget);
    // 効果を足す: ノイズ(FOW のいちばん下の「効果を追加」→ 効果の検索 FOW、D-731)。
    await reveal(tester, find.byKey(const ValueKey('exedit.addEffect')), delta: 200);
    await tester.tap(find.byKey(const ValueKey('exedit.addEffect')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('exedit.effectSearch.input')), 'ノイ');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.pick.edge')), findsNothing, reason: '名前で絞る');
    await tester.tap(find.byKey(const ValueKey('exedit.pick.noise')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('粒の大きさ'), delta: -200);
    expect(find.text('粒の大きさ'), findsOneWidget, reason: '足した効果のノードは開いておく');
    expect(find.text('開く角度(度)'), findsNothing, reason: 'ほかのノードは閉じる');
    // 扇形のノードを開き直して、開く角度を変化させる。
    final fan = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exedit.effect.o'));
    final fanTitle = find.descendant(of: fan, matching: find.text('扇形'));
    await reveal(tester, fanTitle, delta: -200);
    await tester.tap(fanTitle);
    await tester.pumpAndSettle();
    final animate = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exedit.animate.') && (w.key! as ValueKey<String>).value.endsWith('.angle'));
    await tester.ensureVisible(animate);
    await tester.tap(animate);
    await tester.pumpAndSettle();
    expect(find.text('終わり'), findsOneWidget);
    // 区間の値のボタン(始まり → 終わり)から値の FOW: 変化のしかたを選ぶ (D-732)。
    final segButton = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.endsWith('.angle.seg0.value'));
    expect(find.descendant(of: segButton, matching: find.text('90 → 90')), findsOneWidget);
    await tester.ensureVisible(segButton);
    await tester.tap(segButton);
    await tester.pumpAndSettle();
    expect(find.text('直線移動'), findsOneWidget);
    await tester.tap(find.text('加速度移動'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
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
