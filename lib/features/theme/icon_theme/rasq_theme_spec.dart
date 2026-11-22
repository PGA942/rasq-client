import 'package:flutter/foundation.dart';

import 'icon_theme_codec.dart';

/// テーマのデータの形 (D-578)。アイコンに埋め込んだテーマ(アイコンチップ、D-577)だけでなく、第4回の
/// **コミュハッシュタグのテーマ**と **RASQ Atmos**(ハッシュタグがきっかけの SVG アイコン / アクションボタンで再生する SVG
/// アニメーション / そのスレッドの表示だけに効くテーマ)も、この 1 つの形を使い回す。
///
/// - 見た目の中身は [basic](背景・文字色・強調色・パーティクル・予約 3 ビット)と [ext](ベクターの形・軌道・スロット、
///   またはプラグインの配信 URL)= アイコンの四隅に入るものと同じ。アイコンに入らない分は JSON で配る(Central など)。
/// - [frames] = 背景に置く SVG(**ID で置き場から引く**、D-579)。
/// - [scope] = どこに効くか(プロフィール / スレッド / ハッシュタグ)。[triggers] = Atmos のきっかけ(ハッシュタグで
///   アイコンを付ける / アクションで SVG アニメーション)。
/// - [look] = 明暗ごとの色・明暗の指定・ホバーの色 (D-661)。JSON で配るテーマ(Atmos / コミュハッシュタグ)だけ。アイコンには入らない。
/// - JSON の `v` は形の版(今は 1)。知らない項目は読み飛ばす(`look` を足しても 1 のまま = 古いアプリは `basic` で出す)。
@immutable
class RasqThemeSpec {
  const RasqThemeSpec({required this.basic, this.ext, this.frames = const [], this.scope = const RasqThemeScope.profile(), this.triggers = const [], this.source = RasqThemeSource.iconEmbed, this.look});

  /// アイコンから読み戻したテーマ(拡張領域が読めなければ基本だけ)。
  factory RasqThemeSpec.fromIcon(IconThemeDecoded d, {List<RasqThemeFrameRef> frames = const []}) => RasqThemeSpec(basic: d.theme!, ext: d.ext, frames: frames);

  final IconThemeBasic basic;
  final IconThemeExt? ext;
  final List<RasqThemeFrameRef> frames;
  final RasqThemeScope scope;
  final List<RasqThemeTrigger> triggers;
  final RasqThemeSource source;
  final RasqThemeLook? look;

  static const version = 1;

  RasqThemeSpec copyWith({IconThemeBasic? basic, IconThemeExt? ext, bool clearExt = false, List<RasqThemeFrameRef>? frames, RasqThemeScope? scope, List<RasqThemeTrigger>? triggers, RasqThemeSource? source, RasqThemeLook? look}) => RasqThemeSpec(
        basic: basic ?? this.basic,
        ext: clearExt ? null : (ext ?? this.ext),
        frames: frames ?? this.frames,
        scope: scope ?? this.scope,
        triggers: triggers ?? this.triggers,
        source: source ?? this.source,
        look: look ?? this.look,
      );

  Map<String, Object?> toJson() => {
        'v': version,
        'source': source.name,
        'basic': basic.toJson(),
        if (look != null) 'look': look!.toJson(),
        if (ext != null) 'ext': _extToJson(ext!),
        if (frames.isNotEmpty) 'frames': [for (final f in frames) f.toJson()],
        'scope': scope.toJson(),
        if (triggers.isNotEmpty) 'triggers': [for (final t in triggers) t.toJson()],
      };

