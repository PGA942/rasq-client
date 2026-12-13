import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:path_provider/path_provider.dart';

import '../settings/settings_dsl.dart';

/// RAi のパック (D-916): 3D の RAi のモデル・動き(クリップの割り当て)・位置・明かり・出来事ごとの動き / 音 / 表情・
/// まわりに置く物(3D のモデル / RRL)を差し替える。zip(拡張子 `.raipack` / `.zip`)のいちばん上に `rai-pack.json`。
/// 書き方は docs/RAI_PACK.md。2D の RAi(モーションの抑制・3D が使えない端末)には効かない。
const raiPackManifestName = 'rai-pack.json';
const raiPackFormat = 1;

/// 大きさの上限(zip / 展開後 / ファイル数)。
const raiPackMaxZipBytes = 64 << 20;
const raiPackMaxUnpackedBytes = 128 << 20;
const raiPackMaxFiles = 256;

const raiPackSoundExtensions = {'mp3', 'm4a', 'aac', 'wav', 'ogg'};

/// 出来事 (D-916)。パックの `events` のキー。
enum RaiPackEvent {
  /// 吹き出しが出た(RAi が出てきた)。
  open,

  /// FOW が出た。
  appear,

  /// 考え始めた。
  thinking,

  /// 返事が出た。
  answer,

  /// 失敗の返事。パックが無いときは 5% で `accident`。
  error,

  /// 移動を始めた / 着いた。
  moveStart,
  arrive,
}

@immutable
class RaiPackReaction {
  const RaiPackReaction({this.clip, this.sound, this.face, this.chance = 1});
  final String? clip;
  final String? sound;
  final int? face;

  /// 0..1。毎回は鳴らしたくないときに。
  final double chance;

  static RaiPackReaction? fromJson(Object? v) {
    if (v is! Map) return null;
    final c = v['chance'];
    return RaiPackReaction(
      clip: _str(v['clip']),
      sound: _str(v['sound']),
      face: v['face'] is num ? (v['face'] as num).toInt() : null,
      chance: c is num ? c.toDouble().clamp(0, 1) : 1,
    );
  }
}

/// どこに付けるか: stage = RAi の位置に付いて回るが向きは変えない / body = RAi と一緒に回る / world = 空間の決まった位置。
enum RaiPackAttach { stage, body, world }

@immutable
class RaiPackObject {
  const RaiPackObject({this.model, this.rrl, this.position = const [0, 0, 0], this.rotation = const [0, 0, 0], this.size, this.attach = RaiPackAttach.stage, this.clip, this.behind = true, this.box = const [1, 1]});

  /// glb(パックの中のパス)。
  final String? model;

  /// RRL の木(画面の RAi のまわりに Flutter で描く)。
  final Map<String, Object?>? rrl;

  /// 3D: RAi の高さを 1 とした位置。RRL: RAi の中心からのずれ [x, y](RAi の見かけの高さ = 1、y は下が正)。
  final List<double> position;

  /// 度。
  final List<double> rotation;

  /// 3D: 高さ(RAi の高さ = 1)。null = モデルのまま。
  final double? size;
  final RaiPackAttach attach;

  /// 3D: 繰り返し再生するクリップ(null = 最初のクリップ、無ければ動かない)。
  final String? clip;

  /// RRL: RAi の後ろに描くか。
  final bool behind;

  /// RRL: 枠の大きさ [幅, 高さ](RAi の見かけの高さ = 1)。
  final List<double> box;

  static RaiPackObject? fromJson(Object? v) {
    if (v is! Map) return null;
    final rrl = v['rrl'];
    final model = _str(v['model']);
    if (model == null && rrl is! Map) return null;
    return RaiPackObject(
      model: model,
      rrl: rrl is Map ? rrl.cast<String, Object?>() : null,
      position: _vec(v['position'], rrl is Map ? 2 : 3) ?? (rrl is Map ? const [0, 0] : const [0, 0, 0]),
      rotation: _vec(v['rotation'], 3) ?? const [0, 0, 0],
      size: v['size'] is num ? (v['size'] as num).toDouble() : null,
      attach: RaiPackAttach.values.asNameMap()[v['attach']] ?? RaiPackAttach.stage,
      clip: _str(v['clip']),
      behind: v['behind'] != false,
      box: _vec(v['box'], 2) ?? const [1, 1],
    );
  }
}

