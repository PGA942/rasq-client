import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/media/exedit/exedit_model.dart';
import 'package:rasq_client/features/media/exedit/exedit_screen.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

// D-728: 再生位置が帯の押す / 長押しを取らない・目盛りをなぞると動く。オブジェクトの FOW は下から出て、効果はノードで繋ぐ。
void main() {
  const v1 = ExEditObject(id: 'v1', kind: ExEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/tmp/v1.mp4', name: 'v1.mp4', sourceLength: Duration(seconds: 4));
  const v2 = ExEditObject(id: 'v2', kind: ExEditKind.video, layer: 1, start: Duration(seconds: 1), length: Duration(seconds: 2), path: '/tmp/v2.mp4', name: 'v2.mp4');

  late OverlayManager manager;
  var at = Duration.zero;

  Future<void> pump(WidgetTester tester, ExEditProject p) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    manager = OverlayManager();
    at = Duration.zero;
    await tester.pumpWidget(ProviderScope(
      overrides: [overlayManagerProvider.overrideWithValue(manager)],
      child: MaterialApp(
        theme: RasqTheme.light(),
        locale: const Locale('ja'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OverlayHost(
          manager: manager,
          child: ExEditScreen(project: p, preview: (_, _, t) {
            at = t;
            return const ColoredBox(color: Colors.black);
          }),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder panelScroll() => find.descendant(of: find.byKey(const ValueKey('exedit.panel')), matching: find.byType(Scrollable)).first;
  Future<void> reveal(WidgetTester tester, Finder f, {double delta = 200}) async {
    await tester.scrollUntilVisible(f, delta, scrollable: panelScroll());
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }

  Finder byPrefix(String prefix) => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith(prefix));

  test('ExEdit はアプリのナビゲーター(OverlayHost の下)のルート', () {
    expect(Routes.exEdit, '/media-editor/exedit');
  });

  testWidgets('再生位置: 帯の長押しでは動かない。線の上の帯も押せる。目盛りを押す / なぞると動く', (tester) async {
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1, v2]));
    final bar = find.byKey(const ValueKey('exedit.object.v1'));
    final r = tester.getRect(bar);
    final pxPerSec = r.width / 4;

    // 長押し(動かさない)→ 再生位置はそのまま。
    await tester.longPressAt(r.center);
    await tester.pumpAndSettle();
    expect(at, Duration.zero, reason: '帯の長押しで再生位置が吸われない');

    // 目盛りを押す → 2 秒。
    final ruler = tester.getRect(find.byKey(const ValueKey('exedit.ruler')));
    await tester.tapAt(Offset(r.left + pxPerSec * 2, ruler.center.dy));
    await tester.pumpAndSettle();
    expect(at.inMilliseconds, closeTo(2000, 50));

    // 再生位置の線の真上の帯を押すと、その帯の FOW が開く。
    await tester.tapAt(Offset(r.left + pxPerSec * 2, r.center.dy));
    await tester.pumpAndSettle();
    expect(manager.contains('exedit.object'), isTrue);
    expect(find.byKey(const ValueKey('exedit.panel')), findsOneWidget);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    // 目盛りをなぞる → 3 秒あたり。
    await tester.dragFrom(Offset(r.left + pxPerSec * 2, ruler.center.dy), Offset(pxPerSec, 0));
    await tester.pumpAndSettle();
    expect(at.inMilliseconds, closeTo(3000, 120));
  });

  testWidgets('オブジェクトの FOW は下から出る。開いたまま別の帯を押すと中身が替わる', (tester) async {
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1, v2]));
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    final panel = tester.getRect(find.byKey(const ValueKey('exedit.panel')));
    expect(panel.bottom, closeTo(1000, 1), reason: '画面の下から');
    await reveal(tester, find.byKey(const ValueKey('exedit.node.source')));
    expect(find.byKey(const ValueKey('exedit.node.source')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('exedit.node.source')), matching: find.text('v1.mp4')), findsOneWidget);

    // 見えている所の v2 を押す(FOW の上側)。
    final v2Rect = tester.getRect(find.byKey(const ValueKey('exedit.object.v2')));
    expect(v2Rect.center.dy, lessThan(panel.top), reason: 'テストの前提: v2 は FOW に隠れていない');
    await tester.tap(find.byKey(const ValueKey('exedit.object.v2')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('exedit.node.source')));
    expect(find.descendant(of: find.byKey(const ValueKey('exedit.node.source')), matching: find.text('v2.mp4')), findsOneWidget);
  });

  testWidgets('効果のノード: 最下の「効果を追加」で繋ぐ・入れ替え・オフ・消す。キャンセルで全部戻る', (tester) async {
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1]));
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    Future<void> add(String id) async {
      await reveal(tester, find.byKey(const ValueKey('exedit.addEffect')));
      await tester.tap(find.byKey(const ValueKey('exedit.addEffect')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('exedit.pick.$id')));
      await tester.pumpAndSettle();
    }

    await add('noise');
    await add('edge');
    List<String> order() => [
          for (final e in tester.widgetList(byPrefix('exedit.effect.o')))
            if (!(e.key! as ValueKey<String>).value.contains(RegExp(r'\.(up|down|remove|enabled)\.'))) (e.key! as ValueKey<String>).value,
        ];
    final first = order();
    expect(first, hasLength(2));
    expect(find.text('粒の大きさ'), findsNothing, reason: '足したもの(エッジ)だけ開く');

    // 1 つ目(ノイズ)を下へ → 順番が入れ替わる。
    final noiseId = first.first.substring('exedit.effect.'.length);
    await reveal(tester, find.byKey(ValueKey('exedit.effect.down.$noiseId')), delta: -200);
    await tester.tap(find.byKey(ValueKey('exedit.effect.down.$noiseId')));
    await tester.pumpAndSettle();
    expect(order(), [first[1], first[0]]);

    // オフにして、消す。
    await tester.tap(find.byKey(ValueKey('exedit.effect.enabled.$noiseId')));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byKey(ValueKey('exedit.effect.enabled.$noiseId'))).value, isFalse);
    await tester.tap(find.byKey(ValueKey('exedit.effect.remove.$noiseId')));
    await tester.pumpAndSettle();
    expect(order(), [first[1]]);

    // キャンセル → 効果は無いまま。開き直すとノードはオブジェクトだけ。
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    expect(manager.contains('exedit.object'), isFalse);
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    expect(order(), isEmpty);
  });

  testWidgets('値の FOW: 区間のボタン「始まり → 終わり」から数を入れ、中間点を足す / 消す。キャンセルで戻る。効果の検索は種類で絞れる', (tester) async {
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1]));
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    await reveal(tester, find.byKey(const ValueKey('exedit.addEffect')));
    await tester.tap(find.byKey(const ValueKey('exedit.addEffect')));
    await tester.pumpAndSettle();
    expect(find.text('効果を追加'), findsWidgets, reason: '「効果を足す」から改称');
    await tester.tap(find.byKey(const ValueKey('exedit.effectSearch.genre.transform')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.pick.noise')), findsNothing, reason: '変形だけ');
    await tester.tap(find.byKey(const ValueKey('exedit.pick.rotate3d')));
    await tester.pumpAndSettle();

    Finder byEnd(String end) => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.endsWith(end));
    // X 軸を変化させる → 区間は 1 つ(0 → 0)。
    final animateRx = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exedit.animate.') && (w.key! as ValueKey<String>).value.endsWith('.rx'));
    await reveal(tester, animateRx, delta: -200);
    await tester.tap(animateRx);
    await tester.pumpAndSettle();
    final seg0 = byEnd('.rx.seg0.value');
    await reveal(tester, seg0);
    expect(find.descendant(of: seg0, matching: find.text('0 → 0')), findsOneWidget);

    // 値の FOW: 終わりを 90 に、真ん中で分ける。
    await tester.tap(seg0);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('exedit.value.to')), '90');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exedit.value.split')));
    await tester.pumpAndSettle();
    expect(find.text('区間 1 / 2(0% 〜 50%)'), findsOneWidget);
    expect((tester.widget<TextField>(find.byKey(const ValueKey('exedit.value.to'))).controller!.text), '45', reason: '分けた所の値');
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: byEnd('.rx.seg0.value'), matching: find.text('0 → 45')), findsOneWidget);
    await reveal(tester, byEnd('.rx.seg1.value'));
    expect(find.descendant(of: byEnd('.rx.seg1.value'), matching: find.text('45 → 90')), findsOneWidget);

    // 区間 1 の終わりの中間点を消して、キャンセル → 2 区間に戻る。
    await reveal(tester, byEnd('.rx.seg0.value'), delta: -200);
    await tester.tap(byEnd('.rx.seg0.value'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exedit.value.removeMid')));
    await tester.pumpAndSettle();
    expect(byEnd('.rx.seg1.value'), findsNothing);
    await tester.tap(find.text('キャンセル').last);
    await tester.pumpAndSettle();
    await reveal(tester, byEnd('.rx.seg1.value'));
    expect(byEnd('.rx.seg1.value'), findsOneWidget, reason: 'キャンセルで中間点が戻る');
  });

  testWidgets('道具は種類ごと: 素材 → オブジェクト → 画面 → 表示', (tester) async {
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1]));
    expect(find.byKey(const ValueKey('exedit.addVideo')), findsOneWidget);
    expect(find.byKey(const ValueKey('exedit.addShape')), findsNothing);
    for (final (label, key) in [('オブジェクト', 'exedit.addShape'), ('画面', 'exedit.blur'), ('表示', 'exedit.zoomIn'), ('素材', 'exedit.addAudio')]) {
      await tester.tap(find.byKey(const ValueKey('exedit.genre')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: label);
    }
  });
}
