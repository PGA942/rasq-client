// Swing OSP の動き (D-894)。場面([SwingOspScene])を受け取り、タップ・スワイプ・時間で置くものを動かし、
// きっかけが起きたらスクリプトを走らせる。画面を持たない(テストで直接たたける)。
//
// - 長さの単位: 舞台の幅 = 1。縦は幅に合わせる(y = 割合 × 高さ / 幅)。こうすると円の当たりと軌道の長さが縦横で歪まない。
// - 置くもの: 位置は真ん中。大きさ = 幅の割合の正方形。当たりは大きさを直径とする円、制御点は半径の円。
// - 軌道: 区間ごとに 32 点に刻んだ折れ線で、弧長で 0〜1。軌道に乗ったものは t だけを持ち、位置は軌道から出す。
//   スワイプは指の動きを軌道の接線に写して t を進める(前だけ = 戻らない、輪 = 回り込む、開いた軌道 = 両端で止まる)。
//   自由のものは指に付いて動き、離すと(軌道があれば)軌道のいちばん近い点へ戻る。
// - ぶつかる / 触れる / 終点に着く は「起きた瞬間」だけ(離れてからでないと次は起きない)。
// - 外へ出ること(リンク・投票・再生 …)は [onExternal] へ渡す。
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import 'swing_osp_scene.dart';

/// 刻んだ軌道。
class OspPathGeometry {
  OspPathGeometry(OspPath path, double ky) : closed = path.closed {
    Offset at(OspPoint p) => Offset(p.fx, p.fy * ky);
    var prev = at(path.start);
    points.add(prev);
    final segs = [...path.segments, if (path.closed) OspSegment.line(path.start)];
    for (final s in segs) {
      final end = at(s.end);
      if (s.cubic) {
        final c1 = at(s.c1!), c2 = at(s.c2!);
        for (var i = 1; i <= _steps; i++) {
          final t = i / _steps, u = 1 - t;
          points.add(prev * (u * u * u) + c1 * (3 * u * u * t) + c2 * (3 * u * t * t) + end * (t * t * t));
        }
      } else {
        for (var i = 1; i <= _steps; i++) {
          points.add(Offset.lerp(prev, end, i / _steps)!);
        }
      }
      prev = end;
    }
    lengths.add(0);
    for (var i = 1; i < points.length; i++) {
      lengths.add(lengths.last + (points[i] - points[i - 1]).distance);
    }
  }

  static const _steps = 32;
  final bool closed;
  final points = <Offset>[];
  final lengths = <double>[];
  double get length => lengths.last;

  int _index(double t) {
    final target = t.clamp(0.0, 1.0) * length;
    var lo = 0, hi = lengths.length - 1;
    while (lo < hi - 1) {
      final mid = (lo + hi) >> 1;
      if (lengths[mid] <= target) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  Offset pointAt(double t) {
    if (length == 0) return points.first;
    final i = _index(t);
    if (i >= points.length - 1) return points.last;
    final seg = lengths[i + 1] - lengths[i];
    final f = seg == 0 ? 0.0 : (t.clamp(0.0, 1.0) * length - lengths[i]) / seg;
    return Offset.lerp(points[i], points[i + 1], f)!;
  }

  /// 接線の向き(単位ベクトル)。
  Offset tangentAt(double t) {
    final i = math.min(_index(t), points.length - 2);
    for (var k = i; k < points.length - 1; k++) {
      final d = points[k + 1] - points[k];
      if (d.distance > 1e-9) return d / d.distance;
    }
    return const Offset(1, 0);
  }

  /// [p] にいちばん近い点の t。
  double nearestT(Offset p) {
    var best = 0.0, bestD = double.infinity;
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i], b = points[i + 1], ab = b - a;
      final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
      final f = len2 == 0 ? 0.0 : (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
      final d = (p - (a + ab * f)).distance;
      if (d < bestD) {
        bestD = d;
        best = length == 0 ? 0 : (lengths[i] + (lengths[i + 1] - lengths[i]) * f) / length;
      }
    }
    return best;
  }
}

/// 置くもの 1 つのいまの様子。
class OspObjectState {
  OspObjectState(this.spec)
      : visible = spec.visible,
        path = spec.path;
  final OspObject spec;
  Offset position = Offset.zero;
  bool visible;

