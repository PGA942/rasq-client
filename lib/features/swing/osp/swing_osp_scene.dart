// Swing OSP (Open Source Protocol) の場面の中身 (D-893)。仕様の正本は `docs/SWING_OSP_2026-12-11.md`。
//
// どの SNS の普通の投稿(画像・動画・投票・リンク・自分のスレッド)からでも組み立てられる短い「動く場面」。
// 1 枚目のメディア(舞台)の下に足した帯([swing_osp_band.dart])に、この中身をバイト列で書く。
// 外への参照はすべて「投稿の中の番号」(添付の何枚目・投票の何番目・本文のリンクの何本目・スレッドの何件目)で、
// URL や ID は画素に書かない。
//
// 座標は舞台(帯を除いた 1 枚目)の幅・高さを 0〜4095 にした 12 ビット。大きさは舞台の幅に対する対数の 8 ビット。
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

/// 形式の版。
const swingOspVersion = 1;

/// 数の上限(参照が 5 ビット / 4 ビットに収まるように)。
const ospMaxObjects = 32, ospMaxPaths = 15, ospMaxControls = 32, ospMaxScripts = 32, ospMaxSegments = 63, ospMaxActions = 15;

/// 座標(0〜4095)。
const ospCoordMax = 4095;

class SwingOspFormatError implements Exception {
  const SwingOspFormatError(this.message);
  final String message;
  @override
  String toString() => 'SwingOspFormatError: $message';
}

@immutable
class OspPoint {
  const OspPoint(this.x, this.y);
  final int x, y;

  /// 舞台の中の割合(0〜1)。
  double get fx => x / ospCoordMax;
  double get fy => y / ospCoordMax;

  static OspPoint fromFraction(double fx, double fy) => OspPoint((fx.clamp(0.0, 1.0) * ospCoordMax).round(), (fy.clamp(0.0, 1.0) * ospCoordMax).round());

  @override
  bool operator ==(Object other) => other is OspPoint && other.x == x && other.y == y;
  @override
  int get hashCode => Object.hash(x, y);
  @override
  String toString() => '($x,$y)';
}

/// サムネイルの元。
enum OspSourceKind {
  /// 添付の n 枚目(0 = 舞台そのもの)。
  attachment,

  /// 投票の n 番目の選択肢(31 = 投票ぜんぶ)。
  poll,

  /// 本文のリンクの n 本目(OGP のサムネイル)。
  link,

  /// 作者が自分に続けた返信(スレッド)の n 件目(その投稿の 1 枚目のメディア、無ければ本文のカード)。
  thread,

  /// 本文のリンクの n 本目が指す、作者の別の Swing OSP(その舞台のサムネイル)。
  swing,
}

@immutable
class OspSource {
  const OspSource(this.kind, this.index);
  final OspSourceKind kind;

  /// 0〜31。
  final int index;

  static const pollAll = 31;

  int get byte => (kind.index << 5) | (index & 31);
  static OspSource fromByte(int b) {
    final k = b >> 5;
    if (k >= OspSourceKind.values.length) throw SwingOspFormatError('source kind $k');
    return OspSource(OspSourceKind.values[k], b & 31);
  }

  @override
  bool operator ==(Object other) => other is OspSource && other.kind == kind && other.index == index;
  @override
  int get hashCode => Object.hash(kind, index);
}

/// スワイプでの動かし方。
enum OspSwipe {
  /// 動かせない(タップだけ)。
  fixed,

  /// 軌道に沿って前にも後ろにも。
  both,

  /// 軌道に沿って前(始点 → 終点)だけ。
  forward,

  /// 軌道に沿わず自由に(軌道があれば離すと軌道の近い点へ戻る)。
  free,
}

/// 置くもの(サムネイル)。7 バイト。
@immutable
class OspObject {
  const OspObject({
    required this.source,
    required this.position,
    this.size = ospSizeQuarter,
    this.angle = 0,
    this.followTangent = false,
    this.visible = true,
    this.swipe = OspSwipe.fixed,
    this.path = 0,
  });
  final OspSource source;
  final OspPoint position;

  /// 大きさ(8 ビットの対数、[ospSizeToFraction])。
  final int size;

  /// 既定の角度(0〜255 = 0〜360°)。
  final int angle;

  /// 軌道の接線の向きに回る。
  final bool followTangent;

  /// 初めから見えている。
  final bool visible;
  final OspSwipe swipe;

  /// 乗る軌道(1〜15、0 = 無し)。
  final int path;

