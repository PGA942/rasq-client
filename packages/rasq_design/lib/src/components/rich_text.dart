import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;

import '../theme/rasq_tokens_extension.dart';
import 'custom_emoji.dart';
import 'mfm.dart';
import '../platform/media_policy.dart';
import '../platform/media_image.dart';

/// Inline span model for RSL (RASQ Subassembly Language) output.
///
/// The renderer parses body text (plain / MFM / HTML) into a list of
/// [RasqSpan]s; this widget only draws them. Interactive spans are allowed for
/// store-reviewed plugins (旧D2 A案); sideloaded content must be non-interactive
/// — enforcement happens in the renderer's validation gate, not here.
sealed class RasqSpan {
  const RasqSpan();
}

class RasqTextSpan extends RasqSpan {
  const RasqTextSpan(this.text, {this.bold = false, this.italic = false, this.strike = false, this.small = false, this.code = false});
  final String text;
  final bool bold;
  final bool italic;
  final bool strike;
  final bool small;

  /// `` `inline code` `` — monospace + 薄い背景。
  final bool code;

  RasqTextSpan copyWith({bool? bold, bool? italic, bool? strike, bool? small, bool? code}) =>
      RasqTextSpan(text, bold: bold ?? this.bold, italic: italic ?? this.italic, strike: strike ?? this.strike, small: small ?? this.small, code: code ?? this.code);
}

/// Custom emoji rendered inline at text height.
class RasqEmojiSpan extends RasqSpan {
  const RasqEmojiSpan({required this.shortcode, this.url});
  final String shortcode;
  final Uri? url;
}

/// Arbitrary inline image (e.g. badge images inside display names).
class RasqInlineImageSpan extends RasqSpan {
  const RasqInlineImageSpan(this.url, {this.height = 18, this.alt});
  final Uri url;
  final double height;
  final String? alt;
}

class RasqLinkSpan extends RasqSpan {
  const RasqLinkSpan(this.text, {required this.url, this.onTap, this.children});
  final String text;
  final Uri url;
  final VoidCallback? onTap;

  /// ラベルの中の MFM (D-792、Misskey の `[**太字** :emoji: $[x2 大きく]](URL)`)。null = [text] をそのまま描く。
  /// 中の文字・絵文字・MFM の箱の中まで、リンクの色で押すと [onTap]。RSL の wire には載らない([text] だけ)。
  final List<RasqSpan>? children;
}

class RasqMentionSpan extends RasqSpan {
  const RasqMentionSpan(this.handle, {this.onTap});
  final String handle;
  final VoidCallback? onTap;
}

class RasqHashtagSpan extends RasqSpan {
  const RasqHashtagSpan(this.tag, {this.onTap});
  final String tag;
  final VoidCallback? onTap;
}

/// MFM 装飾関数 (`$[fn.args …]` / RSL wire `{s:"transform", fn, args, c}`).
///
/// Rendering is delegated to `RasqMfmTransform` (mfm.dart). Unknown [fn]s
/// render [children] unchanged — the schema's forward-compat rule.
class RasqTransformSpan extends RasqSpan {
  const RasqTransformSpan(this.fn, {this.args = const {}, required this.children});
  final String fn;
  final Map<String, Object?> args;
  final List<RasqSpan> children;
}

/// 本文の中で長押しできるもの (D-917): 絵文字(カスタム / Unicode)・`` ` `` で囲ったコード・リンク。
sealed class RasqContentTarget {
  const RasqContentTarget();
}

class RasqEmojiTarget extends RasqContentTarget {
  const RasqEmojiTarget({required this.shortcode, this.url});

  /// `name` か `name@host`。
  final String shortcode;
  final Uri? url;
  @override
  bool operator ==(Object other) => other is RasqEmojiTarget && other.shortcode == shortcode && other.url == url;
  @override
  int get hashCode => Object.hash(shortcode, url);
}

class RasqUnicodeEmojiTarget extends RasqContentTarget {
  const RasqUnicodeEmojiTarget(this.emoji);
  final String emoji;
  @override
  bool operator ==(Object other) => other is RasqUnicodeEmojiTarget && other.emoji == emoji;
  @override
  int get hashCode => emoji.hashCode;
}

