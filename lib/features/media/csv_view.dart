import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:charset/charset.dart' show ShiftJISDecoder;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../backend/limited_http.dart';
import '../../l10n/l10n.dart';
import 'file_viewer_hooks.dart';

/// CSV の表示 (D-843): 全画面のビューワーで、CSV / TSV の添付を表で見せる。
///
/// - 読むのは**先頭 [csvMaxBytes] バイト**まで([getLimitedHead])。表にするのは**先頭 [csvMaxRows] 行**まで。どちらかで
///   切ったら、表の上に「先頭の N 行だけ」と出す。行は仮想スクロール(見えている行だけ作る)。
/// - 文字コードは BOM → UTF-8(厳密に読めれば)→ Shift_JIS(CP932 の拡張のうち `charset` の表に無い字は �)の順に決める。
/// - 区切りは `,` とタブのどちらか。拡張子が `.tsv` ならタブ、そうでなければ先頭の行で、どちらが行ごとに同じ数だけ出るかで決める。
/// - 1 行目を見出しとして上に留める(CSV に見出しの有無の印は無いので、いつも 1 行目)。

/// 読む上限(バイト)。
const csvMaxBytes = 4 * 1024 * 1024;

/// 表にする上限(行。見出しを含む)。
const csvMaxRows = 5000;

/// 読み込みの期限。
const csvTimeout = Duration(seconds: 60);

enum CsvEncoding {
  utf8('UTF-8'),
  utf16le('UTF-16LE'),
  utf16be('UTF-16BE'),
  shiftJis('Shift_JIS');

  const CsvEncoding(this.label);
  final String label;
}

/// 読んだ表。
@immutable
class CsvTable {
  const CsvTable({required this.rows, required this.encoding, required this.delimiter, required this.truncated});

  /// 行(1 行目が見出し)。行ごとに列の数はそろえていない(足りない列は空で描く)。
  final List<List<String>> rows;
  final CsvEncoding encoding;

  /// `,` か `\t`。
  final String delimiter;

  /// 先頭だけを読んだ / 表にした(続きがある)。
  final bool truncated;

  int get columnCount => rows.fold(0, (m, r) => math.max(m, r.length));
}

/// バイト列を文字にする。戻り = (文字, 文字コード)。[truncated] のときは最後の改行より後ろ(途中で切れた行)を捨てる。
(String, CsvEncoding) decodeCsvBytes(Uint8List bytes, {bool truncated = false}) {
  // BOM
  if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) return (_utf16(bytes, 2, little: true, truncated: truncated), CsvEncoding.utf16le);
  if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) return (_utf16(bytes, 2, little: false, truncated: truncated), CsvEncoding.utf16be);
  var b = bytes;
  if (truncated) {
    // UTF-8 / Shift_JIS とも、0x0A が 2 バイト目に来ることは無いので、最後の改行で切れば字の途中で切れない。
    final nl = b.lastIndexOf(0x0A);
    if (nl >= 0) b = Uint8List.sublistView(b, 0, nl + 1);
  }
  final hasBom = b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF;
  if (hasBom) return (utf8.decode(Uint8List.sublistView(b, 3), allowMalformed: true), CsvEncoding.utf8);
  try {
    return (utf8.decode(b), CsvEncoding.utf8);
  } on FormatException {
    return (decodeShiftJis(b), CsvEncoding.shiftJis);
  }
}

String _utf16(Uint8List b, int start, {required bool little, required bool truncated}) {
  var end = b.length - ((b.length - start) & 1);
  if (truncated) {
    // 最後の改行(0x000A)まで。
    for (var i = end - 2; i >= start; i -= 2) {
      final unit = little ? b[i] | (b[i + 1] << 8) : (b[i] << 8) | b[i + 1];
      if (unit == 0x0A) {
        end = i + 2;
        break;
      }
    }
  }
  final units = Uint16List((end - start) ~/ 2);
  for (var i = 0; i < units.length; i++) {
    final j = start + i * 2;
    units[i] = little ? b[j] | (b[j + 1] << 8) : (b[j] << 8) | b[j + 1];
  }
  return String.fromCharCodes(units);
}

