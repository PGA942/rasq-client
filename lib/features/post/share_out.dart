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
import '../../app/rasq_open_link.dart';
import '../../backend/orgate_client.dart' show centralBaseUrlProvider;
import '../../l10n/l10n.dart';
import '../settings/settings_dsl.dart' show settingsAreaProvider;
import '../compose/post_image_fow.dart' show capturePostTile, isPickablePost;
import '../home/post_row.dart';
import '../vc/astell_post_share.dart' show postWebUrl;
import 'repost_policy.dart';

/// 他のアプリ(X など)へ共有する (D-603 / D-604)。OS の共有シートに、文面と、帯を付けた画像を渡す。
///
/// - 文面 (D-603): `{URL}\n{表示名} さんは{サービス名}を利用しています。\n「{本文}」`(本文が無い / プロフィールなら 3 行目なし)。
///   サービス名は SNS の種類(Misskey / Mastodon / Bluesky …、§5 Q3)。本文は長ければ [externalShareBodyMax] 文字で切る。
///   CW のある投稿は本文の代わりに CW を出す(ネタバレを外へ広げない)。
/// - 画像 (D-604): 投稿はタイムラインと同じ投稿タイル、プロフィールはプロフィールのタイル。既定で下に帯
///   (左に「Share by」+ RASQ の文字バナー、右に設定した Central の QR。白地に黒字、高さは幅の 12%・最小 96、QR は帯の高さの 80%、§5 Q2)。
///   帯を付けるかは共有の前に切り替えられ、最後に選んだものを次の既定にする。Central が未設定なら QR の欄は出さない。
/// - 文字だけで送るとき (D-646) の URL は RASQ の Web クライアントの共有リンク([RasqOpenTarget])。Central が未設定・
///   リンクに出来ない SNS(mixi2 など)は元の URL のまま。
/// - 投稿者のプロフィールか固定投稿に使用・転載禁止の表記があれば、画像付きでは出さない(確かめられないときも。文字だけは出せる、D-646)。
/// - 限定公開(フォロワーのみ / 指名 / ダイレクト)の投稿は外へ共有しない(ノート画像の追加と同じ [isPickablePost]、§5 Q10)。
const externalShareFowId = 'fow.share.external';
const externalShareBodyMax = 100;

/// 宣伝文の帯 (D-978) の切り替えを覚えておく設定の領域とキー(最後に選んだものが次の既定。初めは入れない)。
const externalShareArea = 'share.external';
const externalSharePromoKey = 'promoBand';

/// 帯に並べる「対応済みの SNS」= ロゴのある SNS(ログインの画面と同じ印、[RasqSnsMark])。
List<SnsKind> get sharePromoSns => [for (final k in SnsKind.values) if (RasqBrandAssets.snsLogo(k) != null) k];

/// 共有シートへ渡す口(テストで差し替えて、渡した中身だけを確かめる)。
typedef ExternalSharer = Future<void> Function({required String text, Uint8List? png, Rect? origin});