@immutable
class RaiPackCamera {
  const RaiPackCamera({this.fov = 28, this.position = const [0, 0.6, 3.2], this.target = const [0, 0.5, 0]});
  final double fov;
  final List<double> position;
  final List<double> target;
}

@immutable
class RaiPackLights {
  const RaiPackLights({this.ambient = 1.4, this.key = 1.8, this.fill = 0.9, this.rim = 1.0});
  final double ambient;
  final double key;
  final double fill;
  final double rim;
}

/// パックの中身(`rai-pack.json` を読んだもの)。ファイルは [RaiPackStore] から読む。
@immutable
class RaiPack {
  const RaiPack({
    required this.id,
    required this.name,
    this.author = '',
    this.model,
    this.normalize = true,
    this.scale = 1,
    this.offset = const [0, 0, 0],
    this.yawDeg = 0,
    this.camera = const RaiPackCamera(),
    this.lights = const RaiPackLights(),
    this.screen = 'Screen',
    this.keepMaterials = false,
    this.clips = const {},
    this.events = const {},
    this.objects = const [],
    this.volume = 1,
    this.pauseWhileThinking = true,
  });

  final String id;
  final String name;
  final String author;

  /// glb。null = いつもの RAi(動き・音・物だけ差し替えるパック)。
  final String? model;

  /// 高さ 1 にそろえるか。
  final bool normalize;
  final double scale;
  final List<double> offset;
  final double yawDeg;

  /// 待機の小さい RAi(アイコン)のカメラ。空間の RAi は画面に合わせるので使わない。
  final RaiPackCamera camera;
  final RaiPackLights lights;

  /// 表情を貼るメッシュ / 材質の名前。null = 表情を貼らない。
  final String? screen;

  /// 金属感を下げる調整をしない。
  final bool keepMaterials;

  /// RASQ のクリップ名(idle / run_start / run / … と _armL / _armR)→ パックのクリップ名。
  final Map<String, String> clips;
  final Map<RaiPackEvent, RaiPackReaction> events;
  final List<RaiPackObject> objects;
  final double volume;

  /// 考えているあいだ動きを止めるか(いつもの RAi は止める)。
  final bool pauseWhileThinking;

  /// パックの中で参照しているファイル。
  Set<String> get referencedFiles => {?model, for (final o in objects) ?o.model, for (final r in events.values) ?r.sound};