  double get sizeFraction => ospSizeToFraction(size);
  double get angleRadians => angle / 256 * 2 * math.pi;

  /// 16 ビットの属性: 角度 8 / 接線 1 / 見える 1 / スワイプ 2 / 軌道 4。
  int get attrs => (angle & 0xff) << 8 | (followTangent ? 0x80 : 0) | (visible ? 0x40 : 0) | (swipe.index << 4) | (path & 15);

  @override
  bool operator ==(Object other) =>
      other is OspObject && other.source == source && other.position == position && other.size == size && other.attrs == attrs;
  @override
  int get hashCode => Object.hash(source, position, size, attrs);
}

/// 大きさの 8 ビット: 舞台の幅に対する割合 = 2^(v/32 − 6)。0 → 1/64、128 → 1/4、192 → 1、255 → 約 3.9。
double ospSizeToFraction(int v) => math.pow(2, v / 32 - 6).toDouble();
int ospSizeFromFraction(double f) => f <= 0 ? 0 : ((math.log(f) / math.ln2 + 6) * 32).round().clamp(0, 255);
const ospSizeQuarter = 128;

/// 軌道の 1 区間(直線かベジェ)。
@immutable
class OspSegment {
  const OspSegment.line(this.end)
      : c1 = null,
        c2 = null;
  const OspSegment.cubic(OspPoint this.c1, OspPoint this.c2, this.end);
  final OspPoint? c1, c2;
  final OspPoint end;
  bool get cubic => c1 != null;

  @override
  bool operator ==(Object other) => other is OspSegment && other.c1 == c1 && other.c2 == c2 && other.end == end;
  @override
  int get hashCode => Object.hash(c1, c2, end);
}

/// スワイプの軌道。
@immutable
class OspPath {
  const OspPath({required this.start, required this.segments, this.closed = false, this.active = true});
  final OspPoint start;
  final List<OspSegment> segments;

  /// 終点から始点へ戻る(輪)。
  final bool closed;

  /// 初めから使える(スクリプトで足す / 消す)。
  final bool active;

  @override
  bool operator ==(Object other) =>
      other is OspPath && other.start == start && other.closed == closed && other.active == active && listEquals(other.segments, segments);
  @override
  int get hashCode => Object.hash(start, closed, active, Object.hashAll(segments));
}

/// 制御点(ぶつかると発動する点)。5 バイト。
@immutable
class OspControl {
  const OspControl({required this.position, this.radius = 16, this.visible = false, this.active = true});
  final OspPoint position;

  /// 半径(舞台の幅の radius / 512)。
  final int radius;
  final bool visible;
  final bool active;

  double get radiusFraction => radius / 512;

  @override
  bool operator ==(Object other) => other is OspControl && other.position == position && other.radius == radius && other.visible == visible && other.active == active;
  @override
  int get hashCode => Object.hash(position, radius, visible, active);
}

/// 発動のきっかけ。
enum OspTrigger {
  /// 場面が始まったとき。
  start,

  /// 置くもの a をタップ。
  tap,

  /// 置くもの a と b がぶつかった。
  collide,

  /// 置くもの a が制御点 b に触れた。
  touchControl,

  /// 置くもの a が軌道の終点に着いた。
  pathEnd,

  /// 置くもの a のスワイプを離した。
  release,
}

/// することとその引数の数。
enum OspOp {
  /// 置くもの a を出す。
  show(1),

  /// 置くもの a を隠す。
  hide(1),

  /// 置くもの a を (x, y) へ呼び出す(出して、そこまで動かす)。引数 = a, x/y の 3 バイト。
  summon(4),

  /// 置くもの a を軌道 p に乗せる(0 = 降ろす)。
  setPath(2),

  /// 制御点 c を足す / 消す。
  controlOn(1),
  controlOff(1),

  /// 軌道 p を足す / 消す。
  pathOn(1),
  pathOff(1),

  /// 本文のリンクの n 本目へ移る。
  openLink(1),

  /// 本文のリンクの n 本目が指す作者の別の Swing を開く。
  openSwing(1),

  /// スレッドの n 件目を開く。
  openThread(1),

  /// 投票の n 番目に投票する(確かめてから)。
  vote(1),

  /// 舞台の動画を再生 / 止める。
  play(0),
  pause(0),

  /// 置くもの a を全画面で見る。
  focus(1);

  const OspOp(this.argBytes);
  final int argBytes;
}

