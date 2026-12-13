import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/rai/rai_pack.dart';
import 'package:rasq_client/features/rai/rai_pack_screen.dart';
import 'package:rasq_client/app/providers.dart' show sessionStorageProvider;
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';

Uint8List zipOf(Map<String, Object> files) {
  final a = Archive();
  for (final e in files.entries) {
    final bytes = e.value is String ? utf8.encode(e.value as String) : e.value as List<int>;
    a.addFile(ArchiveFile(e.key, bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

String manifest([Map<String, Object?> extra = const {}]) => jsonEncode({'format': 1, 'name': '見本', 'author': 'me', ...extra});

/// D-916: 3D の RAi のパック。
void main() {
  group('読み込み', () {
    test('いちばん上のフォルダごとの zip も読む。参照しているファイルが揃っていること', () {
      final r = readRaiPackZip(
          zipOf({
            'mypack/rai-pack.json': manifest({
              'model': 'm/rai.glb',
              'clips': {'run': 'Walk'},
              'events': {
                'answer': {'sound': 'a.mp3', 'face': 3, 'chance': 0.5},
                'bogus': {'clip': 'x'},
              },
              'objects': [
                {'model': 'desk.glb', 'attach': 'body', 'size': 0.5},
                {
                  'rrl': {'t': 'Text'},
                  'position': [0.5, -0.2],
                },
                {'nothing': true},
              ],
            }),
            'mypack/m/rai.glb': [1, 2, 3],
            'mypack/desk.glb': [4],
            'mypack/a.mp3': [5],
          }),
          id: 'p1');
      final p = r.pack;
      expect(p.name, '見本');
      expect(p.model, 'm/rai.glb');
      expect(r.files.keys, containsAll(['rai-pack.json', 'm/rai.glb', 'desk.glb', 'a.mp3']));
      expect(p.events.keys, [RaiPackEvent.answer]);
      expect(p.events[RaiPackEvent.answer]!.chance, 0.5);
      expect(p.objects.length, 2);
      expect(p.objects.first.attach, RaiPackAttach.body);
      expect(p.objects.last.position, [0.5, -0.2]);
      expect(p.screen, 'Screen');
    });

    test('違うものは理由つきで断る', () {
      RaiPackError err(Map<String, Object> files) {
        try {
          readRaiPackZip(zipOf(files), id: 'x');
        } on RaiPackException catch (e) {
          return e.error;
        }
        fail('読めてしまった');
      }

      expect(err({'a.txt': 'x'}), RaiPackError.noManifest);
      expect(err({'rai-pack.json': jsonEncode({'format': 2, 'name': 'x'})}), RaiPackError.unsupportedFormat);
      expect(err({'rai-pack.json': jsonEncode({'format': 1})}), RaiPackError.badManifest);
      expect(err({'rai-pack.json': manifest({'model': 'none.glb'})}), RaiPackError.missingFile);
      expect(err({'rai-pack.json': manifest({'model': 'm.fbx'}), 'm.fbx': [1]}), RaiPackError.badFile);
      expect(err({'rai-pack.json': manifest({'model': '../etc.glb'})}), RaiPackError.missingFile);
      expect(
          err({
            'rai-pack.json': manifest({
              'events': {
                'open': {'sound': 'a.exe'},
              },
            }),
            'a.exe': [1],
          }),
          RaiPackError.badFile);
      expect(() => readRaiPackZip(Uint8List.fromList([1, 2, 3]), id: 'x'), throwsA(isA<RaiPackException>().having((e) => e.error, 'error', anyOf(RaiPackError.notZip, RaiPackError.noManifest))));
      expect(raiPackPath('a/../../b'), isNull);
      expect(raiPackPath('/abs'), isNull);
      expect(raiPackPath('./a//b'), 'a/b');
    });

    test('screen: null で表情を貼らない', () {
      final p = RaiPack.fromJson('x', {'format': 1, 'name': 'n', 'screen': null});
      expect(p.screen, isNull);
    });
  });

  test('クリップの割り当て: 割り当て → そのまま → 腕なし → 近い動き → idle', () {
    const avail = {'Idle', 'Walk', 'run_start', 'Fall'};
    const clips = {'idle': 'Idle', 'run': 'Walk'};
    expect(raiResolveClip('run', avail, clips), 'Walk');
    expect(raiResolveClip('run_start_armR', avail, clips), 'run_start');
    expect(raiResolveClip('run_short_armL', avail, clips), 'Walk');
    expect(raiResolveClip('run_stop_short', avail, clips), 'Walk');
    expect(raiResolveClip('idle_armL', avail, clips), 'Idle');
    expect(raiResolveClip('Fall', avail, clips), 'Fall');
    expect(raiResolveClip('accident', avail, clips), 'Idle');
    expect(raiResolveClip('accident', const {}, clips), isNull);
    expect(raiResolveClip('run_short_armR', const {'run_short', 'idle'}), 'run_short');
  });

  group('出来事', () {
    test('パックが無ければ失敗の返事は 5% で accident、ほかは何もしない', () async {
      final c = ProviderContainer(overrides: [raiActivePackProvider.overrideWith((ref) async => null)]);
      addTearDown(c.dispose);
      await c.read(raiActivePackProvider.future);
      final played = <String>[];
      var hits = 0;
      final rng = math.Random(1);
      for (var i = 0; i < 400; i++) {
        played.clear();
        await fireRaiPackEvent(c.read, RaiPackEvent.error, playOnce: played.add, setFace: (_) {}, random: rng);
        if (played.isNotEmpty) hits++;
      }
      expect(hits, inInclusiveRange(5, 40));
      played.clear();
      await fireRaiPackEvent(c.read, RaiPackEvent.answer, playOnce: played.add, setFace: (_) {});
      expect(played, isEmpty);
    });

    test('パックの動き・表情・音(音を切れば鳴らさない)', () async {
      final store = MemoryRaiPackStore();
      await store.write('p', {'s.wav': Uint8List(1)});
      final pack = RaiPack.fromJson('p', {
        'format': 1,
        'name': 'n',
        'volume': 0.3,
        'events': {
          'answer': {'clip': 'Wave', 'face': 4, 'sound': 's.wav'},
        },
      });
      final sounds = <(String, double)>[];
      var soundOn = true;
      final c = ProviderContainer(overrides: [
        raiActivePackProvider.overrideWith((ref) async => pack),
        raiPackStoreProvider.overrideWithValue(store),
        raiPackSoundPlayerProvider.overrideWithValue((p, v) async => sounds.add((p, v))),
        raiPackSoundOnProvider.overrideWith((ref) => soundOn),
      ]);
      addTearDown(c.dispose);
      await c.read(raiActivePackProvider.future);
      final played = <String>[];
      final faces = <int>[];
      await fireRaiPackEvent(c.read, RaiPackEvent.answer, playOnce: played.add, setFace: faces.add);
      expect(played, ['Wave']);
      expect(faces, [4]);
      expect(sounds, [('mem://p/s.wav', 0.3)]);
      soundOn = false;
      c.invalidate(raiPackSoundOnProvider);
      await fireRaiPackEvent(c.read, RaiPackEvent.answer, playOnce: played.add, setFace: faces.add);
      expect(sounds.length, 1);
    });
  });

  testWidgets('パックの画面: 読み込むと選ばれる → いつもの RAi に戻す → 消す', (tester) async {
    final store = MemoryRaiPackStore();
    final zip = zipOf({'rai-pack.json': manifest()});
    late ProviderContainer c;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({})),
        raiPackStoreProvider.overrideWithValue(store),
        raiPackPickerProvider.overrideWithValue(() async => zip),
      ],
      child: Consumer(builder: (context, ref, _) {
        c = ProviderScope.containerOf(context);
        return MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('ja'), home: const RaiPackScreen());
      }),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rai.pack.import')));
    await tester.pumpAndSettle();
    final id = c.read(raiActivePackIdProvider);
    expect(id, isNotNull);
    expect(find.text('見本'), findsOneWidget);
    expect(store.data[id], isNotNull);
    expect((await c.read(raiActivePackProvider.future))?.name, '見本');
    await tester.tap(find.byKey(const ValueKey('rai.pack.default')));
    await tester.pumpAndSettle();
    expect(c.read(raiActivePackIdProvider), isNull);
    await tester.tap(find.byKey(ValueKey('rai.pack.delete.$id')));
    await tester.pumpAndSettle();
    expect(find.text('見本'), findsNothing);
    expect(store.data[id], isNull);
  });

  testWidgets('壊れたパックはその場で理由を出す', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sessionStorageProvider.overrideWithValue(MemorySessionStorage({})),
        raiPackStoreProvider.overrideWithValue(MemoryRaiPackStore()),
        raiPackPickerProvider.overrideWithValue(() async => zipOf({'x.txt': 'x'})),
      ],
      child: MaterialApp(localizationsDelegates: AppLocalizations.localizationsDelegates, supportedLocales: AppLocalizations.supportedLocales, locale: const Locale('ja'), home: const RaiPackScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rai.pack.import')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('rai.pack.error')), findsOneWidget);
    expect(find.textContaining('rai-pack.json'), findsWidgets);
  });
}
