import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;

import '../../backend/rasq_account_page_api.dart';
import '../../l10n/l10n.dart';
import '../../session/session_providers.dart' show usableSessionsProvider;
import 'header_hint/header_hint_codec.dart' show HeaderHint;
import 'header_hint/header_hint_reader.dart' show headerHintProvider;
import '../web/tile_link.dart';
import 'account_preview_fow.dart' show webLinksInProfile;
import 'public_page_meta.dart';
import 'rasq_account_page_screen.dart' show RasqSnsTileChip;
import 'sns_tile_metadata.dart' show watchServerHomeMeta;

/// SNS のプロフィールに出す「アカウント」欄 (D-312 → D-775)。
///
/// 見ている SNS アカウントを、公開ページに出している RASQ アカウントがあれば(本人が「SNS のプロフィールにも、
/// つないだアカウントを出す」を切っていなければ)、その RASQ アカウント(タップでアカウントページ)と、ほかにつないでいる
/// アカウントを並べる。見ているアカウント自身と、自己紹介に書いてあるアカウントは重ねて出さない。
///
/// **追加情報のアカウントも同じ並びに** (D-775、ユーザー指定 2026-11-30「SNS アカウントから RASQ アカウントに遷移するボタンの、
/// 通常アカウントへの遷移ボタンとのデザイン統合 & SNS アカウントが追加情報に書かれている場合に RASQ アカウントと同じ欄に表示」):
/// RASQ アカウントも、ほかの SNS のアカウントと同じチップ(名前 + サーバーの印 + サーバーの名前)にし、追加情報(fields・URL)に
/// 書いてある SNS のアカウントを後ろに足す(RASQ が無くても出す)。
///
/// **ヘッダーに手がかりがあれば by-sns を呼ばない** (D-591): ヘッダーの上の縁に、この SNS アカウントのために書いた RASQ の
/// ハンドルが読めたら、そのハンドルのチップだけを出す(名前・アイコンは取りに行かない。誰のページを見たかを Central へ
/// 送らない)。確かめるのは、押してアカウントページを開いたとき([RasqAccountPageScreen.fromSns])。ヘッダーが無い / 読めない /
/// ほかの人のために書いたもの(写したヘッダー)なら、今まで通り by-sns で引く。読み終わるまでは RASQ の分は出さず、by-sns も呼ばない。
class RasqLinksOnSnsProfile extends ConsumerWidget {
  const RasqLinksOnSnsProfile({super.key, required this.profile});
  final UserProfile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = profile.summary.account.key;
    final viewingAccount = profile.summary.account;
    Widget? rasq;
    RasqSnsOwner? linkedOwner;
    // ヘッダーから読んだ RASQ アカウント (D-591): 欄の印を分ける(by-sns を呼んでいないことを確かめる口)。
    var fromHeader = false;
    if (ref.watch(rasqAccountPageApiProvider) != null) {
      final banner = profile.bannerUrl;
      HeaderHint? hint;
      var waiting = false;
      if (banner != null) {
        final h = ref.watch(headerHintProvider(banner.toString()));
        waiting = h.isLoading;
        if (h.value case final v? when v.writtenFor(key)) hint = v;
      }
      if (hint != null) {
        fromHeader = true;
        rasq = _RasqChip(key: const ValueKey('snsProfile.rasq.header.open'), label: '@${hint.handle}', subtitle: context.l10n.headerHintFromHeader, link: TileLink.rasqAccount(ref, hint.handle, fromSns: key));
      } else if (!waiting) {
        final owner = ref.watch(rasqSnsOwnerProvider(key)).value;
        if (owner != null) {
          final a = owner.account;
          // 見ている SNS アカウントを、この RASQ アカウントが持ち主として確かめているか (D-313)。
          final viewingKey = key.toLowerCase();
          final viewing = owner.snsAccounts.where((t) => t.key.toLowerCase() == viewingKey).firstOrNull;
          rasq = _RasqChip(
            key: const ValueKey('snsProfile.rasq.open'),
            label: a.label,
            handle: a.handle,
            verifiedLabel: viewing != null && viewing.verified ? context.l10n.profilePageViewingVerified(viewing.verifiedLabel) : null,
            link: TileLink.rasqAccount(ref, a.handle),
          );
          linkedOwner = owner;
        }
      }
    }
    // アイコンの長押しのプレビューと同じ並び (D-795): つないでいるアカウント、自己紹介・追加情報・URL 欄のアカウント、
    // OGP に名前と画像がある URL(Pixiv など)。
    final tiles = profileAccountTiles(profile, owner: linkedOwner, viewing: viewingAccount, kindOf: snsKindOfHost(ref.watch(usableSessionsProvider)));
    final webs = [
      for (final u in webLinksInProfile(profile, viewing: viewingAccount))
        if (ref.watch(publicPageMetaProvider(u)).value case final m? when m.title != null && m.image != null) (url: u, meta: m),
    ];
    if (rasq == null && tiles.isEmpty && webs.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      key: ValueKey(fromHeader ? 'snsProfile.rasq.header' : 'snsProfile.rasq'),
      padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(rasq != null ? context.l10n.profilePageRasqAccount : context.l10n.profilePageAccounts, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: RasqSpacing.xs),
        SizedBox(
          height: 40,
          child: ListView.separated(
            key: const ValueKey('snsProfile.rasq.tiles'),
            scrollDirection: Axis.horizontal,
            itemCount: tiles.length + webs.length + (rasq == null ? 0 : 1),
            separatorBuilder: (_, _) => const SizedBox(width: RasqSpacing.sm),
            itemBuilder: (_, i) {
              if (rasq != null && i == 0) return rasq;
              var j = i - (rasq == null ? 0 : 1);
              if (j < tiles.length) {
                final t = tiles[j];
                final link = TileLink.account(t);
                return RasqSnsTileChip(tile: t, onTap: () => link.open(context), onLongPress: (anchor) => link.choose(anchor));
              }
              j -= tiles.length;
              final w = webs[j];
              return _WebChip(url: w.url, meta: w.meta);
            },
          ),
        ),
      ]),
    );
  }
}