class RasqCodeTarget extends RasqContentTarget {
  const RasqCodeTarget(this.code);
  final String code;

  /// 複数行(コードブロック)。
  bool get block => code.contains('\n');
  @override
  bool operator ==(Object other) => other is RasqCodeTarget && other.code == code;
  @override
  int get hashCode => code.hashCode;
}

class RasqLinkTarget extends RasqContentTarget {
  const RasqLinkTarget(this.url, {this.text = ''});
  final Uri url;

  /// 本文に出ていた文字(URL そのままなら空でもよい)。
  final String text;
  @override
  bool operator ==(Object other) => other is RasqLinkTarget && other.url == url && other.text == text;
  @override
  int get hashCode => Object.hash(url, text);
}

/// 長押しで [RasqContentTarget] のメニューを出す範囲 (D-917)。中の [RasqRichText](MFM の箱の中も)の絵文字・コード・リンクを
/// 長押しすると [onLongPress](位置は押したものの画面上の枠)。範囲の外の本文は今まで通り(長押しは祖先へ)。
class RasqContentMenuScope extends InheritedWidget {
  const RasqContentMenuScope({super.key, required this.onLongPress, required super.child});
  final void Function(BuildContext context, RasqContentTarget target, Rect globalRect) onLongPress;

  static RasqContentMenuScope? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<RasqContentMenuScope>();

  @override
  bool updateShouldNotify(RasqContentMenuScope old) => old.onLongPress != onLongPress;
}

/// 長押しできる文字の部分 (D-917)。[target] = コード / リンク。null = ふつうの文字(Unicode の絵文字だけ拾う)。
class _TargetTextSpan extends TextSpan {
  const _TargetTextSpan({super.text, super.style, super.recognizer, this.target});
  final RasqContentTarget? target;
}

// Dart の RegExp は Extended_Pictographic を読める(解析器が知らないだけ)。
// ignore: valid_regexps
final _pictographic = RegExp(r'\p{Extended_Pictographic}|[\u{1F1E6}-\u{1F1FF}]', unicode: true);

/// 押せる部分だけで始まる長押し (D-917): 押した所が [accept] に合わなければ、腕比べ(アリーナ)に入らない(祖先の長押し・選択はそのまま)。
class _ContentLongPressRecognizer extends LongPressGestureRecognizer {
  _ContentLongPressRecognizer({super.debugOwner});
  bool Function(Offset global)? accept;

  @override
  bool isPointerAllowed(PointerDownEvent event) => super.isPointerAllowed(event) && (accept?.call(event.position) ?? false);
}

/// Draws a list of [RasqSpan]s. Stateless; gesture recognizers are owned by
/// the widget and disposed with it.
///
/// MFM の関数 ([RasqTransformSpan]) は Misskey の描画に合わせる (D-509、[RasqMfmTransform]):
/// `x2..x4` / `small` / `plain` / `clickable` は行に流れる文字の様式、ほかの関数は 1 つずつ箱(inline-block = 中の
/// [RasqRichText] を基準線で行に置く [WidgetSpan])、`center` / 引用 / コード / 検索は行の幅いっぱいのブロック。
/// 本文に MFM の関数があれば、カスタム絵文字は Misskey のノートと同じ 2em(MFM アートの位置がずれないように)。
class RasqRichText extends StatefulWidget {
  const RasqRichText(this.spans, {super.key, this.style, this.maxLines, this.overflow = TextOverflow.clip, this.textAlign = TextAlign.start, this.mfm});

  /// Convenience for plain text.
  RasqRichText.plain(String text, {Key? key, TextStyle? style, int? maxLines, TextOverflow overflow = TextOverflow.clip})
      : this([RasqTextSpan(text)], key: key, style: style, maxLines: maxLines, overflow: overflow);

  final List<RasqSpan> spans;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow overflow;
  final TextAlign textAlign;

  /// 入れ子の段(MFM の箱の中)の文脈。null = いちばん外(ここから決める)。
  final RasqMfmContext? mfm;

