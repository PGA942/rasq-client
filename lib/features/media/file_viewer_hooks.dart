import 'package:flutter/widgets.dart';

/// 全画面のビューワーの中で、自分でスクロールするページ(CSV の表 / PDF、D-843 / D-844)がビューワーへ返す口。
/// 画像の拡大中の作法 (D-566 / D-753) に合わせて、**中のスクロールが端で止まっているのに同じ向きへ引いたぶん**だけを
/// ビューワーへ渡す: 横は前 / 次のメディアへ、縦は引っ張って閉じる。中で拡大している間はビューワーのページ送りと
/// 引っ張って閉じるを止める([onZoomed])。
class ViewerEdgeHooks {
  const ViewerEdgeHooks({required this.onHorizontal, required this.onVertical, required this.onEnd, required this.onZoomed});

  /// 横の端を越えて引いたぶん(指の動き、右へ +)。
  final void Function(double dx) onHorizontal;

  /// 縦の端を越えて引いたぶん(指の動き、下へ +)。
  final void Function(double dy) onVertical;

  /// 指を離した(スクロールが止まった)。
  final VoidCallback onEnd;

  /// 中で拡大している / いない。
  final ValueChanged<bool> onZoomed;
}

/// 中のスクロールの端の引っ張りを [hooks] へ渡す。中のスクロールは [ClampingScrollPhysics](端で止まる)にしておくこと
/// (iOS の跳ねるスクロールは端を越えても「越えた」と言わない)。
class ViewerEdgeListener extends StatelessWidget {
  const ViewerEdgeListener({super.key, required this.hooks, required this.child});
  final ViewerEdgeHooks? hooks;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final h = hooks;
    if (h == null) return child;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is OverscrollNotification && n.dragDetails != null) {
          // 指の動き = スクロールの向きの逆(下 / 右へ引くと、上 / 左の端を越える)。
          final move = -n.overscroll;
          if (n.metrics.axis == Axis.horizontal) {
            h.onHorizontal(move);
          } else {
            h.onVertical(move);
          }
        } else if (n is ScrollEndNotification) {
          h.onEnd();
        }
        return false;
      },
      child: child,
    );
  }
}
