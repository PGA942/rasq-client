import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';

import 'astell_models.dart';
import 'astell_stream.dart';
import '../../shell/window_controls.dart';

/// 共有メディアの全画面表示 (D-145 / D-149)。黒背景 + 画像(動画は ▶ の静止画)。
/// ホストの配信 / ピアの画面共有は LiveKit の映像 (D-317、[liveIdentity])、届くまでは静止画。
/// インターフェースは**全画面表示プラグイン**(メディアビューワー D-004 ③)の口 — 加工(クロップ等)はしない。
/// 下段 = プラグイン / 保存 / 共有。
class AstellMediaViewer extends StatelessWidget {
  const AstellMediaViewer({super.key, required this.share, this.liveIdentity, this.liveScreen = false});
  final AstellShare share;

  /// LiveKit の映像を出す人(RASQ アカウントの id)。null なら静止画だけ。
  final String? liveIdentity;

  /// 画面共有の映像か(偽ならカメラ)。
  final bool liveScreen;

  static Future<void> open(BuildContext context, AstellShare share, {String? liveIdentity, bool liveScreen = false}) => Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => AstellMediaViewer(share: share, liveIdentity: liveIdentity, liveScreen: liveScreen)));

  @override
  Widget build(BuildContext context) {
    final url = share.thumbnailUrl ?? share.url;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        leadingWidth: windowAwareLeadingWidth(context), leading: windowAwareImpliedLeading(context), 
        title: Text(share.headline, style: RasqTypography.title.copyWith(color: Colors.white), maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [RasqIconButton(icon: Icons.more_horiz, color: Colors.white, tooltip: context.l10n.vcMenuTooltip, onPressed: () {})],
      ),
      body: Column(children: [
        Expanded(
          child: Builder(builder: (context) {
            final still = Center(
              child: Stack(alignment: Alignment.center, children: [
                if (url != null)
                  InteractiveViewer(
                    child: Image.network(webHtmlElementStrategy: rasqWebImageStrategy, url.toString(), fit: BoxFit.contain, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, size: 64, color: Colors.white54)),
                  )
                else
                  const Icon(Icons.insert_drive_file_outlined, size: 64, color: Colors.white54),
                if (share.isVideo) const Icon(Icons.play_circle_fill, size: 72, color: Colors.white70),
              ]),
            );
            final who = liveIdentity;
            return who == null ? still : AstellLiveVideo(identity: who, screen: liveScreen, fallback: still);
          }),
        ),
        // 下段: 全画面表示プラグインの並び(左 = プラグインのスロット、右 = 保存 / 共有)。
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm, vertical: RasqSpacing.xs),
            child: Row(children: [
              RasqIconButton(icon: Icons.extension_outlined, color: Colors.white54, tooltip: context.l10n.vcViewerPluginsTooltip, onPressed: null),
              const Spacer(),
              Text(context.l10n.vcViewerSharedBy(share.authorName), style: RasqTypography.caption.copyWith(color: Colors.white70)),
              const Spacer(),
              RasqIconButton(icon: Icons.download_outlined, color: Colors.white, tooltip: context.l10n.vcViewerSave, onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.vcViewerSaveNotYet)))),
              RasqIconButton(icon: Icons.ios_share, color: Colors.white, tooltip: context.l10n.vcViewerShare, onPressed: () => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.vcViewerShareNotYet)))),
            ]),
          ),
        ),
      ]),
    );
  }
}