@immutable
class OspAction {
  OspAction(this.op, [List<int> args = const []]) : args = List.unmodifiable(args) {
    if (args.length != op.argBytes) throw SwingOspFormatError('${op.name} takes ${op.argBytes} bytes');
  }
  OspAction.summon(int object, OspPoint to) : this(OspOp.summon, [object, ..._packPoint(to)]);
  final OspOp op;
  final List<int> args;

  OspPoint? get point => op == OspOp.summon ? _unpackPoint(args, 1) : null;

  @override
  bool operator ==(Object other) => other is OspAction && other.op == op && listEquals(other.args, args);
  @override
  int get hashCode => Object.hash(op, Object.hashAll(args));
}

/// きっかけ 1 つと、することの並び。
@immutable
class OspScript {
  const OspScript({required this.trigger, this.a = 0, this.b = 0, this.once = false, required this.actions});
  final OspTrigger trigger;
  final int a, b;

  /// 1 回だけ。
  final bool once;
  final List<OspAction> actions;

  @override
  bool operator ==(Object other) =>
      other is OspScript && other.trigger == trigger && other.a == a && other.b == b && other.once == once && listEquals(other.actions, actions);
  @override
  int get hashCode => Object.hash(trigger, a, b, once, Object.hashAll(actions));
}

/// 場面ぜんぶ。
@immutable
class SwingOspScene {
  const SwingOspScene({this.objects = const [], this.paths = const [], this.controls = const [], this.scripts = const [], this.loopStage = true});
  final List<OspObject> objects;

  /// 軌道。番号は 1 から(0 = 無し)。
  final List<OspPath> paths;
  final List<OspControl> controls;
  final List<OspScript> scripts;

  /// 舞台の動画を繰り返す。
  final bool loopStage;

  /// バイト列にする。上限を超える / 範囲外の参照 → [SwingOspFormatError]。
  Uint8List encode() {
    _check();
    final o = BytesBuilder();
    o.addByte(swingOspVersion);
    o.addByte(loopStage ? 1 : 0);
    o.add([objects.length, paths.length, controls.length, scripts.length]);
    for (final x in objects) {
      o.addByte(x.source.byte);
      o.addByte(x.size);
      o.add(_packPoint(x.position));
      o.add([x.attrs >> 8, x.attrs & 0xff]);
    }
    for (final p in paths) {
      o.addByte(p.segments.length | (p.closed ? 0x80 : 0) | (p.active ? 0x40 : 0));
      o.add(_packPoint(p.start));
      final mask = List.filled((p.segments.length + 7) >> 3, 0);
      for (var i = 0; i < p.segments.length; i++) {
        if (p.segments[i].cubic) mask[i >> 3] |= 0x80 >> (i & 7);
      }
      o.add(mask);
      for (final s in p.segments) {
        if (s.cubic) o.add([..._packPoint(s.c1!), ..._packPoint(s.c2!)]);
        o.add(_packPoint(s.end));
      }
    }
    for (final c in controls) {
      o.add(_packPoint(c.position));
      o.addByte(c.radius);
      o.addByte((c.visible ? 0x80 : 0) | (c.active ? 0x40 : 0));
    }
    for (final s in scripts) {
      o.addByte(s.trigger.index << 5 | (s.once ? 0x10 : 0) | s.actions.length);
      o.add([s.a, s.b]);
      for (final a in s.actions) {
        o.addByte(a.op.index);
        o.add(a.args);
      }
    }
    return o.toBytes();
  }

