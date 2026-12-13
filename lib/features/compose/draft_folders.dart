import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../l10n/l10n.dart';
import '../../session/rasq_accounts.dart' show rasqAccountsProvider, currentRasqAccountProvider, RasqAccountRecord;
import 'compose_providers.dart';

/// 下書きのフォルダー (D-919): 下書き / 下書きの添付を、**この端末の中の**別の RASQ アカウント(自分のもの)のフォルダーか、
/// この端末のフォルダー(どのアカウントからも受け取れる)へ送る。ユーザー決定 2026-12-13: 同じ端末の中だけ・自分のアカウントだけ
/// (サーバーを通さない)。
///
/// 下書きそのものはアプリのメモリの中(D-051)だが、フォルダーは端末のファイル(アプリの中の `draft_folders/<フォルダー>/<id>/`)
/// に置くので、アプリを閉じても残る。受け取ると(下書きに取り込むと)フォルダーからは消える。送った側の下書きは残す(写し)。
const draftDeviceFolder = 'device';

/// RASQ アカウントのフォルダーの名前。
String draftAccountFolder(String rasqAccountId) => 'account.$rasqAccountId';

/// フォルダーの 1 件。
class DraftFolderEntry {
  const DraftFolderEntry({required this.id, required this.sentAt, required this.fromLabel, this.fromAccountId, this.text = '', this.cw = '', this.cwOn = false, this.files = const [], this.mediaOnly = false});

  final String id;
  final DateTime sentAt;

  /// 送ったアカウント(表示用の名前と、台帳の id)。
  final String fromLabel;
  final String? fromAccountId;
  final String text;
  final String cw;
  final bool cwOn;
  final List<ComposerInitialFile> files;

  /// 添付だけを送った(本文は空)。
  final bool mediaOnly;

  String get title {
    final t = text.trim();
    if (t.isNotEmpty) return t.split('\n').first;
    if (cw.trim().isNotEmpty) return '[${cw.trim()}]';
    return files.isNotEmpty ? appL10n.composeDraftTitleAttachments(files.length) : appL10n.composeDraftTitleEmpty;
  }

  /// 下書きに取り込む(新しい id、通常の投稿として)。
  ComposeDraft toDraft(String id, DateTime now) => ComposeDraft(text: text, cw: cw, cwOn: cwOn, files: files, id: id, targetKey: 'normal', createdAt: now);

  static DraftFolderEntry fromDraft(ComposeDraft d, {required String id, required DateTime sentAt, required String fromLabel, String? fromAccountId, bool mediaOnly = false}) => DraftFolderEntry(
        id: id,
        sentAt: sentAt,
        fromLabel: fromLabel,
        fromAccountId: fromAccountId,
        text: mediaOnly ? '' : d.text,
        cw: mediaOnly ? '' : d.cw,
        cwOn: !mediaOnly && d.cwOn,
        files: d.files,
        mediaOnly: mediaOnly,
      );

  Map<String, Object?> toJson() => {
        'v': 1,
        'id': id,
        'sentAt': sentAt.toUtc().toIso8601String(),
        'fromLabel': fromLabel,
        'fromAccountId': fromAccountId,
        'text': text,
        'cw': cw,
        'cwOn': cwOn,
        'mediaOnly': mediaOnly,
        'files': [for (var i = 0; i < files.length; i++) {'path': 'f$i', 'name': files[i].name, 'mimeType': files[i].mimeType, 'sensitive': files[i].sensitive}],
      };

  /// [bytesOf] = 添付の中身(`f<番号>`)。読めない値は null。
  static DraftFolderEntry? fromJson(Object? j, Uint8List? Function(String path) bytesOf) {
    if (j is! Map || j['v'] != 1 || j['id'] is! String) return null;
    final files = <ComposerInitialFile>[];
    for (final f in (j['files'] as List?) ?? const []) {
      if (f is! Map || f['path'] is! String || f['name'] is! String) continue;
      final b = bytesOf(f['path'] as String);
      if (b == null) continue;
      files.add(ComposerInitialFile(bytes: b, name: f['name'] as String, mimeType: f['mimeType'] as String?, sensitive: f['sensitive'] == true));
    }
    return DraftFolderEntry(
      id: j['id'] as String,
      sentAt: DateTime.tryParse('${j['sentAt']}')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
      fromLabel: '${j['fromLabel'] ?? ''}',
      fromAccountId: j['fromAccountId'] as String?,
      text: '${j['text'] ?? ''}',
      cw: '${j['cw'] ?? ''}',
      cwOn: j['cwOn'] == true,
      files: files,
      mediaOnly: j['mediaOnly'] == true,
    );
  }
}

/// フォルダーの置き場。
abstract class DraftFolderStore {
  Future<void> put(String folder, DraftFolderEntry e);
  Future<List<DraftFolderEntry>> list(String folder);
  Future<void> remove(String folder, String id);
}

/// テスト用。
class MemoryDraftFolderStore implements DraftFolderStore {
  final folders = <String, Map<String, DraftFolderEntry>>{};
  @override
  Future<void> put(String folder, DraftFolderEntry e) async => (folders[folder] ??= {})[e.id] = e;
  @override
  Future<List<DraftFolderEntry>> list(String folder) async => [...?folders[folder]?.values];
  @override
  Future<void> remove(String folder, String id) async => folders[folder]?.remove(id);
}

/// 端末のファイル(アプリの中、`draft_folders/`)。
class FileDraftFolderStore implements DraftFolderStore {
  FileDraftFolderStore([this._root]);
  final Directory? _root;

  static final _safe = RegExp(r'^[A-Za-z0-9._-]{1,128}$');

