import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart' show Routes;
import '../compose/kana_romaji.dart' show kanaSearchKey, romajiSearchKey;
import '../rai/rai_reference.dart' show keywordScore;
import 'settings_dsl.dart' show loadSettingsPageJson;
import 'settings_sections.dart';
import '../../l10n/asset_strings.dart';
import '../../l10n/l10n.dart';
import '../../l10n/ui_locale.dart' show uiLocaleProvider, uiLocaleTagProvider, uiTextsKeyProvider;
import '../../app/feature_flags.dart';

/// 設定の検索 (D-385)。「全ての設定」の検索欄から、設定の行と、設定ページ(DSL)の中の項目を探す。
///
/// - 索引 = 第一階層の節([settingsSections])+ その行 + 行が開く設定ページ(`/settings/dsl/<area>`)の見出しと項目の名前。
///   項目に当たったら、その項目があるページを開く(パンくずで「節 › 行」を出す)。
/// - 当て方は RAi の操作リファレンスと同じキーワードのスコア([keywordScore]、語尾の揺れ / 2-gram)と、あいまいな当て方
///   ([settingsFuzzyScore]、D-889)の高いほう。あいまいな当て方は、ひらがな / カタカナ / 半角カナ / 全角英数・ローマ字の揺れ・
///   空白で区切った語ごとの部分一致・間が少し空いた文字の並び・英字の打ち間違い(1〜2 字)を許し、名前のほかに説明・パンくず・
///   ほかの言語(日本語の表示なら英語)の名前でも当てる。
/// - 操作(「〜するには」)は RAi の操作リファレンスからも引き、押すと RAi が手順を案内する(画面側)。

/// 索引の 1 件。
class SettingsSearchEntry {
  const SettingsSearchEntry({required this.title, required this.sectionId, this.path = const [], this.row, this.keys = const []});
  final String title;

  /// 節の id([settingsSections] のキー)。絞り込みのチップに使う。
  final String sectionId;

  /// パンくず(節 › 行)。
  final List<String> path;

  /// 押したときに開く行(null = 節のページ)。
  final SettingsRow? row;

  /// 当てるのに使う語(名前のほか、説明)。
  final List<String> keys;

  String get route => row?.route ?? '/settings/section/$sectionId';
}

class SettingsSearchHit {
  const SettingsSearchHit(this.entry, this.score);
  final SettingsSearchEntry entry;
  final double score;
}

/// 設定ページ(DSL)の中から、名前(`p.title`)のある部品を拾う。お知らせ(Notice)の本文は長いので拾わない。
List<String> settingsPageLabels(Object? node) {
  final out = <String>[];
  void walk(Object? n) {
    if (n is Map) {
      final p = n['p'];
      if (n['t'] != 'Notice' && p is Map && p['title'] is String && (p['title'] as String).trim().isNotEmpty) out.add((p['title'] as String).trim());
      final c = n['c'];
      if (c is List) c.forEach(walk);
      if (n['child'] != null) walk(n['child']);
    } else if (n is List) {
      n.forEach(walk);
    }
  }

  walk(node);
  return out;
}