  /// 読めなければ null(知らない版 / 形が違う)。
  static RasqThemeSpec? fromJson(Object? json) {
    if (json is! Map) return null;
    final v = json['v'];
    if (v is! int || v > version) return null;
    final basic = _basicFromJson(json['basic']);
    if (basic == null) return null;
    return RasqThemeSpec(
      basic: basic,
      ext: _extFromJson(json['ext']),
      look: RasqThemeLook.fromJson(json['look']),
      frames: [for (final f in (json['frames'] as List? ?? const [])) ?RasqThemeFrameRef.fromJson(f)],
      scope: RasqThemeScope.fromJson(json['scope']) ?? const RasqThemeScope.profile(),
      triggers: [for (final t in (json['triggers'] as List? ?? const [])) ?RasqThemeTrigger.fromJson(t)],
      source: RasqThemeSource.values.where((s) => s.name == json['source']).firstOrNull ?? RasqThemeSource.iconEmbed,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RasqThemeSpec && other.basic == basic && other.ext == ext && listEquals(other.frames, frames) && other.scope == scope && listEquals(other.triggers, triggers) && other.source == source && other.look == look;

  @override
  int get hashCode => Object.hash(basic, ext, Object.hashAll(frames), scope, Object.hashAll(triggers), source, look);
}

/// テーマの明暗の指定 (D-661)。
enum RasqThemeMode {
  /// 見る人に合わせる(合う色が無ければ、ある方の明暗)。
  auto,

  /// そのページだけ暗く。
  dark,

  /// そのページだけ明るく。
  light,
}

/// 明暗の片方の色 (D-661)。省いたものは [RasqThemeSpec.basic] の値。
@immutable
class RasqThemePalette {
  const RasqThemePalette({this.bg, this.text, this.accent, this.hover});
  final List<int>? bg;
  final List<int>? text;
  final List<int>? accent;

  /// マウスを乗せた・押した・フォーカスしたときに、中身の下へ 24% で重ねる色。省略は文字色の 8%。
  final List<int>? hover;

  Map<String, Object?> toJson() => {if (bg != null) 'bg': bg, if (text != null) 'text': text, if (accent != null) 'accent': accent, if (hover != null) 'hover': hover};

  /// 読めない色は、その色だけ捨てる。
  static RasqThemePalette? fromJson(Object? j) =>
      j is Map ? RasqThemePalette(bg: _rgb(j['bg']), text: _rgb(j['text']), accent: _rgb(j['accent']), hover: _rgb(j['hover'])) : null;

  @override
  bool operator ==(Object other) =>
      other is RasqThemePalette && listEquals(other.bg, bg) && listEquals(other.text, text) && listEquals(other.accent, accent) && listEquals(other.hover, hover);
  @override
  int get hashCode => Object.hashAll([...?bg, '|', ...?text, '|', ...?accent, '|', ...?hover]);
}

/// テーマの見え方 `look` (D-661、docs/TAG_THEMES.md の 1.1): 明暗の指定と、明暗それぞれの色。
@immutable
class RasqThemeLook {
  const RasqThemeLook({this.mode = RasqThemeMode.auto, this.dark, this.light});
  final RasqThemeMode mode;
  final RasqThemePalette? dark;
  final RasqThemePalette? light;

  Map<String, Object?> toJson() => {if (mode != RasqThemeMode.auto) 'mode': mode.name, if (dark != null) 'dark': dark!.toJson(), if (light != null) 'light': light!.toJson()};

  /// 読めない所だけ捨てる(知らない `mode` は auto)。何も残らなければ null = 指定なし。
  static RasqThemeLook? fromJson(Object? j) {
    if (j is! Map) return null;
    final mode = RasqThemeMode.values.where((m) => m.name == j['mode']).firstOrNull ?? RasqThemeMode.auto;
    final dark = RasqThemePalette.fromJson(j['dark']), light = RasqThemePalette.fromJson(j['light']);
    if (mode == RasqThemeMode.auto && dark == null && light == null) return null;
    return RasqThemeLook(mode: mode, dark: dark, light: light);
  }

  @override
  bool operator ==(Object other) => other is RasqThemeLook && other.mode == mode && other.dark == dark && other.light == light;
  @override
  int get hashCode => Object.hash(mode, dark, light);
}

List<int>? _rgb(Object? v) => v is List && v.length == 3 && v.every((e) => e is int && e >= 0 && e <= 255) ? v.cast<int>() : null;

/// テーマの出どころ。
enum RasqThemeSource {
  /// アイコンの四隅(D-577)。
  iconEmbed,

  /// コミュハッシュタグのテーマ(第4回、フラグで無効)。
  communityTag,

  /// RASQ Atmos のスレッド限定テーマ(第4回、フラグで無効)。
  atmos,

  /// アプリに同梱の見本。
  bundled,
}

/// どこに効くか。
@immutable
class RasqThemeScope {
  const RasqThemeScope.profile() : kind = 'profile', key = null;
  const RasqThemeScope.thread(String rootPostKey) : kind = 'thread', key = rootPostKey;
  const RasqThemeScope.hashtag(String tag) : kind = 'hashtag', key = tag;
  const RasqThemeScope._(this.kind, this.key);

  /// `profile` / `thread`(Atmos: そのスレッドの表示だけ)/ `hashtag`(コミュハッシュタグ)。
  final String kind;
  final String? key;

  Map<String, Object?> toJson() => {'kind': kind, if (key != null) 'key': key};
  static RasqThemeScope? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = j['kind'], key = j['key'];
    if (kind == 'profile') return const RasqThemeScope.profile();
    if ((kind == 'thread' || kind == 'hashtag') && key is String && key.isNotEmpty) return RasqThemeScope._(kind as String, key);
    return null;
  }

  @override
  bool operator ==(Object other) => other is RasqThemeScope && other.kind == kind && other.key == key;
  @override
  int get hashCode => Object.hash(kind, key);
}

/// 背景に置く SVG 1 つ(D-579)。[svgId] で置き場から引く(中身は持たない)。位置は画面に対する割合(0〜1)。
@immutable
class RasqThemeFrameRef {
  const RasqThemeFrameRef({required this.svgId, this.x = 0.5, this.y = 0.5, this.size = 0.3, this.opacity = 0.6, this.rotation = 0});
  final String svgId;
  final double x;
  final double y;