/// Shift_JIS(CP932)を読む。`charset` の表は JIS X 0208 + NEC 特殊文字までで、IBM 拡張(0xFA〜0xFC など)の先頭バイトを
/// 1 バイトしか進めず後ろが化けるので、先頭バイトが 0xF0〜0xFC の 2 バイトは、表に無い 0xEFFC に置き換えて 1 字の � にする。
/// 最後に先頭バイトだけが残っていたら捨てる(表の引き方が範囲の外を読む)。
String decodeShiftJis(Uint8List bytes) {
  final b = Uint8List.fromList(bytes);
  var n = b.length;
  for (var i = 0; i < n; i++) {
    final c = b[i];
    final lead = (c >= 0x81 && c <= 0x9F) || (c >= 0xE0 && c <= 0xFC);
    if (!lead) continue;
    if (i + 1 >= n) {
      n = i;
      break;
    }
    if (c >= 0xF0) {
      b[i] = 0xEF;
      b[i + 1] = 0xFC;
    }
    i++;
  }
  try {
    return const ShiftJISDecoder(allowMalformed: true).convert(Uint8List.sublistView(b, 0, n));
  } catch (_) {
    return utf8.decode(Uint8List.sublistView(b, 0, n), allowMalformed: true);
  }
}

/// 区切りを決める。`.tsv` はタブ。そうでなければ先頭の 30 行(引用符の中は数えない)で、行ごとの数が 1 行目と同じ行の多い方。
/// 同じならタブが多い方、それも同じならカンマ。
String detectCsvDelimiter(String text, {String extension = ''}) {
  if (extension == 'tsv' || extension == 'tab') return '\t';
  final commas = <int>[];
  final tabs = <int>[];
  var c = 0, t = 0;
  var quoted = false;
  for (var i = 0; i < text.length && commas.length < 30; i++) {
    final ch = text[i];
    if (ch == '"') {
      quoted = !quoted;
    } else if (quoted) {
      continue;
    } else if (ch == ',') {
      c++;
    } else if (ch == '\t') {
      t++;
    } else if (ch == '\n') {
      commas.add(c);
      tabs.add(t);
      c = t = 0;
    }
  }
  if (c > 0 || t > 0) {
    commas.add(c);
    tabs.add(t);
  }
  int score(List<int> counts) => counts.isEmpty || counts.first == 0 ? 0 : counts.where((x) => x == counts.first).length;
  final sc = score(commas), st = score(tabs);
  if (st != sc) return st > sc ? '\t' : ',';
  final totalT = tabs.fold(0, (a, b) => a + b), totalC = commas.fold(0, (a, b) => a + b);
  return totalT > totalC ? '\t' : ',';
}

/// RFC 4180 の CSV を読む(引用符・引用符の中の改行 / 区切り・`""`・CR / LF / CRLF)。[maxRows] 行で止め、続きがあれば
/// `truncated = true`。空の行は飛ばす。
({List<List<String>> rows, bool truncated}) parseCsv(String text, String delimiter, {int maxRows = csvMaxRows}) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  var i = 0;
  final n = text.length;
  final d = delimiter.codeUnitAt(0);
  void endRow() {
    row.add(cell.toString());
    cell.clear();
    if (!(row.length == 1 && row.first.isEmpty)) rows.add(row);
    row = <String>[];
  }

  while (i < n) {
    final ch = text.codeUnitAt(i);
    if (quoted) {
      if (ch == 0x22) {
        if (i + 1 < n && text.codeUnitAt(i + 1) == 0x22) {
          cell.writeCharCode(0x22);
          i += 2;
          continue;
        }
        quoted = false;
      } else {
        cell.writeCharCode(ch);
      }
      i++;
      continue;
    }
    if (ch == 0x22 && cell.isEmpty) {
      quoted = true;
    } else if (ch == d) {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == 0x0A || ch == 0x0D) {
      endRow();
      if (ch == 0x0D && i + 1 < n && text.codeUnitAt(i + 1) == 0x0A) i++;
      if (rows.length >= maxRows) {
        // 残りに空でない行があれば、続きがある。
        return (rows: rows, truncated: text.substring(i + 1).trim().isNotEmpty);
      }
    } else {
      cell.writeCharCode(ch);
    }
    i++;
  }
  if (cell.isNotEmpty || row.isNotEmpty) endRow();
  return (rows: rows, truncated: false);
}