/// 索引を組む。[loadPage] = 設定ページの JSON を読む(テストで差し替える。読めなければ null)。
/// [l10n] = 名前の言語(省略するといまの表示の言語)。
/// [alt] = もう 1 つの言語の名前も当てる語に足す(D-889。日本語の表示なら英語。省略すると表示の言語だけ)。
Future<List<SettingsSearchEntry>> buildSettingsSearchIndex(Future<String?> Function(String area) loadPage, {AppLocalizations? l10n, AppLocalizations? alt, RasqFeatureFlags flags = const RasqFeatureFlags()}) async {
  final l = l10n ?? appL10n;
  final out = <SettingsSearchEntry>[];
  final pages = <String, Future<String?>>{};
  // ほかの言語の節と行(並びは同じ。数が違えば足さない)。
  final altSections = alt == null ? null : settingsSectionsOf(alt, flags: flags);
  List<String> altLabels(Object? decoded) {
    if (alt == null || decoded == null) return const [];
    try {
      final page = resolveAssetStrings(decoded, alt);
      return settingsPageLabels(page is Map ? page['root'] : null);
    } catch (_) {
      return const [];
    }
  }

  for (final MapEntry(key: id, value: section) in settingsSectionsOf(l, flags: flags).entries) {
    final altSection = altSections?[id];
    out.add(SettingsSearchEntry(title: section.title, sectionId: id, keys: [?altSection?.title]));
    for (final (ri, r) in section.rows.indexed) {
      final altRow = altSection != null && altSection.rows.length == section.rows.length ? altSection.rows[ri] : null;
      out.add(SettingsSearchEntry(title: r.title, sectionId: id, path: [section.title], row: r, keys: [?r.subtitle, ?r.detail, ...r.keywords, ?altRow?.title]));
      final route = r.route;
      if (route == null || !route.startsWith('/settings/dsl/')) continue;
      final area = route.substring('/settings/dsl/'.length);
      final raw = await (pages[area] ??= loadPage(area));
      if (raw == null) continue;
      Object? decoded;
      Object? page;
      try {
        decoded = jsonDecode(raw);
        // 文言の参照(`@l10n:`)を表示の言語の文言に (D-535)。
        page = resolveAssetStrings(decoded, l);
      } catch (_) {
        continue;
      }
      final labels = settingsPageLabels(page is Map ? page['root'] : null);
      final others = altLabels(decoded);
      final paired = others.length == labels.length;
      final seen = <String>{r.title};
      for (final (li, label) in labels.indexed) {
        if (!seen.add(label)) continue;
        out.add(SettingsSearchEntry(title: label, sectionId: id, path: [section.title, r.title], row: r, keys: [if (paired && others[li] != label) others[li]]));
      }
    }
  }
  // 「全ての設定」の下の段(節に入っていないもの)。
  const words = settingsWords;
  out.addAll([
    SettingsSearchEntry(
      title: l.settingsHomeComposer,
      sectionId: 'other',
      path: [l.settingsHomeOtherHeader],
      row: SettingsRow(l.settingsHomeComposer, route: '/settings/composer'),
      keys: words(l.settingsHomeComposerKeywords),
    ),
    SettingsSearchEntry(
      title: l.settingsSectionsAppearanceThemeTitle,
      sectionId: 'appearance',
      path: [l.settingsSectionsAppearanceTitle],
      row: SettingsRow(l.settingsSectionsAppearanceThemeTitle, route: Routes.settingsTheme),
      keys: words(l.settingsHomeThemeKeywords),
    ),
  ]);
  return out;
}

final settingsSearchIndexProvider = FutureProvider<List<SettingsSearchEntry>>((ref) {
  // 表示の言語が変わったら組み直す (D-484)。
  final l = appL10nFor(ref.watch(uiLocaleProvider));
  final tag = ref.watch(uiLocaleTagProvider);
  ref.watch(uiTextsKeyProvider); // 言語パック (D-592)
  // 日本語などの表示でも英語の名前で当たるように (D-889)。英語の表示なら日本語。
  final alt = appL10nFor(Locale(l.localeName.startsWith('en') ? 'ja' : 'en'));
  return buildSettingsSearchIndex(l10n: l, alt: alt, flags: ref.watch(featureFlagsProvider), (area) async {
    try {
      // 長い文書ページも同じ道で読む。表示の言語の文書があればそれ (D-535)。
      return await loadSettingsPageJson(area, localeTag: tag);
    } catch (_) {
      return null;
    }
  });
});

/// 当たったものを良い順に。[sections] を渡すとその節だけ。同じページへ行く同じ名前は 1 つに。
List<SettingsSearchHit> searchSettings(List<SettingsSearchEntry> index, String query, {Set<String> sections = const {}, int limit = 30, double threshold = 0.55}) {
  final q = query.trim();
  final pool = sections.isEmpty
      ? index
      : [
          for (final e in index)
            if (sections.contains(e.sectionId)) e,
        ];
  if (q.isEmpty) {
    // 語が無くて節だけ選んでいれば、その節の行を並べる。
    return sections.isEmpty
        ? const []
        : [
            for (final e in pool)
              if (e.row != null && e.path.length == 1) SettingsSearchHit(e, 0),
          ];
  }
  final hits = <SettingsSearchHit>[];
  final fq = SettingsFuzzyQuery(q);
  for (final e in pool) {
    var s = keywordScore(q, [e.title, ...e.keys]);
    // 名前にそのまま含まれていれば上へ(説明だけに含まれるものより前)。
    if (e.title.toLowerCase().contains(q.toLowerCase())) s += 0.3;
    // あいまいな当て方 (D-889): 完全に含まれていなくても(かなの揺れ・語の順・打ち間違い)。
    s = math.max(s, settingsFuzzyScore(fq, e));
    if (s >= threshold) hits.add(SettingsSearchHit(e, s));
  }
  // 同じ点なら浅いもの(行)が先。
  hits.sort((a, b) {
    final d = b.score.compareTo(a.score);
    return d != 0 ? d : a.entry.path.length.compareTo(b.entry.path.length);
  });
  final seen = <String>{};
  return [
    for (final h in hits)
      if (seen.add('${h.entry.title}|${h.entry.route}')) h,
  ].take(limit).toList();
}

