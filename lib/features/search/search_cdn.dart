import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../l10n/l10n.dart';
import '../compose/media_file_pick.dart' show mediaAudioExtensions, mediaVideoExtensions;
import '../plugins/slot_plugins.dart' show SlotIds, SlotPlugin, slotPluginsForProvider;
import '../settings/settings_dsl.dart' show settingsAreaProvider;

/// 検索 / トレンドの CDN (D-620、取り決めは `docs/SEARCH_CDN.md`)。
///
/// - 設定の領域 `search.cdn`: `url`(CDN の起点)、`pluginsOff`(切った `search.media` のプラグインの id)。
/// - 宣言(`/.well-known/rasq-search-cdn`)を読み、`media` があれば**メディアで探す**口を出す(検索欄の右の +)。
/// - プラグイン(スロット `search.media`): `search.media.types` で種類を足し、`search.media.prepare` で送る前に整える。
const searchCdnArea = 'search.cdn';
const searchCdnUrlKey = 'url';
const searchCdnPluginsOffKey = 'pluginsOff';
const searchCdnProtocol = 'rasq-search-cdn/1';

/// CDN へ話す http(テストで差し替える)。
final searchCdnHttpProvider = Provider<http.Client>((ref) {
  final c = http.Client();
  ref.onDispose(c.close);
  return c;
});

/// 設定した CDN の起点(未設定なら null)。
final searchCdnUrlProvider = Provider<Uri?>((ref) {
  final raw = ref.watch(settingsAreaProvider(searchCdnArea)).value?[searchCdnUrlKey];
  if (raw is! String || raw.trim().isEmpty) return null;
  final u = Uri.tryParse(raw.trim());
  return u == null || !(u.isScheme('https') || u.isScheme('http')) || u.host.isEmpty ? null : u;
});

@immutable
class SearchCdnMediaType {
  const SearchCdnMediaType({required this.type, this.accept = const [], this.maxBytes});
  final String type;
  final List<String> accept;
  final int? maxBytes;
}

/// CDN の宣言。
@immutable
class SearchCdnInfo {
  const SearchCdnInfo({required this.base, required this.protocol, this.name, this.mediaEndpoint, this.mediaTypes = const [], this.embeddingModel, this.embeddingDimensions, this.sns = const {}});
  final Uri base;

  /// 通す SNS と、そのサーバー(宣言の `sns[]`。`kind` → hosts、`*` = どこでも)。D-833 のおすすめのコミュニティが見る。
  final Map<String, List<String>> sns;

  /// その SNS のそのサーバーを通すか(D-833: 「そのサーバーに有効な CDN」)。
  bool covers(String kind, String host) {
    final hosts = sns[kind];
    if (hosts == null) return false;
    final h = host.toLowerCase();
    return hosts.any((x) => x == '*' || x.toLowerCase() == h);
  }
  final String protocol;
  final String? name;
  final String? mediaEndpoint;
  final List<SearchCdnMediaType> mediaTypes;
  final String? embeddingModel;
  final int? embeddingDimensions;

  bool get hasMedia => mediaEndpoint != null && mediaTypes.isNotEmpty;

  static SearchCdnInfo? fromJson(Uri base, Object? j) {
    if (j is! Map || j['protocol'] is! String) return null;
    final media = j['media'];
    final types = <SearchCdnMediaType>[];
    String? endpoint, model;
    int? dims;
    if (media is Map && media['endpoint'] is String && (media['endpoint'] as String).startsWith('/')) {
      endpoint = media['endpoint'] as String;
      for (final t in media['types'] as List? ?? const []) {
        if (t is Map && t['type'] is String) {
          types.add(SearchCdnMediaType(type: t['type'] as String, accept: [for (final a in t['accept'] as List? ?? const []) if (a is String) a], maxBytes: t['maxBytes'] is int ? t['maxBytes'] as int : null));
        }
      }
      final e = media['embedding'];
      if (e is Map) {
        model = e['model'] is String ? e['model'] as String : null;
        dims = e['dimensions'] is int ? e['dimensions'] as int : null;
      }
    }
    final sns = <String, List<String>>{
      for (final e in j['sns'] as List? ?? const [])
        if (e is Map && e['kind'] is String) e['kind'] as String: [for (final h in e['hosts'] as List? ?? const []) if (h is String) h],
    };
    return SearchCdnInfo(base: base, protocol: j['protocol'] as String, name: j['name'] is String ? j['name'] as String : null, mediaEndpoint: endpoint, mediaTypes: types, embeddingModel: model, embeddingDimensions: dims, sns: sns);
  }
}

/// 取り決めの大きい方の数字が同じか(`rasq-search-cdn/1` と `rasq-search-cdn/1.2` は同じ、`/2` は違う)。
bool searchCdnProtocolSupported(String protocol) {
  final m = RegExp(r'^rasq-search-cdn/(\d+)').firstMatch(protocol);
  return m != null && m.group(1) == '1';
}