  /// 乗っている軌道(1〜、0 = 無し)。
  int path;
  double t = 0;
  bool dragging = false;

  /// 呼び出し / 軌道へ戻る途中の行き先。
  Offset? target;

  /// いまの角度(ラジアン)。
  double angle = 0;

  /// 当たりの半径(幅の単位)。
  double get radius => spec.sizeFraction / 2;
}

class OspRuntime extends ChangeNotifier {
  /// [aspect] = 舞台の幅 / 高さ。
  OspRuntime(this.scene, {required double aspect, this.onExternal}) : ky = 1 / aspect {
    paths = [for (final p in scene.paths) OspPathGeometry(p, ky)];
    pathActive = [for (final p in scene.paths) p.active];
    controlActive = [for (final c in scene.controls) c.active];
    objects = [for (final o in scene.objects) OspObjectState(o)];
    for (final o in objects) {
      o.position = Offset(o.spec.position.fx, o.spec.position.fy * ky);
      if (_geom(o) case final g?) {
        o.t = g.nearestT(o.position);
        o.position = g.pointAt(o.t);
      }
      _updateAngle(o);
    }
  }

  final SwingOspScene scene;

  /// 縦の割合 → 幅の単位。
  final double ky;
  final void Function(OspAction action)? onExternal;
  late final List<OspPathGeometry> paths;
  late final List<bool> pathActive;
  late final List<bool> controlActive;
  late final List<OspObjectState> objects;
  final _fired = <int>{};
  final _touching = <(int, int)>{};
  final _touchingControl = <(int, int)>{};
  final _atEnd = <int>{};
  var _started = false;

  /// 起きたきっかけの記録(テスト・デバッグ用、新しいものが後)。
  final log = <String>[];

  OspPathGeometry? _geom(OspObjectState o) => o.path >= 1 && o.path <= paths.length && pathActive[o.path - 1] ? paths[o.path - 1] : null;

  /// 制御点の位置(幅の単位)。
  Offset controlPosition(int i) => Offset(scene.controls[i].position.fx, scene.controls[i].position.fy * ky);

  void start() {
    if (_started) return;
    _started = true;
    _fire(OspTrigger.start, 0, 0);
    _checkContacts();
    notifyListeners();
  }

  void tap(int i) {
    if (!_alive(i)) return;
    _fire(OspTrigger.tap, i, 0);
    notifyListeners();
  }

  bool canDrag(int i) => _alive(i) && objects[i].spec.swipe != OspSwipe.fixed;

  void dragStart(int i) {
    if (!canDrag(i)) return;
    objects[i]
      ..dragging = true
      ..target = null;
  }

  /// 指の動き [delta](幅の単位)。
  void dragUpdate(int i, Offset delta) {
    if (!canDrag(i)) return;
    final o = objects[i];
    final g = _geom(o);
    if (o.spec.swipe == OspSwipe.free || g == null) {
      if (o.spec.swipe != OspSwipe.free) return;
      o.position += delta;
      o.position = Offset(o.position.dx.clamp(0.0, 1.0), o.position.dy.clamp(0.0, ky));
    } else {
      final tan = g.tangentAt(o.t);
      var dt = (delta.dx * tan.dx + delta.dy * tan.dy) / math.max(g.length, 1e-6);
      if (o.spec.swipe == OspSwipe.forward && dt < 0) dt = 0;
      var t = o.t + dt;
      if (g.closed) {
        if (t >= 1) _reachEnd(i);
        t = t - t.floorToDouble();
      } else {
        t = t.clamp(0.0, 1.0);
        if (t >= 1 && o.t < 1) _reachEnd(i);
        if (t < 1) _atEnd.remove(i);
      }
      o.t = t;
      o.position = g.pointAt(t);
    }
    _updateAngle(o);
    _checkContacts();
    notifyListeners();
  }

  void dragEnd(int i) {
    if (!_alive(i)) return;
    final o = objects[i];
    if (!o.dragging) return;
    o.dragging = false;
    final g = o.spec.swipe == OspSwipe.free ? _geom(o) : null;
    if (g != null) {
      o.t = g.nearestT(o.position);
      o.target = g.pointAt(o.t);
    }
    _fire(OspTrigger.release, i, 0);
    notifyListeners();
  }