// ── あいまいな当て方 (D-889) ──

/// 比べるための形: 小文字・全角英数 → 半角・半角カナ → 全角・カタカナ → ひらがな・空白と記号を落とす。
String settingsNormalize(String input) {
  final b = StringBuffer();
  final runes = input.runes.toList();
  for (var i = 0; i < runes.length; i++) {
    var c = runes[i];
    if (c >= 0xFF01 && c <= 0xFF5E) c -= 0xFEE0; // 全角英数記号
    if (c >= 0xFF61 && c <= 0xFF9F) {
      // 半角カナ(濁点 / 半濁点は次の字と合わせる)。
      final next = i + 1 < runes.length ? runes[i + 1] : 0;
      final full = _halfKana[c - 0xFF61];
      if (next == 0xFF9E && _dakuten.containsKey(full)) {
        c = _dakuten[full]!;
        i++;
      } else if (next == 0xFF9F && _handakuten.containsKey(full)) {
        c = _handakuten[full]!;
        i++;
      } else {
        c = full;
      }
    }
    if (c >= 0x30A1 && c <= 0x30F6) c -= 0x60; // カタカナ → ひらがな
    final ch = String.fromCharCode(c).toLowerCase();
    if (RegExp(r'[\s・･/／\-_,，、。.「」『』()（）\[\]:：!！?？+＋&＆]').hasMatch(ch)) continue;
    b.write(ch);
  }
  return b.toString();
}

const _halfKanaChars = '。「」、・ヲァィゥェォャュョッーアイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン゛゜';
final List<int> _halfKana = _halfKanaChars.runes.toList();
const _dakuten = {0x30AB: 0x30AC, 0x30AD: 0x30AE, 0x30AF: 0x30B0, 0x30B1: 0x30B2, 0x30B3: 0x30B4, 0x30B5: 0x30B6, 0x30B7: 0x30B8, 0x30B9: 0x30BA, 0x30BB: 0x30BC, 0x30BD: 0x30BE, 0x30BF: 0x30C0, 0x30C1: 0x30C2, 0x30C4: 0x30C5, 0x30C6: 0x30C7, 0x30C8: 0x30C9, 0x30CF: 0x30D0, 0x30D2: 0x30D3, 0x30D5: 0x30D6, 0x30D8: 0x30D9, 0x30DB: 0x30DC, 0x30A6: 0x30F4};
const _handakuten = {0x30CF: 0x30D1, 0x30D2: 0x30D4, 0x30D5: 0x30D7, 0x30D8: 0x30DA, 0x30DB: 0x30DD};

/// ローマ字の鍵(英字はそのまま揃え、かなはローマ字に。漢字は落ちる)。
String _romaji(String s) {
  final ascii = RegExp(r'^[\x00-\x7F]*$').hasMatch(s);
  return ascii ? romajiSearchKey(s) : kanaSearchKey(s);
}

/// 打った語を、語(空白で区切る)ごとに比べる形にしたもの。
class SettingsFuzzyQuery {
  SettingsFuzzyQuery(String query)
      : tokens = [
          for (final t in query.trim().split(RegExp(r'[\s\u3000]+')))
            if (settingsNormalize(t).isNotEmpty) (norm: settingsNormalize(t), roma: _romaji(t)),
        ];
  final List<({String norm, String roma})> tokens;
}

final _keyCache = <String, ({String norm, String roma})>{};

({String norm, String roma}) _keyOf(String s) {
  final hit = _keyCache[s];
  if (hit != null) return hit;
  if (_keyCache.length > 4000) _keyCache.clear();
  return _keyCache[s] = (norm: settingsNormalize(s), roma: _romaji(s));
}