  static RaiPack fromJson(String id, Map<String, Object?> j) {
    if (j['format'] != raiPackFormat) throw RaiPackException(RaiPackError.unsupportedFormat, '${j['format']}');
    final name = _str(j['name']);
    if (name == null) throw const RaiPackException(RaiPackError.badManifest, 'name');
    final t = j['transform'] is Map ? (j['transform'] as Map) : const {};
    final cam = j['camera'] is Map ? (j['camera'] as Map) : const {};
    final li = j['lights'] is Map ? (j['lights'] as Map) : const {};
    double n(Map m, String k, double d) => m[k] is num ? (m[k] as num).toDouble() : d;
    final clips = <String, String>{
      if (j['clips'] case final Map m)
        for (final e in m.entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
    };
    final events = <RaiPackEvent, RaiPackReaction>{
      if (j['events'] case final Map m)
        for (final e in m.entries)
          ?RaiPackEvent.values.asNameMap()[e.key]: ?RaiPackReaction.fromJson(e.value),
    };
    final objects = [
      if (j['objects'] case final List l)
        for (final o in l.take(32))
          ?RaiPackObject.fromJson(o),
    ];
    final scale = n(t, 'scale', 1);
    return RaiPack(
      id: id,
      name: name,
      author: _str(j['author']) ?? '',
      model: _str(j['model']),
      normalize: t['normalize'] != false,
      scale: scale <= 0 ? 1 : scale,
      offset: _vec(t['offset'], 3) ?? const [0, 0, 0],
      yawDeg: n(t, 'yaw', 0),
      camera: RaiPackCamera(fov: n(cam, 'fov', 28).clamp(5, 120).toDouble(), position: _vec(cam['position'], 3) ?? const [0, 0.6, 3.2], target: _vec(cam['target'], 3) ?? const [0, 0.5, 0]),
      lights: RaiPackLights(ambient: n(li, 'ambient', 1.4), key: n(li, 'key', 1.8), fill: n(li, 'fill', 0.9), rim: n(li, 'rim', 1.0)),
      screen: j.containsKey('screen') ? _str(j['screen']) : 'Screen',
      keepMaterials: j['keepMaterials'] == true,
      clips: clips,
      events: events,
      objects: objects,
      volume: n(j, 'volume', 1).clamp(0, 1).toDouble(),
      pauseWhileThinking: j['pauseWhileThinking'] != false,
    );
  }

  /// [name] のクリップを、パックにある名前([available])へ。割り当て → そのままの名前 → 腕の付かない名前 → 近い動き → idle の順。
  /// どれも無ければ null(いまの動きのまま)。
  String? resolveClip(String name, Set<String> available) => raiResolveClip(name, available, clips);
}

/// [RaiPack.resolveClip] の中身(パックが無いときも同じ並びで探す)。
String? raiResolveClip(String name, Set<String> available, [Map<String, String> clips = const {}]) {
  String? pick(String n) {
    final m = clips[n];
    if (m != null && available.contains(m)) return m;
    return available.contains(n) ? n : null;
  }

  final base = name.replaceAll(RegExp(r'_arm[LR]$'), '');
  final near = switch (base) {
    'run_short' => 'run',
    'run_start_short' => 'run_start',
    'run_stop_short' => 'run_stop',
    _ => base,
  };
  return pick(name) ?? pick(base) ?? pick(near) ?? (near.startsWith('run') && near != 'run' ? pick('run') : null) ?? pick('idle');
}

enum RaiPackError { tooLarge, notZip, noManifest, unsupportedFormat, badManifest, missingFile, badFile }

class RaiPackException implements Exception {
  const RaiPackException(this.error, [this.detail = '']);
  final RaiPackError error;
  final String detail;
  @override
  String toString() => 'RaiPackException(${error.name}: $detail)';
}

String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

List<double>? _vec(Object? v, int len) {
  if (v is! List || v.length != len || v.any((e) => e is! num)) return null;
  return [for (final e in v) (e as num).toDouble()];
}

/// zip を読んで中身を確かめる(パスの外への抜け・大きさ・参照しているファイル・形式)。ファイル名は `rai-pack.json` の
/// ある場所からの相対パスにそろえる(いちばん上のフォルダごと zip にしたものも読む)。
({RaiPack pack, Map<String, Uint8List> files}) readRaiPackZip(Uint8List zip, {required String id}) {
  if (zip.length > raiPackMaxZipBytes) throw const RaiPackException(RaiPackError.tooLarge);
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(zip);
  } catch (e) {
    throw RaiPackException(RaiPackError.notZip, '$e');
  }
  final entries = [for (final f in archive.files) if (f.isFile) f];
  if (entries.length > raiPackMaxFiles) throw RaiPackException(RaiPackError.tooLarge, '${entries.length} files');
  final manifest = entries.where((f) => f.name == raiPackManifestName || f.name.endsWith('/$raiPackManifestName')).fold<ArchiveFile?>(null, (a, f) => a == null || f.name.length < a.name.length ? f : a);
  if (manifest == null) throw const RaiPackException(RaiPackError.noManifest);
  final prefix = manifest.name.substring(0, manifest.name.length - raiPackManifestName.length);
  final files = <String, Uint8List>{};
  var total = 0;
  for (final f in entries) {
    if (!f.name.startsWith(prefix)) continue;
    final rel = raiPackPath(f.name.substring(prefix.length));
    if (rel == null) throw RaiPackException(RaiPackError.badFile, f.name);
    final bytes = f.readBytes();
    if (bytes == null) continue;
    total += bytes.length;
    if (total > raiPackMaxUnpackedBytes) throw const RaiPackException(RaiPackError.tooLarge);
    files[rel] = bytes;
  }
  final Map<String, Object?> j;
  try {
    j = (jsonDecode(utf8.decode(files[raiPackManifestName]!)) as Map).cast<String, Object?>();
  } catch (e) {
    throw RaiPackException(RaiPackError.badManifest, '$e');
  }
  final pack = RaiPack.fromJson(id, j);
  for (final path in pack.referencedFiles) {
    final p = raiPackPath(path);
    if (p == null || !files.containsKey(p)) throw RaiPackException(RaiPackError.missingFile, path);
  }
  for (final o in pack.objects) {
    if (o.model != null && !o.model!.toLowerCase().endsWith('.glb')) throw RaiPackException(RaiPackError.badFile, o.model!);
  }
  if (pack.model != null && !pack.model!.toLowerCase().endsWith('.glb')) throw RaiPackException(RaiPackError.badFile, pack.model!);
  for (final r in pack.events.values) {
    final s = r.sound;
    if (s != null && !raiPackSoundExtensions.contains(s.split('.').last.toLowerCase())) throw RaiPackException(RaiPackError.badFile, s);
  }
  return (pack: pack, files: files);
}