  /// 1 つの本文(いちばん外の [RasqRichText])で作る MFM の箱(中に [RasqRichText] を持つ [RasqMfmTransform])の上限 (D-546)。
  /// 静止の `rainbow` は中身を 2 枚重ねで 2 回作るので、`rainbow` とその中の箱は 2 つと数える(動くかどうか・どちらの
  /// 層かに関わらず同じ数え方)。超えた装飾は箱を作らず、中身をそのまま行に流す。
  static const int maxMfmBoxes = 1000;

  @override
  State<RasqRichText> createState() => _RasqRichTextState();
}

class _RasqRichTextState extends State<RasqRichText> {
  final List<GestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  GestureRecognizer? _tap(VoidCallback? cb) {
    if (cb == null) return null;
    final r = TapGestureRecognizer()..onTap = cb;
    _recognizers.add(r);
    return r;
  }

  /// MFM の関数(Misskey の装飾)を含むか。
  static bool _hasMfmFn(List<RasqSpan> spans) => spans.any((s) => switch (s) {
        RasqTransformSpan() => RasqMfmTransform.misskeyFns.contains(s.fn) || _hasMfmFn(s.children),
        RasqLinkSpan(children: final c?) => _hasMfmFn(c),
        _ => false,
      });

  static bool _isBox(String fn) => RasqMfmTransform.boxFns.contains(fn) || RasqMfmTransform.blockFns.contains(fn);

  /// 箱 1 つの数え方([RasqRichText.maxMfmBoxes])。`rainbow` の中(2 枚重ねで 2 回作られる)と `rainbow` 自身は 2。
  static int _boxCost(String fn, bool inRainbow) => inRainbow || fn == 'rainbow' ? 2 : 1;

  static int _countBoxes(List<RasqSpan> spans, bool inRainbow) {
    var n = 0;
    for (final s in spans) {
      if (s is RasqLinkSpan && s.children != null) n += _countBoxes(s.children!, inRainbow);
      if (s is! RasqTransformSpan) continue;
      if (_isBox(s.fn)) n += _boxCost(s.fn, inRainbow);
      n += _countBoxes(s.children, inRainbow || s.fn == 'rainbow');
    }
    return n;
  }

  /// 箱の数を [RasqRichText.maxMfmBoxes] に収める (D-546)。前から数えて、超えた箱の装飾は外して中身だけ残す。
  /// 収まる本文(ふつうの本文)はそのまま返す。
  static List<RasqSpan> _withinBoxBudget(List<RasqSpan> spans) {
    if (_countBoxes(spans, false) <= RasqRichText.maxMfmBoxes) return spans;
    var left = RasqRichText.maxMfmBoxes;
    List<RasqSpan> trim(List<RasqSpan> spans, bool inRainbow) {
      final out = <RasqSpan>[];
      for (final s in spans) {
        if (s is RasqLinkSpan && s.children != null) {
          out.add(RasqLinkSpan(s.text, url: s.url, onTap: s.onTap, children: trim(s.children!, inRainbow)));
        } else if (s is! RasqTransformSpan) {
          out.add(s);
        } else if (!_isBox(s.fn)) {
          out.add(RasqTransformSpan(s.fn, args: s.args, children: trim(s.children, inRainbow)));
        } else if (left < _boxCost(s.fn, inRainbow)) {
          out.addAll(trim(s.children, inRainbow));
        } else {
          left -= _boxCost(s.fn, inRainbow);
          out.add(RasqTransformSpan(s.fn, args: s.args, children: trim(s.children, inRainbow || s.fn == 'rainbow')));
        }
      }
      return out;
    }

    return trim(spans, false);
  }

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    final base = DefaultTextStyle.of(context).style.merge(widget.style);
    final nested = widget.mfm != null;
    final RasqMfmContext ctx;
    if (widget.mfm != null) {
      ctx = widget.mfm!;
    } else {
      // デカ絵文字: 本文が絵文字(と空白)だけなら 2.5em(RASQ)。MFM の関数があれば Misskey のノートと同じ 2em。
      final emojiOnly = widget.spans.isNotEmpty &&
          widget.spans.every((s) => switch (s) {
                RasqEmojiSpan() => true,
                RasqTextSpan() => s.text.trim().isEmpty,
                _ => false,
              });
      ctx = RasqMfmContext(emojiEm: _hasMfmFn(widget.spans) ? 2.0 : (emojiOnly ? 2.5 : 1.25), textAlign: widget.textAlign);
    }