/// 語 [t] が名前 [k] にどれだけ当たるか(0 = 当たらない)。
double _tokenScore(({String norm, String roma}) t, ({String norm, String roma}) k, {required bool title}) {
  if (k.norm.isEmpty) return 0;
  // 部分一致(かなの揺れ・全角半角を揃えたあと)。
  if (k.norm.contains(t.norm)) return 0.6 + 0.4 * math.min(1.0, t.norm.length / k.norm.length);
  // ローマ字で揃えて部分一致(もーしょん / mosyon / モーション)。
  if (t.roma.length >= 3 && k.roma.isNotEmpty && k.roma.contains(t.roma)) return 0.58 + 0.3 * math.min(1.0, t.roma.length / k.roma.length);
  final len = t.norm.length;
  // 間が少し空いた並び(「文字サイズ」→「文字の大きさ」は無理でも、「通知おと」→「通知の音」)。名前だけ。
  if (title && len >= (RegExp(r'^[a-z0-9]+$').hasMatch(t.norm) ? 3 : 2)) {
    final w = _subsequenceWindow(k.norm, t.norm);
    if (w != null && w <= len * 2) return 0.5 + 0.25 * len / w;
  }
  // 英字の打ち間違い(4 字以上で 1 字、8 字以上で 2 字まで)。
  final a = t.roma.isNotEmpty ? t.roma : t.norm;
  if (RegExp(r'^[a-z0-9]{4,}$').hasMatch(a)) {
    final target = RegExp(r'^[a-z0-9]+$').hasMatch(k.norm) ? k.norm : k.roma;
    if (target.length >= 3) {
      final d = _substringDistance(a, target);
      final allow = a.length >= 8 ? 2 : 1;
      if (d <= allow) return 0.56 - 0.02 * d;
    }
  }
  return 0;
}

/// [hay] の中に [needle] の字が順に現れる最も短い幅(現れなければ null)。
int? _subsequenceWindow(String hay, String needle) {
  int? best;
  for (var start = 0; start < hay.length; start++) {
    if (hay[start] != needle[0]) continue;
    var j = 1, i = start + 1;
    while (j < needle.length && i < hay.length) {
      if (hay[i] == needle[j]) j++;
      i++;
    }
    if (j == needle.length) {
      final w = i - start;
      if (best == null || w < best) best = w;
    }
  }
  return best;
}

/// [needle] と、[hay] の中のどこかの部分との編集距離の最小(Sellers)。
int _substringDistance(String needle, String hay) {
  var prev = List<int>.filled(hay.length + 1, 0);
  for (var i = 1; i <= needle.length; i++) {
    final cur = List<int>.filled(hay.length + 1, i);
    for (var j = 1; j <= hay.length; j++) {
      final cost = needle[i - 1] == hay[j - 1] ? 0 : 1;
      cur[j] = math.min(math.min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
    }
    prev = cur;
  }
  return prev.reduce(math.min);
}

/// 索引の 1 件への、あいまいな当て方の点(0〜1)。語がすべてどこか(名前 / 説明・ほかの言語 / パンくず)に当たったときだけ。
/// 名前に当たった語は重く、パンくずだけに当たった語は軽く数える。
double settingsFuzzyScore(SettingsFuzzyQuery q, SettingsSearchEntry e) {
  if (q.tokens.isEmpty) return 0;
  final title = _keyOf(e.title);
  final keys = [for (final k in e.keys) _keyOf(k)];
  final path = [for (final p in e.path) _keyOf(p)];
  var sum = 0.0;
  var onTitle = 0;
  for (final t in q.tokens) {
    var best = _tokenScore(t, title, title: true);
    if (best > 0) onTitle++;
    for (final k in keys) {
      best = math.max(best, 0.92 * _tokenScore(t, k, title: false));
    }
    for (final p in path) {
      best = math.max(best, 0.75 * _tokenScore(t, p, title: false));
    }
    if (best <= 0) return 0;
    sum += best;
  }
  final avg = sum / q.tokens.length;
  // 語の 1 つも名前に当たっていなければ、少し下げる(説明・パンくずだけの当たりは後ろへ)。
  return onTitle == 0 ? avg * 0.95 : avg;
}
