import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show ActionDescriptor;
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../backend/orgate_client.dart' show centralBaseUrlProvider;
import '../../l10n/l10n.dart';
import '../compose/post_image_fow.dart' show capturePostTile, isPickablePost;
import '../home/post_row.dart';
import '../vc/astell_post_share.dart' show postWebUrl;

/// 他のアプリ(X など)へ共有する (D-603 / D-604)。OS の共有シートに、文面と、帯を付けた画像を渡す。
///
/// - 文面 (D-603): `{URL}\n{表示名} さんは{サービス名}を利用しています。\n「{本文}」`(本文が無い / プロフィールなら 3 行目なし)。
///   サービス名は SNS の種類(Misskey / Mastodon / Bluesky …、§5 Q3)。本文は長ければ [externalShareBodyMax] 文字で切る。
///   CW のある投稿は本文の代わりに CW を出す(ネタバレを外へ広げない)。
/// - 画像 (D-604): 投稿はタイムラインと同じ投稿タイル、プロフィールはプロフィールのタイル。既定で下に帯
///   (左に「Share by」+ RASQ の文字バナー、右に設定した Central の QR。白地に黒字、高さは幅の 12%・最小 96、QR は帯の高さの 80%、§5 Q2)。
///   帯を付けるかは共有の前に切り替えられ、最後に選んだものを次の既定にする。Central が未設定なら QR の欄は出さない。
/// - 限定公開(フォロワーのみ / 指名 / ダイレクト)の投稿は外へ共有しない(ノート画像の追加と同じ [isPickablePost]、§5 Q10)。
const externalShareFowId = 'fow.share.external';
const externalShareBodyMax = 100;

/// 共有シートへ渡す口(テストで差し替えて、渡した中身だけを確かめる)。
typedef ExternalSharer = Future<void> Function({required String text, Uint8List? png});

final externalSharerProvider = Provider<ExternalSharer>((ref) => ({required String text, Uint8List? png}) async {
      await SharePlus.instance.share(ShareParams(
        text: text,
        files: png == null ? null : [XFile.fromData(png, mimeType: 'image/png', name: 'rasq-share.png')],
      ));
    });

/// サービス名(SNS の種類)。
String externalServiceName(SnsKind kind) => switch (kind) {
      SnsKind.bluesky => 'Bluesky',
      SnsKind.misskey => 'Misskey',
      SnsKind.mastodon => 'Mastodon',
      SnsKind.mixi2 => 'mixi2',
      SnsKind.other => 'SNS',
    };

/// 共有の文面。[body] が空なら 3 行目を付けない。
String externalShareText({required Uri url, required String displayName, required String service, String? body}) {
  final lines = [url.toString(), appL10n.postShareExtUses(displayName, service)];
  var b = (body ?? '').trim();
  if (b.isNotEmpty) {
    final chars = b.characters;
    if (chars.length > externalShareBodyMax) b = '${chars.take(externalShareBodyMax)}…';
    lines.add(appL10n.postShareExtQuote(b));
  }
  return lines.join('\n');
}

/// 投稿を外へ共有してよいか(限定公開は出さない)。
bool canShareExternally(Post p) => isPickablePost(p);

/// 投稿の文面。
String externalPostShareText(Post p) {
  final cw = p.contentWarning?.trim() ?? '';
  return externalShareText(
    url: postWebUrl(p),
    displayName: p.author.displayName,
    service: externalServiceName(p.account.kind),
    body: cw.isNotEmpty ? '[CW] $cw' : p.body,
  );
}

/// プロフィールの文面(3 行目なし)。
String externalProfileShareText(UserProfile p) => externalShareText(
      url: p.profileUrl ?? Uri.https(p.summary.account.instance, '/@${p.summary.handle}'),
      displayName: p.summary.displayName,
      service: externalServiceName(p.summary.account.kind),
    );

/// QR に入れる Central の URL(オリジンだけ。API の路は外す)。未設定なら null。
Uri? shareQrUrl(Uri? central) => central == null ? null : Uri(scheme: central.scheme, host: central.host, port: central.hasPort ? central.port : null, path: '/');

/// 投稿を他のアプリで共有する FOW。見本は [PostShareCard](左に QR、アクションバーの右端に「Share by RASQ」、D-612)。
Future<void> showExternalPostShare(WidgetRef ref, Post post, {int column = 0}) {
  if (!canShareExternally(post)) return Future.value();
  final actions = ref.read(sessionForAccountProvider(post.account.key))?.actions ?? const <ActionDescriptor>[];
  return _showExternalShare(
    ref,
    column: column,
    text: externalPostShareText(post),
    preview: (qr) => PostShareCard(post: post, actions: actions, qr: qr),
  );
}