final externalSharerProvider = Provider<ExternalSharer>((ref) => ({required String text, Uint8List? png, Rect? origin}) async {
      await SharePlus.instance.share(ShareParams(
        text: text,
        sharePositionOrigin: origin,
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

/// 投稿の文面。[url] を渡せば 1 行目をそれに。
String externalPostShareText(Post p, {Uri? url}) {
  final cw = p.contentWarning?.trim() ?? '';
  return externalShareText(
    url: url ?? postWebUrl(p),
    displayName: p.author.displayName,
    service: externalServiceName(p.account.kind),
    body: cw.isNotEmpty ? '[CW] $cw' : p.body,
  );
}

/// プロフィールの文面(3 行目なし)。
String externalProfileShareText(UserProfile p, {Uri? url}) => externalShareText(
      url: url ?? p.profileUrl ?? Uri.https(p.summary.account.instance, '/@${p.summary.handle}'),
      displayName: p.summary.displayName,
      service: externalServiceName(p.summary.account.kind),
    );

/// QR に入れる Central の URL(オリジンだけ。API の路は外す)。未設定なら null。
Uri? shareQrUrl(Uri? central) => central == null ? null : Uri(scheme: central.scheme, host: central.host, port: central.hasPort ? central.port : null, path: '/');

/// 投稿の QR に入れる URL (D-741): その投稿の SNS のページ(RASQ の Central ではない)。
Uri postShareQrUrl(Post post) => postWebUrl(post);

/// プロフィールの QR に入れる URL (D-763、ユーザー指定 2026-11-29「一旦プロフィール共有の QR も URL 先をそのインスタンスの
/// URL に」): その人のプロフィールの SNS のページ(無ければ `https://<インスタンス>/@<ハンドル>`)。
Uri profileShareQrUrl(UserProfile p) => p.profileUrl ?? Uri.https(p.summary.account.instance, '/@${p.summary.handle}');

/// 投稿を他のアプリで共有する FOW。見本は [PostShareCard](左に QR、アクションバーの右端に「Share by RASQ」、D-612)。
Future<void> showExternalPostShare(WidgetRef ref, Post post, {int column = 0}) {
  if (!canShareExternally(post)) return Future.value();
  final actions = ref.read(sessionForAccountProvider(post.account.key))?.actions ?? const <ActionDescriptor>[];
  final policy = ref.read(repostPolicyProvider);
  return _showExternalShare(
    ref,
    column: column,
    text: externalPostShareText(post),
    textOnly: externalPostShareText(post, url: _webLink(ref, RasqOpenTarget.ofPost(post))),
    // 見本は引用元も写す(返信元は写さない)。
    check: () => policy.ofPost(post),
    // 投稿の QR は RASQ でなく、その投稿の SNS のページ (D-741、ユーザー指定 2026-11-27)。
    preview: (_) => PostShareCard(post: post, actions: actions, qr: postShareQrUrl(post)),
  );
}

/// 投稿に付いたメディアを他のアプリで共有する FOW (D-631、全画面表示の共有から)。見本は [MediaShareCard](メディア +
/// アカウントの情報のタイル + 「Share by 📡RASQ」だけ)。文面は投稿と同じ(URL は投稿)。
Future<void> showExternalMediaShare(WidgetRef ref, Post post, MediaItem media, {int column = 0}) {
  if (!canShareExternally(post)) return Future.value();
  final policy = ref.read(repostPolicyProvider);
  return _showExternalShare(
    ref,
    column: column,
    text: externalPostShareText(post),
    textOnly: externalPostShareText(post, url: _webLink(ref, RasqOpenTarget.ofPost(post))),
    check: () => policy.ofPost(post, authorOnly: true),
    preview: (_) => MediaShareCard(post: post, media: media),
  );
}

/// プロフィールを他のアプリで共有する FOW。見本は [ProfileShareCard](D-612)。
///
/// [viewer] = そのプロフィールを見ていたアカウント(転載禁止の確認に使う。null なら表示中のアカウント)。
/// [verdict] = 確かめた結果を呼ぶ側が持っているとき(RASQ アカウントのページ、D-894: SNS の人ではないので SNS には聞けない)。
///
/// [promo] = 宣伝文の帯の切り替えを出す(RASQ アカウントの共有、D-978)。
Future<void> showExternalProfileShare(WidgetRef ref, UserProfile profile, {AccountId? viewer, int column = 0, bool avatarRounded = false, RepostVerdict? verdict, bool promo = false}) {
  final policy = ref.read(repostPolicyProvider);
  final account = viewer ?? ref.read(currentAccountProvider);
  return _showExternalShare(
    ref,
    column: column,
    text: externalProfileShareText(profile),
    textOnly: externalProfileShareText(profile, url: _webLink(ref, RasqOpenTarget.ofUser(profile.summary))),
    check: () async => verdict ?? (account == null ? RepostVerdict.unknown : policy.ofUser(account, profile.summary)),
    // プロフィールの QR も RASQ でなく、その人のインスタンスのページ (D-763)。
    preview: (_) => ProfileShareCard(profile: profile, avatarRounded: avatarRounded, qr: profileShareQrUrl(profile)),
    promo: promo,
  );
}

/// 文字だけのときのリンク(作れなければ null = 元の URL)。
Uri? _webLink(WidgetRef ref, RasqOpenTarget? target) {
  final central = ref.read(centralBaseUrlProvider);
  return central == null ? null : target?.webUrl(central);
}

Future<void> _showExternalShare(
  WidgetRef ref, {
  required String text,
  required String textOnly,
  required Future<RepostVerdict> Function() check,
  required Widget Function(Uri? qr) preview,
  required int column,
  bool promo = false,
}) async {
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
    builder: (ctx, handle) => ExternalShareBody(text: text, textOnly: textOnly, check: check, preview: preview, promo: promo, onDone: () => manager.close(externalShareFowId)),
  );
}

/// 共有の FOW の中身: 見本(この見た目のまま画像にする)・帯の切り替え(いまは外せない)・共有するボタン。
class ExternalShareBody extends ConsumerStatefulWidget {
  const ExternalShareBody({super.key, required this.text, required this.preview, required this.onDone, this.textOnly, this.check, this.promo = false});
  final String text;

  /// 宣伝文の帯 (D-978) の切り替えを出すか(RASQ アカウントの共有だけ)。
  final bool promo;

  /// 文字だけで送るときの文面(D-646: URL が RASQ の Web クライアント)。null なら [text]。
  final String? textOnly;

  /// 画像付きで出してよいか (D-646)。null = 確かめることが無い。
  final Future<RepostVerdict> Function()? check;

  /// 見本。[Uri] = QR に入れる Central(未設定なら null)。
  final Widget Function(Uri? qr) preview;
  final VoidCallback onDone;

  @override
  ConsumerState<ExternalShareBody> createState() => _ExternalShareBodyState();
}

class _ExternalShareBodyState extends ConsumerState<ExternalShareBody> {
  final _boundary = GlobalKey(debugLabel: 'share.external.boundary');
  bool _busy = false;

  /// null = 確かめている。
  RepostVerdict? _verdict;

  @override
  void initState() {
    super.initState();
    if (widget.check == null) {
      _verdict = RepostVerdict.allowed;
    } else {
      unawaited(_check());
    }
  }

  Future<void> _check() async {
    RepostVerdict verdict;
    try {
      verdict = await widget.check!();
    } catch (e) {
      debugPrint('share check: $e');
      verdict = RepostVerdict.unknown;
    }
    if (mounted) setState(() => _verdict = verdict);
  }

  bool get _imageAllowed => _verdict == RepostVerdict.allowed;

  /// 宣伝文の帯を付けるか (D-978)。最後に選んだものを覚えておく。
  bool get _promoOn => widget.promo && (ref.watch(settingsAreaProvider(externalShareArea)).value?[externalSharePromoKey] == true);

  Future<void> _share({required bool withImage}) async {
    if (withImage && !_imageAllowed) return;
    setState(() => _busy = true);
    try {
      final png = withImage ? await capturePostTile(_boundary) : null;
      await ref.read(externalSharerProvider)(text: png == null ? (widget.textOnly ?? widget.text) : widget.text, png: png);
      widget.onDone();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final qr = shareQrUrl(ref.watch(centralBaseUrlProvider));
    final l10n = context.l10n;
    final note = RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant);
    final plain = widget.textOnly ?? widget.text;
    return ListView(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.page), children: [
      Text(_imageAllowed ? widget.text : plain, key: const ValueKey('share.external.text'), style: RasqTypography.bodySmall),
      if (_imageAllowed && plain != widget.text)
        Padding(
          padding: const EdgeInsets.only(top: RasqSpacing.xs),
          child: Text(l10n.postShareExtTextOnlyLink(plain.split('\n').first), key: const ValueKey('share.external.textOnlyLink'), style: note),
        ),
      const SizedBox(height: RasqSpacing.md),
      // 画像に出来ないときは見本も作らない (D-646)。
      if (_verdict == null)
        Padding(padding: const EdgeInsets.all(RasqSpacing.md), child: Text(l10n.postShareExtChecking, key: const ValueKey('share.external.checking'), style: note))
      else if (!_imageAllowed)
        Padding(
          key: const ValueKey('share.external.blocked'),
          padding: const EdgeInsets.symmetric(vertical: RasqSpacing.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_verdict == RepostVerdict.prohibited ? l10n.postShareExtProhibited : l10n.postShareExtUnknown, style: RasqTypography.bodySmall),
            if (_verdict == RepostVerdict.unknown)
              TextButton(
                key: const ValueKey('share.external.recheck'),
                onPressed: () {
                  setState(() => _verdict = null);
                  unawaited(_check());
                },
                child: Text(l10n.postShareExtRecheck),
              ),
          ]),
        )
      else
        DecoratedBox(
          decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant)),
          child: AbsorbPointer(
            child: RepaintBoundary(
              key: _boundary,
              child: ColoredBox(
                color: scheme.surface,
                child: _promoOn
                    ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [widget.preview(qr), const SharePromoBand()])
                    : widget.preview(qr),
              ),
            ),
          ),
        ),
      // 帯(QR と「Share by RASQ」)は、いまは外せない (D-612。将来はサブスクリプションで外せるようにする)。切り替えは押せない形で出しておく。
      if (_imageAllowed) SwitchListTile(
        key: const ValueKey('share.external.band'),
        contentPadding: EdgeInsets.zero,
        title: Text(context.l10n.postShareExtBand),
        subtitle: qr == null ? Text(context.l10n.postShareExtBandNoQr) : null,
        value: true,
        onChanged: null,
      ),
      if (_imageAllowed && widget.promo)
        SwitchListTile(
          key: const ValueKey('share.external.promo'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.postShareExtPromo),
          subtitle: Text(l10n.postShareExtPromoCaption),
          value: _promoOn,
          onChanged: _busy ? null : (v) => ref.read(settingsAreaProvider(externalShareArea).notifier).set(externalSharePromoKey, v),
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
            onPressed: _busy || !_imageAllowed ? null : () => _share(withImage: true),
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

/// 宣伝文の帯 (D-978、ユーザー指定 2026-12-18「帯に『{対応済みのSNSアイコン} ばらばらのSNSを、ひとつの広場に。』を追加」):
/// 共有の画像のいちばん下に、対応済みの SNS の印を並べ、その右に宣伝文。白地に黒い字で、テーマに関わらず同じ見た目。
class SharePromoBand extends StatelessWidget {
  const SharePromoBand({super.key});

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('share.external.promoBand'),
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.sm),
        child: Row(children: [
          for (final k in sharePromoSns)
            Padding(padding: const EdgeInsets.only(right: 4), child: RasqSnsMark(kind: k, size: 22)),
          const SizedBox(width: RasqSpacing.xs),
          Expanded(
            child: Text(
              context.l10n.postShareExtPromoText,
              key: const ValueKey('share.external.promoText'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.black, fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ]),
      );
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

/// 投稿の共有の画像 (D-612 → D-631): タイムラインと同じ投稿タイルで、Central の QR は**アイコンの下**(D-612 ではタイルの左端に
/// めり込ませていた)。アクションバーの共有のボタンは無くし、右端に「Share by 📡RASQ」(ボタンはその左に詰める)。
/// Central が未設定なら QR は無し。アクションの無い投稿(セッションが無い)は、タイルの右下に「Share by」。
class PostShareCard extends StatelessWidget {
  const PostShareCard({super.key, required this.post, required this.actions, this.qr});
  final Post post;
  final List<ActionDescriptor> actions;
  final Uri? qr;

  @override
  Widget build(BuildContext context) => Column(key: const ValueKey('share.external.card'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PostRow(
          post: post,
          actions: actions,
          onAction: (action, {args = const {}}) async {},
          showReplyParent: false,
          compactQuote: true,
          showAllMedia: true,
          shareEnd: const ShareByMark(),
          belowAvatar: qr == null ? null : ShareQr(url: qr!, size: postShareQrSize),
        ),
        if (actions.isEmpty) const Padding(padding: EdgeInsets.only(right: RasqSpacing.page, bottom: RasqSpacing.xs), child: Align(alignment: Alignment.centerRight, child: ShareByMark())),
      ]);
}

/// 投稿の画像の QR の大きさ(アイコンの列に収まる程度。白い縁 4 を足して 56)。
const double postShareQrSize = 48;

/// メディアの共有の画像 (D-631): メディアそのものの下に、アカウントの情報のタイル(アイコン・表示名・@ハンドル・SNS)と
/// 「Share by 📡RASQ」だけ(本文・アクションバー・QR は出さない)。
class MediaShareCard extends StatelessWidget {
  const MediaShareCard({super.key, required this.post, required this.media});
  final Post post;
  final MediaItem media;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final u = post.author;
    final url = media.type == MediaType.image ? media.url : (media.thumbnailUrl ?? media.url);
    final placeholder = ColoredBox(color: scheme.surfaceContainerHighest, child: const SizedBox(height: 200, child: Center(child: Icon(Icons.image_outlined, size: 40))));
    return Column(key: const ValueKey('share.external.mediaCard'), mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      !rasqMediaAllowed(context, url) ? placeholder : Image(image: rasqMediaImage(context, url), fit: BoxFit.fitWidth, errorBuilder: (_, _, _) => placeholder),
      Padding(
        key: const ValueKey('share.external.mediaAccount'),
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.sm, RasqSpacing.sm),
        child: Row(children: [
          RasqAvatar(imageUrl: u.avatarUrl, size: RasqSizes.avatarMd, fallbackLabel: u.displayName),
          const SizedBox(width: RasqSpacing.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Flexible(child: Text(u.displayName, style: RasqTypography.displayName, maxLines: 1, overflow: TextOverflow.ellipsis)),
                RasqVerifiedBadge(kind: u.verification, size: 16),
              ]),
              Row(children: [
                Flexible(child: Text('@${u.handle}', style: RasqTypography.handle.copyWith(color: scheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 4),
                RasqSnsPill(account: u.account, showLabel: false, dotSize: 12),
              ]),
            ]),
          ),
          const ShareByMark(),
        ]),
      ),
    ]);
  }
}

