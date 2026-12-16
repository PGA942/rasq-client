import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../backend/rasq_account.dart';
import '../../shell/headers.dart';
import '../../backend/rasq_account_page_api.dart';
import '../../l10n/l10n.dart';
import 'rasq_post_tile.dart';

/// RASQ の過去の投稿のアーカイブ (D-939、Central S-162)。二つの形:
/// - **書き出して保存**(既定・いちばん上の大きいボタン): 自分の投稿をぜんぶ(返信・アーカイブ済みも)、画像と一緒に 1 つの zip に
///   まとめて、端末の共有で渡す。中身は `posts.json`(Central の形そのまま)・`posts.html`(そのまま開いて読める)・`images/`。
/// - **非表示にして取っておく**: 本人だけが見られるようにする(消さない・戻せる)。1 件ずつは投稿の「…」から、まとめては
///   ここの「〇〇より前をアーカイブ」から。アーカイブしたものは、この画面の下に並ぶ(「…」→「アーカイブから戻す」)。
class RasqPostArchiveScreen extends ConsumerStatefulWidget {
  const RasqPostArchiveScreen({super.key});

  @override
  ConsumerState<RasqPostArchiveScreen> createState() =>
      _RasqPostArchiveScreenState();
}

/// まとめてアーカイブの区切り(この日数より前に書いたもの)。
const rasqArchiveBeforeDays = [30, 90, 365];

class _RasqPostArchiveScreenState extends ConsumerState<RasqPostArchiveScreen> {
  final _posts = <RasqAccountPost>[];
  DateTime? _next;
  bool _loading = true;
  bool _end = false;
  Object? _error;
  bool _exporting = false;
  final _bulkKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  Future<void> _reload() async {
    setState(() {
      _posts.clear();
      _next = null;
      _end = false;
      _error = null;
    });
    await _more();
  }

