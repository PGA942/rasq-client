import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../backend/orgate_client.dart' show centralBaseUrlProvider;
import '../../l10n/l10n.dart';
import '../compose/post_image_fow.dart' show capturePostTile, isPickablePost;
import '../home/post_row.dart';
import '../settings/settings_dsl.dart';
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
const shareSettingsArea = 'share.v1';
const _bandKey = 'band';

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

/// 帯の高さ(画像の幅の 12%、最小 96)。
double shareBandHeight(double width) => math.max(96, width * 0.12);

/// QR に入れる Central の URL(オリジンだけ。API の路は外す)。未設定なら null。
Uri? shareQrUrl(Uri? central) => central == null ? null : Uri(scheme: central.scheme, host: central.host, port: central.hasPort ? central.port : null, path: '/');

/// 投稿を他のアプリで共有する FOW。
Future<void> showExternalPostShare(WidgetRef ref, Post post, {int column = 0}) {
  if (!canShareExternally(post)) return Future.value();
  return _showExternalShare(
    ref,
    column: column,
    text: externalPostShareText(post),
    preview: PostRow(post: post, actions: const [], onAction: (action, {args = const {}}) async {}, showReplyParent: false, compactQuote: true, showAllMedia: true),
  );
}

/// プロフィールを他のアプリで共有する FOW。
Future<void> showExternalProfileShare(WidgetRef ref, UserProfile profile, {int column = 0, bool avatarRounded = false}) => _showExternalShare(
      ref,
      column: column,
      text: externalProfileShareText(profile),
      preview: RasqUserTileLarge(profile: profile, avatarRounded: avatarRounded),
    );

Future<void> _showExternalShare(WidgetRef ref, {required String text, required Widget preview, required int column}) async {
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

/// 共有の FOW の中身: 見本(この見た目のまま画像にする)・帯の切り替え・共有するボタン。
class ExternalShareBody extends ConsumerStatefulWidget {
  const ExternalShareBody({super.key, required this.text, required this.preview, required this.onDone});
  final String text;
  final Widget preview;
  final VoidCallback onDone;

  @override
  ConsumerState<ExternalShareBody> createState() => _ExternalShareBodyState();
}

class _ExternalShareBodyState extends ConsumerState<ExternalShareBody> {
  final _boundary = GlobalKey(debugLabel: 'share.external.boundary');
  bool _busy = false;

  bool get _band => ref.watch(settingsAreaProvider(shareSettingsArea)).value?[_bandKey] as bool? ?? true;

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
    final band = _band;
    return ListView(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.page), children: [
      Text(widget.text, key: const ValueKey('share.external.text'), style: RasqTypography.bodySmall),
      const SizedBox(height: RasqSpacing.md),
      DecoratedBox(
        decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant)),
        child: AbsorbPointer(
          child: RepaintBoundary(
            key: _boundary,
            child: ColoredBox(
              color: scheme.surface,
              child: LayoutBuilder(builder: (context, c) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    widget.preview,
                    if (band) ShareBand(width: c.maxWidth, qr: qr),
                  ])),
            ),
          ),
        ),
      ),
      SwitchListTile(
        key: const ValueKey('share.external.band'),
        contentPadding: EdgeInsets.zero,
        title: Text(context.l10n.postShareExtBand),
        subtitle: qr == null ? Text(context.l10n.postShareExtBandNoQr) : null,
        value: band,
        onChanged: (v) => ref.read(settingsAreaProvider(shareSettingsArea).notifier).set(_bandKey, v),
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

/// 画像の下の帯: 左に「Share by」+ RASQ の文字バナー、右に Central の QR(白地に黒字。テーマに関わらず同じ見た目)。
class ShareBand extends StatelessWidget {
  const ShareBand({super.key, required this.width, this.qr});
  final double width;
  final Uri? qr;

  @override
  Widget build(BuildContext context) {
    final h = shareBandHeight(width);
    return Container(
      key: const ValueKey('share.external.bandView'),
      height: h,
      color: Colors.white,
      padding: EdgeInsets.symmetric(horizontal: h * 0.18),
      child: Row(children: [
        Text('Share by', style: TextStyle(color: Colors.black, fontSize: h * 0.16, fontWeight: FontWeight.w600)),
        SizedBox(width: h * 0.1),
        RasqLogo(height: h * 0.55, monochrome: false),
        const Spacer(),
        if (qr != null)
          QrImageView(
            key: const ValueKey('share.external.qr'),
            data: qr.toString(),
            size: h * 0.8,
            padding: EdgeInsets.zero,
            backgroundColor: Colors.white,
            eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
            dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: Colors.black),
          ),
      ]),
    );
  }
}
