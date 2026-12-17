import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:rasq_client/features/compose/media_file_pick.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_screen.dart' show plusEditIsAudioSource;
import 'package:rasq_client/features/plugins/video_trim_bar.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';

/// D-942〜D-944: m4a を音声として扱う / 全画面メディア編集の上のシークバー / 音声から PlusEdit。
void main() {
  test('D-942: 拡張子が音声なら、端末が video/mp4 と言っても音声(m4a は MP4 の入れ物)', () {
    expect(mediaMimeFor('voice.m4a', reported: 'video/mp4'), 'audio/mp4');
    expect(mediaMimeFor('a.aac', reported: 'video/mp4'), 'audio/aac');
    expect(mediaMimeFor('a.m4a', reported: 'audio/x-m4a'), 'audio/x-m4a', reason: '音声の型が来ていればそれ');
    expect(mediaMimeFor('clip.mp4', reported: 'video/mp4'), 'video/mp4');
    expect(mediaMimeFor('photo.jpg', reported: 'image/jpeg'), isNull, reason: '絵は扱わない(呼ぶ側が元の型を使う)');
  });

  test('D-944: PlusEdit の素材が音声か(拡張子 / 絵の大きさが 0)', () {
    expect(plusEditIsAudioSource('voice.m4a', const Size(0, 0)), isTrue);
    expect(plusEditIsAudioSource('rec.mp4', Size.zero), isTrue, reason: '絵の無い mp4');
    expect(plusEditIsAudioSource('clip.mp4', const Size(1920, 1080)), isFalse);
    expect(plusEditIsAudioSource('clip.mp4', null), isFalse, reason: '読めなかったときは今まで通り動画');
  });

  group('D-943: 上のシークバー', () {
    late ProVideoController c;
    late List<TrimDurationSpan> ends;
    late List<String> calls;

    Future<void> pump(WidgetTester tester) async {
      ends = [];
      calls = [];
      c = ProVideoController(videoPlayer: const SizedBox(), videoDuration: const Duration(seconds: 10), initialResolution: const Size(640, 360), fileSize: 1);
      c.initialize(
        callbacksAudioFunction: () => const AudioEditorCallbacks(),
        callbacksFunction: () => VideoEditorCallbacks(
          onPlay: () => calls.add('play'),
          onPause: () => calls.add('pause'),
          onMuteToggle: (m) => calls.add('mute:$m'),
          onTrimSpanEnd: ends.add,
        ),
        configsFunction: () => const VideoEditorConfigs(),
      );
      c.setTrimSpan(const TrimDurationSpan(start: Duration.zero, end: Duration(seconds: 10)));
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ja'),
        home: Scaffold(body: SizedBox(width: 600, child: RasqVideoTrimBar(controller: c))),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('左端に再生、右端にミュート(押すと切り替わる)', (tester) async {
      await pump(tester);
      final play = tester.getCenter(find.byKey(rasqTrimPlayKey));
      final bar = tester.getRect(find.byKey(rasqTrimBarKey));
      final mute = tester.getCenter(find.byKey(rasqTrimMuteKey));
      expect(play.dx < bar.left && bar.right < mute.dx, isTrue, reason: '再生 | 帯 | ミュート');
      await tester.tap(find.byKey(rasqTrimPlayKey));
      await tester.pump();
      expect(c.isPlayingNotifier.value, isTrue);
      expect(find.byIcon(Icons.pause), findsOneWidget);
      await tester.tap(find.byKey(rasqTrimMuteKey));
      await tester.pump();
      expect(c.isMutedNotifier.value, isTrue);
      expect(find.byIcon(Icons.volume_off), findsOneWidget);
      expect(calls, ['play', 'mute:true']);
    });

    testWidgets('つまみは PlusEdit のハンドルと同じ形。動かすと範囲が変わり、離すと onTrimSpanEnd。1 秒より短くはならない', (tester) async {
      await pump(tester);
      // 白い角丸 12 幅のつまみ(PlusEdit の帯のハンドル)。
      final grip = tester.widgetList<Container>(find.descendant(of: find.byKey(rasqTrimStartKey), matching: find.byType(Container))).first;
      expect((grip.decoration! as BoxDecoration).borderRadius, BorderRadius.circular(3));
      await tester.drag(find.byKey(rasqTrimStartKey), const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(c.startTime > const Duration(seconds: 1), isTrue);
      expect(ends.single.start, c.startTime);
      // 右のつまみを左へ大きく: 左のつまみ + 1 秒で止まる。
      await tester.drag(find.byKey(rasqTrimEndKey), const Offset(-1000, 0));
      await tester.pumpAndSettle();
      expect((c.endTime - c.startTime).inMilliseconds, closeTo(1000, 20));
    });
  });
}