/// プロフィールの共有の画像 (D-612 → D-631): 低めのヘッダーの画像に、アイコンを半分めり込ませる(アイコンの中心 = ヘッダーの下端)。
/// Central の QR も同じ中心線に右端。アイコンの下に名前と @ハンドル(白地に黒い字)、自己紹介は 3 行まで。3 行目の右端に
/// 「Share by 📡RASQ」(はみ出す分は「…」)。フォロー / フォロワーの数の行・場所・登録日・誕生日・リンクなどは出さない。
class ProfileShareCard extends StatelessWidget {
  const ProfileShareCard({super.key, required this.profile, this.avatarRounded = false, this.qr});
  final UserProfile profile;
  final bool avatarRounded;
  final Uri? qr;

  static const double bannerHeight = 84;
  static const double avatarSize = 72;
  static const double qrSize = 64;
  static const int bioLines = 3;

  @override
  Widget build(BuildContext context) {
    final u = profile.summary;
    const ink = Colors.black;
    const sub = Color(0xFF5F6368);
    final banner = profile.bannerUrl;
    final bio = profile.description?.trim() ?? '';
    const qrBox = qrSize + 8; // ShareQr の白い縁
    // アイコン(白い縁 3 を足した大きさ)の、ヘッダーの下にはみ出す分。
    const avatarBox = avatarSize + 6;
    const below = avatarBox / 2;
    return ColoredBox(
      key: const ValueKey('share.external.profileCard'),
      color: Colors.white,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: bannerHeight + below,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: bannerHeight,
              child: banner == null || !rasqMediaAllowed(context, banner)
                  ? const ColoredBox(key: ValueKey('share.external.profileBanner'), color: Color(0xFFE8EAED))
                  : Image(key: const ValueKey('share.external.profileBanner'), image: rasqMediaImage(context, banner), fit: BoxFit.cover, errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFFE8EAED))),
            ),
            // アイコンを半分めり込ませる(白い縁で、ヘッダーとの境目を見せる)。
            Positioned(
              left: RasqSpacing.page,
              top: bannerHeight - avatarBox / 2,
              child: Container(
                key: const ValueKey('share.external.profileAvatar'),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(avatarRounded ? avatarBox * 0.2 : avatarBox)),
                child: RasqAvatar(imageUrl: u.avatarUrl, size: avatarSize, fallbackLabel: u.displayName, rounded: avatarRounded),
              ),
            ),
            // QR もアイコンと同じ中心線(ヘッダーの下端)に。
            if (qr case final url?) Positioned(right: RasqSpacing.page, top: bannerHeight - qrBox / 2, child: ShareQr(url: url, size: qrSize)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm + 3, RasqSpacing.page, 0),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.xs),
          child: ShareBioWithMark(text: bio, style: RasqTypography.body.copyWith(color: ink), maxLines: bioLines),
        ),
      ]),
    );
  }
}