/// バイト列から表まで(読み込みのあと、裏で回す)。
CsvTable parseCsvBytes(Uint8List bytes, {bool truncatedBytes = false, String extension = '', int maxRows = csvMaxRows}) {
  final (text, encoding) = decodeCsvBytes(bytes, truncated: truncatedBytes);
  final delimiter = detectCsvDelimiter(text, extension: extension);
  final parsed = parseCsv(text, delimiter, maxRows: maxRows);
  return CsvTable(rows: parsed.rows, encoding: encoding, delimiter: delimiter, truncated: truncatedBytes || parsed.truncated);
}

CsvTable _parseInBackground((Uint8List, bool, String) a) => parseCsvBytes(a.$1, truncatedBytes: a.$2, extension: a.$3);

/// 添付の CSV を読む(先頭 [csvMaxBytes] まで)。
Future<CsvTable> loadCsvTable(MediaItem item, {bool Function()? cancelled}) async {
  final head = await getLimitedHead(item.url, maxBytes: csvMaxBytes, timeout: csvTimeout, cancelled: cancelled);
  if (head.response.statusCode != 200) throw Exception('HTTP ${head.response.statusCode}');
  return compute(_parseInBackground, (head.response.bodyBytes, head.truncated, item.fileExtension));
}

/// 全画面のビューワーの CSV の 1 枚 (D-843): 読み込み → 表。
class CsvFileView extends StatefulWidget {
  const CsvFileView({super.key, required this.item, this.loader = loadCsvTable, this.hooks});
  final MediaItem item;

  /// 読み込み(テストは差し替える)。
  final Future<CsvTable> Function(MediaItem item, {bool Function()? cancelled}) loader;
  final ViewerEdgeHooks? hooks;

  @override
  State<CsvFileView> createState() => _CsvFileViewState();
}

class _CsvFileViewState extends State<CsvFileView> {
  late Future<CsvTable> _table = _load();
  bool _disposed = false;

  Future<CsvTable> _load() => widget.loader(widget.item, cancelled: () => _disposed);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<CsvTable>(
        future: _table,
        builder: (context, snap) {
          // やり直しで future を替えても、前のエラーは残る(FutureBuilder の作り)。待っている間は読み込み中を出す。
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator(key: ValueKey('csv.loading')));
          if (snap.hasError) {
            return FileViewerMessage(
              key: const ValueKey('csv.error'),
              icon: Icons.table_chart_outlined,
              text: context.l10n.mediaFileLoadFailed('${snap.error}'),
              onRetry: () => setState(() {
                _table = _load();
              }),
            );
          }
          final t = snap.requireData;
          if (t.rows.isEmpty) return FileViewerMessage(key: const ValueKey('csv.empty'), icon: Icons.table_chart_outlined, text: context.l10n.mediaFileEmpty);
          return CsvTableView(table: t, hooks: widget.hooks);
        },
      );
}

/// 読めなかった / 空のときの面(アイコン + 文言 + やり直し)。
class FileViewerMessage extends StatelessWidget {
  const FileViewerMessage({super.key, required this.icon, required this.text, this.onRetry});
  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(RasqSpacing.page),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color.withValues(alpha: 0.7), size: 64),
          const SizedBox(height: RasqSpacing.sm),
          Text(text, style: TextStyle(color: color), textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: RasqSpacing.sm),
            TextButton(key: const ValueKey('file.retry'), onPressed: onRetry, child: Text(context.l10n.mediaFileRetry)),
          ],
        ]),
      ),
    );
  }
}