  /// [encode] の逆。壊れている → [SwingOspFormatError]。
  static SwingOspScene decode(List<int> b) {
    var i = 0;
    int next() {
      if (i >= b.length) throw const SwingOspFormatError('truncated');
      return b[i++];
    }

    OspPoint point() => _unpackPoint([next(), next(), next()], 0);
    final version = next();
    if (version != swingOspVersion) throw SwingOspFormatError('version $version');
    final flags = next();
    final no = next(), np = next(), nc = next(), ns = next();
    final objects = [
      for (var k = 0; k < no; k++)
        () {
          final src = OspSource.fromByte(next());
          final size = next();
          final pos = point();
          final hi = next(), lo = next();
          final swipe = (lo >> 4) & 3;
          return OspObject(source: src, size: size, position: pos, angle: hi, followTangent: lo & 0x80 != 0, visible: lo & 0x40 != 0, swipe: OspSwipe.values[swipe], path: lo & 15);
        }(),
    ];
    final paths = [
      for (var k = 0; k < np; k++)
        () {
          final h = next();
          final n = h & 63;
          final start = point();
          final mask = [for (var m = 0; m < (n + 7) >> 3; m++) next()];
          final segs = [
            for (var s = 0; s < n; s++)
              if (mask[s >> 3] & (0x80 >> (s & 7)) != 0) OspSegment.cubic(point(), point(), point()) else OspSegment.line(point()),
          ];
          return OspPath(start: start, segments: segs, closed: h & 0x80 != 0, active: h & 0x40 != 0);
        }(),
    ];
    final controls = [
      for (var k = 0; k < nc; k++)
        () {
          final pos = point();
          final r = next(), f = next();
          return OspControl(position: pos, radius: r, visible: f & 0x80 != 0, active: f & 0x40 != 0);
        }(),
    ];
    final scripts = [
      for (var k = 0; k < ns; k++)
        () {
          final h = next();
          final t = h >> 5;
          if (t >= OspTrigger.values.length) throw SwingOspFormatError('trigger $t');
          final a = next(), bb = next();
          final actions = [
            for (var n = 0; n < (h & 15); n++)
              () {
                final op = next();
                if (op >= OspOp.values.length) throw SwingOspFormatError('op $op');
                final kind = OspOp.values[op];
                return OspAction(kind, [for (var j = 0; j < kind.argBytes; j++) next()]);
              }(),
          ];
          return OspScript(trigger: OspTrigger.values[t], a: a, b: bb, once: h & 0x10 != 0, actions: actions);
        }(),
    ];
    final scene = SwingOspScene(objects: objects, paths: paths, controls: controls, scripts: scripts, loopStage: flags & 1 != 0);
    scene._check();
    return scene;
  }

  void _check() {
    void need(bool ok, String what) {
      if (!ok) throw SwingOspFormatError(what);
    }

    need(objects.length <= ospMaxObjects, 'objects');
    need(paths.length <= ospMaxPaths, 'paths');
    need(controls.length <= ospMaxControls, 'controls');
    need(scripts.length <= ospMaxScripts, 'scripts');
    for (final o in objects) {
      need(o.path <= paths.length, 'object path ${o.path}');
      need(o.source.index < 32, 'source index');
    }
    for (final p in paths) {
      need(p.segments.isNotEmpty && p.segments.length <= ospMaxSegments, 'segments');
    }
    bool obj(int v) => v < objects.length;
    for (final s in scripts) {
      need(s.actions.length <= ospMaxActions, 'actions');
      switch (s.trigger) {
        case OspTrigger.start:
          break;
        case OspTrigger.tap || OspTrigger.pathEnd || OspTrigger.release:
          need(obj(s.a), 'trigger object ${s.a}');
        case OspTrigger.collide:
          need(obj(s.a) && obj(s.b), 'collide ${s.a} ${s.b}');
        case OspTrigger.touchControl:
          need(obj(s.a) && s.b < controls.length, 'control ${s.b}');
      }
      for (final a in s.actions) {
        switch (a.op) {
          case OspOp.show || OspOp.hide || OspOp.summon || OspOp.focus:
            need(obj(a.args[0]), '${a.op.name} ${a.args[0]}');
          case OspOp.setPath:
            need(obj(a.args[0]) && a.args[1] <= paths.length, 'setPath');
          case OspOp.controlOn || OspOp.controlOff:
            need(a.args[0] < controls.length, a.op.name);
          case OspOp.pathOn || OspOp.pathOff:
            need(a.args[0] >= 1 && a.args[0] <= paths.length, a.op.name);
          case OspOp.openLink || OspOp.openSwing || OspOp.openThread || OspOp.vote:
            need(a.args[0] < 32, a.op.name);
          case OspOp.play || OspOp.pause:
            break;
        }
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      other is SwingOspScene &&
      other.loopStage == loopStage &&
      listEquals(other.objects, objects) &&
      listEquals(other.paths, paths) &&
      listEquals(other.controls, controls) &&
      listEquals(other.scripts, scripts);
  @override
  int get hashCode => Object.hash(loopStage, Object.hashAll(objects), Object.hashAll(paths), Object.hashAll(controls), Object.hashAll(scripts));
}

List<int> _packPoint(OspPoint p) {
  final x = p.x.clamp(0, ospCoordMax), y = p.y.clamp(0, ospCoordMax);
  return [x >> 4, ((x & 15) << 4) | (y >> 8), y & 0xff];
}

OspPoint _unpackPoint(List<int> b, int at) => OspPoint((b[at] << 4) | (b[at + 1] >> 4), ((b[at + 1] & 15) << 8) | b[at + 2]);