/// 自己紹介 + 「Share by 📡RASQ」(D-631): [maxLines] 行まで。最後の行の右端に印を置き、その行の字ははみ出す分を「…」にする
/// (「{説明 3 行目}… Share by 📡RASQ」)。字が短ければ、印は字の次の行(字が無ければ 1 行)の右寄せ。
class ShareBioWithMark extends StatelessWidget {
  const ShareBioWithMark({super.key, required this.text, required this.style, this.maxLines = 3});
  final String text;
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const mark = ShareByMark(onWhite: true);
        if (text.isEmpty) return const Align(key: ValueKey('share.external.bio'), alignment: Alignment.centerRight, child: mark);
        // 最後の行より前の行まで(maxLines - 1 行)に入る分を、全部の幅で測って切り出す。
        final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: Directionality.of(context), textScaler: MediaQuery.textScalerOf(context), maxLines: maxLines - 1)
          ..layout(maxWidth: c.maxWidth);
        final lines = tp.computeLineMetrics();
        var head = text, rest = '';
        if (tp.didExceedMaxLines && lines.isNotEmpty) {
          final last = lines.last;
          final end = tp.getLineBoundary(tp.getPositionForOffset(Offset(c.maxWidth, last.baseline - last.ascent / 2))).end;
          head = text.substring(0, end).trimRight();
          rest = text.substring(end).replaceAll('\n', ' ').trimLeft();
        }
        tp.dispose();
        final headText = Text(head, style: style, maxLines: maxLines - 1, overflow: TextOverflow.clip);
        return Column(key: const ValueKey('share.external.bio'), crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          if (rest.isEmpty) ...[
            // 全部が前の行までに入る: 印は次の行の右寄せ(字の行の幅は変えない)。
            headText,
            const Align(alignment: Alignment.centerRight, child: mark),
          ] else ...[
            headText,
            Row(children: [
              Expanded(child: Text(rest, key: const ValueKey('share.external.bioLast'), style: style, maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: RasqSpacing.sm),
              mark,
            ]),
          ],
        ]);
      });
}