  Future<void> _more() async {
    final api = ref.read(rasqAccountPageApiProvider);
    if (api == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final page = await api.myPosts(archivedOnly: true, until: _next);
      if (!mounted) return;
      setState(() {
        _posts.addAll(page.posts);
        _next = page.nextUntil;
        _end = page.nextUntil == null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _export() async {
    final api = ref.read(rasqAccountPageApiProvider);
    if (api == null || _exporting) return;
    final l = context.l10n;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final box = context.findRenderObject() as RenderBox?;
    setState(() => _exporting = true);
    try {
      final zip = await buildRasqPostsExport(api);
      final now = DateTime.now();
      final name =
          'rasq-posts-${now.year}${_two(now.month)}${_two(now.day)}.zip';
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(zip, name: name, mimeType: 'application/zip')],
          fileNameOverrides: [name],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (e) {
      messenger?.showSnackBar(
        SnackBar(content: Text(l.profilePostArchiveExportFailed('$e'))),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _archiveBefore() async {
    final api = ref.read(rasqAccountPageApiProvider);
    if (api == null) return;
    final l = context.l10n;
    final manager = ref.read(overlayManagerProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final b = _bulkKey.currentContext?.findRenderObject() as RenderBox?;
    final days = await manager.showDropdown<int>(
      id: 'rasqArchive.before',
      anchor: b == null
          ? const Rect.fromLTWH(0, 0, 1, 1)
          : b.localToGlobal(Offset.zero) & b.size,
      items: [
        for (final d in rasqArchiveBeforeDays)
          RasqDropdownItem(l.profilePostArchiveBeforeDays(d), d),
      ],
    );
    if (days == null || !mounted) return;
    final ok = await manager.showAlert(
      id: 'rasqArchive.before.confirm',
      title: l.profilePostArchiveBeforeDays(days),
      message: l.profilePostArchiveBeforeMessage,
      confirmText: l.profilePostArchiveConfirm,
      cancelText: l.profilePostCancel,
    );
    if (!ok || !mounted) return;
    try {
      final n = await api.archiveBefore(
        DateTime.now().subtract(Duration(days: days)),
      );
      messenger?.showSnackBar(
        SnackBar(content: Text(l.profilePostArchiveDone(n))),
      );
      _invalidateMine();
      await _reload();
    } catch (e) {
      messenger?.showSnackBar(
        SnackBar(content: Text(l.profilePostErrorFailed('$e'))),
      );
    }
  }

  void _invalidateMine() {
    final me = ref.read(orgateAccountProvider).value;
    if (me != null) ref.invalidate(rasqAccountPageProvider(me.handle));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final hint = RasqTypography.bodySmall.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: RasqPageHeader(title: l.profilePostArchiveTitle),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(RasqSpacing.page),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 既定 = 書き出し(ユーザーの決め、2026-12-16)。
                  FilledButton.icon(
                    key: const ValueKey('rasqArchive.export'),
                    onPressed: _exporting ? null : _export,
                    icon: _exporting
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_outlined),
                    label: Text(
                      _exporting
                          ? l.profilePostArchiveExporting
                          : l.profilePostArchiveExport,
                    ),
                  ),
                  const SizedBox(height: RasqSpacing.xs),
                  Text(l.profilePostArchiveExportHint, style: hint),
                  const SizedBox(height: RasqSpacing.lg),
                  OutlinedButton.icon(
                    key: _bulkKey,
                    onPressed: _archiveBefore,
                    icon: const Icon(Icons.inventory_2_outlined),
                    label: Text(l.profilePostArchiveBefore),
                  ),
                  const SizedBox(height: RasqSpacing.xs),
                  Text(l.profilePostArchiveHideHint, style: hint),
                ],
              ),
            ),
            RasqSectionHeader(title: l.profilePostArchiveListTitle),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(RasqSpacing.page),
                child: Text(l.profilePostErrorFailed('$_error'), style: hint),
              )
            else if (_posts.isEmpty && !_loading)
              RasqEmptyView(
                key: const ValueKey('rasqArchive.empty'),
                title: l.profilePostArchiveEmpty,
              )
            else ...[
              for (final p in _posts) ...[
                RasqPostTileView(
                  key: ValueKey('rasqArchive.post.${p.id}'),
                  post: p,
                  onChanged: () {
                    _invalidateMine();
                    unawaited(_reload());
                  },
                ),
                const Divider(height: 1),
              ],
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(RasqSpacing.page),
                  child: RasqLoading(),
                )
              else if (!_end)
                TextButton(
                  onPressed: _more,
                  child: Text(l.profilePostArchiveMore),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

/// 自分の投稿をぜんぶ引いて、zip(posts.json・posts.html・images/)にする。画像が取れなかったものは、URL だけ残す。
Future<Uint8List> buildRasqPostsExport(
  RasqAccountPageApi api, {
  Future<Uint8List> Function(String imageId)? imageBytes,
}) async {
  final fetchImage = imageBytes ?? api.postImageBytes;
  final raw = <Map<String, Object?>>[];
  final posts = <RasqAccountPost>[];
  DateTime? until;
  do {
    final page = await api.myPostsRaw(until: until);
    raw.addAll(page.raw);
    posts.addAll(page.page.posts);
    until = page.page.nextUntil;
  } while (until != null);
  final out = Archive();
  final files = <String, String>{};
  for (final p in posts) {
    for (final img in p.images) {
      final ext = switch (img.type) {
        'video' => 'mp4',
        'gif' => 'gif',
        _ => 'jpg',
      };
      final path = 'images/${img.id}.$ext';
      try {
        final bytes = await fetchImage(img.id);
        out.addFile(ArchiveFile(path, bytes.length, bytes));
        files[img.id] = path;
      } catch (_) {
        // 取れなかったものは posts.json の URL のまま。
      }
    }
  }
  final json = utf8.encode(
    const JsonEncoder.withIndent('  ').convert({
      'format': 'rasq-posts/1',
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'posts': raw,
    }),
  );
  out.addFile(ArchiveFile('posts.json', json.length, json));
  final html = utf8.encode(rasqPostsExportHtml(posts, files));
  out.addFile(ArchiveFile('posts.html', html.length, html));
  return Uint8List.fromList(ZipEncoder().encode(out));
}

/// そのままブラウザで読める一覧。本文はエスケープする(リンクやタグとしては働かせない)。
String rasqPostsExportHtml(
  List<RasqAccountPost> posts,
  Map<String, String> files,
) {
  String esc(String s) => const HtmlEscape().convert(s);
  String attr(String s) => const HtmlEscape(HtmlEscapeMode.attribute).convert(s);
  final b = StringBuffer(
    '<!DOCTYPE html><html><head><meta charset="utf-8"><title>RASQ</title>'
    '<style>body{font-family:system-ui,sans-serif;max-width:640px;margin:2em auto;padding:0 1em}article{border-bottom:1px solid #ddd;padding:1em 0}'
    'time{color:#777;font-size:.85em}.cw{color:#a60}img,video{max-width:100%;border-radius:8px;margin-top:.5em}pre{white-space:pre-wrap;font:inherit;margin:.5em 0}</style></head><body>',
  );
  for (final p in posts) {
    b.write(
      '<article><time>${esc(p.createdAt?.toLocal().toString() ?? '')}</time>',
    );
    if (p.isReply) b.write(' ↩');
    if (p.archived) b.write(' 📦');
    if (p.cw.isNotEmpty) b.write('<div class="cw">${esc(p.cw)}</div>');
    b.write('<pre>${esc(p.body)}</pre>');
    for (final img in p.images) {
      final src = files[img.id];
      if (src == null) continue;
      b.write(
        img.type == 'video'
            ? '<video controls src="${attr(src)}"></video>'
            : '<img src="${attr(src)}" alt="">',
      );
    }
    b.write('</article>');
  }
  b.write('</body></html>');
  return b.toString();
}