  /// 短い辺に対する大きさ(0.05〜1)。
  final double size;
  final double opacity;

  /// 度。
  final double rotation;

  static final idPattern = RegExp(r'^[a-z0-9][a-z0-9_.-]{0,63}$');

  Map<String, Object?> toJson() => {'svg': svgId, 'x': x, 'y': y, 'size': size, 'opacity': opacity, if (rotation != 0) 'rotation': rotation};
  static RasqThemeFrameRef? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['svg'];
    if (id is! String || !idPattern.hasMatch(id)) return null;
    double n(Object? v, double def, double lo, double hi) => v is num ? v.toDouble().clamp(lo, hi) : def;
    return RasqThemeFrameRef(svgId: id, x: n(j['x'], 0.5, 0, 1), y: n(j['y'], 0.5, 0, 1), size: n(j['size'], 0.3, 0.05, 1), opacity: n(j['opacity'], 0.6, 0, 1), rotation: n(j['rotation'], 0, -360, 360));
  }

  @override
  bool operator ==(Object other) => other is RasqThemeFrameRef && other.svgId == svgId && other.x == x && other.y == y && other.size == size && other.opacity == opacity && other.rotation == rotation;
  @override
  int get hashCode => Object.hash(svgId, x, y, size, opacity, rotation);
}

/// Atmos のきっかけ (D-578 / D-584)。
@immutable
class RasqThemeTrigger {
  const RasqThemeTrigger.hashtagBadge({required String this.hashtag, required this.svgId}) : kind = 'hashtagBadge', actionId = null, motion = RasqThemeMotion.pop;
  const RasqThemeTrigger.actionAnimation({required String this.actionId, required this.svgId, this.motion = RasqThemeMotion.pop}) : kind = 'actionAnimation', hashtag = null;
  const RasqThemeTrigger._(this.kind, this.svgId, this.hashtag, this.actionId, this.motion);

  /// `hashtagBadge` = そのハッシュタグの投稿に SVG のアイコンを付ける / `actionAnimation` = そのアクションのボタンで SVG の
  /// アニメーションを再生する。
  final String kind;

  /// 置き場の SVG の ID。
  final String svgId;
  final String? hashtag;

  /// アクションの ID(`reaction` / `renote` / `like` …)か、アクションの種類(`Reaction` / `Repost` …、大文字小文字は見ない)。
  final String? actionId;

  /// アニメーションの動き (D-584)。**SVG の中の `<animate>` やスクリプトは使わない**(消毒で捨てる)。静止した SVG を、アプリが
  /// 決まった動き(拡大して消える / 回る / 浮かぶ / 散らばる)で動かす。知らない名前は [RasqThemeMotion.pop]。
  final RasqThemeMotion motion;

  Map<String, Object?> toJson() => {'kind': kind, 'svg': svgId, if (hashtag != null) 'hashtag': hashtag, if (actionId != null) 'action': actionId, if (actionId != null && motion != RasqThemeMotion.pop) 'motion': motion.name};
  static RasqThemeTrigger? fromJson(Object? j) {
    if (j is! Map) return null;
    final svg = j['svg'];
    if (svg is! String || !RasqThemeFrameRef.idPattern.hasMatch(svg)) return null;
    final motion = RasqThemeMotion.values.where((m) => m.name == j['motion']).firstOrNull ?? RasqThemeMotion.pop;
    return switch (j['kind']) {
      'hashtagBadge' when j['hashtag'] is String && (j['hashtag'] as String).isNotEmpty => RasqThemeTrigger._('hashtagBadge', svg, j['hashtag'] as String, null, RasqThemeMotion.pop),
      'actionAnimation' when j['action'] is String && (j['action'] as String).isNotEmpty => RasqThemeTrigger._('actionAnimation', svg, null, j['action'] as String, motion),
      _ => null,
    };
  }