/// パックの中のパスをそろえる。外へ抜ける / 絶対パス / 空は null。
String? raiPackPath(String p) {
  final parts = <String>[];
  for (final s in p.replaceAll('\\', '/').split('/')) {
    if (s.isEmpty || s == '.') continue;
    if (s == '..' || s.contains(':')) return null;
    parts.add(s);
  }
  if (p.startsWith('/') || parts.isEmpty) return null;
  return parts.join('/');
}

/// パックのファイルの置き場。
abstract class RaiPackStore {
  Future<void> write(String id, Map<String, Uint8List> files);
  Future<Uint8List?> read(String id, String path);

  /// 音を鳴らすときに渡す、端末の中のファイルの場所(無ければ null)。
  Future<String?> localPath(String id, String path);
  Future<void> delete(String id);
}

class FileRaiPackStore implements RaiPackStore {
  Future<Directory> _dir(String id) async => Directory('${(await getApplicationSupportDirectory()).path}/rai_packs/$id');

  @override
  Future<void> write(String id, Map<String, Uint8List> files) async {
    final dir = await _dir(id);
    if (await dir.exists()) await dir.delete(recursive: true);
    for (final e in files.entries) {
      final f = File('${dir.path}/${e.key}');
      await f.parent.create(recursive: true);
      await f.writeAsBytes(e.value);
    }
  }

  @override
  Future<Uint8List?> read(String id, String path) async {
    final p = raiPackPath(path);
    if (p == null) return null;
    final f = File('${(await _dir(id)).path}/$p');
    return await f.exists() ? f.readAsBytes() : null;
  }

  @override
  Future<String?> localPath(String id, String path) async {
    final p = raiPackPath(path);
    if (p == null) return null;
    final f = File('${(await _dir(id)).path}/$p');
    return await f.exists() ? f.path : null;
  }

