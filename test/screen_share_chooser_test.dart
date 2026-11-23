import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/onboarding/broadcast_media.dart';
import 'package:rasq_client/features/onboarding/screen_glimpse.dart';
import 'package:rasq_client/features/vc/astell_providers.dart';
import 'package:rasq_client/features/vc/astell_stream.dart';
import 'package:rasq_client/features/vc/astell_fows.dart';
import 'package:rasq_client/features/onboarding/screen_share_chooser.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rasq_models/rasq_models.dart' show AccountId;

import 'support/fakes.dart';

class _NativeGlimpse extends DummyScreenGlimpse {
  _NativeGlimpse();
  final events$ = StreamController<GlimpseEvent>.broadcast();
  int cancels = 0;
  @override
  bool get isDummy => false;
  @override
  bool get native => true;
  @override
  Stream<GlimpseEvent> get events => events$.stream;
  @override
  Future<void> cancel() async => cancels++;
}

class _Media extends IosBroadcastMedia {
  final commands = <(String, String)>[];
  final acknowledged = <String>[];
  bool grant = true;
  @override
  Future<void> probe() async {}
  @override
  Future<bool> select(String id, String mode) async {
    commands.add((id, mode));
    return mode != 'record' || grant;
  }
  @override
  Future<Uint8List?> movie(String id, AccountId? account) async => Uint8List.fromList([0, 1, 2]);
  @override
  Future<void> acknowledge(String id) async => acknowledged.add(id);
}

class _Stream extends NullAstellStreamer {
  String? source;
  @override
  Future<void> publish(String kind, {required bool mic, String? screenSourceId}) {
    source = screenSourceId;
    return super.publish(kind, mic: mic, screenSourceId: screenSourceId);
  }
}

/// 何も開いていないときに画面の共有を始めたら、使い道を選ぶ窓 (2026-11-23)。
void main() {
  Future<(ProviderContainer, _NativeGlimpse)> pump(WidgetTester tester, {_Media? media, _Stream? stream}) async {
    final glimpse = _NativeGlimpse();
    addTearDown(glimpse.events$.close);
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(storage),
        pluginRegistryProvider.overrideWithValue(PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const []))),
        screenGlimpseProvider.overrideWithValue(glimpse),
        if (media != null) iosBroadcastMediaProvider.overrideWithValue(media),
        if (stream != null) astellStreamerFactoryProvider.overrideWithValue(() => stream),
      ],
      child: const RasqApp(),
    ));
    await tester.pumpAndSettle();
    return (ProviderScope.containerOf(tester.element(find.byType(RasqApp))), glimpse);
  }

  testWidgets('受け手がいないときは使い道を選ぶ。「やめる」で共有を止める、「サーバーを探す」で読み取りの画面へ', (tester) async {
    final (_, glimpse) = await pump(tester);
    expect(glimpseListeners.value, 0);
    glimpse.events$.add(const GlimpseEvent('armed'));
    await tester.pumpAndSettle();
    expect(find.text('画面の共有を始めました'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('screenShare.chooser.stop')));
    await tester.pumpAndSettle();
    expect(glimpse.cancels, 1);
    glimpse.events$.add(const GlimpseEvent('armed'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('screenShare.chooser.find')));
    await tester.pumpAndSettle();
    // 読み取りの画面が開いている間は、その画面が受ける(窓は出さない)。
    expect(glimpseListeners.value, greaterThan(0), reason: '読み取りの画面(内容から探す)が受けている');
    glimpse.events$.add(const GlimpseEvent('armed'));
    await tester.pumpAndSettle();
    expect(find.text('画面の共有を始めました'), findsNothing);
  });
  const id = 'broadcast-123';
  testWidgets('録画では写真の動画を添えたコンポーザーを開く', (tester) async {
    final media = _Media();
    final (_, glimpse) = await pump(tester, media: media);
    glimpse.events$.add(const GlimpseEvent('armed', id: id));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('screenShare.chooser.record')));
    await tester.pumpAndSettle();
    expect(media.commands, [(id, 'hold'), (id, 'record')]);
    glimpse.events$.add(const GlimpseEvent('movie', id: id));
    await tester.pumpAndSettle();
    expect(find.text('screen-recording.mp4'), findsOneWidget);
    expect(media.acknowledged, [id]);
  });

  testWidgets('録画の許可がないときは共有を止め、下書きを開かない', (tester) async {
    final media = _Media()..grant = false;
    final (_, glimpse) = await pump(tester, media: media);
    glimpse.events$.add(const GlimpseEvent('armed', id: id));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('screenShare.chooser.record')));
    await tester.pumpAndSettle();
    expect(media.commands.last, (id, 'endBroadcast'));
    expect(find.byKey(const ValueKey('composer.attachments')), findsNothing);
  });

  testWidgets('ASTell の作成後に同じ配信を共有し、コントロールセンターで停止したら共有も止める', (tester) async {
    final media = _Media();
    final stream = _Stream();
    final (c, glimpse) = await pump(tester, media: media, stream: stream);
    glimpse.events$.add(const GlimpseEvent('armed', id: id));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('screenShare.chooser.astell')));
    await tester.pumpAndSettle();
    expect(media.commands, [(id, 'hold')]);
    await tester.enterText(find.widgetWithText(TextField, 'タイトル'), 'テスト配信');
    final form = find.descendant(of: find.byKey(astellCreateFormKey), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('作成').last, 200, scrollable: form);
    await tester.tap(find.text('作成').last);
    await tester.pumpAndSettle();
    expect(stream.source, 'replaykit:$id');
    expect(c.read(astellSessionProvider)?.screenShareOn, isTrue);
    glimpse.events$.add(const GlimpseEvent('stopped', id: id, reason: 'ended'));
    await tester.pumpAndSettle();
    expect(c.read(astellSessionProvider)?.screenShareOn, isFalse);
    await c.read(astellSessionProvider.notifier).leave();
    await tester.pumpAndSettle();
  });

}