/// 行の高さ(仮想スクロールの 1 行)。
const csvRowHeight = 32.0;

/// 表 (D-843): 上に文字コード・区切り・行数(切ったら「先頭の N 行だけ」)、1 行目を見出しとして留め、残りを仮想スクロール。
/// 左に行番号。列の幅は先頭 200 行の字の数から(全角は 2 字ぶん、56〜320px)。表が画面より広ければ横にもスクロールする。
class CsvTableView extends StatelessWidget {
  const CsvTableView({super.key, required this.table, this.hooks});
  final CsvTable table;
  final ViewerEdgeHooks? hooks;

  static double _units(String s) {
    var u = 0.0;
    for (final r in s.runes.take(60)) {
      u += r < 0x1100 || (r >= 0xFF61 && r <= 0xFF9F) ? 1 : 2;
    }
    return u;
  }

  List<double> _widths() {
    final cols = table.columnCount;
    final w = List<double>.filled(cols, 0);
    for (final r in table.rows.take(200)) {
      for (var c = 0; c < r.length; c++) {
        w[c] = math.max(w[c], _units(r[c]));
      }
    }
    return [for (final u in w) (u * 7.5 + 20).clamp(56.0, 320.0)];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final widths = _widths();
    final numWidth = 16.0 + 8 * '${table.rows.length}'.length;
    final total = numWidth + widths.fold(0.0, (a, b) => a + b);
    final body = table.rows.length - 1;
    final info = [
      table.encoding.label,
      table.delimiter == '\t' ? l10n.mediaCsvDelimiterTab : l10n.mediaCsvDelimiterComma,
      l10n.mediaCsvRows(body),
    ].join('・');
    final border = BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5), width: 0.5);
    Widget cellOf(String text, double width, {bool head = false, bool number = false}) => Container(
          width: width,
          height: csvRowHeight,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: number ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(border: Border(right: border)),
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: (head ? RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700) : RasqTypography.bodySmall).copyWith(color: number ? scheme.onSurfaceVariant : scheme.onSurface),
          ),
        );
    Widget rowOf(int index, {bool head = false}) {
      final r = table.rows[index];
      return Container(
        key: head ? const ValueKey('csv.head') : null,
        decoration: BoxDecoration(color: head ? scheme.surfaceContainerHigh : (index.isEven ? scheme.surfaceContainerLow : scheme.surface), border: Border(bottom: border)),
        child: Row(children: [
          cellOf(head ? '' : '$index', numWidth, number: true),
          for (var c = 0; c < widths.length; c++) cellOf(c < r.length ? r[c] : '', widths[c], head: head),
        ]),
      );
    }

    return Column(key: const ValueKey('csv.table'), children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md, vertical: RasqSpacing.xs),
        child: Row(children: [
          Expanded(child: Text(info, key: const ValueKey('csv.info'), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))),
          if (table.truncated) Text(l10n.mediaCsvTruncated(table.rows.length), key: const ValueKey('csv.truncated'), style: RasqTypography.caption.copyWith(color: scheme.tertiary)),
        ]),
      ),
      Expanded(
        child: ViewerEdgeListener(
          hooks: hooks,
          child: LayoutBuilder(
            builder: (context, c) => SingleChildScrollView(
              key: const ValueKey('csv.hscroll'),
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: SizedBox(
                width: math.max(total, c.maxWidth),
                child: Column(children: [
                  rowOf(0, head: true),
                  Expanded(
                    child: ListView.builder(
                      key: const ValueKey('csv.rows'),
                      primary: false,
                      physics: const ClampingScrollPhysics(),
                      itemExtent: csvRowHeight,
                      itemCount: body,
                      itemBuilder: (_, i) => rowOf(i + 1),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
