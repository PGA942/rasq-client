import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show AccountSession;
import 'package:share_plus/share_plus.dart';

import '../../app/providers.dart';
import '../../app/router.dart' show routerProvider;
import '../../l10n/l10n.dart';
import '../../shell/third_column.dart' show fowColumnOf;
import '../compose/compose_providers.dart' show customEmojisProvider;
import '../compose/compose_target.dart' show ComposeNormal;
import '../compose/composer_sheet.dart' show showComposerWith;
import '../compose/emoji_presets.dart' show quickEmojisProvider, quickEmojisSettingsKey, emojiShortName;
import '../home/reaction_history.dart' show reactionSettingsArea;
import '../post/open_link.dart' show externalUrlLauncherProvider;
import '../settings/settings_dsl.dart' show settingsAreaProvider;
import 'tile_link.dart';

/// 本文の絵文字 / コード / リンクと、リンクのタイル・OGP のカードの長押しのメニュー (D-917)。フッター付きの FOW で、
/// 「引用(Markdown で投稿の FOW へ)/ 内容をコピー / 既定の絵文字に追加 / 絵文字の詳細を表示 / アカウントを選んでアクセス /
/// アプリ内ブラウザで開く / Web ブラウザで開く / 共有」のうち、その物で使えるものだけ出す。
///
/// リンクのタイル(プロフィール・OGP のカード、D-788〜D-790)も同じメニュー([TileLink.choose])。
const contentMenuFowId = 'tileLink.destinations';

/// メニューの FOW の最大幅 (D-955、ユーザー指定 2026-12-17「リンク FOW をフッターから出現する & 幅を小さくする」)。
/// 押した所につながった形をやめ、フッターの上から出す(広い画面ではこの幅で真ん中)。
const contentMenuMaxWidth = 400.0;

/// 共有の口(テストで差し替える)。
final contentShareProvider = Provider<Future<void> Function(String text)>((ref) => (text) async {
      await SharePlus.instance.share(ShareParams(text: text));
    });

/// カスタム絵文字の名前(`name@host` の host を落とす)。
String _emojiName(String shortcode) => shortcode.split('@').first;

/// 絵文字のサーバー(`name@host` の host、無ければ画像の host)。
String? _emojiHost(RasqEmojiTarget t) {
  final at = t.shortcode.indexOf('@');
  if (at >= 0 && at + 1 < t.shortcode.length) return t.shortcode.substring(at + 1);
  return t.url?.host;
}

/// コピー / 共有する文字。
String? contentMenuText(RasqContentTarget? t, {Uri? url}) => switch (t) {
      RasqEmojiTarget() => ':${_emojiName(t.shortcode)}:',
      RasqUnicodeEmojiTarget() => t.emoji,
      RasqCodeTarget() => t.code,
      RasqLinkTarget() => t.url.toString(),
      null => url?.toString(),
    };

/// 引用(Markdown)。リンクは文字が URL と違えば `[文字](URL)`。
String? contentMenuQuote(RasqContentTarget? t, {Uri? url}) => switch (t) {
      RasqCodeTarget(:final code) when code.contains('\n') => '```\n$code\n```',
      RasqCodeTarget(:final code) => '`${code.replaceAll('`', 'ˋ')}`',
      RasqLinkTarget(:final url, :final text) when text.trim().isNotEmpty && text.trim() != url.toString() && !url.toString().endsWith(text.trim()) =>
        '[${text.replaceAll(']', '\\]')}](${url.toString().replaceAll(')', '%29')})',
      _ => contentMenuText(t, url: url),
    };

/// 本文の中の長押し (D-917)。[RasqContentMenuScope] から呼ぶ。
Future<void> showContentMenu(BuildContext context, RasqContentTarget target, Rect anchor) async {
  if (target is RasqLinkTarget) {
    return TileLink.preview(target.url).choose(context, anchorRect: anchor, target: target);
  }
  final container = ProviderScope.containerOf(context, listen: false);
  final l = context.l10n;
  await container.read(overlayManagerProvider).showFow<void>(
        id: contentMenuFowId,
        barrierBehavior: OverlayBarrierBehavior.dismissDiscard,
        spec: FowSpec(
          title: switch (target) {
            RasqCodeTarget() => l.postContentMenuTitleCode,
            _ => l.postContentMenuTitleEmoji,
          },
          cancelText: MaterialLocalizations.of(context).closeButtonTooltip,
          columnIndex: fowColumnOf(context),
          initialHeightFactor: 0.44,
          dockAboveFooter: true,
          maxWidth: contentMenuMaxWidth,
        ),
        builder: (_, handle) => ContentMenu(target: target, container: container, onDone: handle.close),
      );
}

