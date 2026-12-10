import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_screen.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

// D-728〜D-738: 再生位置・オブジェクトの FOW(下から)・効果のノード・制御点・トランジションの FOW・効果の検索・道具のジャンル。
void main() {
  const v1 = PlusEditObject(id: 'v1', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/tmp/v1.mp4', name: 'v1.mp4', sourceLength: Duration(seconds: 4));
  const v2 = PlusEditObject(id: 'v2', kind: PlusEditKind.video, layer: 1, start: Duration(seconds: 1), length: Duration(seconds: 2), path: '/tmp/v2.mp4', name: 'v2.mp4');

  late OverlayManager manager;
  var at = Duration.zero;

  Future<void> pump(WidgetTester tester, PlusEditProject p) async {
    tester.view.physicalSize = const Size(1200, 2400);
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
          child: PlusEditScreen(project: p, preview: (_, _, t) {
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

  test('PlusEdit はアプリのナビゲーター(OverlayHost の下)のルート', () {
    expect(Routes.plusEdit, '/media-editor/exedit');
  });

  Future<void> longPressBar(WidgetTester tester, String id, {Offset? at}) async {
    final r = tester.getRect(find.byKey(ValueKey('exedit.object.$id')));
    await tester.longPressAt(at ?? r.center);
    await tester.pumpAndSettle();
  }

  testWidgets('再生位置: 帯の長押し(動かさない)はメニューで、再生位置は動かない。線の上の帯も押せる。目盛りを押す / なぞると動く', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1, v2]));
    final r = tester.getRect(find.byKey(const ValueKey('exedit.object.v1')));
    final pxPerSec = r.width / 4;

    await longPressBar(tester, 'v1');
    expect(at, Duration.zero, reason: '帯の長押しで再生位置が吸われない');
    expect(find.text('コピー'), findsOneWidget, reason: '帯のメニュー');
    manager.close('exedit.bar.menu');
    await tester.pumpAndSettle();

    final ruler = tester.getRect(find.byKey(const ValueKey('exedit.ruler')));
    await tester.tapAt(Offset(r.left + pxPerSec * 2, ruler.center.dy));
    await tester.pumpAndSettle();
    expect(at.inMilliseconds, closeTo(2000, 50));

    await tester.tapAt(Offset(r.left + pxPerSec * 2, r.center.dy));
    await tester.pumpAndSettle();
    expect(manager.contains('exedit.object'), isTrue);
    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();

    await tester.dragFrom(Offset(r.left + pxPerSec * 2, ruler.center.dy), Offset(pxPerSec, 0));
    await tester.pumpAndSettle();
    expect(at.inMilliseconds, closeTo(3000, 120));
  });

  testWidgets('見本: 押すと再生 / 一時停止、止まっている間は真ん中に再生ボタン、右下に「いま/全体」', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]));
    expect(find.byKey(const ValueKey('exedit.play.button')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('exedit.time'))).data, '0:00.0/0:04.0');
    await tester.tap(find.byKey(const ValueKey('exedit.play')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const ValueKey('exedit.play.button')), findsNothing, reason: '再生中');
    await tester.tap(find.byKey(const ValueKey('exedit.play')));
    await tester.pump();
    expect(find.byKey(const ValueKey('exedit.play.button')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('exedit.time'))).data, isNot('0:00.0/0:04.0'));
  });

  testWidgets('PlusEdit の間はほかの FOW(コンポーザーなど)を出さない。閉じると戻す', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]));
    unawaited(manager.showFow<void>(id: 'composer.test', builder: (_, _) => const Text('COMPOSER')));
    await tester.pumpAndSettle();
    expect(find.text('COMPOSER'), findsNothing, reason: 'PlusEdit の前に出ない');
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.panel')), findsOneWidget, reason: 'PlusEdit の FOW は出す');
    manager.close('exedit.object', result: true);
    await tester.pumpWidget(ProviderScope(overrides: [overlayManagerProvider.overrideWithValue(manager)], child: MaterialApp(home: OverlayHost(manager: manager, child: const SizedBox()))));
    await tester.pumpAndSettle();
    expect(find.text('COMPOSER'), findsOneWidget, reason: 'PlusEdit を閉じたら戻す');
  });

  testWidgets('オブジェクトの FOW: 見出しは「名前(種類)」。開いたまま別の帯を押すと、その帯で開き直す', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1, v2]));
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    final panel = tester.getRect(find.byKey(const ValueKey('exedit.panel')));
    expect(panel.bottom, closeTo(1200, 1), reason: '画面の下から');
    expect(find.text('v1.mp4(動画)'), findsOneWidget);
    final v2Rect = tester.getRect(find.byKey(const ValueKey('exedit.object.v2')));
    expect(v2Rect.center.dy, lessThan(panel.top), reason: 'テストの前提: v2 は FOW に隠れていない');
    await tester.tapAt(v2Rect.center);
    await tester.pumpAndSettle();
    expect(find.text('v2.mp4(動画)'), findsOneWidget);
    expect(find.text('v1.mp4(動画)'), findsNothing);
  });

  Future<void> addEffect(WidgetTester tester, String id) async {
    await reveal(tester, find.byKey(const ValueKey('exedit.addEffect')));
    await tester.tap(find.byKey(const ValueKey('exedit.addEffect')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('exedit.pick.$id')));
    await tester.pumpAndSettle();
  }

  List<String> nodeIds(WidgetTester tester) => [
        for (final e in tester.widgetList(byPrefix('exedit.effect.o')))
          if (!(e.key! as ValueKey<String>).value.contains(RegExp(r'\.(up|down|more|enabled)\.'))) (e.key! as ValueKey<String>).value.substring('exedit.effect.'.length),
      ];

  testWidgets('効果のノード: 「効果を追加」(ノード検索と同じ形)で繋ぐ・入れ替え・オフ・「…」で消す。キャンセルで全部戻る', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]));
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    // 検索: 種類のチップで絞る・名前で探す。
    await reveal(tester, find.byKey(const ValueKey('exedit.addEffect')));
    await tester.tap(find.byKey(const ValueKey('exedit.addEffect')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.effectSearch')), findsOneWidget);
    await tester.tap(find.text('変形').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.pick.noise')), findsNothing, reason: '変形だけ');
    expect(find.byKey(const ValueKey('exedit.pick.rotate3d')), findsOneWidget);
    await tester.tap(find.text('すべて').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byKey(const ValueKey('exedit.effectSearch')), matching: find.byType(TextField)), 'ノイ');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.pick.edge')), findsNothing, reason: '名前で絞る');
    await tester.tap(find.byKey(const ValueKey('exedit.pick.noise')));
    await tester.pumpAndSettle();
    await addEffect(tester, 'edge');

    final first = nodeIds(tester);
    expect(first, hasLength(2));
    final noise = first.first;
    await reveal(tester, find.byKey(ValueKey('exedit.effect.down.$noise')), delta: -200);
    await tester.tap(find.byKey(ValueKey('exedit.effect.down.$noise')));
    await tester.pumpAndSettle();
    expect(nodeIds(tester), [first[1], first[0]]);
    await tester.tap(find.byKey(ValueKey('exedit.effect.enabled.$noise')));
    await tester.pumpAndSettle();
    expect(tester.widget<Switch>(find.byKey(ValueKey('exedit.effect.enabled.$noise'))).value, isFalse);
    // 「…」→ 複製 → 削除。
    await tester.tap(find.byKey(ValueKey('exedit.effect.more.$noise')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('複製'));
    await tester.pumpAndSettle();
    expect(nodeIds(tester), hasLength(3));
    await reveal(tester, find.byKey(ValueKey('exedit.effect.more.$noise')), delta: -200);
    await tester.tap(find.byKey(ValueKey('exedit.effect.more.$noise')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('削除').last);
    await tester.pumpAndSettle();
    expect(nodeIds(tester), hasLength(2));
    expect(nodeIds(tester).contains(noise), isFalse);

    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    expect(nodeIds(tester), isEmpty, reason: 'キャンセルで戻る');
  });

  testWidgets('制御点を左右にドラッグして動かす (D-771): 選んだ帯だけ', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [PlusEditObject(id: 'v1', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/tmp/v1.mp4', name: 'v1.mp4', sourceLength: Duration(seconds: 4), points: [0.5])]));
    expect(find.byKey(const ValueKey('exedit.point.v1.500')), findsOneWidget);
    await tester.drag(find.byKey(const ValueKey('exedit.pointDrag.v1.0')), const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.point.v1.500')), findsOneWidget, reason: '選んでいない帯では動かない');
    // 選ぶ(FOW はキャンセルで閉じる)。
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('キャンセル').last);
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byKey(const ValueKey('exedit.object.v1')));
    // 動き出すまでの遊び(kTouchSlop)のぶんを足す。
    await tester.drag(find.byKey(const ValueKey('exedit.pointDrag.v1.0')), Offset(bar.width / 4 + kTouchSlop, 0));
    await tester.pumpAndSettle();
    expect(byPrefix('exedit.point.v1.7'), findsOneWidget, reason: '0.5 → 0.75 ぐらい');
  });

  testWidgets('制御点: 帯の長押しで再生位置に足す / 消す。区間の行で移り、パラメーターの値のボタンは区間の「始まり→終わり」。トランジションの FOW で選ぶ', (tester) async {
    const fx = PlusEditEffect(id: 'fx', spec: 'rotate3d');
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [PlusEditObject(id: 'v1', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 4), path: '/tmp/v1.mp4', name: 'v1.mp4', sourceLength: Duration(seconds: 4), effects: [fx])]));
    final r = tester.getRect(find.byKey(const ValueKey('exedit.object.v1')));
    // 再生位置を 2 秒に → 帯の長押し → 制御点を追加。
    final ruler = tester.getRect(find.byKey(const ValueKey('exedit.ruler')));
    await tester.tapAt(Offset(r.left + r.width / 2, ruler.center.dy));
    await tester.pumpAndSettle();
    await longPressBar(tester, 'v1', at: Offset(r.left + r.width / 4, r.center.dy));
    await tester.tap(find.text('制御点を追加(再生位置)'));
    await tester.pumpAndSettle();
    expect(byPrefix('exedit.point.v1.'), findsOneWidget, reason: '帯に印');

    // FOW: 区間の行(2 区間、いまは 2 つ目)。X 軸のボタン → トランジションの FOW で直線移動 → 終わりの値 90。
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('exedit.region.label'))).data, '区間 2/2');
    final rx = find.byKey(const ValueKey('exedit.param.fx.rx.value'));
    await reveal(tester, rx);
    expect(find.descendant(of: rx, matching: find.text('0.0')), findsOneWidget, reason: '変化させないなら値だけ');
    await tester.tap(rx);
    await tester.pumpAndSettle();
    expect(find.text('トランジション'), findsOneWidget);
    expect(find.text('トランジションを選択'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('exedit.curve.linear')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('exedit.value.to')), '90');
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: rx, matching: find.text('0.0→90.0')), findsOneWidget);
    expect(tester.widget<RangeSlider>(find.byKey(const ValueKey('exedit.param.fx.rx'))).values, const RangeValues(0, 90), reason: '2 つのつまみ');
    // 前の区間へ: 0.0→0.0(制御点の値はそのとき〔変化させる前〕の値)。再生位置も区間の始まりへ。
    await reveal(tester, find.byKey(const ValueKey('exedit.region.prev')), delta: -200);
    await tester.tap(find.byKey(const ValueKey('exedit.region.prev')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('exedit.region.label'))).data, '区間 1/2');
    expect(at, Duration.zero);
    await reveal(tester, rx);
    expect(find.descendant(of: rx, matching: find.text('0.0→0.0')), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // 再生位置を 2 秒に戻して、制御点を削除 → 区間は 1 つ(0→90)。
    await tester.tapAt(Offset(r.left + r.width / 2, ruler.center.dy));
    await tester.pumpAndSettle();
    await longPressBar(tester, 'v1', at: Offset(r.left + r.width / 4, r.center.dy));
    await tester.tap(find.text('制御点を削除(再生位置)'));
    await tester.pumpAndSettle();
    expect(byPrefix('exedit.point.v1.'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.region.label')), findsNothing);
    await reveal(tester, rx);
    expect(find.descendant(of: rx, matching: find.text('0.0→90.0')), findsOneWidget);
    // 「変化なし」で固定の値に。
    await tester.tap(rx);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exedit.curve.none')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: rx, matching: find.text('0.0')), findsOneWidget);
  });

  testWidgets('コピー → 帯の無い所の長押しで貼り付け。グループ制御も置ける', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]));
    await longPressBar(tester, 'v1');
    await tester.tap(find.text('コピー'));
    await tester.pumpAndSettle();
    final r = tester.getRect(find.byKey(const ValueKey('exedit.object.v1')));
    // 3 つ下のレイヤー(空いた所)を長押し → 貼り付け。
    await tester.longPressAt(Offset(r.left + 10, r.center.dy + 44 * 3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('貼り付け'));
    await tester.pumpAndSettle();
    final bars = byPrefix('exedit.object.');
    expect(bars, findsNWidgets(2));
    await tester.longPressAt(Offset(r.left + 10, r.center.dy + 44 * 2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('グループ制御を追加'));
    await tester.pumpAndSettle();
    expect(bars, findsNWidgets(3));
  });

  testWidgets('道具 (D-756): 最初は種類の丸いボタンの横の並び、押すと角丸の帯に道具と逆の端に ×、× で並びに戻る', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]));
    expect(find.byKey(const ValueKey('exedit.genres')), findsOneWidget);
    expect(find.byKey(const ValueKey('exedit.addVideo')), findsNothing, reason: '最初は種類だけ');
    for (final (g, key) in [('object', 'exedit.addShape'), ('scene', 'exedit.blur'), ('view', 'exedit.zoomIn'), ('media', 'exedit.addAudio')]) {
      await tester.tap(find.byKey(ValueKey('exedit.genre.$g')));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: g);
      expect(find.byKey(const ValueKey('exedit.genres')), findsNothing);
      final close = tester.getCenter(find.byKey(const ValueKey('exedit.tools.close')));
      expect(close.dx, greaterThan(tester.getCenter(find.byKey(const ValueKey('exedit.genre'))).dx), reason: '× は丸いボタンの逆の端');
      await tester.tap(find.byKey(const ValueKey('exedit.tools.close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('exedit.genres')), findsOneWidget);
    }
    // 素材にテキスト・ステッカー (D-768)。
    await tester.tap(find.byKey(const ValueKey('exedit.genre.media')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.addPreset')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('exedit.tools.close')));
    await tester.pumpAndSettle();
    // 丸いボタンを押しても戻る。
    await tester.tap(find.byKey(const ValueKey('exedit.genre.view')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exedit.genre')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.genres')), findsOneWidget);
  });

  testWidgets('既定のパラメーター (D-744): 透明度は効果と同じ行(トランジションで変化)、音量は値だけ(トランジションを出さない)', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]));
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    final opacity = find.byKey(const ValueKey('exedit.opacity.value'));
    await reveal(tester, opacity);
    expect(find.descendant(of: opacity, matching: find.text('1.00')), findsOneWidget);
    await tester.tap(opacity);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('exedit.curve.linear')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('exedit.value.to')), '0');
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: opacity, matching: find.text('1.00→0.00')), findsOneWidget);
    expect(tester.widget<RangeSlider>(find.byKey(const ValueKey('exedit.opacity'))).values, const RangeValues(0, 1));
    // 音量: 値の FOW にトランジションは出ない。
    final volume = find.byKey(const ValueKey('exedit.volume.value'));
    await reveal(tester, volume);
    await tester.tap(volume);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.value.curveButton')), findsNothing);
    expect(find.byKey(const ValueKey('exedit.curve.linear')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('exedit.value.from')), '0.5');
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: volume, matching: find.text('0.50')), findsOneWidget);
  });

  test('FOW の退避は、掛けた画面だけが外す (D-743: 加工の画面 → PlusEdit で、閉じた画面の dispose があとに来ても外さない)', () {
    final m = OverlayManager();
    bool editor(RasqOverlayEntry e) => true;
    bool exedit(RasqOverlayEntry e) => !e.id.startsWith('exedit.');
    final composer = RasqOverlayEntry(id: 'fow.composer', layer: OverlayLayer.fow, builder: (_, _) => const SizedBox());
    m.setFowSuspend(editor);
    m.setFowSuspend(exedit); // PlusEdit が開いた
    m.releaseFowSuspend(editor); // 加工の画面の dispose(あとから)
    expect(m.isFowSuspended(composer), isTrue, reason: 'PlusEdit の退避は残る');
    m.releaseFowSuspend(exedit);
    expect(m.isFowSuspended(composer), isFalse);
  });

  testWidgets('再生速度もトランジションで変化させられ (D-745)、変化させている間は音を書き出さない旨を出す', (tester) async {
    await pump(tester, const PlusEditProject(canvas: Size(1280, 720), objects: [v1]));
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    final speed = find.byKey(const ValueKey('exedit.speed.value'));
    await reveal(tester, speed);
    await tester.tap(speed);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.value.curveButton')), findsOneWidget, reason: 'トランジションを選べる');
    await tester.tap(find.byKey(const ValueKey('exedit.curve.accel')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('exedit.value.to')), '2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: speed, matching: find.text('1.0→2.0')), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('exedit.speed.noAudio')));
    expect(find.text('速さを変化させている間、このオブジェクトの音は書き出しません'), findsOneWidget);
  });
}