  Future<Directory> _dir(String folder, [String? id]) async {
    if (!_safe.hasMatch(folder) || (id != null && !_safe.hasMatch(id))) throw ArgumentError('draft folder: bad name');
    final root = _root ?? Directory('${(await getApplicationSupportDirectory()).path}/draft_folders');
    return Directory(id == null ? '${root.path}/$folder' : '${root.path}/$folder/$id');
  }

  @override
  Future<void> put(String folder, DraftFolderEntry e) async {
    final dir = await _dir(folder, e.id);
    await dir.create(recursive: true);
    for (var i = 0; i < e.files.length; i++) {
      await File('${dir.path}/f$i').writeAsBytes(e.files[i].bytes, flush: true);
    }
    // 目録は最後に書く(途中で止まったものは目録が無いので一覧に出ない)。
    await File('${dir.path}/entry.json').writeAsString(jsonEncode(e.toJson()), flush: true);
  }

  @override
  Future<List<DraftFolderEntry>> list(String folder) async {
    final dir = await _dir(folder);
    if (!await dir.exists()) return const [];
    final out = <DraftFolderEntry>[];
    await for (final d in dir.list()) {
      if (d is! Directory) continue;
      final m = File('${d.path}/entry.json');
      if (!await m.exists()) continue;
      try {
        final e = DraftFolderEntry.fromJson(jsonDecode(await m.readAsString()), (p) {
          if (!_safe.hasMatch(p)) return null;
          final f = File('${d.path}/$p');
          return f.existsSync() ? f.readAsBytesSync() : null;
        });
        if (e != null) out.add(e);
      } on Object {
        // 壊れた 1 件は飛ばす。
      }
    }
    return out;
  }

  @override
  Future<void> remove(String folder, String id) async {
    final dir = await _dir(folder, id);
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}

final draftFolderStoreProvider = Provider<DraftFolderStore>((ref) => FileDraftFolderStore());

/// 送り先(フォルダーの名前と表示)。
class DraftFolderTarget {
  const DraftFolderTarget({required this.folder, required this.label, this.account});
  final String folder;
  final String label;
  final RasqAccountRecord? account;
  bool get isDevice => folder == draftDeviceFolder;
}

String draftAccountLabel(RasqAccountRecord a) {
  final name = a.displayName ?? a.handle;
  if (name != null && name.isNotEmpty) return a.handle != null && a.handle != name ? '$name (@${a.handle})' : name;
  return '${a.kind.label} · ${a.id}';
}

/// 送り先: この端末の自分の別の RASQ アカウント + この端末のフォルダー。
final draftFolderTargetsProvider = Provider<List<DraftFolderTarget>>((ref) {
  final state = ref.watch(rasqAccountsProvider).value;
  final current = state?.current;
  return [
    for (final a in state?.accounts ?? const <RasqAccountRecord>[])
      if (a.id != current?.id) DraftFolderTarget(folder: draftAccountFolder(a.id), label: draftAccountLabel(a), account: a),
    DraftFolderTarget(folder: draftDeviceFolder, label: appL10n.composeDraftFolderDevice),
  ];
});

/// 受け取った 1 件(どのフォルダーにあるか)。
typedef DraftInboxItem = ({String folder, DraftFolderEntry entry});

/// いまのアカウントが受け取れるもの: 自分のフォルダー + この端末のフォルダー(新しい順)。
final draftInboxProvider = FutureProvider<List<DraftInboxItem>>((ref) async {
  final store = ref.watch(draftFolderStoreProvider);
  final current = ref.watch(currentRasqAccountProvider);
  final folders = [if (current != null) draftAccountFolder(current.id), draftDeviceFolder];
  final out = <DraftInboxItem>[
    for (final f in folders)
      for (final e in await store.list(f)) (folder: f, entry: e),
  ];
  out.sort((a, b) => b.entry.sentAt.compareTo(a.entry.sentAt));
  return out;
});

/// [drafts] を [target] へ送る([mediaOnly] = 添付だけ、添付の無い下書きは飛ばす)。送った数を返す。
Future<int> sendDraftsToFolder(WidgetRef ref, Iterable<ComposeDraft> drafts, DraftFolderTarget target, {bool mediaOnly = false}) async {
  final store = ref.read(draftFolderStoreProvider);
  final me = ref.read(currentRasqAccountProvider);
  final now = DateTime.now();
  var n = 0;
  for (final d in drafts) {
    if (mediaOnly && d.files.isEmpty) continue;
    final id = 'r-${now.microsecondsSinceEpoch}-$n';
    await store.put(target.folder, DraftFolderEntry.fromDraft(d, id: id, sentAt: now, fromLabel: me == null ? appL10n.composeDraftFolderDevice : draftAccountLabel(me), fromAccountId: me?.id, mediaOnly: mediaOnly));
    n++;
  }
  ref.invalidate(draftInboxProvider);
  return n;
}

/// 受け取る: 下書きに取り込み、フォルダーからは消す。取り込んだ下書きを返す。
Future<ComposeDraft> takeDraftFromFolder(WidgetRef ref, DraftInboxItem item) async {
  final d = item.entry.toDraft(ComposeDraftsStore.newId(), DateTime.now());
  ref.read(composeDraftsProvider.notifier).save(d.id, d);
  await ref.read(draftFolderStoreProvider).remove(item.folder, item.entry.id);
  ref.invalidate(draftInboxProvider);
  return d;
}

/// 受け取らずに消す。
Future<void> discardDraftFromFolder(WidgetRef ref, DraftInboxItem item) async {
  await ref.read(draftFolderStoreProvider).remove(item.folder, item.entry.id);
  ref.invalidate(draftInboxProvider);
}