  @override
  bool operator ==(Object other) => other is RasqThemeTrigger && other.kind == kind && other.svgId == svgId && other.hashtag == hashtag && other.actionId == actionId && other.motion == motion;
  @override
  int get hashCode => Object.hash(kind, svgId, hashtag, actionId, motion);
}

/// アクションのアニメーションの動き (D-584)。
enum RasqThemeMotion {
  /// 大きくなりながら消える。
  pop,

  /// 回りながら消える。
  spin,

  /// 上へ浮かんで消える。
  float,

  /// 6 つに分かれて散らばる。
  burst,
}

IconThemeBasic? _basicFromJson(Object? j) {
  if (j is! Map) return null;
  int n(Object? v, int def, int max) => v is int && v >= 0 && v <= max ? v : def;
  final bg = _rgb(j['bg']), text = _rgb(j['text']), accent = _rgb(j['accent']);
  if (bg == null || text == null || accent == null) return null;
  final hint = j['hint'];
  return IconThemeBasic(
    bgMode: j['bgMode'] == 'grad' ? IconThemeBg.gradient : IconThemeBg.solid,
    gradient: n(j['grad'], 0, 15),
    bg: bg,
    text: text,
    accent: accent,
    particle: n(j['particle'], 0, 15),
    amount: n(j['amount'], 8, 15),
    speed: n(j['speed'], 4, 15),
    hint: hint is int && hint >= 0 && hint <= 7 ? hint : null,
  );
}

Map<String, Object?> _extToJson(IconThemeExt e) => e.url != null
    ? {'url': e.url}
    : {
        'shapes': [
          for (final s in e.shapes) [for (final c in s) c.toJson()],
        ],
        'paths': e.paths,
        'angle': e.angle,
        'anim': e.anim,
        'animSpeed': e.animSpeed,
        'slots': [
          for (final s in e.slots)
            {'trig': s.trigger.index, 'shape': s.shape, 'path': s.path, 'rand': s.rand, 'arand': s.angleRand, 'ea': s.easeA, 'eb': s.easeB, 'mix': s.mix, 'sway': s.sway, 'spin': s.spin},
        ],
      };

/// JSON の拡張は、アイコンに書けるものと同じ範囲だけ受ける(詰めて書ければ受ける = 同じ検査)。
IconThemeExt? _extFromJson(Object? j) {
  if (j is! Map) return null;
  try {
    final IconThemeExt ext;
    if (j['url'] is String) {
      ext = IconThemeExt.url(j['url'] as String);
    } else {
      int n(Object? v, int max) => v is int && v >= 0 && v <= max ? v : throw const FormatException('range');
      ext = IconThemeExt(
        shapes: [
          for (final s in (j['shapes'] as List))
            [
              for (final c in (s as List))
                () {
                  final cmd = (c as List), op = cmd.first as String;
                  if (!const {'M', 'L', 'Q', 'Z'}.contains(op)) throw const FormatException('op');
                  return IconThemeCmd(op, [for (final a in cmd.skip(1)) n(a, 31)]);
                }(),
            ],
        ],
        paths: [
          for (final p in (j['paths'] as List)) [for (final v in (p as List)) n(v, 31)],
        ],
        angle: n(j['angle'], 15),
        anim: n(j['anim'], 7),
        animSpeed: n(j['animSpeed'], 7),
        slots: [
          for (final s in (j['slots'] as List))
            () {
              final m = s as Map;
              return IconThemeSlot(
                trigger: IconThemeTrigger.values[n(m['trig'], 2)],
                shape: n(m['shape'], 3),
                path: n(m['path'], 3),
                rand: n(m['rand'], 15),
                angleRand: n(m['arand'], 15),
                easeA: n(m['ea'], 3),
                easeB: n(m['eb'], 3),
                mix: n(m['mix'], 7),
                sway: n(m['sway'], 15),
                spin: n(m['spin'], 15),
              );
            }(),
        ],
      );
    }
    final back = iconThemeUnpackExt(iconThemePackExt(ext).$1);
    return back == ext ? ext : null;
  } catch (_) {
    return null;
  }
}