/// プロフィールを他のアプリで共有する FOW。見本は [ProfileShareCard](D-612)。
Future<void> showExternalProfileShare(WidgetRef ref, UserProfile profile, {int column = 0, bool avatarRounded = false}) => _showExternalShare(
      ref,
      column: column,
      text: externalProfileShareText(profile),
      preview: (qr) => ProfileShareCard(profile: profile, avatarRounded: avatarRounded, qr: qr),
    );

Future<void> _showExternalShare(WidgetRef ref, {required String text, required Widget Function(Uri? qr) preview, required int column}) async {
  final manager = ref.read(overlayManagerProvider);
  final spec = FowSpec(
    type: FowPanelType.widget,
    initialHeightFactor: 0.8,
    minHeightFactor: 0.4,
    maxHeightFactor: 0.95,
    dockAboveFooter: true,
    columnIndex: column,
    title: appL10n.postShareExtTitle,
    // 見出しの左にキャンセル、外を押しても閉じる (D-607)。
    cancelText: appL10n.postShareCancel,
    closeOnOutsideTap: true,
  );
  await manager.showFow<void>(
    id: externalShareFowId,
    spec: spec,
    semanticsLabel: appL10n.postShareExtTitle,
    builder: (ctx, handle) => ExternalShareBody(text: text, preview: preview, onDone: () => manager.close(externalShareFowId)),
  );
}

/// 共有の FOW の中身: 見本(この見た目のまま画像にする)・帯の切り替え(いまは外せない)・共有するボタン。
class ExternalShareBody extends ConsumerStatefulWidget {
  const ExternalShareBody({super.key, required this.text, required this.preview, required this.onDone});
  final String text;

  /// 見本。[Uri] = QR に入れる Central(未設定なら null)。
  final Widget Function(Uri? qr) preview;
  final VoidCallback onDone;

  @override
  ConsumerState<ExternalShareBody> createState() => _ExternalShareBodyState();
}

class _ExternalShareBodyState extends ConsumerState<ExternalShareBody> {
  final _boundary = GlobalKey(debugLabel: 'share.external.boundary');
  bool _busy = false;

  Future<void> _share({required bool withImage}) async {
    setState(() => _busy = true);
    try {
      final png = withImage ? await capturePostTile(_boundary) : null;
      await ref.read(externalSharerProvider)(text: widget.text, png: png);
      widget.onDone();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final qr = shareQrUrl(ref.watch(centralBaseUrlProvider));
    return ListView(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.page), children: [
      Text(widget.text, key: const ValueKey('share.external.text'), style: RasqTypography.bodySmall),
      const SizedBox(height: RasqSpacing.md),
      DecoratedBox(
        decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant)),
        child: AbsorbPointer(
          child: RepaintBoundary(
            key: _boundary,
            child: ColoredBox(color: scheme.surface, child: widget.preview(qr)),
          ),
        ),
      ),
      // 帯(QR と「Share by RASQ」)は、いまは外せない (D-612。将来はサブスクリプションで外せるようにする)。切り替えは押せない形で出しておく。
      SwitchListTile(
        key: const ValueKey('share.external.band'),
        contentPadding: EdgeInsets.zero,
        title: Text(context.l10n.postShareExtBand),
        subtitle: qr == null ? Text(context.l10n.postShareExtBandNoQr) : null,
        value: true,
        onChanged: null,
      ),
      const SizedBox(height: RasqSpacing.sm),
      Row(children: [
        Expanded(
          child: OutlinedButton(
            key: const ValueKey('share.external.textOnly'),
            onPressed: _busy ? null : () => _share(withImage: false),
            child: Text(context.l10n.postShareExtTextOnly),
          ),
        ),
        const SizedBox(width: RasqSpacing.sm),
        Expanded(
          child: FilledButton.icon(
            key: const ValueKey('share.external.share'),
            onPressed: _busy ? null : () => _share(withImage: true),
            icon: const Icon(Icons.ios_share, size: 18),
            label: Text(context.l10n.postShareExtShare),
          ),
        ),
      ]),
    ]);
  }
}

/// 「Share by 📡RASQ」の印 (D-612): 「Share by」+ RASQ の文字バナー(アンテナの印つき)。
/// [onWhite] = 白地の上(プロフィールの見本)。黒い字で、テーマに関わらず同じ見た目。
class ShareByMark extends StatelessWidget {
  const ShareByMark({super.key, this.onWhite = false});
  final bool onWhite;

  @override
  Widget build(BuildContext context) {
    final color = onWhite ? Colors.black : Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(key: const ValueKey('share.external.shareBy'), mainAxisSize: MainAxisSize.min, children: [
      Text('Share by', style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600)),
      const SizedBox(width: 2),
      // 文字バナーの絵は上下に余白が多いので、高さを大きめに取る(字は 11 くらい)。
      RasqLogo(height: 34, monochrome: onWhite ? false : null),
    ]);
  }
}

