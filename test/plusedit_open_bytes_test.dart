import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_screen.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

// D-777: 添付の動画(バイト列)から開く道。initState の中で文言(Localizations)を読んで「動画を開けませんでした」になっていた。
void main() {
  testWidgets('動画のバイト列から開ける(開けない旨を出さない)', (tester) async {
    final dir = Directory.systemTemp.createTempSync('exedit-open');
    addTearDown(() => dir.deleteSync(recursive: true));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (call) async => dir.path);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null));
    tester.view.physicalSize = const Size(1200, 2400);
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
        home: OverlayHost(manager: manager, child: PlusEditScreen(bytes: Uint8List.fromList(const [0, 0, 0, 24, 0x66, 0x74, 0x79, 0x70]), name: 'v.mp4', preview: (_, _, _) => const ColoredBox(color: Colors.black))),
      ),
    ));
    // 一時ファイルの書き込みなどは本物の入出力: タイムラインか「開けない」が出るまで待つ(遅い CI でも、5 秒まで)。
    for (var i = 0; i < 100; i++) {
      if (find.byKey(const ValueKey('exedit.timeline')).evaluate().isNotEmpty || find.text('動画を開けませんでした').evaluate().isNotEmpty) break;
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    // テストでは動画のプラグインの口が無い(そのログの流れの例外は捨てる。素材の長さは読めずに既定の 5 秒)。
    tester.takeException();
    expect(find.text('動画を開けませんでした'), findsNothing);
    expect(find.byKey(const ValueKey('exedit.timeline')), findsOneWidget);
  });
}