  @override
  Future<void> delete(String id) async {
    final dir = await _dir(id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}

class MemoryRaiPackStore implements RaiPackStore {
  final data = <String, Map<String, Uint8List>>{};
  @override
  Future<void> write(String id, Map<String, Uint8List> files) async => data[id] = Map.of(files);
  @override
  Future<Uint8List?> read(String id, String path) async => data[id]?[raiPackPath(path)];
  @override
  Future<String?> localPath(String id, String path) async => data[id]?.containsKey(raiPackPath(path)) == true ? 'mem://$id/${raiPackPath(path)}' : null;
  @override
  Future<void> delete(String id) async => data.remove(id);
}

final raiPackStoreProvider = Provider<RaiPackStore>((ref) => FileRaiPackStore());

/// 読み込んだパックの一覧と選んでいるもの(設定エリア `rai.pack`: `packs` = [{id, name, author}]、`active` = id / null)。
const raiPackArea = 'rai.pack';

@immutable
class RaiPackEntry {
  const RaiPackEntry({required this.id, required this.name, this.author = ''});
  final String id;
  final String name;
  final String author;
  Map<String, Object?> toJson() => {'id': id, 'name': name, if (author.isNotEmpty) 'author': author};
}

final raiPackEntriesProvider = Provider<List<RaiPackEntry>>((ref) {
  final raw = ref.watch(settingsAreaProvider(raiPackArea)).value?['packs'];
  return [
    if (raw is List)
      for (final e in raw)
        if (e is Map && e['id'] is String) RaiPackEntry(id: e['id'] as String, name: '${e['name'] ?? e['id']}', author: '${e['author'] ?? ''}'),
  ];
});

final raiActivePackIdProvider = Provider<String?>((ref) {
  final id = ref.watch(settingsAreaProvider(raiPackArea)).value?['active'];
  return id is String && ref.watch(raiPackEntriesProvider).any((e) => e.id == id) ? id : null;
});

/// 選んでいるパック(null = いつもの RAi)。読めなければ null(いつもの RAi で続ける)。
final raiActivePackProvider = FutureProvider<RaiPack?>((ref) async {
  final id = ref.watch(raiActivePackIdProvider);
  if (id == null) return null;
  final bytes = await ref.read(raiPackStoreProvider).read(id, raiPackManifestName);
  if (bytes == null) return null;
  try {
    return RaiPack.fromJson(id, (jsonDecode(utf8.decode(bytes)) as Map).cast<String, Object?>());
  } catch (e) {
    debugPrint('RAi pack $id: $e');
    return null;
  }
});

String _newPackId() => '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${math.Random().nextInt(1 << 20).toRadixString(36)}';

/// zip を読み込んで置き場に書き、一覧に足して選ぶ。形が違えば [RaiPackException]。
Future<RaiPack> importRaiPack(WidgetRef ref, Uint8List zip) async {
  final id = _newPackId();
  final r = readRaiPackZip(zip, id: id);
  await ref.read(raiPackStoreProvider).write(id, r.files);
  final store = ref.read(settingsAreaProvider(raiPackArea).notifier);
  await ref.read(settingsAreaProvider(raiPackArea).future);
  final now = ref.read(raiPackEntriesProvider);
  await store.set('packs', [for (final e in now) e.toJson(), RaiPackEntry(id: id, name: r.pack.name, author: r.pack.author).toJson()]);
  await store.set('active', id);
  return r.pack;
}

Future<void> selectRaiPack(WidgetRef ref, String? id) async {
  await ref.read(settingsAreaProvider(raiPackArea).future);
  await ref.read(settingsAreaProvider(raiPackArea).notifier).set('active', id);
}

Future<void> deleteRaiPack(WidgetRef ref, String id) async {
  await ref.read(settingsAreaProvider(raiPackArea).future);
  final store = ref.read(settingsAreaProvider(raiPackArea).notifier);
  if (ref.read(raiActivePackIdProvider) == id) await store.set('active', null);
  await store.set('packs', [for (final e in ref.read(raiPackEntriesProvider)) if (e.id != id) e.toJson()]);
  await ref.read(raiPackStoreProvider).delete(id);
}

/// パックの音を鳴らす口(テストで差し替える)。[path] は端末の中のファイル。
final raiPackSoundPlayerProvider = Provider<Future<void> Function(String path, double volume)>((ref) {
  final player = AudioPlayer();
  ref.onDispose(player.dispose);
  return (path, volume) async {
    await player.stop();
    await player.play(DeviceFileSource(path), volume: volume);
  };
});

/// パックの音を鳴らすか(設定エリア `rai.pack` の `sound`、既定は鳴らす)。
final raiPackSoundOnProvider = Provider<bool>((ref) => ref.watch(settingsAreaProvider(raiPackArea)).value?['sound'] != false);

/// パックが無いときの出来事の動き(いままでどおり: 失敗の返事は 5% で accident)。
const raiDefaultReactions = {RaiPackEvent.error: RaiPackReaction(clip: 'accident', chance: 0.05)};

/// 出来事の動き / 表情 / 音 (D-916)。[playOnce] / [setFace] は 3D の RAi へ。3D でないときは呼ばない(パックは 3D だけ)。
Future<void> fireRaiPackEvent(
  T Function<T>(ProviderListenable<T>) read,
  RaiPackEvent event, {
  required void Function(String clip) playOnce,
  required void Function(int face) setFace,
  math.Random? random,
}) async {
  final pack = read(raiActivePackProvider).value;
  final r = pack?.events[event] ?? raiDefaultReactions[event];
  if (r == null) return;
  if (r.chance < 1 && (random ?? math.Random()).nextDouble() >= r.chance) return;
  if (r.clip case final c?) playOnce(c);
  if (r.face case final f?) setFace(f);
  final sound = r.sound;
  if (pack == null || sound == null || !read(raiPackSoundOnProvider)) return;
  try {
    final path = await read(raiPackStoreProvider).localPath(pack.id, sound);
    if (path != null) await read(raiPackSoundPlayerProvider)(path, pack.volume);
  } catch (e) {
    debugPrint('RAi pack sound: $e');
  }
}