/// ホスト → SNS の種類 (D-775): そのサーバーにログインしていればその種類、無ければ `fediverse`(押すとブラウザで開く)。
String Function(String host) snsKindOfHost(Iterable<AccountSession> sessions) => (host) =>
    sessions.where((s) => s.account.instance.toLowerCase() == host.toLowerCase()).firstOrNull?.account.kind.name ?? 'fediverse';

/// プロフィールに並べる SNS のアカウント (D-795、ユーザー指定 2026-12-05「ユーザーページ内のアカウント欄も、FOW 内のアカウントと
/// 同じ個数出現するように」): アイコンの長押しのプレビュー(D-789)とユーザーページの「アカウント」欄で同じもの。
/// [owner] = この SNS アカウントをつないでいる RASQ アカウント(そのほかのアカウントを先に。見ているアカウント自身は除く)、
/// 後ろに自己紹介・追加情報・URL 欄に書いてあるアカウント。前のユーザーページは自己紹介に書いてあるものを省いていた (D-312) が、
/// プレビューと数を揃えるため省かない。
List<RasqSnsTile> profileAccountTiles(UserProfile? p, {RasqSnsOwner? owner, required AccountId viewing, String Function(String host)? kindOf}) {
  final written = p == null
      ? const <RasqSnsTile>[]
      : snsTilesInText(
          [p.description ?? '', for (final f in p.fields) '${f.name} ${f.value}', if (p.url != null) p.url.toString()],
          viewing: viewing,
          kindOf: kindOf,
        );
  final linked = owner == null
      ? const <RasqSnsTile>[]
      : [
          for (final t in owner.snsAccounts)
            if (!(t.instance.toLowerCase() == viewing.instance.toLowerCase() && t.handle.toLowerCase() == viewing.handle.toLowerCase())) t,
        ];
  return mergeSnsTiles(linked, written);
}

/// OGP に名前と画像がある URL のチップ (D-795): アイコン(`og:image`)+ 名前(`og:title`)+ サイトの印と名前。
/// 押すとリンクと同じ開き方、長押しで開き方の FOW(プレビューのカードと同じ)。
class _WebChip extends ConsumerWidget {
  const _WebChip({required this.url, required this.meta});
  final Uri url;
  final PublicPageMeta meta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final host = url.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
    final icon = meta.icon ?? watchServerHomeMeta(ref, url.host)?.icon;
    final link = TileLink.preview(url);
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: scheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Builder(builder: (anchor) => InkWell(
        key: ValueKey('snsProfile.web.$url'),
        onTap: () => link.open(context),
        onLongPress: () => link.choose(anchor),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            RasqAvatar(imageUrl: meta.image, size: 22, fallbackLabel: meta.title!),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(meta.title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 8),
            if (icon != null)
              ClipRRect(borderRadius: BorderRadius.circular(4), child: Image.network(webHtmlElementStrategy: rasqWebImageStrategy, icon.toString(), width: 18, height: 18, fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(Icons.public, size: 16, color: scheme.onSurfaceVariant)))
            else
              Icon(Icons.public, size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(meta.siteName ?? host, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
          ]),
        ),
      )),
    );
  }
}

/// RASQ でつないだものを先に、追加情報などから読んだものを後ろに(同じサーバー・ハンドルは 1 つ、RASQ の方が名前とアイコンを持つ)。
List<RasqSnsTile> mergeSnsTiles(List<RasqSnsTile> linked, List<RasqSnsTile> written) {
  String id(RasqSnsTile t) => '${t.instance.toLowerCase()}:${t.handle.toLowerCase()}';
  final have = {for (final t in linked) id(t)};
  return [...linked, for (final t in written) if (!have.contains(id(t))) t];
}

/// RASQ アカウントのチップ (D-775): ほかの SNS のアカウントのチップ([RasqSnsTileChip])と同じ形(名前 + 印 + 「RASQ」)。
class _RasqChip extends StatelessWidget {
  const _RasqChip({super.key, required this.label, this.handle, this.subtitle, this.verifiedLabel, required this.link});
  final String label;
  final String? handle;
  final String? subtitle;
  final String? verifiedLabel;
  final TileLink link;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chip = Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: scheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Builder(builder: (anchor) => InkWell(
        onTap: () => link.open(context),
        onLongPress: () => link.choose(anchor),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(width: 8),
            const RasqBrandIcon(size: 16),
            const SizedBox(width: 4),
            Text(subtitle ?? 'RASQ', style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
            if (verifiedLabel != null) ...[
              const SizedBox(width: 4),
              Tooltip(message: verifiedLabel!, child: Icon(Icons.verified, key: const ValueKey('snsProfile.rasq.verified'), size: 14, color: scheme.primary, semanticLabel: context.l10n.profilePageVerifiedSemantics)),
            ],
          ]),
        ),
      )),
    );
    return handle == null ? chip : Tooltip(message: '@$handle', child: chip);
  }
}