/// 設定した CDN の宣言。未設定 / 読めない / 知らない取り決めなら null(メディアで探す口は出さない)。
final searchCdnInfoProvider = FutureProvider<SearchCdnInfo?>((ref) async {
  final base = ref.watch(searchCdnUrlProvider);
  if (base == null) return null;
  final client = ref.watch(searchCdnHttpProvider);
  try {
    final res = await client.get(base.resolve('/.well-known/rasq-search-cdn')).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;
    final info = SearchCdnInfo.fromJson(base, jsonDecode(utf8.decode(res.bodyBytes)));
    return info != null && searchCdnProtocolSupported(info.protocol) ? info : null;
  } catch (e) {
    debugPrint('search cdn: $e');
    return null;
  }
});

/// 添付するメディアの種類(検索欄の + の FOW に並ぶ)。[pluginId] = 足したプラグイン(その種類の整えもそのプラグイン)。
@immutable
class SearchMediaType {
  const SearchMediaType({required this.type, required this.label, required this.icon, this.accept = const [], this.maxBytes, this.pluginId});
  final String type;
  final String label;
  final IconData icon;
  final List<String> accept;
  final int? maxBytes;
  final String? pluginId;
}

/// 有効な `search.media` のプラグイン(設定で切ったものは除く)。
final searchMediaPluginsProvider = Provider<List<SlotPlugin>>((ref) {
  final off = {for (final x in (ref.watch(settingsAreaProvider(searchCdnArea)).value?[searchCdnPluginsOffKey] as List? ?? const [])) '$x'};
  return [for (final p in ref.watch(slotPluginsForProvider(SlotIds.searchMedia))) if (!off.contains(p.id)) p];
});

/// プラグインが足す種類(`search.media.types` → `{types: [{type, label, accept}]}`)。
final searchMediaPluginTypesProvider = FutureProvider<List<SearchMediaType>>((ref) async {
  final out = <SearchMediaType>[];
  for (final p in ref.watch(searchMediaPluginsProvider)) {
    final v = await p.value('search.media.types', const {});
    for (final t in v?['types'] as List? ?? const []) {
      if (t is Map && t['type'] is String && t['label'] is String) {
        out.add(SearchMediaType(type: t['type'] as String, label: t['label'] as String, icon: Icons.extension_outlined, accept: [for (final a in t['accept'] as List? ?? const []) if (a is String) a], pluginId: p.id));
      }
    }
  }
  return out;
});

/// 検索欄の + に並べる種類: CDN の宣言にある種類のうち、画像 / 音声 / 動画と、同じ名前の種類を持つプラグインのもの。
/// CDN にメディアの口が無ければ空(+ を出さない)。
final searchMediaTypesProvider = Provider<List<SearchMediaType>>((ref) {
  final info = ref.watch(searchCdnInfoProvider).value;
  if (info == null || !info.hasMedia) return const [];
  final plugins = ref.watch(searchMediaPluginTypesProvider).value ?? const <SearchMediaType>[];
  final l = appL10n;
  final out = <SearchMediaType>[];
  for (final t in info.mediaTypes) {
    final builtin = switch (t.type) {
      'image' => (l.searchMediaImage, Icons.image_outlined),
      'audio' => (l.searchMediaAudio, Icons.graphic_eq),
      'video' => (l.searchMediaVideo, Icons.movie_outlined),
      _ => null,
    };
    if (builtin != null) out.add(SearchMediaType(type: t.type, label: builtin.$1, icon: builtin.$2, accept: t.accept, maxBytes: t.maxBytes));
    for (final p in plugins) {
      if (p.type == t.type && builtin == null) out.add(SearchMediaType(type: p.type, label: p.label, icon: p.icon, accept: p.accept.isEmpty ? t.accept : p.accept, maxBytes: t.maxBytes, pluginId: p.pluginId));
    }
  }
  return out;
});

/// 添付したファイル(検索欄が広がって、添付の行が付く)。
@immutable
class SearchAttachment {
  const SearchAttachment({required this.type, required this.name, required this.bytes, this.mime});
  final SearchMediaType type;
  final String name;
  final Uint8List bytes;
  final String? mime;
}

class SearchAttachmentStore extends Notifier<SearchAttachment?> {
  @override
  SearchAttachment? build() => null;
  void set(SearchAttachment? a) => state = a;
}

final searchAttachmentProvider = NotifierProvider<SearchAttachmentStore, SearchAttachment?>(SearchAttachmentStore.new);

