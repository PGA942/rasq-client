import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
    await tester.pumpWidget(MaterialApp(
      theme: RasqTheme.light(),
      locale: const Locale('ja'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: ExEditScreen(project: p, preview: (_, top, _) {
        shown.add(top?.id ?? '-');
        return const ColoredBox(color: Colors.black);
      }),
    ));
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

  testWidgets('選ぶと効果のパネル、音声を分離すると音声のオブジェクトができる', (tester) async {
    await pump(tester, const ExEditProject(canvas: Size(1280, 720), objects: [v1]), []);
    await tester.tap(find.byKey(const ValueKey('exedit.object.v1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.panel')), findsOneWidget);
    expect(find.byKey(const ValueKey('exedit.opacity')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('exedit.splitAudio')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.splitAudio')), findsNothing);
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
    await tester.tap(find.byKey(const ValueKey('exedit.addFilter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('exedit.brightness')), findsOneWidget);
    expect(find.text('色の補正'), findsWidgets);
  });
}
