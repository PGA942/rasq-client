import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show BackButton, CloseButton;
import 'package:flutter/widgets.dart';
import 'package:is_app_windowed/is_app_windowed.dart';

/// iPadOS のウィンドウのボタン(左上の 🚥、D-909)。アプリがウィンドウで開いているとき([IsAppWindowed])、左上に重なる
/// アイコン / 入力欄をずらす。
///
/// [IsAppWindowed] は「画面と窓の大きさが違う」で決めるので、Mac / Windows / Web では常に窓に見える。iPad(iOS)だけで使う。
abstract final class RasqWindowControls {
  /// 🚥 の幅(3 つの丸 + 余白、論理ピクセル)。
  static const double width = 78;

  /// 🚥 の高さの目安(窓の上端から)。
  static const double height = 44;

  /// テスト用: iOS かどうかの判定を差し替える。
  @visibleForTesting
  static bool? debugIsIos;

  static bool get _isIos => debugIsIos ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);

  /// いま 🚥 を避ける必要があるか。
  static bool active(BuildContext context) => _isIos && (IsAppWindowed.maybeOf(context) ?? false);
}

/// 窓の判定を下に配る(アプリの一番上に置く)。iOS 以外では何もしない(常に「窓ではない」)。
class RasqWindowControlsScope extends StatelessWidget {
  const RasqWindowControlsScope({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => RasqWindowControls._isIos ? IsAppWindowedProvider(child: child) : child;
}

/// 中身が窓の左上(🚥 の範囲)に重なるときだけ、右(または下)へずらす (D-909)。
///
/// 位置は描いたあとに測る(同じ部品でも、カラムの左端にあるかどうかで要る / 要らないが変わる)。
class AvoidWindowControls extends StatefulWidget {
  const AvoidWindowControls({super.key, required this.child, this.axis = Axis.horizontal, this.enabled = true});
  final Widget child;

  /// horizontal = 右へずらす(ヘッダーの左のアイコン、上付きのコンポーザー)。vertical = 下へ(レールの一番上のアイコン)。
  final Axis axis;
  final bool enabled;

  @override
  State<AvoidWindowControls> createState() => _AvoidWindowControlsState();
}

class _AvoidWindowControlsState extends State<AvoidWindowControls> {
  bool _overlaps = false;

  void _measure() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    // ずらす前の位置で比べる(ずらしたあとは、ずらした分を引いて戻す)。
    final at = box.localToGlobal(Offset.zero);
    final shift = _overlaps ? RasqWindowControls.width : 0.0;
    final origin = widget.axis == Axis.horizontal ? Offset(at.dx - shift, at.dy) : Offset(at.dx, at.dy - (_overlaps ? RasqWindowControls.height : 0.0));
    final overlaps = origin.dx < RasqWindowControls.width && origin.dy < RasqWindowControls.height;
    if (overlaps != _overlaps) setState(() => _overlaps = overlaps);
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && RasqWindowControls.active(context);
    if (!active) {
      _overlaps = false;
      return widget.child;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    if (!_overlaps) return widget.child;
    return Padding(
      key: const ValueKey('windowControls.avoid'),
      padding: widget.axis == Axis.horizontal ? const EdgeInsets.only(left: RasqWindowControls.width) : const EdgeInsets.only(top: RasqWindowControls.height),
      child: widget.child,
    );
  }
}

/// AppBar の `leadingWidth` (D-965): 🚥 を避けて右へずらすときは、そのぶん広げる(`leading` は [AvoidWindowControls] で包む)。
double? windowAwareLeadingWidth(BuildContext context) => RasqWindowControls.active(context) ? 56 + RasqWindowControls.width : null;

/// 自動で出る AppBar の < (D-970): `leading` を書いていない AppBar は、窓のときだけ同じ < を [AvoidWindowControls] で包んで渡す
/// (窓でなければ null = いつもどおり AppBar が決める)。`leadingWidth` は [windowAwareLeadingWidth]。
Widget? windowAwareImpliedLeading(BuildContext context) {
  if (!RasqWindowControls.active(context)) return null;
  final route = ModalRoute.of(context);
  if (!(route?.impliesAppBarDismissal ?? false)) return null;
  final close = route is PageRoute && route.fullscreenDialog;
  return AvoidWindowControls(child: close ? const CloseButton() : const BackButton());
}