/// 種類に合うファイルを選ぶ(テストで差し替える)。やめたら null。
final searchMediaPickerProvider = Provider<Future<SearchAttachment?> Function(SearchMediaType type)>((ref) => (type) async {
      final XFile? f;
      switch (type.type) {
        case 'image':
          f = await ImagePicker().pickImage(source: ImageSource.gallery);
        case 'video':
          f = await ImagePicker().pickVideo(source: ImageSource.gallery);
        case 'audio':
          f = await openFile(acceptedTypeGroups: [XTypeGroup(label: type.label, extensions: mediaAudioExtensions, mimeTypes: const ['audio/*'], uniformTypeIdentifiers: const ['public.audio'])]);
        default:
          f = await openFile(acceptedTypeGroups: [XTypeGroup(label: type.label, mimeTypes: type.accept, extensions: type.accept.contains('video/*') ? mediaVideoExtensions : null)]);
      }
      if (f == null) return null;
      return SearchAttachment(type: type, name: f.name, bytes: await f.readAsBytes(), mime: f.mimeType);
    });

/// 見つかった 1 件(どの投稿か + 写し)。
@immutable
class MediaSearchHit {
  const MediaSearchHit({required this.kind, required this.host, required this.id, this.url, this.score = 0, this.mediaUrl, this.thumbnailUrl, this.text, this.authorHandle, this.authorName, this.authorAvatar});
  final String kind;
  final String host;
  final String id;
  final Uri? url;
  final double score;
  final Uri? mediaUrl;
  final Uri? thumbnailUrl;
  final String? text;
  final String? authorHandle;
  final String? authorName;
  final Uri? authorAvatar;

  static MediaSearchHit? fromJson(Object? j) {
    if (j is! Map || j['ref'] is! Map) return null;
    final ref = j['ref'] as Map;
    if (ref['kind'] is! String || ref['host'] is! String || ref['id'] is! String) return null;
    Uri? u(Object? v) => v is String ? Uri.tryParse(v) : null;
    final media = j['media'] is Map ? j['media'] as Map : const {};
    final preview = j['preview'] is Map ? j['preview'] as Map : const {};
    final author = preview['author'] is Map ? preview['author'] as Map : const {};
    return MediaSearchHit(
      kind: ref['kind'] as String,
      host: ref['host'] as String,
      id: ref['id'] as String,
      url: u(ref['url']),
      score: (j['score'] as num?)?.toDouble() ?? 0,
      mediaUrl: u(media['url']),
      thumbnailUrl: u(media['thumbnailUrl']),
      text: preview['text'] is String ? preview['text'] as String : null,
      authorHandle: author['handle'] is String ? author['handle'] as String : null,
      authorName: author['displayName'] is String ? author['displayName'] as String : null,
      authorAvatar: u(author['avatarUrl']),
    );
  }
}

/// メディアで探せなかった(CDN の誤りなど)。
class MediaSearchException implements Exception {
  const MediaSearchException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// メディアで探す (§3)。プラグインの種類なら、送る前に `search.media.prepare` で整える(特徴量にすれば、ファイルは CDN へ出ない)。
Future<List<MediaSearchHit>> runMediaSearch(WidgetRef ref, SearchAttachment a, {String text = '', int limit = 20}) async {
  final info = await ref.read(searchCdnInfoProvider.future);
  if (info == null || !info.hasMedia) throw MediaSearchException(appL10n.searchMediaNoCdn);
  final max = a.type.maxBytes;
  if (max != null && a.bytes.length > max) throw MediaSearchException(appL10n.searchMediaTooLarge);
  final body = <String, Object?>{'type': a.type.type, 'limit': limit, if (text.trim().isNotEmpty) 'text': text.trim()};
  Map<String, dynamic>? prepared;
  if (a.type.pluginId case final id?) {
    final p = ref.read(searchMediaPluginsProvider).where((x) => x.id == id).firstOrNull;
    prepared = await p?.value('search.media.prepare', {'type': a.type.type, 'name': a.name, 'mime': a.mime, 'data': base64Encode(a.bytes)});
  }
  if (prepared?['embedding'] is List) {
    body['embedding'] = prepared!['embedding'];
    body['model'] = prepared['model'] ?? info.embeddingModel;
  } else {
    body['data'] = prepared?['data'] is String ? prepared!['data'] : base64Encode(a.bytes);
  }
  final res = await ref.read(searchCdnHttpProvider).post(info.base.resolve(info.mediaEndpoint!), headers: {'Content-Type': 'application/json'}, body: jsonEncode(body)).timeout(const Duration(seconds: 30));
  final j = res.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
  if (res.statusCode != 200) {
    final msg = j is Map && j['error'] is Map ? '${(j['error'] as Map)['message']}' : 'HTTP ${res.statusCode}';
    throw MediaSearchException(appL10n.searchMediaFailed(msg));
  }
  return [for (final it in (j is Map ? j['items'] as List? : null) ?? const []) ?MediaSearchHit.fromJson(it)];
}