/// Central の QR(白地に黒、テーマに関わらず同じ見た目)。
class ShareQr extends StatelessWidget {
  const ShareQr({super.key, required this.url, this.size = 64});
  final Uri url;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('share.external.qr'),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4)),
        child: QrImageView(
          data: url.toString(),
          size: size,
          padding: EdgeInsets.zero,
          backgroundColor: Colors.white,
          eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
          dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
        ),
      );
}

/// 投稿の共有の画像 (D-612): タイムラインと同じ投稿タイルの左端に Central の QR をめり込ませ(投稿の中身は右へずらす)、
/// アクションバーも出す。アクションバーの共有のボタンは無くし、右端に「Share by 📡RASQ」(ボタンはその左に詰める)。
/// Central が未設定なら QR の欄は無し。アクションの無い投稿(セッションが無い)は、タイルの右下に「Share by」。
class PostShareCard extends StatelessWidget {
  const PostShareCard({super.key, required this.post, required this.actions, this.qr});
  final Post post;
  final List<ActionDescriptor> actions;
  final Uri? qr;

  @override
  Widget build(BuildContext context) => Row(key: const ValueKey('share.external.card'), crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (qr case final url?) Padding(padding: const EdgeInsets.only(left: RasqSpacing.sm, top: RasqSpacing.md), child: ShareQr(url: url)),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PostRow(post: post, actions: actions, onAction: (action, {args = const {}}) async {}, showReplyParent: false, compactQuote: true, showAllMedia: true, shareEnd: const ShareByMark()),
            if (actions.isEmpty) const Padding(padding: EdgeInsets.only(right: RasqSpacing.page, bottom: RasqSpacing.xs), child: Align(alignment: Alignment.centerRight, child: ShareByMark())),
          ]),
        ),
      ]);
}

/// プロフィールの共有の画像 (D-612): ヘッダーの画像の右に Central の QR、アイコンの横に名前と @ハンドル(白地に黒い字)、
/// 自己紹介とフォロー / フォロワーの数、左下に「Share by 📡RASQ」。場所・登録日・誕生日・リンクなどの項目は出さない。
class ProfileShareCard extends StatelessWidget {
  const ProfileShareCard({super.key, required this.profile, this.avatarRounded = false, this.qr});
  final UserProfile profile;
  final bool avatarRounded;
  final Uri? qr;

  static const double _bannerH = 120;
  static const double _avatar = 64;

  @override
  Widget build(BuildContext context) {
    final u = profile.summary;
    const ink = Colors.black;
    const sub = Color(0xFF5F6368);
    final banner = profile.bannerUrl;
    final bio = profile.description?.trim() ?? '';
    Widget count(int? n, String label) => n == null
        ? const SizedBox.shrink()
        : Row(mainAxisSize: MainAxisSize.min, children: [
            Text('$n', style: RasqTypography.displayName.copyWith(color: ink)),
            const SizedBox(width: 4),
            Text(label, style: RasqTypography.bodySmall.copyWith(color: sub)),
          ]);
    return ColoredBox(
      key: const ValueKey('share.external.profileCard'),
      color: Colors.white,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Stack(children: [
          SizedBox(
            height: _bannerH,
            width: double.infinity,
            child: banner == null || !rasqMediaAllowed(context, banner)
                ? const ColoredBox(color: Color(0xFFE8EAED))
                : Image(image: rasqMediaImage(context, banner), fit: BoxFit.cover, errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFE8EAED))),
          ),
          // ヘッダーの右に QR。
          if (qr case final url?) Positioned(right: RasqSpacing.md, top: (_bannerH - 80) / 2, child: ShareQr(url: url, size: 72)),
        ]),
        // アイコンの横に名前(白地)。
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.md, RasqSpacing.page, 0),
          child: Row(children: [
            RasqAvatar(imageUrl: u.avatarUrl, size: _avatar, fallbackLabel: u.displayName, rounded: avatarRounded),
            const SizedBox(width: RasqSpacing.md),
            Expanded(
              child: Column(key: const ValueKey('share.external.profileName'), crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(child: Text(u.displayName, style: RasqTypography.title.copyWith(color: ink), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  RasqVerifiedBadge(kind: u.verification, size: 18),
                ]),
                Row(children: [
                  Flexible(child: Text('@${u.handle}', style: RasqTypography.handle.copyWith(color: sub), maxLines: 1, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 4),
                  RasqSnsPill(account: u.account, showLabel: false, dotSize: 12),
                ]),
              ]),
            ),
          ]),
        ),
        if (bio.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
            child: Text(bio, style: RasqTypography.body.copyWith(color: ink), maxLines: 6, overflow: TextOverflow.ellipsis),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          child: Wrap(spacing: 16, children: [count(profile.followingCount, context.designL10n.designFollowing), count(profile.followersCount, context.designL10n.designFollowers)]),
        ),
        // 左下に「Share by 📡RASQ」。
        const Padding(
          padding: EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.xs),
          child: Align(alignment: Alignment.centerLeft, child: ShareByMark(onWhite: true)),
        ),
      ]),
    );
  }
}