    // 箱の上限はいちばん外で 1 度だけ(中の段は外で削った中身を受け取る = 本文全体で 1 つの予算)。
    final spans = nested ? widget.spans : _withinBoxBudget(widget.spans);
    _menu = RasqContentMenuScope.of(context);
    final text = Text.rich(
      key: _textKey,
      TextSpan(children: _spans(spans, base, ctx)),
      maxLines: widget.maxLines,
      overflow: widget.overflow,
      textAlign: nested ? ctx.textAlign : widget.textAlign,
      // 箱の中は中身の幅(inline-block の shrink-to-fit)。
      textWidthBasis: nested ? TextWidthBasis.longestLine : TextWidthBasis.parent,
      style: base,
    );
    final menu = _menu;
    if (menu == null) return text;
    // 絵文字・コード・リンクの上で始まった長押しだけ拾う (D-917)。
    return RawGestureDetector(
      gestures: {
        _ContentLongPressRecognizer: GestureRecognizerFactoryWithHandlers<_ContentLongPressRecognizer>(
          () => _ContentLongPressRecognizer(debugOwner: this),
          (r) => r
            ..accept = ((g) => _targetAt(g) != null)
            ..onLongPressStart = (d) {
              final hit = _targetAt(d.globalPosition);
              if (hit != null) menu.onLongPress(context, hit.$1, hit.$2);
            },
        ),
      },
      child: text,
    );
  }

  /// 本文の中の長押しのメニュー (D-917)。build のあいだだけ読む。
  RasqContentMenuScope? _menu;

  /// いま組み立てているリンクのラベルの中か(中の文字 / 絵文字もリンクとして長押しする)。
  RasqLinkTarget? _linkTarget;
  final _textKey = GlobalKey();

  static Rect _globalRect(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return Rect.zero;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  RenderParagraph? _paragraph() {
    RenderParagraph? found;
    void visit(RenderObject o) {
      if (found != null) return;
      if (o is RenderParagraph) {
        found = o;
        return;
      }
      o.visitChildren(visit);
    }

    final root = _textKey.currentContext?.findRenderObject();
    if (root != null) visit(root);
    return found;
  }

  /// [global] の下の、長押しできるもの(とその文字の枠)。
  (RasqContentTarget, Rect)? _targetAt(Offset global) {
    final p = _paragraph();
    if (p == null || !p.attached || !p.hasSize) return null;
    final local = p.globalToLocal(global);
    if (!(Offset.zero & p.size).contains(local)) return null;
    final pos = p.getPositionForOffset(local);
    // 押した所が文字の上か(行の外 / 行の終わりの空きは拾わない)。キャレットの前後の 1 文字を確かめる。
    for (final i in [pos.offset, pos.offset - 1, pos.offset - 2]) {
      if (i < 0) continue;
      // サロゲートペア(絵文字)は 1 単位では枠が出ないので 2 単位も。
      final hit = [
        for (final n in const [1, 2]) ...p.getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + n)),
      ].where((b) => b.toRect().inflate(2).contains(local)).firstOrNull;
      if (hit == null) continue;
      final found = _spanAt(p.text, i);
      if (found == null) continue;
      final (span, start) = found;
      if (span is! _TargetTextSpan) return null;
      final origin = p.localToGlobal(Offset.zero);
      if (span.target case final t?) {
        // コード / リンクは、その部分全体の枠。
        final all = p.getBoxesForSelection(TextSelection(baseOffset: start, extentOffset: start + (span.text?.length ?? 0)));
        final rect = all.isEmpty ? hit.toRect() : all.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b));
        return (t, rect.shift(origin));
      }
      // ふつうの文字: その文字が絵文字なら。
      final text = span.text ?? '';
      final at = i - start;
      var offset = 0;
      for (final g in text.characters) {
        if (at >= offset && at < offset + g.length) {
          if (!_pictographic.hasMatch(g)) return null;
          final r = p.getBoxesForSelection(TextSelection(baseOffset: start + offset, extentOffset: start + offset + g.length));
          final rect = r.isEmpty ? hit.toRect() : r.map((b) => b.toRect()).reduce((a, b) => a.expandToInclude(b));
          return (RasqUnicodeEmojiTarget(g), rect.shift(origin));
        }
        offset += g.length;
      }
      return null;
    }
    return null;
  }

  /// [offset] の文字を持つ葉の span と、その span の始まり。
  static (InlineSpan, int)? _spanAt(InlineSpan root, int offset) {
    var pos = 0;
    (InlineSpan, int)? out;
    root.visitChildren((span) {
      final len = switch (span) {
        TextSpan(:final text) => text?.length ?? 0,
        _ => 1, // WidgetSpan などの置き場は 1 文字
      };
      if (offset >= pos && offset < pos + len) {
        out = (span, pos);
        return false;
      }
      pos += len;
      return true;
    });
    return out;
  }

  List<InlineSpan> _spans(List<RasqSpan> spans, TextStyle st, RasqMfmContext ctx) {
    final out = <InlineSpan>[];
    for (var i = 0; i < spans.length; i++) {
      final s = spans[i];
      out.add(_span(s, st, ctx));
      // ブロックの直後の改行は、HTML ではブロックの後ろに空の行を作る(Flutter ではブロックが行を終えるので 1 つ足す)。
      final next = i + 1 < spans.length ? spans[i + 1] : null;
      if (s is RasqTransformSpan && RasqMfmTransform.blockFns.contains(s.fn) && next is RasqTextSpan && next.text.startsWith('\n')) {
        out.add(TextSpan(text: '\n', style: st));
      }
    }
    return out;
  }

  TextStyle _tint(TextStyle t, RasqMfmContext ctx) {
    if (ctx.transparentText) return t.copyWith(color: const Color(0x00000000));
    if (ctx.opacity >= 1) return t;
    final c = t.color ?? const Color(0xFF000000);
    return t.copyWith(color: c.withValues(alpha: c.a * ctx.opacity));
  }

  InlineSpan _span(RasqSpan s, TextStyle st, RasqMfmContext ctx) {
    final tokens = RasqTokens.of(context);
    final scheme = Theme.of(context).colorScheme;
    final size = st.fontSize ?? 15;
    final linkStyle = _tint(st.copyWith(color: tokens.link), ctx);
    switch (s) {
      case RasqTextSpan():
        return _TargetTextSpan(
          target: _linkTarget ?? (s.code ? RasqCodeTarget(s.text) : null),
          text: s.text,
          // リンクのラベルの中 (D-792): 文字はリンクの動き。
          recognizer: ctx.linkTap == null ? null : _tap(ctx.linkTap),
          style: _tint(
            st.copyWith(
              fontWeight: s.bold ? FontWeight.w700 : null,
              fontStyle: s.italic ? FontStyle.italic : null,
              decoration: s.strike ? TextDecoration.lineThrough : null,
              fontSize: s.small ? size * 0.85 : null,
              fontFamily: s.code ? 'monospace' : null,
              fontFamilyFallback: s.code ? const ['Menlo', 'Courier New'] : null,
              backgroundColor: s.code ? scheme.surfaceContainerHighest : null,
            ),
            ctx,
          ),
        );
      case RasqEmojiSpan():
        if (s.url == null) return TextSpan(text: ':${s.shortcode}:', style: _tint(st, ctx));
        Widget emoji = RasqCustomEmoji(url: s.url, fallbackText: ':${s.shortcode}:', height: size * ctx.emojiEm, name: s.shortcode, semanticLabel: s.shortcode, chipOnLongPress: _menu == null);
        if (ctx.hideEmoji || ctx.opacity < 1) emoji = Opacity(opacity: ctx.hideEmoji ? 0 : ctx.opacity, child: emoji);
        final menu = _menu;
        final link = _linkTarget;
        if (ctx.linkTap != null || menu != null) {
          final target = link ?? RasqEmojiTarget(shortcode: s.shortcode, url: s.url);
          final inner = emoji;
          emoji = Builder(
            builder: (context) => GestureDetector(
              onTap: ctx.linkTap,
              onLongPress: menu == null ? null : () => menu.onLongPress(context, target, _globalRect(context)),
              child: inner,
            ),
          );
        }
        // 可変幅ルール + ホバー/長押しチップ (D-040)。Misskey の `vertical-align: middle`。
        return WidgetSpan(alignment: PlaceholderAlignment.middle, child: emoji);
      case RasqInlineImageSpan():
        return WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          // プラグインの面では、その権限で読めない URL は読まない (D-407)。
          child: Builder(
            builder: (context) => rasqMediaAllowed(context, s.url)
                ? Image(image: rasqMediaImage(context, s.url), height: s.height, semanticLabel: s.alt, errorBuilder: (_, _, _) => const SizedBox.shrink())
                : const SizedBox.shrink(),
          ),
        );
      case RasqLinkSpan(children: final children?):
        // ラベルに MFM (D-792): 中をリンクの色で描き、文字・絵文字・箱の中まで押すとリンク(押せないリンクは色だけ)。
        final outer = _linkTarget;
        _linkTarget = RasqLinkTarget(s.url, text: s.text);
        try {
          return TextSpan(children: _spans(children, linkStyle, ctx.copyWith(linkTap: s.onTap ?? _noTap)), style: linkStyle);
        } finally {
          _linkTarget = outer;
        }
      case RasqLinkSpan():
        return _TargetTextSpan(text: s.text, style: linkStyle, recognizer: _tap(s.onTap), target: RasqLinkTarget(s.url, text: s.text));
      case RasqMentionSpan():
        return TextSpan(text: '@${s.handle}', style: linkStyle, recognizer: _tap(s.onTap));
      case RasqHashtagSpan():
        return TextSpan(text: '#${s.tag}', style: linkStyle, recognizer: _tap(s.onTap));
      case RasqTransformSpan():
        return _transform(s, st, ctx);
    }
  }

  static void _noTap() {}

  InlineSpan _transform(RasqTransformSpan s, TextStyle st, RasqMfmContext ctx) {
    final fn = s.fn;
    // 箱を作らない: 文字の様式だけ(`x2` の入れ子は半分だけ効く)。
    if (RasqMfmTransform.inlineFns.contains(fn)) {
      final childStyle = RasqMfmTransform.childStyle(fn, s.args, st, zoomDepth: ctx.zoomDepth);
      final childCtx = switch (fn) {
        'x2' || 'x3' || 'x4' => ctx.copyWith(zoomDepth: ctx.zoomDepth + 1),
        'small' => ctx.copyWith(opacity: ctx.opacity * 0.7),
        _ => ctx,
      };
      return TextSpan(children: _spans(s.children, childStyle, childCtx), style: childStyle);
    }
    final block = RasqMfmTransform.blockFns.contains(fn);
    if (!block && !RasqMfmTransform.boxFns.contains(fn)) {
      // 知らない関数は中身をそのまま(RSL の前方互換)。
      return TextSpan(children: _spans(s.children, st, ctx), style: st);
    }
    final childStyle = RasqMfmTransform.childStyle(fn, s.args, st, zoomDepth: ctx.zoomDepth);
    final childCtx = fn == 'center' ? ctx.copyWith(textAlign: TextAlign.center) : ctx;
    Widget layer(RasqMfmContext Function(RasqMfmContext) adjust) => RasqRichText(s.children, style: childStyle, mfm: adjust(childCtx));
    // 静止の `rainbow` の層の中の `rainbow` は重ねない (D-546): 外の層がもう文字の色(グラデーション)と絵文字の
    // 出し分けを決めているので見た目は同じ。重ねると入れ子の段ごとに中身を作る数が倍々になる。
    final inRainbowLayer = ctx.hideEmoji || ctx.transparentText;
    final box = RasqMfmTransform(fn: fn, args: s.args, style: childStyle, layer: inRainbowLayer ? null : layer, child: layer((c) => c));
    if (block) return WidgetSpan(child: box);
    // inline-block: 中の最初の行の基準線を行の基準線に揃える。
    return WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, child: box);
  }
}