/// メニューの中身。[link] があればリンクの行き先(アカウント / アプリ内ブラウザ / Web ブラウザ)も出す。
class ContentMenu extends StatefulWidget {
  const ContentMenu({super.key, this.target, this.link, required this.container, required this.onDone, this.onOpen});

  /// 本文の中の物(リンクのタイルなら null で [link] だけ)。
  final RasqContentTarget? target;
  final TileLink? link;
  final ProviderContainer container;
  final VoidCallback onDone;

  /// 行き先を選んだ(FOW を閉じてから開く)。
  final ValueChanged<TileLinkOpen>? onOpen;

  @override
  State<ContentMenu> createState() => _ContentMenuState();
}

class _ContentMenuState extends State<ContentMenu> {
  bool _accounts = false;
  bool _detail = false;
  final _checks = <String, Future<TileLinkOpen?>>{};

  ProviderContainer get c => widget.container;

  void _snack(String text) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text)));

  /// 既定の絵文字(リアクションのプリセット)へ足せる値。足せない(このサーバーに無いカスタム絵文字 / もう入っている)なら null。
  String? _presetValue() {
    final t = widget.target;
    final value = switch (t) {
      RasqUnicodeEmojiTarget() => t.emoji,
      RasqEmojiTarget() when (c.read(customEmojisProvider).value ?? const []).any((e) => e.name == _emojiName(t.shortcode)) => ':${_emojiName(t.shortcode)}:',
      _ => null,
    };
    if (value == null || c.read(quickEmojisProvider).contains(value)) return null;
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = widget.target;
    final link = widget.link;
    final url = link?.url;
    final text = contentMenuText(t, url: url);
    final quote = contentMenuQuote(t, url: url);
    final preset = _presetValue();
    final emoji = t is RasqEmojiTarget || t is RasqUnicodeEmojiTarget;
    final accounts = link == null ? const <AccountSession>[] : link.accounts(c);
    return Material(
      type: MaterialType.transparency,
      child: ListView(
        key: const ValueKey('contentMenu'),
        children: [
          if (quote != null)
            ListTile(
              key: const ValueKey('contentMenu.quote'),
              leading: const Icon(Icons.format_quote_outlined),
              title: Text(l.postContentMenuQuote),
              onTap: () {
                widget.onDone();
                showComposerWith(const ComposeNormal(), manager: c.read(overlayManagerProvider), router: c.read(routerProvider), initialText: quote);
              },
            ),
          if (text != null)
            ListTile(
              key: const ValueKey('contentMenu.copy'),
              leading: const Icon(Icons.copy_outlined),
              title: Text(l.postContentMenuCopy),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: text));
                if (!mounted) return;
                _snack(l.postContentMenuCopied);
                widget.onDone();
              },
            ),
          if (preset != null)
            ListTile(
              key: const ValueKey('contentMenu.addPreset'),
              leading: const Icon(Icons.add_reaction_outlined),
              title: Text(l.postContentMenuAddPreset),
              onTap: () async {
                final store = c.read(settingsAreaProvider(reactionSettingsArea).notifier);
                await c.read(settingsAreaProvider(reactionSettingsArea).future);
                await store.set(quickEmojisSettingsKey, [...c.read(quickEmojisProvider), preset]);
                if (!mounted) return;
                _snack(l.postContentMenuAddedPreset(emojiShortName(preset)));
                widget.onDone();
              },
            ),
          if (emoji) ...[
            ListTile(
              key: const ValueKey('contentMenu.emojiDetail'),
              leading: const Icon(Icons.info_outline),
              title: Text(l.postContentMenuEmojiDetail),
              trailing: Icon(_detail ? Icons.expand_less : Icons.expand_more),
              onTap: () => setState(() => _detail = !_detail),
            ),
            if (_detail) _EmojiDetail(target: t!),
          ],
          if (link != null) ...[
            if (link.direct case final direct?)
              ListTile(
                leading: const Icon(Icons.open_in_new),
                title: Text(l.postOpenLinkApp),
                onTap: () => widget.onOpen?.call(direct),
              )
            else if (link.findsNative)
              ListTile(
                key: const ValueKey('tileLink.accounts'),
                leading: const Icon(Icons.switch_account_outlined),
                title: Text(l.profilePageLinkAccounts),
                subtitle: accounts.isNotEmpty ? null : Text(l.profilePageLinkUnavailable),
                trailing: Icon(_accounts ? Icons.expand_less : Icons.expand_more),
                enabled: accounts.isNotEmpty,
                onTap: accounts.isEmpty
                    ? null
                    : () => setState(() {
                          _accounts = !_accounts;
                          if (_accounts) {
                            for (final a in accounts) {
                              _checks.putIfAbsent(a.account.key, () => link.lookup(c, a));
                            }
                          }
                        }),
              ),
            if (_accounts)
              for (final a in accounts)
                FutureBuilder<TileLinkOpen?>(
                  future: _checks[a.account.key],
                  builder: (context, snapshot) {
                    final open = snapshot.data;
                    final loading = snapshot.connectionState != ConnectionState.done;
                    return ListTile(
                      key: ValueKey('tileLink.account.${a.account.key}'),
                      contentPadding: const EdgeInsetsDirectional.only(start: 56, end: 16),
                      title: Text('@${a.account.handle}@${a.account.instance}'),
                      subtitle: loading ? Text(l.postOpenLinkLoading) : open == null ? Text(l.profilePageLinkUnavailable) : null,
                      enabled: open != null,
                      onTap: open == null ? null : () => widget.onOpen?.call(open),
                    );
                  },
                ),
            // アプリ内ブラウザ (D-790)。
            if (link.canBrowse(c))
              ListTile(
                key: const ValueKey('tileLink.inAppBrowser'),
                leading: const Icon(Icons.web_asset_outlined),
                title: Text(l.profilePageLinkInAppBrowser),
                onTap: () => widget.onOpen?.call((_) => link.browse(c)),
              ),
            if (url != null)
              ListTile(
                key: const ValueKey('tileLink.external'),
                leading: const Icon(Icons.open_in_browser),
                title: Text(l.profilePageLinkExternalBrowser),
                onTap: () => widget.onOpen?.call((_) => c.read(externalUrlLauncherProvider)(url)),
              ),
          ],
          if (text != null)
            ListTile(
              key: const ValueKey('contentMenu.share'),
              leading: const Icon(Icons.ios_share),
              title: Text(l.postContentMenuShare),
              onTap: () {
                widget.onDone();
                c.read(contentShareProvider)(text);
              },
            ),
        ],
      ),
    );
  }
}

