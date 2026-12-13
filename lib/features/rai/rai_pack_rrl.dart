import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rrl_core/rrl_core.dart';
import 'package:rrl_renderer/rrl_renderer.dart';

import 'rai_mascot_3d.dart';
import 'rai_pack.dart';

/// パックの RRL の物 (D-916): 画面の RAi の位置([RaiMascot3dController.screenPos])と見かけの大きさ([RaiMascot3dController.sizePx])に
/// 合わせて置く。RRL はパックの中のデータなので、画像は端末の中(`data:`)だけ読む(外へ通信しない)。
class RaiPackRrlLayer extends StatelessWidget {
  const RaiPackRrlLayer({super.key, required this.packId, required this.objects, required this.controller});
  final String packId;
  final List<RaiPackObject> objects;
  final RaiMascot3dController controller;

  @override
  Widget build(BuildContext context) {
    final host = RrlHost(instanceScope: 'host:rai.pack:$packId', scope: RrlScope(const {}), mediaPolicy: RasqMediaPolicy.localOnly);
    final nodes = <(RaiPackObject, RrlNode)>[];
    for (final o in objects) {
      try {
        nodes.add((o, RrlNode.fromJson(o.rrl!).sanitizeTags()));
      } catch (e) {
        debugPrint('RAi pack rrl: $e');
      }
    }
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final unit = controller.sizePx * 1.25; // RAi の見かけの高さ
        final c = controller.screenPos;
        return Opacity(
          opacity: controller.opacity.clamp(0.0, 1.0),
          child: Stack(children: [
            for (final (o, n) in nodes)
              Positioned(
                left: c.dx + o.position[0] * unit - o.box[0] * unit / 2,
                top: c.dy + o.position[1] * unit - o.box[1] * unit / 2,
                width: o.box[0] * unit,
                height: o.box[1] * unit,
                child: RrlRenderer(node: n, host: host),
              ),
          ]),
        );
      },
    );
  }
}
