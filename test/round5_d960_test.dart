import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_audio.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_rai.dart';
import 'package:rasq_client/features/plugins/video_trim_bar.dart';
import 'package:rasq_client/features/store/multi_store_client.dart';
import 'package:rasq_client/features/store/store_client.dart';
import 'package:rasq_client/features/store/store_models.dart';
import 'package:rasq_client/features/store/store_providers.dart' show storeSourcesFrom, storeSourcesMax;
import 'package:rasq_client/l10n/gen/app_localizations.dart';

/// D-960〜D-963: シークバーの丸いハンドル / 音声のオブジェクトの自動配置 / RAi からの PlusEdit の編集 / 複数のストア。
void main() {
  testWidgets('D-960: 帯の下の段に再生位置の丸いハンドル。押す / 左右に動かすとその位置へ', (tester) async {
    final c = ProVideoController(videoPlayer: const SizedBox(), videoDuration: const Duration(seconds: 10), initialResolution: const Size(640, 360), fileSize: 1);
    c.initialize(
      callbacksAudioFunction: () => const AudioEditorCallbacks(),
      callbacksFunction: () => VideoEditorCallbacks(),
      configsFunction: () => const VideoEditorConfigs(),
    );
    c.setTrimSpan(const TrimDurationSpan(start: Duration.zero, end: Duration(seconds: 10)));
    final seeks = <Duration>[];
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ja'),
      home: Scaffold(body: SizedBox(width: 600, child: RasqVideoTrimBar(controller: c, onSeek: seeks.add))),
    ));
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byKey(rasqTrimBarKey));
    final lane = tester.getRect(find.byKey(rasqTrimSeekKey));
    expect(lane.top, greaterThanOrEqualTo(bar.bottom - 0.5), reason: '範囲を動かす当たりより下の段');
    expect(lane.height, rasqTrimSeekLaneHeight);

    await tester.tapAt(Offset(lane.left + 12 + (lane.width - 24) / 2, lane.center.dy));
    expect(seeks.last.inMilliseconds, closeTo(5000, 50));

    seeks.clear();
    final g = await tester.startGesture(Offset(lane.left + 12, lane.center.dy));
    await g.moveBy(Offset((lane.width - 24) * 0.8, 0));
    await g.up();
    expect(seeks, isNotEmpty);
    expect(seeks.last.inMilliseconds, closeTo(8000, 80), reason: '動かした先の位置へ');
    // 範囲(切り出し)は動かない。
    expect(c.startTime, Duration.zero);
  });

  group('D-961: 音声のオブジェクトの自動配置', () {
    var n = 0;
    String id() => 'n${n++}';
    const audio = PlusEditObject(id: 'a', kind: PlusEditKind.audio, layer: 0, start: Duration.zero, length: Duration(seconds: 12), path: '/tmp/a.m4a', name: 'a.m4a');

    test('アイコン(上)・波形(中)・シークバー(下)を音声の長さぶん、音声より上のレイヤーに', () {
      final p = plusEditAutoAudioLayout(const PlusEditProject(canvas: Size(1280, 720), objects: [audio]), newId: id, name: '音声オブジェクト');
      final shapes = [for (final o in p.objects) if (o.kind == PlusEditKind.shape) o];
      expect([for (final o in shapes) o.effects.single.spec], ['audioIcon', 'audioWave', 'audioSeek']);
      for (final o in shapes) {
        expect(o.start, Duration.zero);
        expect(o.length, const Duration(seconds: 12));
        expect(o.layer, greaterThan(0));
      }
      expect({for (final o in shapes) o.layer}.length, 3, reason: '別々のレイヤー');
      final cy = [for (final o in shapes) o.effects.single.params['cy']!.start];
      expect(cy[0] < cy[1] && cy[1] < cy[2], isTrue, reason: '上から アイコン → 波形 → シークバー');
      expect(PlusEditAudioMeters.needed(p), isTrue);

      // 2 回目は何もしない。
      expect(identical(plusEditAutoAudioLayout(p, newId: id, name: 'x'), p), isTrue);
    });

    test('音声が無ければ何もしない', () {
      const p = PlusEditProject(canvas: Size(1280, 720), objects: [
        PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 3), path: '/tmp/v.mp4', name: 'v'),
      ]);
      expect(identical(plusEditAutoAudioLayout(p, newId: id, name: 'x'), p), isTrue);
    });
  });

  group('D-962: RAi からの PlusEdit の編集', () {
    var n = 0;
    String id() => 'r${n++}';
    const base = PlusEditProject(canvas: Size(1280, 720), objects: [
      PlusEditObject(id: 'a', kind: PlusEditKind.audio, layer: 0, start: Duration.zero, length: Duration(seconds: 10), path: '/tmp/a.m4a', name: 'a'),
    ]);

    test('置く: 図形 / 音声(長さは鳴っている音声の残り)/ 重なれば下のレイヤーへ / 知らない中身は置かない', () {
      final shape = plusEditRaiAdd(base, kind: 'shape', shape: 'star', at: const Duration(seconds: 1), newId: id, name: '図形')!;
      final s = shape.project.byId(shape.id)!;
      expect(s.kind, PlusEditKind.shape);
      expect(s.effects.single.spec, 'star');
      expect(s.length, const Duration(seconds: 3));
      expect(s.layer, 1, reason: 'レイヤー 1 は音声で埋まっている');

      final wave = plusEditRaiAdd(base, kind: 'audio', at: const Duration(seconds: 4), newId: id, name: '音声')!;
      final w = wave.project.byId(wave.id)!;
      expect(w.effects.single.spec, 'audioWave');
      expect(w.length, const Duration(seconds: 6));

      expect(plusEditRaiAdd(base, kind: 'shape', shape: 'nope', at: Duration.zero, newId: id, name: 'x'), isNull);
      expect(plusEditRaiAdd(base, kind: 'audio', shape: 'star', at: Duration.zero, newId: id, name: 'x'), isNull, reason: '音声のオブジェクトは音声の中身だけ');
      expect(plusEditRaiAdd(base, kind: 'video', at: Duration.zero, newId: id, name: 'x'), isNull, reason: '素材(動画 / 音声)は置かない');
    });

    test('値を変える: オブジェクトの値は範囲に丸め、図形のパラメーターは宣言の範囲と整数に', () {
      final added = plusEditRaiAdd(base, kind: 'audio', at: Duration.zero, newId: id, name: '音声')!;
      var p = plusEditRaiSet(added.project, added.id, 'opacity', 3)!;
      expect(p.byId(added.id)!.opacity, 1);
      p = plusEditRaiSet(p, added.id, 'param.bands', 1000.4)!;
      expect(p.byId(added.id)!.effects.single.params['bands']!.start, 128);
      p = plusEditRaiSet(p, added.id, 'param.bands', 33.6)!;
      expect(p.byId(added.id)!.effects.single.params['bands']!.start, 34);
      expect(plusEditRaiSet(p, added.id, 'param.nope', 1), isNull);
      expect(plusEditRaiSet(p, added.id, 'path', 1), isNull, reason: '素材の場所などは変えさせない');
      expect(plusEditRaiSet(p, 'missing', 'opacity', 1), isNull);
      expect(plusEditRaiSet(p, added.id, 'opacity', double.nan), isNull);
    });

    test('exedit.get の行に中身の図形と名前', () {
      final added = plusEditRaiAdd(base, kind: 'shape', shape: 'polygon', at: Duration.zero, newId: id, name: '図形 1')!;
      final line = plusEditRaiLine(added.project.byId(added.id)!);
      expect(line, contains('shape=polygon'));
      expect(line, contains('name=図形 1'));
      expect(line, contains('layer=2'));
    });
  });

  group('D-963: 公式と同時に、いくつものストア', () {
    test('設定の読み方: 前の版の url も読み、重なりを除き、上限まで', () {
      expect(storeSourcesFrom(null), isEmpty);
      expect(storeSourcesFrom({'url': 'https://a.example/api/v1/'}).map((u) => '$u'), ['https://a.example']);
      expect(
        storeSourcesFrom({
          'urls': ['https://a.example', 'https://a.example/', 'ftp://x', 'https://b.example/store'],
          'url': 'https://c.example',
        }).map((u) => '$u'),
        ['https://a.example', 'https://b.example/store', 'https://c.example'],
      );
      expect(storeSourcesFrom({'urls': [for (var i = 0; i < 20; i++) 'https://s$i.example']}).length, storeSourcesMax);
    });

    final a = Uri.parse('https://a.example');
    final b = Uri.parse('https://b.example');

    test('一覧は公式に足す(同じ id は公式が先)・つながらないストアは黙って落とす', () async {
      final official = _FakeStore({'x': '1.0.0'});
      final multi = MultiStoreClient(official, {a: _FakeStore({'x': '9.9.9', 'y': '1.0.0'}), b: _FakeStore({}, fails: true)}, timeout: const Duration(milliseconds: 200));
      final found = await multi.search('');
      expect([for (final c in found) c.id], ['x', 'y']);
      expect(found.first.version, '1.0.0', reason: '公式の x');
      final home = await multi.home();
      expect([for (final c in home.recent) c.id], ['x', 'y']);
    });

    test('プラグインごとの口は、その id を最初に持っていたストアへ(公式が先)', () async {
      final official = _FakeStore({'x': '1.0.0'});
      final sa = _FakeStore({'x': '9.9.9', 'y': '2.0.0'});
      final sb = _FakeStore({'y': '3.0.0', 'z': '1.0.0'});
      final multi = MultiStoreClient(official, {a: sa, b: sb});
      expect(await multi.sourceOf('x'), isNull, reason: '公式にある id は公式');
      expect(await multi.sourceOf('y'), a, reason: '先に並べたストア');
      expect(await multi.sourceOf('z'), b);
      expect(await storeSourceOfPlugin(multi, 'z'), b);
      expect((await multi.plugin('y'))!.version, '2.0.0');
      await multi.downloadArtifact('z', 'bundle');
      expect(sb.downloads, ['z/bundle']);
      // ブックマーク・購入は公式だけ。
      await multi.setBookmark('z', true);
      expect(official.bookmarked, ['z']);
      expect(sb.bookmarked, isEmpty);
      // ストアが 1 つ(公式だけ)なら、いつも公式。
      expect(await storeSourceOfPlugin(official, 'z'), isNull);
    });
  });
}

class _FakeStore implements StoreClient {
  _FakeStore(this.versions, {this.fails = false});
  final Map<String, String> versions;
  final bool fails;
  final downloads = <String>[];
  final bookmarked = <String>[];

  Future<T> _maybeFail<T>(T v) => fails ? Completer<T>().future : Future.value(v);

  List<StorePluginCard> get _cards => [for (final e in versions.entries) StorePluginCard(id: e.key, name: e.key, version: e.value)];

  @override
  Future<StoreHomeSections> home() => _maybeFail((trending: const <StorePluginCard>[], bookmarks: const <StorePluginCard>[], recent: _cards));

  @override
  Future<List<StorePluginCard>> search(String q, {Set<StoreFilter> filters = const {}}) => _maybeFail(_cards);

  @override
  Future<StorePluginDetail?> plugin(String id) =>
      _maybeFail(versions[id] == null ? null : StorePluginDetail(id: id, name: id, version: versions[id]!));

  @override
  Future<Uint8List> downloadArtifact(String pluginId, String artifactId, {String? version}) async {
    downloads.add('$pluginId/$artifactId');
    return Uint8List(0);
  }

  @override
  Future<void> setBookmark(String pluginId, bool bookmarked) async => this.bookmarked.add(pluginId);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