class _EmojiDetail extends StatelessWidget {
  const _EmojiDetail({required this.target});
  final RasqContentTarget target;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final t = target;
    final (Widget big, String name, String? host, Uri? url) = switch (t) {
      RasqEmojiTarget() => (
          RasqCustomEmoji(url: t.url, fallbackText: ':${_emojiName(t.shortcode)}:', height: 64),
          ':${_emojiName(t.shortcode)}:',
          _emojiHost(t),
          t.url,
        ),
      RasqUnicodeEmojiTarget() => (Text(t.emoji, style: const TextStyle(fontSize: 56)), emojiShortName(t.emoji), null, null),
      _ => (const SizedBox.shrink(), '', null, null),
    };
    final caption = RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant);
    return Padding(
      key: const ValueKey('contentMenu.emojiDetail.body'),
      padding: const EdgeInsets.fromLTRB(56, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        big,
        const SizedBox(width: RasqSpacing.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(name, style: RasqTypography.title),
            Text(host == null ? l.postContentMenuEmojiUnicode : l.postContentMenuEmojiServer(host), style: caption),
            if (url != null) SelectableText(url.toString(), style: caption, maxLines: 2),
          ]),
        ),
      ]),
    );
  }
}

/// 本文の外の MFM(プロフィールの自己紹介・RASQ アカウントのページ・RASQ リスト / クリップの説明・お知らせなど)にも、本文と同じ
/// 長押しの FOW を付ける (D-928)。リンク(MFM の箱の中も)・絵文字・コードの上で長押しすると [showContentMenu]。
class ContentMenuArea extends StatelessWidget {
  const ContentMenuArea({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => RasqContentMenuScope(onLongPress: showContentMenu, child: child);
}