  /// 時間を [dt] 秒進める(呼び出し・戻りの動き)。動いているものがあれば true。
  bool tick(double dt) {
    var moving = false;
    for (final o in objects) {
      final to = o.target;
      if (to == null || o.dragging) continue;
      final next = Offset.lerp(o.position, to, math.min(1, dt * 8))!;
      if ((next - to).distance < 0.002) {
        o.position = to;
        o.target = null;
      } else {
        o.position = next;
        moving = true;
      }
      _updateAngle(o);
    }
    if (moving || objects.any((o) => o.target == null)) _checkContacts();
    notifyListeners();
    return moving;
  }

  bool _alive(int i) => i >= 0 && i < objects.length && objects[i].visible;

  void _reachEnd(int i) {
    if (_atEnd.add(i)) _fire(OspTrigger.pathEnd, i, 0);
  }

  void _updateAngle(OspObjectState o) {
    var a = o.spec.angleRadians;
    if (o.spec.followTangent && o.target == null) {
      if (_geom(o) case final g?) {
        final tan = g.tangentAt(o.t);
        a += math.atan2(tan.dy, tan.dx);
      }
    }
    o.angle = a;
  }

  void _checkContacts() {
    for (var a = 0; a < objects.length; a++) {
      for (var b = a + 1; b < objects.length; b++) {
        final oa = objects[a], ob = objects[b];
        final hit = oa.visible && ob.visible && (oa.position - ob.position).distance < oa.radius + ob.radius;
        if (hit) {
          if (_touching.add((a, b))) {
            _fire(OspTrigger.collide, a, b);
            _fire(OspTrigger.collide, b, a);
          }
        } else {
          _touching.remove((a, b));
        }
      }
      for (var c = 0; c < scene.controls.length; c++) {
        final o = objects[a];
        final hit = o.visible && controlActive[c] && (o.position - controlPosition(c)).distance < o.radius + scene.controls[c].radiusFraction;
        if (hit) {
          if (_touchingControl.add((a, c))) _fire(OspTrigger.touchControl, a, c);
        } else {
          _touchingControl.remove((a, c));
        }
      }
    }
  }

  void _fire(OspTrigger trigger, int a, int b) {
    for (var k = 0; k < scene.scripts.length; k++) {
      final s = scene.scripts[k];
      if (s.trigger != trigger) continue;
      if (trigger != OspTrigger.start && s.a != a) continue;
      if ((trigger == OspTrigger.collide || trigger == OspTrigger.touchControl) && s.b != b) continue;
      if (s.once && !_fired.add(k)) continue;
      log.add('${trigger.name}($a,$b)#$k');
      for (final act in s.actions) {
        _run(act);
      }
    }
  }

  void _run(OspAction act) {
    final x = act.args.isEmpty ? 0 : act.args[0];
    switch (act.op) {
      case OspOp.show:
        objects[x].visible = true;
      case OspOp.hide:
        objects[x]
          ..visible = false
          ..dragging = false;
      case OspOp.summon:
        final p = act.point!;
        objects[x]
          ..visible = true
          ..path = 0
          ..target = Offset(p.fx, p.fy * ky);
      case OspOp.setPath:
        final o = objects[x]..path = act.args[1];
        if (_geom(o) case final g?) {
          o.t = g.nearestT(o.position);
          o.target = g.pointAt(o.t);
        }
      case OspOp.controlOn || OspOp.controlOff:
        controlActive[x] = act.op == OspOp.controlOn;
      case OspOp.pathOn || OspOp.pathOff:
        pathActive[x - 1] = act.op == OspOp.pathOn;
        for (final o in objects) {
          if (o.path == x && act.op == OspOp.pathOn) {
            o.t = paths[x - 1].nearestT(o.position);
            o.target = paths[x - 1].pointAt(o.t);
          }
          _updateAngle(o);
        }
      case OspOp.openLink || OspOp.openSwing || OspOp.openThread || OspOp.vote || OspOp.play || OspOp.pause || OspOp.focus:
        onExternal?.call(act);
    }
  }
}
