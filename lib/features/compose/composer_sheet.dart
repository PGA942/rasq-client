import '../../shell/window_controls.dart';
import '../notifications/misskey_achievements.dart' show recordMisskeyPublication;
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueListenable, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../session/sanctions.dart';
import '../child_safe/child_safe_providers.dart' show childComposeVerdict, childComposeSent, childComposeBlocked, childComposeFeatureBlock, childGateProvider, childSafeSearchUsers, childSafeUserSearch, childUserSearchBlockReason;
import '../compose_policy/compose_policy.dart';
import '../compose_policy/compose_policy_providers.dart' show currentComposePolicy, reportComposeTrips;
import '../../app/router.dart';
import '../../shell/app_overlay_root.dart';
import '../../text/inline_spans.dart';
import '../../text/post_excerpt.dart';
import '../home/plugin_actions.dart';
import '../home/post_row.dart' show PostRow;
import '../home/timeline_providers.dart' show childKindBlocked, resolveNodeFetch;
import '../nodeprog/node_executor.dart';
import '../nodeprog/node_graph.dart';
import '../nodeprog/node_tabs.dart';
import '../nodeprog/tl_components.dart';
import '../settings/settings_dsl.dart';
import '../../l10n/l10n.dart';
import 'composer_learning.dart';
import 'composer_tool_order.dart';
import 'compose_providers.dart';
export 'compose_providers.dart' show ComposerInitialFile;
import 'account_select.dart';
import '../home/account_affinity.dart';
import '../home/own_posts.dart';
import 'kana_romaji.dart';
import 'compose_target.dart';
import 'media_file_pick.dart';
import 'media_drop.dart';
import 'drafts_fow.dart';
import '../ads/export_ad.dart' show ExportAdSlot, exportAdAllowedProvider, exportAdConfigProvider, exportAdNetworkProvider, exportAdSdkProvider;
import '../plugins/media_plugin_panel.dart' show MediaEditResult, MediaEditorOverlay, MediaExportCancel, MediaExportJob;
import 'emoji_picker_fow.dart';
import 'mfm_picker_fow.dart';
import '../../backend/orgate_client.dart';
import '../../backend/rasq_account.dart';
import '../../backend/rasq_account_page_api.dart';
import '../plugins/slot_plugins.dart';
import 'poll_editor.dart';
import '../../session/guest_memos.dart';
import '../plugins/pro_media_editor_screen.dart' show ProEditorExtraAction, ProEditorLayerExport;

/// 送った後に出す、プラグインの知らせ(契約 v0.25 の `notice`、D-500)の文。[notices] = (アカウント表記, 知らせ)。
/// [multi] = 複数のアカウントへ送った(本体 + 連動)ので、どのアカウントの話かをアカウント名で添える。
/// 知らせが 1 つも無ければ null(何も出さない — `notice` を返さない古いプラグイン)。2 つ以上は行に分ける。
String? composePostNoticeText(List<(String, SnsNotice)> notices, {required bool multi, AppLocalizations? l10n}) {
  if (notices.isEmpty) return null;
  final l = l10n ?? appL10n;
  return [
    for (final (account, n) in notices) multi && account.isNotEmpty ? l.composePostNoticeForAccount(account, n.message) : n.message,
  ].join('\n');
}

/// Opens the composer as an interstitial FOW (docked, resizable). Child FOWs
/// (絵文字ピッカー) are owned by it and closed with it.
/// Resolves with the created post, or null on cancel.
const composerFowId = 'fow.composer';

/// [resident] (D-050): スレッド/DM ページ下部の**常駐 stick** — ページを開くと
/// 縮小状態で置かれ、送信しても閉じずに(下書きをリセットして)残る。✕ は
/// 折りたたみ。消えるのはページ遷移のときだけ。[onPosted] は送信毎に呼ばれる
/// (スレッド/ルームの再読込用)。
/// [initialText] は本文の初期値(AsTell の共有リンク転送 D-159 など)。下書きが
/// 残っていればそちらを優先する。
/// [postAs] は投稿先アカウントの初期値(共有 FOW で選んだアカウント、D-170)。
/// [rasqTarget] = RASQ 指定で開く (D-275。アカウントページの「RASQ に投稿」から)。
/// [memoOwner] = メモとして書く (D-837。未ログインのバンドルの仮のアカウントページの + から): 送らずに、その台帳の行のメモとして
/// 端末にだけ保存する。
Future<Post?> showComposer(WidgetRef ref, ComposeTarget target, {bool resident = false, ValueChanged<Post>? onPosted, int column = 0, String? initialText, AccountSession? postAs, List<ComposerInitialFile>? initialFiles, bool rasqTarget = false, String? memoOwner, ValueChanged<int>? onClosedInColumn, ValueListenable<Post?>? replyFollows}) =>
    showComposerWith(manager: ref.read(overlayManagerProvider), router: ref.read(routerProvider), target, resident: resident, onPosted: onPosted, column: column, initialText: initialText, postAs: postAs, initialFiles: initialFiles, rasqTarget: rasqTarget, memoOwner: memoOwner, onClosedInColumn: onClosedInColumn, replyFollows: replyFollows);

/// 最後に動かした返信コンポーザーのカラム (ユーザー指定 2026-11-23「最後に操作した返信コンポーザーを出せるカラムに出現する」)。
/// 返信コンポーザーをページのカラムからほかのカラムへ動かして閉じたら(ページを移ったら)覚え、次のスレッドの返信コンポーザーは
/// そのカラムに出す。ページのカラムのまま閉じたら忘れる。カラムが無くなっていれば、ホストがいちばん近いカラムに収める。
int? lastReplyComposerColumn;

/// [showComposer] の本体 (D-225): Widget の外(RAi の関数 `post.reply` などのオートフィル)からも
/// 開けるよう、[OverlayManager] と [GoRouter] を直接受ける。
Future<Post?> showComposerWith(ComposeTarget target, {required OverlayManager manager, required GoRouter router, bool resident = false, ValueChanged<Post>? onPosted, int column = 0, String? initialText, AccountSession? postAs, List<ComposerInitialFile>? initialFiles, bool rasqTarget = false, String? memoOwner, ValueChanged<int>? onClosedInColumn, ValueListenable<Post?>? replyFollows}) async {
  // 返信 / ダイレクト投稿は **stick FOW** (D-047): ヘッダー無しで根本が
  // フッターメニュー/キーボードの上に貼り付き、タップ(フォーカス)すると
  // ヘッダーと返信先タイルが上から割り込んでくる(書き込み領域とアクション
  // バーはシームレスなまま)。通常/引用は従来のインタースティシャル。
  final stick = target is ComposeReply || target is ComposeDm;
  final spec = stick
      ? FowSpec(
          type: FowPanelType.widget,
          confirmMode: FowConfirmMode.stick,
          initialHeightFactor: _ComposerBodyState.stickCollapsedFactor,
          minHeightFactor: 0.10,
          maxHeightFactor: 0.8,
          dockAboveFooter: true,
          stackChildrenOutside: true,
          columnIndex: column,
          // 高さの段階 (D-049): 折りたたみ/全部ピッタリの 2 段(実測が入ると
          // 本体が差し替える)。最上段より上はシームレス、最下段で止まる。
          heightStops: const [_ComposerBodyState.stickCollapsedFactor, _ComposerBodyState.stickExpandedFactor],
          freeAboveStops: true,
        )
      : FowSpec(
          // 同手法化 (D-051): 通常/引用も stick と同じ角丸枠 + パネル内
          // ヘッダー + フッター上ドック + ピッタリ高さ段階。ただしこちらは
          // インタースティシャル(スクリムあり)で、**余白クリックで自動的に
          // 下書きへ入って消失**する(ポップアップは出ない)。
          type: FowPanelType.interstitial,
          confirmMode: FowConfirmMode.saveDiscard,
          initialHeightFactor: 0.45,
          minHeightFactor: 0.2,
          maxHeightFactor: 0.9,
          dockAboveFooter: true,
          stackChildrenOutside: true,
          columnIndex: column,
          heightStops: const [0.45],
          freeAboveStops: true,
        );
  // stick は特定の返信/DM ページに張り付くもの (D-048): ページ遷移(戻る・
  // タブ切替・別投稿へ移動)を検知したら自動で消滅する。
  void onNavigate() => manager.close(composerFowId, reason: OverlayCloseReason.discard);
  if (stick) router.routerDelegate.addListener(onNavigate);
  // 動画を裏で書き出している間は、後ろを触れる(ほかの画面を見られる、D-742)。
  final barrier = ValueNotifier<bool>(true);
  try {
    final res = await manager.showFow<Post>(
      id: composerFowId,
      spec: spec,
      barrierEnabled: barrier,
      builder: (ctx, handle) => _ComposerBody(
        target: target,
        spec: spec,
        exportBarrier: barrier,
        resident: resident,
        initialText: initialText,
        initialPostAs: postAs,
        initialFiles: initialFiles,
        initialRasqTarget: rasqTarget,
        memoOwner: memoOwner,
        replyFollows: replyFollows,
        // 常駐は送信で閉じない(本体が下書きをリセットして残る)。
        onSent: resident ? (p) => onPosted?.call(p) : (p) => handle.close(result: p),
        onClose: () => handle.close(),
      ),
    );
    return res;
  } finally {
    if (stick) router.routerDelegate.removeListener(onNavigate);
    manager.closeOwnedBy(composerFowId);
    manager.close(composerDraftsFowId); // 子にしていない下書きの FOW (D-740)
    barrier.dispose();
    // 閉じたときのカラム(壁付けにしていたら知らせない)。
    if (spec.pinnedWall == 0) onClosedInColumn?.call(spec.columnIndex);
  }
}

/// FOW ヘッダー右側のコントロール群 (D-045)。状態は [composeOptionsProvider]
/// (本文側と共有、アプリ起動中は前回値を記憶)。
class ComposerHeaderControls extends ConsumerWidget {
  const ComposerHeaderControls({
    super.key,
    required this.ownerId,
    required this.tetherSide,
    this.visibilities = composeAllVisibilities,
  });

  final String ownerId;
  final TetherSide tetherSide;

  /// 投稿先の SNS で選べる公開範囲 ([composeVisibilitiesFor]、#8)。1 つだけなら公開範囲のボタンは出さない。
  final List<String> visibilities;

  Rect _anchorOf(BuildContext ctx) {
    final box = ctx.findRenderObject() as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final opts = ref.watch(composeOptionsProvider);
    final store = ref.read(composeOptionsProvider.notifier);
    final manager = ref.read(overlayManagerProvider);
    final shown = visibilities.contains(opts.visibility) ? opts.visibility : visibilities.first;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (visibilities.length > 1)
      Builder(builder: (ctx) {
          final (icon, label) = switch (shown) {
            'home' => (Icons.home_outlined, context.l10n.composeVisibilityHome),
            'followers' => (Icons.lock_outline, context.l10n.composeVisibilityFollowers),
            _ => (Icons.public, context.l10n.composeVisibilityPublic),
          };
          return RasqActionButton.icon(
            key: const ValueKey('composer.visibility.menu'),
            icon: icon,
            tooltip: context.l10n.composeVisibilityTooltip(label),
            onTap: () async {
              final picked = await manager.showDropdown<String>(id: 'composer.visibility', ownerId: ownerId, anchor: _anchorOf(ctx), dense: true, tetherSide: tetherSide, tetherAnchorChild: Icon(icon, size: 20), items: [
                if (visibilities.contains('public')) RasqDropdownItem(context.l10n.composeVisibilityPublic, 'public'),
                if (visibilities.contains('home')) RasqDropdownItem(context.l10n.composeVisibilityHome, 'home'),
                if (visibilities.contains('followers')) RasqDropdownItem(context.l10n.composeVisibilityFollowers, 'followers'),
              ]);
              if (picked != null) store.setVisibility(picked);
            },
          );
        }),
      RasqActionButton.icon(
        icon: Icons.rocket_launch_outlined,
        doneIcon: Icons.public_off,
        done: opts.localOnly,
        tooltip: opts.localOnly ? context.l10n.composeLocalOnlyOnTooltip : context.l10n.composeLocalOnlyOffTooltip,
        onTap: () => store.setLocalOnly(!opts.localOnly),
      ),
      Builder(builder: (ctx) {
        return RasqActionButton.icon(
          key: const ValueKey('composer.reaction.menu'),
          icon: Icons.add_reaction_outlined,
          doneIcon: Icons.add_reaction,
          done: opts.reactionAcceptance != null,
          tooltip: context.l10n.composeReactionAcceptanceTooltip('${reactionAcceptanceLabels[opts.reactionAcceptance]}'),
          onTap: () async {
            final picked = await manager.showDropdown<(String?,)>(id: 'composer.reaction', ownerId: ownerId, anchor: _anchorOf(ctx), dense: true, tetherSide: tetherSide, tetherAnchorChild: Icon(opts.reactionAcceptance == null ? Icons.add_reaction_outlined : Icons.add_reaction, size: 20), items: [
              for (final e in reactionAcceptanceLabels.entries) RasqDropdownItem(e.value, (e.key,)),
            ]);
            if (picked != null) store.setReactionAcceptance(picked.$1);
          },
        );
      }),
      const SizedBox(width: 4),
    ]);
  }
}

final _composeCapabilitiesProvider = FutureProvider.autoDispose.family<void, SnsSession>(
  (_, session) => session.ensurePostCapabilities(),
);

class _Attachment {
  _Attachment({required this.bytes, required this.name, this.mimeType});
  final Uint8List bytes;
  final String name;
  final String? mimeType;
  String? get uploadMimeType => mediaMimeFor(name, reported: mimeType) ?? mimeType;
  bool sensitive = false;
  MediaItem? uploaded;
}

/// 送る内容 (セキュリティ確認 2026-10-21 の #19): 送るときに入力欄・注釈・投票・公開範囲・添付・連動先から写して確定したもの。
/// 見守り / 制限の判定はこれにかけ、送るのもこれだけ。判定のあと(アップロード / 検閲の待ち / 警告の確認のあいだ)に入力欄や
/// 投票・公開範囲が変わっても、プラグインが本文を書き換えても、ここは変わらない(判定し直していないものは送らない)。
class _SendPlan {
  const _SendPlan({
    required this.input,
    required this.cwInput,
    required this.poll,
    required this.files,
    required this.opts,
    required this.direct,
    required this.fallback,
    required this.primaryText,
    required this.linked,
    required this.transformed,
  });

  /// 入力欄の本文そのまま(判定と、当たった語の印の範囲はこれに対して)。
  final String input;
  String get text => input.trim();

  /// 注釈の入力(注釈がオンのときだけ。判定はこのまま)。
  final String? cwInput;
  String? get cw => (cwInput?.trim().isNotEmpty ?? false) ? cwInput!.trim() : null;
  final NewPoll? poll;

  /// 添付と、確定したときのセンシティブの印。
  final List<(_Attachment, bool)> files;
  final ComposeOptions opts;

  /// 公開範囲がダイレクトになる投稿([_ComposerBodyState._sendsDirect] を確定したときの公開範囲で)。
  final bool direct;

  /// 代わりのフォーマット (D-126)。
  final Map<String, String>? fallback;

  /// 本体へ送る本文(正規表現の加工 (D-130) のあと)。
  final String primaryText;

  /// 連動先 (D-128/D-129): (セッション, フォールバック, 届け方, 送る本文(そのアカウントでの加工のあと))。
  final List<(AccountSession, Map<String, String>?, String, String)> linked;

  /// 送る前の加工があるか(無ければ送る本文 = 入力欄の本文)。
  final bool transformed;

  /// 判定に足す、実際に送る本文 ([20]): 本体と連動先ごと(下書きにするだけのものは除く。開いて送るときにまた判定する)。
  List<String> get sentTexts => !transformed
      ? const <String>[]
      : [
          primaryText,
          for (final (_, _, delivery, t) in linked)
            if (delivery != 'draft') t,
        ];
}

/// FOW の外に置くコンポーザー (D-421)。中身は投稿 / 返信のコンポーザー([showComposer])と同じもの
/// (アクションバー・添付と加工・投票・注釈・絵文字 / MFM・メンションの補完・テキスト加工プラグイン・下書き)。
/// Swing の返信(`SwingBar` のコンポーザーの形)が使う。
///
/// - [targetPreview] = 上に出す返信先のタイル(無ければ投稿の返信と同じタイル)。
/// - [rasqReplyAttachments] = RASQ の返信にも添付と投票を付けられる(Swing のスレッドへの返信、Central S-076)。
/// - [ownerId] / [column] / [hostSpec] = 子 FOW(絵文字 / MFM ピッカー・下書き)の持ち主・カラム・避ける余白を付ける FOW。
/// - [onFitHeight] = 全部をピッタリ出せる高さ(px、ハンドルは含まない)。置き場所の高さを合わせるのに使う。
class EmbeddedComposer extends StatelessWidget {
  const EmbeddedComposer({
    super.key,
    required this.target,
    required this.onSent,
    this.onClose,
    this.targetPreview,
    this.rasqReplyAttachments = false,
    this.ownerId,
    this.column = 0,
    this.hostSpec,
    this.onFitHeight,
  });
  final ComposeTarget target;
  final ValueChanged<Post> onSent;
  final VoidCallback? onClose;
  final Widget? targetPreview;
  final bool rasqReplyAttachments;
  final String? ownerId;
  final int column;
  final FowSpec? hostSpec;
  final ValueChanged<double>? onFitHeight;

  @override
  Widget build(BuildContext context) => _ComposerBody(
        target: target,
        onSent: onSent,
        onClose: onClose,
        targetPreview: targetPreview,
        rasqReplyAttachments: rasqReplyAttachments,
        ownerId: ownerId,
        column: column,
        hostSpec: hostSpec,
        onFitHeight: onFitHeight,
      );
}

class _ComposerBody extends ConsumerStatefulWidget {
  const _ComposerBody({
    required this.target,
    required this.onSent,
    this.spec,
    this.onClose,
    this.resident = false,
    this.initialText,
    this.initialPostAs,
    this.initialFiles,
    this.initialRasqTarget = false,
    this.memoOwner,
    this.targetPreview,
    this.rasqReplyAttachments = false,
    this.ownerId,
    this.column = 0,
    this.hostSpec,
    this.onFitHeight,
    this.exportBarrier,
    this.replyFollows,
  });
  final ComposeTarget target;

  /// FOW の後ろを覆うか (D-742): 裏で書き出している間は false(ほかの画面を見られる)。
  final ValueNotifier<bool>? exportBarrier;

  /// 返信先を追いかける (D-976): DM の流れの画面の常駐コンポーザーは、いつも**流れの最後の 1 通**へ返信する。
  /// 値が変われば(相手の新しい 1 通・自分が送った 1 通)返信先もそれに替わる。null のあいだは [target] のまま。
  final ValueListenable<Post?>? replyFollows;

  /// [EmbeddedComposer] の項目 (D-421)。FOW として開くときは既定のまま。
  final Widget? targetPreview;
  final bool rasqReplyAttachments;
  final String? ownerId;
  final int column;
  final FowSpec? hostSpec;
  final ValueChanged<double>? onFitHeight;

  /// 本文の初期値(下書きが無いときだけ)。
  final String? initialText;
  final AccountSession? initialPostAs;
  final List<ComposerInitialFile>? initialFiles;

  /// RASQ 指定で開く (D-275)。
  final bool initialRasqTarget;

  /// メモとして書く (D-837): 台帳の行の id。送らずに端末にだけ保存する。
  final String? memoOwner;
  final ValueChanged<Post> onSent;

  /// stick モード (D-047) の高さ調整用(展開/折りたたみで heightFactor を動かす)。
  final FowSpec? spec;
  final VoidCallback? onClose;

  /// ページ常駐 stick (D-050): 縮小状態で開き、送信後も閉じずに残る。
  final bool resident;
  @override
  ConsumerState<_ComposerBody> createState() => _ComposerBodyState();
}

class _ComposerBodyState extends ConsumerState<_ComposerBody> {
  final _text = TextEditingController();
  final _cw = TextEditingController();
  final _focus = FocusNode();
  bool _cwOn = false;
  PollDraft? _poll;
  final List<_Attachment> _files = [];
  bool _busy = false;

  /// 裏で書き出している添付 → 進み具合(0〜1、分からなければ null)(D-742)。
  final Map<_Attachment, ValueNotifier<double?>> _exporting = {};

  /// 書き出しの間、小さく畳んでいる(stick)か。
  bool _exportCollapsed = false;
  double? _heightBeforeExport;

  /// テキスト加工プラグイン (D-167): 本文変化のデバウンスと入力欄トークン。
  Timer? _textPluginTimer;
  late final String _textToken = 'composer-${identityHashCode(this)}';
  SlotPluginsNotifier? _slots; // dispose で ref を触らないための写し

  /// テキスト加工プラグインの ON / OFF(契約 v0.14 §2.3 temp、D-305): ActionKey → このコンポーザーでの状態(面ローカル、保存しない)。
  /// 最初に見たとき初期状態(利用者の上書き → 審査済みの宣言 auto → 既定 ON)で埋める。オフのあいだ `text.changed` は送らない。
  final Map<String, bool> _textPluginOn = {};
  String? _error;
  String? _progress;
  bool _textPluginIsOn(PluginAction a) => _textPluginOn.putIfAbsent(a.id, () => a.effectiveAuto(ref.read(actionButtonPrefsProvider)));

  /// アクションバーのテキスト加工プラグインのボタン (D-474: 入力欄の上のチップ行から、絵文字 / 画像 / 投票と同じ行へ)。
  /// switch がオンの `composer.text` プラグインごとに 1 つ。押すとこのコンポーザーでの ON / OFF(全画面の viewer.overlay の
  /// ボタンと同じ)、長押しでボタンにつながったパネル(このコンポーザーでの ON / OFF と「次からも自動でオン」)。
  /// テキスト加工プラグインのボタンの場所(プラグインの FOW をボタンにつながった形で出す、2026-11-26)。
  final Map<String, GlobalKey> _textPluginKeys = {};

  /// [pluginId] のボタンの画面上の矩形(描かれていなければ null)。
  Rect? _textPluginRect(String pluginId) {
    final box = _textPluginKeys[pluginId]?.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize && box.attached ? box.localToGlobal(Offset.zero) & box.size : null;
  }

  List<Widget> _textPluginButtons(List<PluginAction> actions) => [
        for (final a in actions)
          Builder(key: _textPluginKeys.putIfAbsent(a.plugin.id, GlobalKey.new), builder: (ctx) {
            final icon = PostRow.iconFor(a.decl.icon, Icons.extension_outlined);
            final on = _textPluginIsOn(a);
            return RasqActionButton.icon(
              key: ValueKey('composer.textPlugin.${a.plugin.id}'),
              icon: icon,
              doneIcon: icon,
              done: on,
              tooltip: context.l10n.composeTextPluginTooltip(a.decl.label, on ? context.l10n.composeOn : context.l10n.composeOff),
              onTap: () => setState(() {
                _textPluginOn[a.id] = !on;
                if (!on) _scheduleTextPlugins();
              }),
              onLongPress: () {
                final box = ctx.findRenderObject() as RenderBox;
                _openTextPluginPanel(a, box.localToGlobal(Offset.zero) & box.size, icon);
              },
            );
          }),
      ];

  /// 長押しのパネル (D-474): ボタンにつながった形([TetheredPanel])。OK で、このコンポーザーでの状態と
  /// 次からの初期状態(temp、契約 v0.14 §2.11)を書く。キャンセル / 外のタップは何も変えない。
  Future<void> _openTextPluginPanel(PluginAction a, Rect anchor, IconData icon) async {
    final prefs = ref.read(actionButtonPrefsProvider);
    var here = _textPluginIsOn(a);
    final override = prefs.autoOverride(a.id);
    var auto = a.effectiveAuto(prefs);
    var reset = false;
    final scheme = Theme.of(context).colorScheme;
    final ok = await ref.read(overlayManagerProvider).showTetheredPanel<bool>(
      id: 'composer.textPlugin.panel',
      ownerId: _ownerId,
      anchor: anchor,
      title: a.decl.label,
      // コンポーザーのアクションバーは画面の下なので、上に開く(入らなければ下)。
      preferredSide: TetherSide.above,
      anchorChild: Icon(icon, size: 20, color: here ? scheme.primary : scheme.onSurface),
      onConfirm: () => true,
      builder: (_) => StatefulBuilder(
        builder: (context, set) => Column(mainAxisSize: MainAxisSize.min, children: [
          RasqSwitchListTile(
            key: const ValueKey('composer.textPlugin.panel.here'),
            title: context.l10n.composeTextPluginHereTitle,
            subtitle: context.l10n.composeTextPluginHereSubtitle,
            value: here,
            onChanged: (v) => set(() => here = v),
          ),
          RasqSwitchListTile(
            key: const ValueKey('composer.textPlugin.panel.auto'),
            title: context.l10n.composeTextPluginAutoTitle,
            subtitle: reset || override == null ? context.l10n.composeTextPluginAutoDefault(a.declaredAuto ? context.l10n.composeOn : context.l10n.composeOff) : context.l10n.composeTextPluginAutoOverridden(a.declaredAuto ? context.l10n.composeOn : context.l10n.composeOff),
            value: auto,
            onChanged: (v) => set(() {
              auto = v;
              reset = false;
            }),
          ),
          if (override != null && !reset)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => set(() {
                  reset = true;
                  auto = a.declaredAuto;
                }),
                child: Text(context.l10n.composeTextPluginResetDefault),
              ),
            ),
          RasqCaption(context.l10n.composeTextPluginCaption(a.plugin.manifest.name), padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page, vertical: RasqSpacing.xs)),
        ]),
      ),
    );
    if (ok != true || !mounted) return;
    final wasOn = _textPluginIsOn(a);
    setState(() => _textPluginOn[a.id] = here);
    if (here && !wasOn) _scheduleTextPlugins();
    final next = reset ? null : (auto == a.declaredAuto && override == null ? null : auto);
    if (next != override) await setActionAuto(ref.read(settingsAreaProvider(actionButtonPrefsArea).notifier), prefs, a.id, next);
  }

  // stick FOW (D-047/D-049) の高さ: 折りたたみ = 入力行 + ツールバーだけ、
  // 展開 = ヘッダー + 返信先タイルが割り込む。定数は実測が入るまでの初期値で、
  // レイアウト後に「全部をピッタリ表示できる」段階を計算して差し替える。
  // 実測が入るまでの初期値 (D-178: ハンドル 26px + ツールバー 57px が 600px 高でも入るよう 0.15 → 0.17)。
  static const stickCollapsedFactor = 0.17;
  static const stickExpandedFactor = 0.44;

  Post? get _replyTo => widget.replyFollows?.value ?? switch (widget.target) { ComposeReply(to: final p) => p, _ => null };
  void _onReplyFollows() {
    if (mounted) setState(() {});
  }
  Post? get _quoteOf => switch (widget.target) { ComposeQuote(of: final p) => p, _ => null };

  /// RASQ の投稿の引用 (D-276): 投稿先は RASQ に固定(SNS には引用できない)。
  bool get _rasqQuote => _quoteOf != null && isRasqPost(_quoteOf!);

  /// RASQ の投稿への返信 (D-292): SNS の返信と同じコンポーザー(スレッド画面の常駐コンポーザーも)で、投稿先は RASQ に固定。
  /// 返信は文字だけ(500 文字まで)。
  bool get _rasqReply => _replyTo != null && isRasqPost(_replyTo!);

  /// RASQ の返信で、投票を付けられないもの(Swing のスレッドへの返信は付けられる、D-421 / S-076)。
  /// D-424: 返信先が Swing のスレッドの投稿(`visibility = swing`、返信への返信も)なら、どこから開いても付けられる
  /// (通知 / 投稿の詳細から開いた返信のコンポーザーでも。Central は返信先が Swing のスレッドなら受ける)。
  /// D-941 (Central S-164): 画像 / 動画 / 音声はどの返信にも付けられる。止めるのは投票だけ。
  bool get _rasqNoPollReply => _rasqReply && !widget.rasqReplyAttachments && _replyTo!.visibility != 'swing';

  /// 子 FOW の持ち主 (D-421: 埋め込みでは置き場所の FOW)。
  String get _ownerId => widget.ownerId ?? composerFowId;

  /// ダイレクト投稿への返信 = 公開範囲をダイレクト(specified)に固定 (D-047)。
  bool get _directReply => _replyTo?.isDirect ?? false;

  /// DM ルームではないが、送る公開範囲がダイレクトになる(ダイレクト投稿への返信 = specified + 宛先継承)。
  /// 見守り / アカウントの処置では DM としても確かめる(セキュリティ確認 2026-10-09 の [19])。
  bool get _sendsDirect => !_isDm && (_directReply || const {'specified', 'direct'}.contains(ref.read(composeOptionsProvider).visibility));

  /// 縮小状態を持つのはページ常駐 stick だけ (D-051: 通常/引用は常に展開)。
  bool get _collapsible => widget.resident;

  bool get _stickExpanded => _focus.hasFocus || _text.text.trim().isNotEmpty || _files.isNotEmpty || _poll != null || _cwOn;

  /// ヘッダー(キャンセル/タイトル/下書き)と対象タイルを見せるか。
  bool get _expandedView => !_collapsible || _stickExpanded;

  /// ヘッダー中央のタイトル (D-052: 「投稿/返信」)。
  String get _headerTitle => switch (widget.target) {
        ComposeNormal() => context.l10n.composeHeaderPost,
        ComposeReply() => context.l10n.composeHeaderReply,
        ComposeQuote() => context.l10n.composeHeaderQuote,
        ComposeDm() => '→ ${widget.target.title}',
      };

  /// 下書きに保存できる内容があるか(D-052 の「下書き」ボタン)。
  bool get _canDraft => _text.text.trim().isNotEmpty || _cw.text.trim().isNotEmpty || _files.isNotEmpty;

  /// 添付を下書きに(D-174: バイトごとメモリに残す)。
  List<ComposerInitialFile> get _draftFiles => [for (final f in _files) ComposerInitialFile(bytes: f.bytes, name: f.name, mimeType: f.mimeType, sensitive: f.sensitive)];

  // ---- 高さ段階の実測 (D-049) ------------------------------------------
  final _stickContentKey = GlobalKey();
  final _stickToolbarKey = GlobalKey();
  // 割り込みヘッダー: AnimatedSize(アニメ中の見かけの高さ)と中身
  // (自然な高さ)。fit = content − 見かけ + 自然、でアニメ非依存に測れる。
  final _stickHeaderAnimKey = GlobalKey();
  final _stickHeaderInnerKey = GlobalKey();
  bool? _wasExpanded;
  double? _fitCollapsed;
  double? _fitExpanded;

  void _syncStickHeight() {
    if (!mounted) return;
    setState(() {});
  }

  /// FOW 内ヘッダー/フッターを「掴んで左右カラム間移動」のグリップにする
  /// (D-062。ハンドルは縦リサイズ専用の役割分担)。
  Widget _grip(Widget child) => widget.spec == null ? child : FowMoveGrip(spec: widget.spec!, child: child);

  /// 子 FOW(絵文字/MFM ピッカー)はコンポーザーと同じカラムに開く。
  int get _column => widget.spec?.columnIndex ?? widget.hostSpec?.columnIndex ?? widget.column;

  /// build 毎に呼ぶ(冪等)。レイアウト後に「全部をピッタリ表示できる」
  /// 高さを実測し、高さ段階(heightStops)と現在高さへ反映する。
  void _scheduleStickFit() {
    if (_exportCollapsed) return; // 書き出しの間は畳んだ高さのまま (D-742)
    final spec = widget.spec;
    if (spec == null) {
      if (widget.onFitHeight != null) WidgetsBinding.instance.addPostFrameCallback((_) => _reportFit());
      return;
    }
    if (_wasExpanded != _expandedView) {
      _wasExpanded = _expandedView;
      spec.userResized = false; // 段階が変わったら自動フィットを再開
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureStickFit());
  }

  /// 埋め込み (D-421): 全部をピッタリ出せる高さを置き場所へ知らせる(変わったときだけ)。
  double? _lastFit;
  void _reportFit() {
    if (!mounted) return;
    final content = _stickContentKey.currentContext?.size?.height;
    final toolbar = _stickToolbarKey.currentContext?.size?.height;
    if (content == null || toolbar == null) return;
    final headerAnim = _stickHeaderAnimKey.currentContext?.size?.height ?? 0;
    final headerInner = _stickHeaderInnerKey.currentContext?.size?.height ?? 0;
    final px = (content - headerAnim + headerInner) + toolbar + (_mentionHits.isEmpty && _tagHits.isEmpty && _mfmHits.isEmpty ? 0 : 44) + RasqSpacing.sm + 2;
    if (_lastFit != null && (px - _lastFit!).abs() < 0.5) return;
    _lastFit = px;
    widget.onFitHeight?.call(px);
  }

  void _measureStickFit() {
    if (!mounted) return;
    final spec = widget.spec;
    if (spec == null) return;
    final content = _stickContentKey.currentContext?.size?.height;
    final toolbar = _stickToolbarKey.currentContext?.size?.height;
    if (content == null || toolbar == null) return;
    final headerAnim = _stickHeaderAnimKey.currentContext?.size?.height ?? 0;
    final headerInner = _stickHeaderInnerKey.currentContext?.size?.height ?? 0;
    // パネルが実際に使える高さ = ホスト − キーボード(無ければフッタードック)。
    final mq = MediaQuery.of(context);
    final avail = mq.size.height - (mq.viewInsets.bottom > 0 ? mq.viewInsets.bottom : fowDockInsetOf(context, ref.read(routerProvider)));
    if (avail <= 0) return;
    // 内訳: コンテンツ(割り込みヘッダーはアニメ後の自然高さに補正)+
    // ツールバー + ハンドル + スクロール上パディング + 予備。
    final px = (content - headerAnim + headerInner) + toolbar + kFowHandleHeight + RasqSpacing.sm + 2;
    final fit = (px / avail).clamp(spec.minHeightFactor, spec.maxHeightFactor).toDouble();
    if (_expandedView) {
      _fitExpanded = fit;
    } else {
      _fitCollapsed = fit;
    }
    // 縮小状態を持たない通常/引用は「ピッタリ」1 段だけ (D-051)。
    final lo = _collapsible ? (_fitCollapsed ?? stickCollapsedFactor) : fit;
    final hi = math.max(lo, _fitExpanded ?? stickExpandedFactor);
    spec.heightStops = (hi - lo).abs() < 0.005 ? [lo] : [lo, hi];
    // 全部をピッタリ表示: ユーザーがハンドルで調整していない限り、現在段階の
    // フィット高さへ追従する(はみ出す分はスクロールで読めるので強制しない)。
    // 差はピクセルで見る (D-178): 比率 0.005 だと 3px 余りの不足を見逃して本体が数 px はみ出す。
    if (!spec.userResized && (spec.heightFactor.value - fit).abs() * avail > 0.5) {
      spec.heightFactor.value = fit;
    }
  }

  // 返信の下書きプリセット。常駐 stick (D-050) では縮小状態を保つため、
  // 最初のフォーカスまで適用を遅らせる(送信後も次の返信用に再アーム)。
  String? _mentionPrefill;
  String? _cwPrefill;
  bool _prefillPending = false;

  /// 下書き (D-051): 閉じるときに保存済みなら復元する。
  /// (notifier は dispose 中に ref が使えないためフィールドに保持する。)
  String get _draftKey => _memo ? 'memo:${widget.memoOwner}' : draftKeyOf(widget.target);

  /// メモとして書く (D-837)。投稿先は選べない(どこにも送らない)。
  bool get _memo => widget.memoOwner != null;

  /// 開いている下書きの id (D-176): 復元 / 保存で決まる。null なら保存時に新規。
  String? _draftId;
  bool _skipDraftOnDispose = false;
  late final ComposeDraftsStore _drafts;

  @override
  void initState() {
    super.initState();
    widget.replyFollows?.addListener(_onReplyFollows);
    // 上付き ⇄ 下付きで見出しとアクションバーを入れ替えるので、付け先が変わったら描き直す。
    (widget.spec ?? widget.hostSpec)?.geometryRev.addListener(_onGeometry);
    _drafts = ref.read(composeDraftsProvider.notifier);
    _focus.addListener(_onFocusChanged);
    // 公開範囲の既定 (D-614): DM 以外は、開くたびに設定の既定へ(「前回の選択」なら今まで通り)。組み立ての最中には変えない。
    if (widget.target is! ComposeDm) {
      final options = ref.read(composeOptionsProvider.notifier);
      Future.microtask(options.applyDefaultVisibility);
    }
    // ハンドル / 空いたところのタップで展開 (D-340): 常駐 stick はフォーカスで展開する(ヘッダーと返信先が割り込む)。
    if (widget.spec case final spec?) {
      spec.stickState = () => _collapsible && !_stickExpanded;
      spec.onExpandStick = _focus.requestFocus;
    }
    final t = widget.target;
    // ↓ で別アカウントのコピーから開いた返信/引用 (D-155): 対象の投稿が属する
    // アカウントを投稿先にする(現在と違い、ログイン中なら)。
    final targetPost = switch (t) { ComposeReply(to: final p) => p, ComposeQuote(of: final p) => p, _ => null };
    if (targetPost != null && targetPost.account != ref.read(currentAccountProvider)) {
      final s = ref.read(sessionsProvider).value?.sessions.where((x) => x.account == targetPost.account).firstOrNull;
      if (s != null) _postAs = s;
    }
    if (t is ComposeReply) {
      final a = t.to.author;
      // 返信するアカウント(投稿が流れてきたアカウント。総合表示では現在のアカウントと違うことがある、D-423)。
      final me = _postAs?.account ?? ref.read(currentAccountProvider);
      // RASQ の投稿への返信 (D-292) は、RASQ のハンドルだけ(`@handle`)。Bluesky のハンドルはドメインそのものなので、
      // `@handle@サーバー` にしない (D-423)。
      final mention = isRasqPost(t.to) || a.account.kind == SnsKind.bluesky || a.account.instance == me?.instance ? '@${a.handle}' : '@${a.handle}@${a.account.instance}';
      // 自分の RASQ の投稿への返信には、自分へのメンションを入れない。
      final selfRasq = isRasqPost(t.to) && a.handle.toLowerCase() == ref.read(orgateAccountProvider).value?.handle.toLowerCase();
      _mentionPrefill = selfRasq ? null : '$mention ';
      final cw = t.to.contentWarning;
      _cwPrefill = (cw != null && cw.isNotEmpty) ? cw : null;
      if (widget.resident) {
        _prefillPending = true;
      } else {
        _applyPrefill();
      }
    }
    if (widget.initialText != null && widget.initialText!.isNotEmpty) {
      _text.text = widget.initialText!;
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
    }
    // 共有 FOW で選んだアカウント / プラグインが添えた画像 (D-170)。
    if (widget.initialPostAs != null) _postAs = widget.initialPostAs;
    if ((widget.initialRasqTarget && widget.target is ComposeNormal) || _rasqQuote || _rasqReply) _rasqTarget = true;
    for (final f in widget.initialFiles ?? const <ComposerInitialFile>[]) {
      // 共有で来た m4a などは拡張子から音声に (D-942)。
      _files.add(_Attachment(bytes: f.bytes, name: f.name, mimeType: mediaMimeFor(f.name, reported: f.mimeType) ?? f.mimeType)..sensitive = f.sensitive);
    }
    // 下書きは自動では入れない (D-177): 開くときは空で、下書き FOW(「下書き」)から選んで開く。
    // 埋め込み (D-421): 置き場所の FOW がほかのものにフォーカスを持っていても、開いたら入力欄に入る。
    if (widget.spec == null && !widget.resident) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
    _scheduleTargetEval(); // ポスト先ノード (D-116): 開いた時点の内容で初回評価
  }

  void _applyPrefill() {
    if (_mentionPrefill != null && _text.text.isEmpty) {
      _text.text = _mentionPrefill!;
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
    }
    if (_cwPrefill != null) {
      _cwOn = true;
      _cw.text = _cwPrefill!;
    }
    _prefillPending = false;
  }

  void _onFocusChanged() {
    if (_focus.hasFocus && _prefillPending) _applyPrefill();
    _syncStickHeight();
  }

  /// 意味のある入力があるか(自動入力のメンション/CW だけなら「無し」扱い)。
  bool get _hasDraftContent {
    final t = _text.text.trim();
    final mentionOnly = t.isEmpty || t == (_mentionPrefill?.trim() ?? '');
    final cwCustom = _cwOn && _cw.text.trim().isNotEmpty && _cw.text.trim() != (_cwPrefill ?? '');
    return !mentionOnly || _files.isNotEmpty || _poll != null || cwCustom;
  }

  ComposeDraft _draftNow(String id) => ComposeDraft(id: id, targetKey: _draftKey, createdAt: DateTime.now(), text: _text.text, cw: _cw.text, cwOn: _cwOn, files: _draftFiles, target: widget.target);

  void _saveDraft({bool asNew = false}) {
    if (_text.text.trim().isEmpty && _cw.text.trim().isEmpty && _files.isEmpty) return; // 中身の無い下書きは残さない
    final id = asNew ? ComposeDraftsStore.newId() : (_draftId ?? ComposeDraftsStore.newId());
    _draftId = id;
    _drafts.save(id, _draftNow(id));
  }

  /// 「下書き」(D-176): 下書き FOW — 保存して閉じる / 別の下書きを開く / 消す。
  Future<void> _openDrafts() async {
    final r = await showDraftsFow(ref, currentDraftId: _draftId, hasContent: _canDraft, column: _column, ownerId: _ownerId);
    if (!mounted || r == null) return;
    switch (r) {
      case DraftsSaveAndClose(asNew: final asNew):
        _saveDraft(asNew: asNew);
        _skipDraftOnDispose = true;
        widget.onClose?.call();
      case DraftsLoad(draft: final d):
        // 書きかけがあれば自分の下書きとして残してから差し替える。
        if (_canDraft && d.id != _draftId) _saveDraft();
        // 相手の違う下書き(別の投稿への返信など)は、その相手のコンポーザーで開き直す(2026-11-26: 返信の下書きは元の返信に付く)。
        final other = d.target;
        if (other != null && d.targetKey != _draftKey) {
          _skipDraftOnDispose = true;
          final column = _column;
          // 閉じたあとは ref を使えないので、先に取っておく。
          final manager = ref.read(overlayManagerProvider);
          final router = ref.read(routerProvider);
          widget.onClose?.call();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(showComposerWith(other, manager: manager, router: router, column: column, initialText: d.text, initialFiles: d.files));
          });
          return;
        }
        setState(() {
          _draftId = d.id;
          _text.text = d.text;
          _text.selection = TextSelection.collapsed(offset: _text.text.length);
          _cwOn = d.cwOn;
          _cw.text = d.cw;
          _files
            ..clear()
            ..addAll([for (final f in d.files) _Attachment(bytes: f.bytes, name: f.name, mimeType: f.mimeType)..sensitive = f.sensitive]);
        });
    }
  }

  /// ✕ / 余白クリック等での閉じ方 (D-051):
  /// - 常駐 stick: 自動入力のメンションだけなら黙って閉じる。入力がある場合は
  ///   「下書きに保存 / 破棄」をポップアップで確認してから閉じる。
  /// - 通常/引用: 確認なしで閉じる(dispose で自動的に下書きへ入る)。
  Future<void> _handleClose() async {
    if (!_hasDraftContent) {
      _skipDraftOnDispose = true; // メンションだけなら下書きも残さない
      widget.onClose?.call();
      return;
    }
    // メンション以外の入力があるときのキャンセル (D-176 改 / D-177): ポップアップ
    // 「下書きに保存しますか」= 保存 / 変更を破棄 / キャンセル(編集に戻る)、
    // 開いている下書きなら「下書きを上書きしますか」= 上書き / 新規保存 / 変更を破棄 / キャンセル。
    final manager = ref.read(overlayManagerProvider);
    final editing = _draftId != null;
    final pick = await manager.showChoiceAlert<_CloseChoice>(
      id: 'composer.close',
      title: editing ? context.l10n.composeCloseOverwriteTitle : context.l10n.composeCloseSaveTitle,
      message: editing ? context.l10n.composeCloseOverwriteMessage : context.l10n.composeCloseSaveMessage,
      choices: [
        if (editing) ...[
          RasqAlertChoice(context.l10n.composeCloseOverwrite, _CloseChoice.overwrite, primary: true, key: const ValueKey('composer.close.overwrite')),
          RasqAlertChoice(context.l10n.composeCloseSaveNew, _CloseChoice.saveNew, key: const ValueKey('composer.close.saveNew')),
        ] else
          RasqAlertChoice(context.l10n.composeCloseSave, _CloseChoice.overwrite, primary: true, key: const ValueKey('composer.close.save')),
        RasqAlertChoice(context.l10n.composeCloseDiscard, _CloseChoice.discard, destructive: true, key: const ValueKey('composer.close.discard')),
      ],
      cancelText: context.l10n.composeCancel,
    );
    if (!mounted || pick == null) return;
    switch (pick) {
      case _CloseChoice.overwrite:
        _saveDraft();
      case _CloseChoice.saveNew:
        _saveDraft(asNew: true);
      case _CloseChoice.discard:
        break; // 保存済みの下書きは元のまま、今の変更は捨てる
    }
    _skipDraftOnDispose = true; // dispose では触らない
    widget.onClose?.call();
  }

  /// 添付をメディア加工プラグインへ (D-167、CONTRACT §2.2)。
  Future<void> _editAttachment(_Attachment a) async {
    if (!_files.contains(a)) return;
    // 加工 (D-173): 基本動作は pro_image_editor、プラグイン(wasm / ONNX / アセットに無いフィルター)は
    // その下段バーからメディアエディター (D-169) へバイパス。結果(本サイズ)で添付を差し替える。
    // 動画は PlusEdit モード (D-713) へも: 加工の画面の「PlusEdit で編集」で閉じて、レイヤーのタイムラインで編集する。

    // 通常の編集 ⇄ PlusEdit (D-767 / D-770): 「PlusEdit で編集」で置いたレイヤーを持って PlusEdit へ、PlusEdit の「通常の編集に戻る」で
    // 焼き込んだ動画と透明なコマを持って通常の編集へ、を何度でも。
    var bytes = a.bytes;
    var name = a.name;
    // 種類が分からない / 拡張子が音声なのに動画と言われた添付は、名前から (D-942: m4a が `video/mp4` で来ると動画として開いていた)。
    var mime = mediaMimeFor(name, reported: a.mimeType) ?? a.mimeType ?? 'image/png';
    final isVideo = mime.startsWith('video/');
    final isAudio = mime.startsWith('audio/');
    // 動画 / 音声の加工では、書き出しの始めの全画面の広告を読んでおく (D-747)。
    if (isVideo || isAudio) _preloadExportAd();
    MediaEditorOverlay? overlay;
    MediaEditResult? result;
    while (true) {
      var toPlusEdit = false;
      ({List<ProEditorLayerExport> layers, Size reference})? carried;
      result = await context.pushProMediaEditor(bytes: bytes, name: name, mimeType: mime, deferVideo: true, overlay: overlay, extraActions: [
        // 音声の編集でも (D-944): PlusEdit では音声のオブジェクトとして開く。
        if (isVideo || isAudio)
          ProEditorExtraAction(id: 'exedit', label: context.l10n.plusEditOpenFromEditor, icon: Icons.view_timeline_outlined, glyph: RasqGlyph.plusEdit, onTap: (editor) async {
            try {
              carried = await editor.captureLayers();
            } catch (e) {
              debugPrint('composer: capture layers $e');
            }
            toPlusEdit = true;
            editor.close();
          }),
      ]);
      if (!toPlusEdit || !mounted) break;
      result = await context.pushPlusEdit(bytes: bytes, name: name, defer: true, layers: carried?.layers ?? const [], reference: carried?.reference, overlay: overlay, backToEditor: true);
      if (!mounted || result == null || !result.backToEditor) break;
      bytes = result.bytes;
      name = result.name ?? name;
      mime = result.mimeType;
      overlay = result.overlay;
    }
    final edited = result;
    if (!mounted || edited == null) return;
    // 動画の書き出しは裏で (D-742): 待つ間はコンポーザーを畳んで、ほかの画面を見られる。
    if (edited.job case final job?) return _runExport(a, job);
    final i = _files.indexOf(a);
    if (i < 0) return;
    setState(() => _files[i] = _Attachment(bytes: edited.bytes, name: edited.name ?? a.name, mimeType: edited.mimeType)..sensitive = a.sensitive);
  }

  /// 動画を裏で書き出す (D-742、ユーザー指定 2026-11-27「動画系の変換 / 書き出し中に、コンポーザーを stick にしてほかの画面を
  /// 見られるように。そのタイルに小さい広告、変換の始めに全画面の広告」): 始めに全画面の広告(読めていれば、書き出しは待たない)、
  /// コンポーザーは畳んで後ろを触れるように(見出しの「書き出し中…」と 開く / キャンセル、進み具合、バナーの広告)。
  /// 終わったら添付を差し替えて開き直す。失敗したら元の添付のまま知らせる。「キャンセル」で止めて元の添付のまま (D-747)。
  /// 書き出しの間は送れない。
  Future<void> _runExport(_Attachment a, MediaExportJob job) async {
    final progress = ValueNotifier<double?>(null);
    final cancel = MediaExportCancel();
    setState(() {
      _exporting[a] = progress;
      _exportCancels[a] = cancel;
    });
    _collapseForExport();
    unawaited(_showExportStartAd());
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    try {
      final r = await job((v) {
        if (!cancel.cancelled) progress.value = v;
      }, cancel);
      if (cancel.cancelled) return;
      if (!mounted) {
        // 書き出しの途中で閉じた (D-971、ユーザー指定 2026-12-17「書き出し中の FOW が消えても、裏で動き続けて下書きを更新」):
        // 閉じたときに残した下書き(元の添付のまま)の、その添付を書き出した結果に差し替える。
        final key = _closedDraftKey;
        final at = _closedFiles?.indexOf(a) ?? -1;
        if (key == null || at < 0) return;
        final drafts = _drafts;
        final file = ComposerInitialFile(bytes: r.bytes, name: r.name ?? a.name, mimeType: r.mimeType, sensitive: a.sensitive);
        // 閉じたときの保存はマイクロタスクに回しているので、その後に差し替える。
        Future.microtask(() {
          try {
            if (drafts.replaceFile(key, at, file)) messenger?.showSnackBar(SnackBar(content: Text(l.composeMediaExportDraftUpdated)));
          } catch (_) {/* store ごと破棄済み */}
        });
        return;
      }
      final i = _files.indexOf(a);
      if (i >= 0) setState(() => _files[i] = _Attachment(bytes: r.bytes, name: r.name ?? a.name, mimeType: r.mimeType)..sensitive = a.sensitive);
      messenger?.showSnackBar(SnackBar(content: Text(l.composeMediaExportDone)));
    } catch (e) {
      if (cancel.cancelled) return; // 止めた(知らせはキャンセルのときに出した)
      debugPrint('composer export: $e');
      messenger?.showSnackBar(SnackBar(content: Text(l.composeMediaExportFailed('$e'))));
    } finally {
      progress.dispose();
      if (mounted && _exporting[a] == progress) {
        setState(() {
          _exporting.remove(a);
          _exportCancels.remove(a);
        });
        if (_exporting.isEmpty) _expandFromExport();
      }
    }
  }

  /// 書き出しの途中で閉じたときに残した下書きの鍵と、そのときの添付の並び (D-971)。
  String? _closedDraftKey;
  List<_Attachment>? _closedFiles;

  /// 書き出しを止める口(添付 → 止める口、D-747)。
  final Map<_Attachment, MediaExportCancel> _exportCancels = {};

  /// 「キャンセル」(D-747): 書き出しを止め、元の添付のまま開き直す。
  void _cancelExports() {
    if (_exporting.isEmpty) return;
    for (final c in _exportCancels.values) {
      c.cancel();
    }
    setState(() {
      _exporting.clear();
      _exportCancels.clear();
    });
    _expandFromExport();
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(context.l10n.composeMediaExportCancelled)));
  }

  /// 全画面の広告を読んでおく(加工を開いたとき、D-747): 書き出しの始めにすぐ出せるように。
  void _preloadExportAd() {
    if (!ref.read(exportAdAllowedProvider)) return;
    final network = ref.read(exportAdNetworkProvider);
    if (network == null) return;
    unawaited(ref.read(exportAdSdkProvider).loadFullscreen(network: network, config: ref.read(exportAdConfigProvider)).then((_) {}, onError: (_) {}));
  }

  /// 書き出しの始めの全画面の広告 (D-742 → D-747、ユーザー指定 2026-11-28「書き出しを始めた直後に 1 回」): 加工を開いたときから
  /// 読んでおき、始めてから少しのうちに読めていれば出す。読めなければ出さない(あとから急に出ないように)。見守り中・出せない端末では出さない。
  Future<void> _showExportStartAd() async {
    if (!ref.read(exportAdAllowedProvider)) return;
    final network = ref.read(exportAdNetworkProvider);
    if (network == null) return;
    final sdk = ref.read(exportAdSdkProvider);
    try {
      final ready = await sdk.loadFullscreen(network: network, config: ref.read(exportAdConfigProvider)).timeout(const Duration(seconds: 3), onTimeout: () => false);
      if (ready && mounted && _exporting.isNotEmpty) await sdk.showFullscreen();
    } catch (_) {}
  }

  /// 畳んだタイルのバナーの広告の高さ(これが全部見える高さに畳む、D-747)。
  static const exportBannerHeight = 100.0;

  /// 畳んだ高さ: 見出し・進み具合・バナーが全部入る高さ(画面に対する割合)。
  double _exportStickFactor(FowSpec spec) {
    final mq = MediaQuery.of(context);
    final avail = mq.size.height - mq.padding.vertical;
    // ハンドル 18 + 見出し 44 + 進み具合 20 + 余白 + バナー + 下の余白。
    const need = 18 + 44 + 20 + RasqSpacing.sm * 3 + exportBannerHeight + RasqSpacing.md;
    if (avail <= 0) return spec.minHeightFactor;
    return (need / avail).clamp(spec.minHeightFactor, 0.6).toDouble();
  }

  /// 畳む: 後ろを触れるように(バリアを外す)して、見出し・進み具合・バナーの入る高さへ。
  void _collapseForExport() {
    if (_exportCollapsed) return;
    final spec = widget.spec;
    _heightBeforeExport = spec?.heightFactor.value;
    setState(() => _exportCollapsed = true);
    if (spec != null) spec.heightFactor.value = _exportStickFactor(spec);
    widget.exportBarrier?.value = false;
    ref.read(overlayManagerProvider).requestRebuild();
  }

  /// 開き直す(「開く」/ 書き出しが終わった / キャンセル)。書き出し中に開いたら、後ろはまた覆う(送れないのは同じ)。
  void _expandFromExport() {
    if (!_exportCollapsed) return;
    final spec = widget.spec;
    setState(() => _exportCollapsed = false);
    if (spec != null && _heightBeforeExport != null) spec.heightFactor.value = _heightBeforeExport!;
    widget.exportBarrier?.value = true;
    ref.read(overlayManagerProvider).requestRebuild();
  }

  final _exportStickScroll = ScrollController();

  /// 畳んだ高さの見積もりが足りなければ(ホストのフッター・インセットのぶん)、はみ出したぶんだけ FOW を伸ばす。
  void _fitExportStick() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final spec = widget.spec;
      if (!mounted || !_exportCollapsed || spec == null || !_exportStickScroll.hasClients) return;
      final pos = _exportStickScroll.position;
      final over = pos.maxScrollExtent;
      if (over <= 0.5) return;
      // いまの高さ(割合)と、見えている高さから、1 割合あたりの px を出して足す。
      final pxPerFactor = (pos.viewportDimension + 60) / spec.heightFactor.value;
      if (pxPerFactor <= 0) return;
      spec.heightFactor.value = (spec.heightFactor.value + (over + 2) / pxPerFactor).clamp(spec.minHeightFactor, 0.7).toDouble();
    });
  }

  /// 畳んだときのタイル (D-747、ユーザー指定 2026-11-28): 見出しに「書き出し中…」と 開く / キャンセル、その下に進み具合と
  /// バナーの広告(全部見える高さを取っておく)。
  Widget _exportStick(BuildContext context) {
    _fitExportStick();
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    final progress = _exporting.values.firstOrNull;
    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        key: const ValueKey('composer.export.stick'),
        controller: _exportStickScroll,
        padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.xs, RasqSpacing.page, RasqSpacing.sm),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // 見出し: キャンセル / 書き出し中… / 開く(ほかの FOW の見出しと同じ並び)。
          SizedBox(
            height: 44,
            child: Row(children: [
              TextButton(
                key: const ValueKey('composer.export.cancel'),
                onPressed: _cancelExports,
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32), alignment: Alignment.centerLeft),
                child: Text(l.composeCancel, style: RasqTypography.bodySmall.copyWith(color: tokens.danger)),
              ),
              Expanded(
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.movie_creation_outlined, size: 18, color: scheme.primary),
                  const SizedBox(width: 6),
                  Flexible(child: Text(l.composeMediaExportHeader, key: const ValueKey('composer.export.title'), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700), maxLines: 1, overflow: TextOverflow.ellipsis)),
                ]),
              ),
              TextButton(
                key: const ValueKey('composer.export.open'),
                onPressed: _expandFromExport,
                style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32), alignment: Alignment.centerRight),
                child: Text(l.composeMediaExportOpen, style: RasqTypography.bodySmall.copyWith(color: tokens.link, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
          if (progress != null)
            ValueListenableBuilder<double?>(
              valueListenable: progress,
              builder: (_, v, _) => SizedBox(
                height: 20,
                child: Row(children: [
                  Expanded(child: LinearProgressIndicator(key: const ValueKey('composer.export.progress'), value: v)),
                  const SizedBox(width: RasqSpacing.sm),
                  Text(v == null ? '…' : '${(v * 100).round()}%', style: RasqTypography.caption),
                ]),
              ),
            ),
          const SizedBox(height: RasqSpacing.sm),
          // バナーの広告: 高さを取っておく(読めるまで / 読めなくても、ほかの行が動かないように)。
          const SizedBox(key: ValueKey('composer.export.adArea'), height: exportBannerHeight, child: Center(child: ExportAdSlot(key: ValueKey('composer.export.ad'), maxHeight: exportBannerHeight))),
        ]),
      ),
    );
  }

  /// 本文の変化をテキスト加工プラグインへ (D-167、CONTRACT §2.3)。200ms デバウンス。
  /// switch がオンで、このコンポーザーでオン(チップ)のプラグインだけ (契約 v0.14)。
  void _scheduleTextPlugins() {
    final plugins = [for (final a in ref.read(composerTextPluginsProvider)) if (_textPluginIsOn(a)) a.plugin];
    if (plugins.isEmpty) return;
    _slots ??= ref.read(slotPluginsProvider.notifier);
    _textPluginTimer?.cancel();
    _textPluginTimer = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      final sel = _text.selection;
      final actions = ref.read(composerTextPluginsProvider);
      for (final p in plugins) {
        final decl = actions.where((a) => a.plugin.id == p.id).firstOrNull?.decl;
        ref.read(slotPluginsProvider.notifier).textChanged(
          p,
          // プラグインの FOW は、このプラグインのボタンにつながった形で(2026-11-26)。
          anchor: _textPluginRect(p.id),
          anchorIcon: decl == null ? null : Icon(PostRow.iconFor(decl.icon, Icons.extension_outlined), size: 20),
          token: _textToken,
          text: _text.text,
          selectionStart: sel.isValid ? sel.start : _text.text.length,
          selectionEnd: sel.isValid ? sel.end : _text.text.length,
          // インライン FOW (D-169): MFM ピッカーと同じく、コンポーザーの子として同じカラムに。
          fowOwner: _ownerId,
          column: _column,
          onReplace: (start, end, text) {
            if (!mounted) return;
            final cur = _text.text;
            if (start < 0 || end < start || end > cur.length) return;
            _text.value = TextEditingValue(text: cur.replaceRange(start, end, text), selection: TextSelection.collapsed(offset: start + text.length));
            _syncStickHeight();
          },
        );
      }
    });
  }

  bool? _attachTop;
  void _onGeometry() {
    final top = (widget.spec ?? widget.hostSpec)?.attachTop ?? false;
    if (top != _attachTop && mounted) setState(() => _attachTop = top);
  }

  @override
  void dispose() {
    widget.replyFollows?.removeListener(_onReplyFollows);
    _exportStickScroll.dispose();
    (widget.spec ?? widget.hostSpec)?.geometryRev.removeListener(_onGeometry);
    _textPluginTimer?.cancel();
    _mentionTimer?.cancel();
    _tagTimer?.cancel();
    _slots?.textDone(_textToken);
    // 余白クリック/ページ遷移などで閉じたときの自動下書き (D-051)。
    // unmount 中は provider を変更できないためマイクロタスクへ遅延する。
    if (!_skipDraftOnDispose && _hasDraftContent && (_text.text.trim().isNotEmpty || _cw.text.trim().isNotEmpty || _files.isNotEmpty)) {
      final drafts = _drafts;
      final key = _draftId ?? ComposeDraftsStore.newId();
      // 書き出しの途中なら、終わったときにこの下書きを更新する (D-971)。書き出しは止めない。
      if (_exporting.isNotEmpty) {
        _closedDraftKey = key;
        _closedFiles = [..._files];
      }
      final d = _draftNow(key);
      Future.microtask(() {
        try {
          drafts.save(key, d);
        } catch (_) {/* アプリ終了などで store ごと破棄済みなら諦める */}
      });
    }
    _targetEval?.cancel();
    _focus.removeListener(_onFocusChanged);
    _text.dispose();
    _cw.dispose();
    _focus.dispose();
    _poll?.dispose();
    super.dispose();
  }

  /// 常駐 stick (D-050): 送信後に下書きをリセットして縮小状態へ戻る。
  void _resetDraft() {
    _text.clear();
    _cw.clear();
    _cwOn = false;
    _files.clear();
    _poll?.dispose();
    _poll = null;
    _error = null;
    _suggestedPostAs = null; // 下書きが消えたのでサジェストも仕切り直し (D-116)
    _suggestedFallback = null;
    _matchedTargets = const [];
    if (widget.target is ComposeReply) _prefillPending = true; // 次の返信用に再アーム
    _focus.unfocus();
  }

  /// 選択範囲を [prefix]…[suffix] で包む。カーソルは中身部分(サフィックス
  /// 直前)へ — MFM 挿入後にそのまま本文を打てる (D-045)。
  void _wrapSelection(String prefix, String suffix) {
    final v = _text.value;
    final sel = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
    final selected = v.text.substring(sel.start, sel.end);
    final next = v.text.replaceRange(sel.start, sel.end, '$prefix$selected$suffix');
    _text.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: sel.start + prefix.length + selected.length));
    setState(() {});
  }

  /// 投稿先アカウント (D-089): アカウントバンドルタイルで選ぶ。null は
  /// 現在アカウント。通常投稿(ComposeNormal)のみ — 返信/引用/DM は対象の
  /// 投稿が属するアカウント文脈に固定する。
  AccountSession? _postAs;
  bool _targetsOpen = false;

  /// RASQ 指定 (D-271): バンドルタイルの RASQ アカウントの行を**長押し**すると、SNS ではなく RASQ アカウントとして投稿する
  /// (アカウントページの「投稿」に出る。本文 1000 文字 + 画像 4 枚、第一期は 3 件まで)。通常の新規投稿のときだけ。
  bool _rasqTarget = false;

  /// RASQ 指定を、ポスト先ノードの一致で自動で入れたか (D-283)。手で入り切りしたら false。
  bool _rasqSuggested = false;

  int get _maxFiles => _fileLimit(hasVideo: _files.any(_videoAttachment));

  int _fileLimit({required bool hasVideo}) {
    if (_memo) return 0;
    if (_isDm) return 1;
    return _rasqTarget
        ? rasqPostMaxImages
        : _attachmentLimit(_session, _selectedAttachmentTargets, hasVideo: hasVideo);
  }

  Iterable<AccountSession> get _selectedAttachmentTargets sync* {
    if (!_multiSelect || widget.target is! ComposeNormal) return;
    final primary = _session?.account.key;
    for (final session in [
      ...ref.read(usableSessionsProvider),
      if (_rasqLinkEnabled) _rasqLinkSession,
    ]) {
      if (session.account.key != primary &&
          (_multiSel['${session.account}'] ?? _selNone) != _selNone) {
        yield session;
      }
    }
  }

  static bool _videoAttachment(_Attachment file) =>
      file.uploadMimeType?.startsWith('video/') ?? false;

  int _attachmentLimit(SnsSession? primary, Iterable<AccountSession> linked, {required bool hasVideo}) {
    final registry = ref.read(pluginRegistryProvider);
    int allowedFor(SnsSession? sns) {
      final max = sns?.maxPostAttachments ?? 4;
      return hasVideo && sns?.account.kind == SnsKind.bluesky
          ? math.min(max, 1)
          : max;
    }
    var limit = allowedFor(primary);
    for (final target in linked) {
      final allowed = target.pluginId == rasqLinkPluginId
          ? rasqPostMaxImages
          : allowedFor(registry.session(target));
      limit = math.min(limit, allowed);
    }
    return limit;
  }

  Iterable<SnsSession> _composeSnsSessions(SnsSession? primary, Iterable<AccountSession> linked) sync* {
    if (primary != null) yield primary;
    final registry = ref.read(pluginRegistryProvider);
    for (final target in linked) {
      if (target.pluginId != rasqLinkPluginId) yield registry.session(target);
    }
  }

  /// 複数選択モード (D-128): アカウントごとに 非選択(0)→ 通常投稿(1)→
  /// **ノードを通した連動投稿**(2, ポスト先グラフにそのアカウントの
  /// ノード設定がある場合のみ)を循環する。選択分は送信時に連動投稿される。
  bool _multiSelect = false;
  final Map<String, int> _multiSel = {};
  static const _selNone = 0, _selNormal = 1, _selLinked = 2;

  /// composercfg(アカウント別のポスト先設定, D-125/D-129/D-130)。
  Future<Map<String, ComposerAccountFilter>> _composerAccountCfg() async {
    try {
      final accKey = ref.read(currentAccountProvider)?.key;
      final area = await ref.read(settingsAreaProvider(nodeprogAreaFor(accKey, 'composer')).future);
      final raw = area['composercfg'];
      if (raw is! String) return const {};
      final out = <String, ComposerAccountFilter>{};
      (jsonDecode(raw) as Map).cast<String, Object?>().forEach((k, v) => out[k] = ComposerAccountFilter.fromJson((v as Map).cast<String, Object?>()));
      return out;
    } catch (_) {
      return const {};
    }
  }

  /// 連動の絞り込み (D-131): composer.linkgate を下書きで評価する。
  Future<Map<String, bool>> _linkGates() async {
    try {
      final accKey = ref.read(currentAccountProvider)?.key;
      final raw = await readNodeGraphRaw((a) => ref.read(settingsAreaProvider(a).future), accKey, 'composer');
      if (raw == null) return const {};
      final graph = NodeGraph.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
      final me = ref.read(currentUserProvider);
      final draft = Post(id: 'draft', account: me.account, author: me, createdAt: DateTime.now(), body: _text.text);
      final session = ref.read(currentSnsSessionProvider);
      SnsSession? sessionForAccount(String label) {
        final s = ref.read(sessionsProvider).value?.sessions.where((x) => '${x.account}' == label || x.account.key == label).firstOrNull;
        return s == null ? null : ref.read(pluginRegistryProvider).session(s);
      }

      return await composerLinkGates(
        graph,
        draft,
        fetch: session == null ? null : (kid) => resolveNodeFetch(session, kid, sessionFor: sessionForAccount, rasqMine: _rasqMine, kindBlocked: childKindBlocked(ref.read(childGateProvider))),
      );
    } catch (_) {
      return const {};
    }
  }

  /// 投稿加工(正規表現, D-130)のルール。ポスト先グラフの composer.regex から。
  Future<List<(String, String, String)>> _regexRules() async {
    try {
      final accKey = ref.read(currentAccountProvider)?.key;
      final raw = await readNodeGraphRaw((a) => ref.read(settingsAreaProvider(a).future), accKey, 'composer');
      if (raw == null) return const [];
      return composerRegexRules(NodeGraph.fromJson((jsonDecode(raw) as Map).cast<String, Object?>()));
    } catch (_) {
      return const [];
    }
  }

  /// ポスト先グラフにノード設定(ポスト先/フォールバック)があるアカウント。
  Future<Set<String>> _linkedCapableAccounts() async {
    try {
      final accKey = ref.read(currentAccountProvider)?.key;
      final raw = await readNodeGraphRaw((a) => ref.read(settingsAreaProvider(a).future), accKey, 'composer');
      if (raw == null) return const {};
      final graph = NodeGraph.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
      return {
        for (final n in graph.nodes)
          if (n.type == 'composer.target' || n.type == 'composer.fallback')
            if ((n.inputs.where((i) => i.label == 'アカウント').firstOrNull?.value ?? '').trim().isNotEmpty) // l10n-ignore
              n.inputs.where((i) => i.label == 'アカウント').firstOrNull!.value!.trim(), // l10n-ignore
      };
    } catch (_) {
      return const {};
    }
  }

  Set<String> _linkable = const {};

  /// RASQ としての自分の投稿(ポスト先の絞り込みで、RASQ のタブの「自分の投稿」と比べる。D-286)。
  Future<List<Post>> _rasqMine() async {
    final api = ref.read(rasqAccountPageApiProvider);
    final me = ref.read(orgateAccountProvider).value;
    if (api == null || me == null) return const [];
    try {
      return [for (final p in (await api.posts(me.handle)).posts) if (p.rebroadedBy == null) p.toPost()];
    } catch (_) {
      return const [];
    }
  }

  /// RASQ への連動投稿 (D-286)。設定「投稿コンポーザー → RASQ アカウントへも連動投稿する」(既定 off)+ RASQ にログイン中のときだけ。
  bool get _rasqLinkEnabled => ref.read(orgateAccountProvider).value != null && (ref.read(settingsAreaProvider('composer.prefs')).value ?? const {})['rasqLinked'] == true;

  /// 連動の計画は [AccountSession] で持つので、RASQ は仮のセッション(pluginId = [rasqLinkPluginId])で表す。
  /// 送るときに見分けて、SNS のプラグインではなく Central へ投稿する。
  AccountSession get _rasqLinkSession {
    final rasq = ref.read(rasqAccountProvider);
    return AccountSession(account: rasq.account, pluginId: rasqLinkPluginId, token: '', createdAt: DateTime.fromMillisecondsSinceEpoch(0), displayName: rasq.displayName, avatarUrl: rasq.avatarUrl);
  }

  Future<void> _cycleMulti(String label) async {
    if (_linkable.isEmpty) _linkable = await _linkedCapableAccounts();
    if (!mounted) return;
    setState(() {
      final cur = _multiSel[label] ?? _selNone;
      _multiSel[label] = cur == _selNone
          ? _selNormal
          : cur == _selNormal
              ? (_linkable.contains(label) ? _selLinked : _selNone)
              : _selNone;
    });
  }

  /// ポスト先ノードの実行 (D-116): 下書き内容で `composer` スコープの条件を
  /// 評価して投稿先をサジェストする。手動選択(_postAs)が常に優先。
  AccountSession? _suggestedPostAs;
  List<String> _matchedTargets = const [];

  /// 代わりのフォーマットで投稿 (D-126): サジェストがフォールバック経由の
  /// とき、送信時に適用するフォーマット({'format': ..., 'cw': ...})。
  Map<String, String>? _suggestedFallback;
  Timer? _targetEval;

  AccountSession? get _effectivePostAs => _postAs ?? _suggestedPostAs;

  /// 送り先は、持っている [AccountSession] をそのまま使わず、今使ってよいセッション ([usableSessionsProvider]) から
  /// key で引き直す(セキュリティ確認 2026-11-11 の #10)。開いているあいだに保護者がその SNS / サーバーを止めたら null(送れない)。
  SnsSession? get _session {
    final t = _effectivePostAs;
    if (t != null) {
      final live = _usableSession(t.account.key);
      return live == null ? null : ref.read(pluginRegistryProvider).session(live);
    }
    return ref.read(currentSnsSessionProvider);
  }

  AccountSession? _usableSession(String key) => ref.read(usableSessionsProvider).where((s) => s.account.key == key).firstOrNull;

  /// 送る直前の確かめ直し (#9 / #10): 待ち(検閲の遅延 / アップロード / 確認)のあいだに、見守りで投稿 / DM / 添付を止めたり、
  /// 送り先の SNS を止めたりしていたら、理由を出して false。[accountKey] = 送り先のアカウント(RASQ へは null)。
  bool _stillAllowed(_SendPlan plan, {String? accountKey, bool dm = false}) {
    final why = childComposeFeatureBlock(ref.read(childGateProvider), dm: dm, direct: plan.direct, media: plan.files.isNotEmpty) ??
        (accountKey != null && _usableSession(accountKey) == null ? appL10n.composeTargetUnavailable : null);
    if (why == null) return true;
    if (mounted) setState(() => _error = why);
    return false;
  }

  void _scheduleTargetEval() {
    if (widget.target is! ComposeNormal) return;
    _targetEval?.cancel();
    _targetEval = Timer(const Duration(milliseconds: 400), _evalComposerTargets);
  }

  /// 下書きでポスト先グラフを評価した選択肢(通常 → フォールバック,
  /// D-116/D-126/D-128)。グラフ未設定/失敗は空。
  Future<List<(String, Map<String, String>?)>> _composerChoices() async {
    try {
      final accKey = ref.read(currentAccountProvider)?.key;
      final raw = await readNodeGraphRaw((a) => ref.read(settingsAreaProvider(a).future), accKey, 'composer');
      if (raw == null || !mounted) return const [];
      final graph = NodeGraph.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
      final me = ref.read(currentUserProvider);
      // 条件評価用の下書き投稿(本文/注釈/添付数が条件タグの対象)。
      final draft = Post(
        id: 'draft',
        account: me.account,
        author: me,
        createdAt: DateTime.now(),
        body: _text.text,
        contentWarning: _cwOn && _cw.text.trim().isNotEmpty ? _cw.text.trim() : null,
        media: [for (var i = 0; i < _files.length; i++) MediaItem(id: 'draft$i', type: MediaType.image, url: Uri.parse('draft:$i'))],
      );
      final storageArea = storageSafeAreaFor(accKey);
      // 基準取得 (D-125): 絞り込みの基準(そのアカウントの投稿/リアクション/
      // 返信)を各アカウントのセッションから引けるようにする。
      final session = ref.read(currentSnsSessionProvider);
      SnsSession? sessionForAccount(String label) {
        final s = ref.read(sessionsProvider).value?.sessions.where((x) => '${x.account}' == label || x.account.key == label).firstOrNull;
        return s == null ? null : ref.read(pluginRegistryProvider).session(s);
      }

      // フォールバック込みの選択 (D-126): 通常候補 → 代替フォーマット候補。
      return await composerTargetChoices(
        graph,
        draft,
        fetch: session == null ? null : (kid) => resolveNodeFetch(session, kid, sessionFor: sessionForAccount, rasqMine: _rasqMine, kindBlocked: childKindBlocked(ref.read(childGateProvider))),
        storageRead: (slot) async => (await ref.read(settingsAreaProvider(storageArea).future))[slot],
      );
    } catch (_) {
      return const []; // グラフ未設定/読めない → サジェストなし
    }
  }

  Future<void> _evalComposerTargets() async {
    if (!mounted) return;
    final choices = await _composerChoices();
    if (!mounted) return;
    final sessions = ref.read(sessionsProvider).value?.sessions ?? const <AccountSession>[];
    AccountSession? find(String label) =>
        label.isEmpty || label == '現在のアカウント' ? null : sessions.where((s) => '${s.account}' == label || s.account.key == label).firstOrNull; // l10n-ignore
    // 投稿アカウントの自動選択 (D-131: その他の設定 → 投稿コンポーザー)。
    // オフでも一致マーク/並び替えは出す(自動で顔は切り替えない)。
    final autoAccount = (ref.read(settingsAreaProvider('composer.prefs')).value ?? const {})['autoAccount'] != false;
    // RASQ アカウントのポスト先ノード (D-283): いちばんに一致したら、RASQ 指定にする(手で選んでいないとき、通常の投稿だけ)。
    // 一致しなくなったら、自動で入れたぶんだけ戻す。
    final rasqLabel = ref.read(orgateAccountProvider).value == null ? null : '${ref.read(rasqAccountProvider).account}';
    final rasqFirst = autoAccount && rasqLabel != null && choices.isNotEmpty && choices.first.$1 == rasqLabel && widget.target is ComposeNormal && _postAs == null;
    setState(() {
      if (rasqFirst && !_rasqTarget) {
        _rasqTarget = true;
        _rasqSuggested = true;
      } else if (!rasqFirst && _rasqSuggested) {
        _rasqTarget = false;
        _rasqSuggested = false;
      }
      _matchedTargets = [for (final c in choices) c.$1];
      _suggestedPostAs = !autoAccount || choices.isEmpty ? null : find(choices.first.$1);
      _suggestedFallback = !autoAccount || choices.isEmpty ? null : choices.first.$2;
    });
  }

  /// ポスト先ノードの条件に一致した順位(タイルのソート用)。不一致は末尾。
  int _targetRank(AccountSession s) {
    final i = _matchedTargets.indexWhere((l) => l == '${s.account}' || l == s.account.key);
    return i < 0 ? _matchedTargets.length : i;
  }

  /// 投稿先のカスタマイズ (D-089/D-126): 完全に別ページ(アカウントごと
  /// タブ選択形式。グラフでの編集は … メニューの「グラフで編集」)。
  Future<void> _openTargetCustomize() async {
    // 設定を編集している間も下書きの State は保持する。
    final manager = ref.read(overlayManagerProvider);
    final router = ref.read(routerProvider);
    final owner = _ownerId;
    bool suspendComposer(RasqOverlayEntry entry) => entry.id == owner || entry.ownerId == owner;
    manager.setFowSuspend(suspendComposer);
    try {
      await router.push<void>(Routes.composerConfig);
    } finally {
      manager.releaseFowSuspend(suspendComposer);
    }
  }

  /// アカウントバンドルタイル (D-089/D-091): アバタータップで出てくる。
  /// RASQ アカウントの顔 + 投稿先リスト。サイドバー(D-087)と同じ作法
  /// (バンドル=素の @handle、個別=handle@instance)。ヘッダー行タップで閉じる。
  Widget _bundleTile(ColorScheme scheme, RasqTokens tokens) {
    final rasq = ref.watch(rasqAccountProvider);
    final sessions = ref.watch(sessionsProvider).value?.sessions ?? const <AccountSession>[];
    final selectedKey = (_effectivePostAs ?? ref.watch(currentAccountSessionProvider))?.account.key;
    // ポスト先ノードの条件に一致したアカウントを上へ (D-116: 投稿内容による
    // 投稿アカウントのソート)。一致なし/グラフなしなら元の並びのまま。
    final ordered = [...sessions]
      ..sort((a, b) {
        final r = _targetRank(a).compareTo(_targetRank(b));
        return r != 0 ? r : sessions.indexOf(a).compareTo(sessions.indexOf(b)); // 安定
      });
    return Container(
      margin: const EdgeInsets.only(bottom: RasqSpacing.sm),
      decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          key: const ValueKey('composer.rasqRow'),
          borderRadius: BorderRadius.circular(12),
          // 複数選択モード (D-286): SNS の行と同じく、タップで 非選択 → 通常投稿 → ノード連動(設定で有効のとき)。
          onTap: () => _multiSelect && _rasqLinkEnabled && !_rasqTarget ? _cycleMulti('${rasq.account}') : setState(() => _targetsOpen = false),
          // 長押し = RASQ 指定の入り切り (D-271)。
          onLongPress: widget.target is! ComposeNormal || ref.read(orgateAccountProvider).value == null
              ? null
              : () {
                  setState(() {
                    _rasqTarget = !_rasqTarget;
                    _rasqSuggested = false;
                    _targetsOpen = false;
                    _error = null;
                  });
                  // 連動の下書き (D-129 / D-286: delivery=draft): RASQ 宛の下書きがあれば、空のコンポーザーに復元して消費する。
                  final key = 'linked:${rasq.account.key}';
                  final linked = ref.read(composeDraftsProvider)[key];
                  if (_rasqTarget && linked != null && _text.text.trim().isEmpty) {
                    _text.text = linked.text;
                    _text.selection = TextSelection.collapsed(offset: _text.text.length);
                    _cwOn = linked.cwOn;
                    _cw.text = linked.cw;
                    _drafts.clear(key);
                    setState(() {});
                  }
                },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md, vertical: 6),
            child: Row(children: [
              RasqAvatar(imageUrl: rasq.avatarUrl, size: RasqSizes.avatarSm, fallbackLabel: rasq.displayName),
              const SizedBox(width: RasqSpacing.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(rasq.displayName, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                  Text('@${rasq.account.handle}', style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant), overflow: TextOverflow.ellipsis),
                ]),
              ),
              if (_multiSelect && _rasqLinkEnabled && !_rasqTarget)
                Padding(
                  key: const ValueKey('composer.rasqRow.multi'),
                  padding: const EdgeInsets.only(right: 4),
                  child: switch (_multiSel['${rasq.account}'] ?? _selNone) {
                    _selNormal => Text(context.l10n.composeMultiNormal, style: RasqTypography.caption.copyWith(color: tokens.link)),
                    _selLinked => Text(context.l10n.composeMultiLinked, style: RasqTypography.caption.copyWith(color: tokens.link)),
                    _ => Icon(Icons.radio_button_unchecked, size: 16, color: scheme.onSurfaceVariant.withValues(alpha: 0.4)),
                  },
                ),
              if (_rasqTarget) Padding(padding: const EdgeInsets.only(right: 4), child: Text(context.l10n.composeRasqTarget, style: RasqTypography.caption.copyWith(color: tokens.link))),
              if (_rasqTarget) Icon(Icons.check, size: 16, color: tokens.link),
              const Icon(Icons.keyboard_arrow_up, size: 20),
            ]),
          ),
        ),
        ...[
          for (final s in ordered)
            InkWell(
              // 複数選択モード (D-128): 行タップで 非選択 → 通常投稿 →
              // ノード連動投稿(設定があれば)を循環。通常モードは投稿先切替。
              onTap: () {
                if (_multiSelect) {
                  _cycleMulti('${s.account}');
                } else {
                  setState(() {
                    _postAs = s;
                    _rasqTarget = _rasqQuote || _rasqReply;
                    _targetsOpen = false;
                  });
                  // 連動の下書き (D-129: delivery=draft): このアカウント宛の
                  // 下書きがあれば、空のコンポーザーに復元して消費する。
                  final linked = ref.read(composeDraftsProvider)['linked:${s.account.key}'];
                  if (linked != null && _text.text.trim().isEmpty) {
                    _text.text = linked.text;
                    _text.selection = TextSelection.collapsed(offset: _text.text.length);
                    _cwOn = linked.cwOn;
                    _cw.text = linked.cw;
                    _drafts.clear('linked:${s.account.key}');
                    setState(() {});
                  }
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md, vertical: 6),
                child: Row(children: [
                  RasqSnsPill(account: s.account, showLabel: false, dotSize: 14),
                  const SizedBox(width: RasqSpacing.sm),
                  Expanded(child: Text('${s.account}', style: RasqTypography.bodySmall.copyWith(fontWeight: s.account.key == selectedKey ? FontWeight.w700 : null), overflow: TextOverflow.ellipsis)),
                  // ポスト先ノードの条件に一致 (D-116)。
                  if (_targetRank(s) < _matchedTargets.length)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Tooltip(message: context.l10n.composeTargetMatchedTooltip, child: Icon(Icons.auto_awesome, size: 14, color: scheme.onSurfaceVariant)),
                    ),
                  if (_multiSelect) ...[
                    switch (_multiSel['${s.account}'] ?? _selNone) {
                      _selNormal => Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(context.l10n.composeMultiNormal, style: RasqTypography.caption.copyWith(color: tokens.link)),
                          const SizedBox(width: 4),
                          Icon(Icons.check_circle_outline, size: 16, color: tokens.link),
                        ]),
                      _selLinked => Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(context.l10n.composeMultiLinked, style: RasqTypography.caption.copyWith(color: tokens.link)),
                          const SizedBox(width: 4),
                          Icon(Icons.alt_route, size: 16, color: tokens.link),
                        ]),
                      _ => Icon(Icons.radio_button_unchecked, size: 16, color: scheme.onSurfaceVariant.withValues(alpha: 0.4)),
                    },
                  ] else if (s.account.key == selectedKey)
                    Icon(Icons.check, size: 16, color: tokens.link),
                ]),
              ),
            ),
          InkWell(
            // 投稿先のカスタマイズ(ノードプログラミング)。チャイルド
            // セーフティーや投稿内容による投稿アカウントのソートを組む口。
            key: const ValueKey('composer.target.customize'),
            onTap: _openTargetCustomize,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md, vertical: 8),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.settings, size: 16, color: tokens.link),
                const SizedBox(width: 6),
                Text(context.l10n.composeTargetCustomize, style: RasqTypography.bodySmall.copyWith(color: tokens.link)),
              ]),
            ),
          ),
          // 複数選択モード (D-128): 選んだアカウントへ同時に投稿する
          // (通常 = 同内容 / ノード連動 = ポスト先グラフを通して成立時のみ)。
          if (widget.target is ComposeNormal)
            InkWell(
              onTap: () async {
                final linkable = await _linkedCapableAccounts();
                if (!mounted) return;
                setState(() {
                  _linkable = linkable;
                  _multiSelect = !_multiSelect;
                  if (!_multiSelect) _multiSel.clear();
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.md, vertical: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                  Icon(_multiSelect ? Icons.checklist_rtl : Icons.checklist, size: 16, color: tokens.link),
                  const SizedBox(width: 6),
                  Text(_multiSelect ? context.l10n.composeMultiSelectOff : context.l10n.composeMultiSelectOn, style: RasqTypography.bodySmall.copyWith(color: tokens.link)),
                ]),
              ),
            ),
        ],
      ]),
    );
  }

  /// 連動投稿の計画 (D-128/D-129): (セッション, フォールバック, 届け方)。
  /// 通常投稿は常に auto。ノード連動はポスト先グラフの成立分だけ +
  /// composercfg の届け方(auto/confirm/draft)。
  Future<List<(AccountSession, Map<String, String>?, String)>> _buildMultiPlan() async {
    if (!_multiSelect || widget.target is! ComposeNormal || !_multiSel.values.any((v) => v != _selNone)) return const [];
    final sessions = ref.read(usableSessionsProvider);
    final primaryKey = (_effectivePostAs ?? ref.read(currentAccountSessionProvider))?.account.key;
    List<(String, Map<String, String>?)> choices = const [];
    Map<String, bool> gates = const {};
    if (_multiSel.values.contains(_selLinked)) {
      choices = await _composerChoices();
      gates = await _linkGates(); // 連動の絞り込み (D-131)
    }
    final cfg = await _composerAccountCfg();
    final primaryLabel = '${(_effectivePostAs ?? ref.read(currentAccountSessionProvider))?.account ?? ''}';
    final plan = <(AccountSession, Map<String, String>?, String)>[];
    // RASQ も連動先にできる (D-286)。RASQ 指定で投稿しているとき(= 主投稿先が RASQ)は、RASQ 自身には連動しない。
    for (final s in [...sessions, if (_rasqLinkEnabled && !_rasqTarget) _rasqLinkSession]) {
      final label = '${s.account}';
      final mode = _multiSel[label] ?? _selNone;
      if (mode == _selNone || s.account.key == primaryKey) continue;
      if (mode == _selLinked) {
        // 連動元のアカウント選択 (D-131): 主投稿先が許可リストにあるときだけ。
        if (!(cfg[label]?.linkAllowedFrom(primaryLabel) ?? true)) continue;
        // 連動の絞り込み (D-131: F_target): 関門があるなら通過が必要。
        if (gates.containsKey(label) && gates[label] != true) continue;
        final hit = choices.where((c) => c.$1 == label || c.$1 == s.account.key).firstOrNull;
        if (hit == null) continue; // ノード不成立 → このアカウントには連動しない
        plan.add((s, hit.$2, cfg[label]?.delivery ?? 'auto'));
      } else {
        plan.add((s, null, 'auto'));
      }
    }
    return plan;
  }

  /// confirm (D-129): 投稿前に連動先を**チェック済み状態で表示**して確認。
  /// 戻り値 null = 送信自体を中止。チェックを外した連動先は計画から外す。
  Future<(List<(AccountSession, Map<String, String>?, String)>, List<String>)?> _confirmLinked(List<(AccountSession, Map<String, String>?, String)> plan) async {
    final targets = [for (final e in plan) if (e.$3 == 'confirm') e];
    if (targets.isEmpty) return (plan, const <String>[]);
    final manager = ref.read(overlayManagerProvider);
    final checked = {for (final e in targets) e.$1.account.key: true};
    final ok = await manager.showBottomSheet<bool>(
      id: 'composer.linked.confirm',
      title: appL10n.composeLinkedConfirmTitle,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setLocal) {
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final e in targets)
            RasqSwitchListTile(
              title: '${e.$1.account}',
              subtitle: e.$2 == null ? ctx.l10n.composeLinkedConfirmSame : ctx.l10n.composeLinkedConfirmAlt,
              value: checked[e.$1.account.key] ?? true,
              onChanged: (v) => setLocal(() => checked[e.$1.account.key] = v),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, RasqSpacing.sm),
            child: FilledButton(onPressed: () => manager.close('composer.linked.confirm', result: true), child: Text(ctx.l10n.composeLinkedConfirmPost)),
          ),
        ]);
      }),
    );
    if (ok != true) return null; // シートを閉じた = 送信中止
    // チェックを外した連動先 = リレーションの負例 (D-132: 学習データの分離)。
    return (
      [
        for (final e in plan)
          if (e.$3 != 'confirm' || (checked[e.$1.account.key] ?? true)) e,
      ],
      [for (final e in targets) if (checked[e.$1.account.key] != true) '${e.$1.account}'],
    );
  }

  /// 計画の実行 (D-128/D-129/D-130): auto/confirm 済み = 投稿、draft =
  /// そのアカウント宛の下書き(次にそのアカウントを投稿先に選ぶと復元)。
  /// 失敗したアカウント表記を返す(本体は落とさない)。プラグインが添えた知らせ(D-500)もアカウント表記と一緒に返す。
  /// 送る本文・添付は確定した送る内容 ([_SendPlan]、#19) のもの。本文は連動先ごとに判定した加工のあとのものをそのまま送る。
  Future<(List<String>, List<String>, List<(String, SnsNotice)>)> _executeMultiPlan(
      List<(AccountSession, Map<String, String>?, String, String)> plan, NewPost base, List<(_Attachment, bool)> files) async {
    final registry = ref.read(pluginRegistryProvider);
    final errors = <String>[];
    final posted = <String>[]; // 連動の正例 (D-132)
    final notices = <(String, SnsNotice)>[];
    for (final (s, fb, delivery, text) in plan) {
      final label = '${s.account}';
      var cw = base.contentWarning;
      var visibility = base.visibility;
      var localOnly = base.localOnly;
      // フォールバック経由 (D-126) は代替フォーマットを適用。
      switch (fb?['format']) {
        case 'cw':
          cw ??= (fb!['cw']?.isNotEmpty ?? false) ? fb['cw'] : '別フォーマット'; // l10n-ignore
        case 'followers':
          visibility = 'followers';
        case 'localOnly':
          localOnly = true;
      }
      // 公開範囲 (#8): この送り先の SNS が選んだ公開範囲で送れないなら送らない(黙って公開にしない)。
      if (delivery != 'draft' && s.pluginId != rasqLinkPluginId && !composeVisibilitySupported(s.account.kind, visibility)) {
        errors.add(label);
        continue;
      }
      // 投稿加工(正規表現, D-130): 送信先アカウントごとに本文へ適用したもの(確定したときに作り、判定したもの)。
      if (delivery == 'draft') {
        // 下書きだけ作る (D-129): 次にそのアカウントを投稿先に選ぶと復元。
        _drafts.save('linked:${s.account.key}', ComposeDraft(text: text, cw: cw ?? '', cwOn: cw != null));
        continue;
      }
      // 送る直前に確かめ直す (#9 / #10): 見守りで投稿を止めた / この SNS を止めたなら、この送り先には送らない。
      if (childComposeFeatureBlock(ref.read(childGateProvider), media: files.isNotEmpty) != null || (s.pluginId != rasqLinkPluginId && _usableSession(s.account.key) == null)) {
        errors.add(label);
        continue;
      }
      // RASQ への連動 (D-286): SNS のプラグインではなく、Central へ。RASQ に無いもの(指名 / 連合なし)は近いものへ寄せ、上限を超える分は送らない。
      if (s.pluginId == rasqLinkPluginId) {
        try {
          final api = ref.read(rasqAccountPageApiProvider);
          if (api == null) throw StateError(appL10n.composeRasqNoServer);
          if (text.length > rasqPostMaxChars || files.length > rasqPostMaxImages || (base.poll?.choices.length ?? 0) > rasqPostMaxPollChoices) throw StateError(appL10n.composeRasqOverLimit);
          await api.createPost(
            text,
            images: [for (final (f, sensitive) in files) (bytes: f.bytes as List<int>, contentType: f.mimeType ?? 'image/jpeg', sensitive: sensitive)],
            cw: cw ?? '',
            visibility: const {'public', 'home', 'followers'}.contains(visibility) ? visibility! : (visibility == null ? 'public' : 'followers'),
            likeOnly: base.reactionAcceptance == 'likeOnly',
            poll: base.poll == null ? null : (choices: base.poll!.choices, multiple: base.poll!.multiple, expiresAfter: base.poll!.expiresAfter),
          );
          final me = ref.read(orgateAccountProvider).value;
          if (me != null) ref.invalidate(rasqAccountPageProvider(me.handle));
          posted.add(label);
        } catch (e) {
          errors.add(label);
          debugPrint('連動投稿 $label: $e');
        }
        continue;
      }
      try {
        final session = registry.session(_usableSession(s.account.key)!);
        if (files.length > session.maxPostAttachments) {
          throw StateError(appL10n.composeAttachmentLimit(session.maxPostAttachments));
        }
        // メディアは各アカウントのサーバーへ上げ直す(id は流用できない)。
        final ids = <String>[];
        for (final (f, sensitive) in files) {
          // 各添付を上げる直前にも確かめ直す (D-595、Codex Security 2026-11-18 #8): 前の添付を上げている間に見守りの制限が
          // 変わった / このアカウントが使えなくなったなら、残りを連動先の SNS へ上げない。
          if (childComposeFeatureBlock(ref.read(childGateProvider), media: true) != null || _usableSession(s.account.key) == null) throw StateError('blocked while uploading');
          ids.add((await session.uploadMedia(f.bytes, f.name, mimeType: f.uploadMimeType, sensitive: sensitive)).id);
        }
        if (childComposeFeatureBlock(ref.read(childGateProvider), media: files.isNotEmpty) != null || _usableSession(s.account.key) == null) throw StateError('blocked while uploading');
        final sent = await session.createPostWithNotice(NewPost(
            text: text, contentWarning: cw, visibility: visibility, localOnly: localOnly, reactionAcceptance: base.reactionAcceptance, mediaIds: ids, poll: base.poll));
        recordMisskeyPublication(ref, session, sent.post);
        posted.add(label);
        if (sent.notice != null) notices.add((label, sent.notice!));
      } catch (e) {
        errors.add(label);
        debugPrint('連動投稿 $label: $e');
      }
    }
    return (errors, posted, notices);
  }

  /// 学習ループ (D-132): 確定ラベルをプロファイルへ EMA 追加(手動切替は
  /// 強く学習)+ 連動 (A→B) の正例/負例の記録。送信は落とさない。
  Future<void> _recordLearning({required String primaryLabel, required String text, required bool corrected, required List<String> posted, required List<String> removed}) async {
    try {
      final accKey = ref.read(currentAccountProvider)?.key;
      final area = storageSafeAreaFor(accKey);
      final slot = composerLearnSlot(primaryLabel);
      final existing = (await ref.read(settingsAreaProvider(area).future))[slot];
      final updated = composerLearnUpdate(existing is Map ? existing.cast<String, Object?>() : null, text, weight: corrected ? 3.0 : 1.0);
      await ref.read(settingsAreaProvider(area).notifier).set(slot, updated);
      if (posted.isNotEmpty || removed.isNotEmpty) {
        var relations = ((await ref.read(settingsAreaProvider('composer.learn').future))['relations'] as Map?)?.cast<String, Object?>() ?? const <String, Object?>{};
        for (final b in posted) {
          relations = composerRelationBump(relations, primaryLabel, b, positive: true);
        }
        for (final b in removed) {
          relations = composerRelationBump(relations, primaryLabel, b, positive: false);
        }
        await ref.read(settingsAreaProvider('composer.learn').notifier).set('relations', relations);
      }
    } catch (e) {
      debugPrint('学習ループ: $e');
    }
  }

  bool get _isDm => widget.target is ComposeDm;

  String get _rasqTextOnlyTip => context.l10n.composeRasqTextOnlyTip;
  int get _max => _memo ? guestMemoMaxChars : _rasqTarget ? (_rasqReply ? rasqReplyMaxChars : rasqPostMaxChars) : (_session?.maxPostLength ?? 500);

  // ── @ 補完 (D-285) ──
  List<({String insert, String name, Uri? avatarUrl})> _mentionHits = const [];
  Timer? _mentionTimer;
  int _mentionSeq = 0;

  /// キャレットの直前の `@…`(打っている途中のメンション)。無ければ null。戻り = (@ の位置, 打った文字)。
  (int, String)? get _mentionAtCaret {
    final v = _text.value;
    if (!v.selection.isValid || !v.selection.isCollapsed) return null;
    return mentionQueryAt(v.text, v.selection.start);
  }

  void _scheduleMentionSearch() {
    _mentionTimer?.cancel();
    final q = _mentionAtCaret;
    if (q == null || q.$2.isEmpty) {
      if (_mentionHits.isNotEmpty) setState(() => _mentionHits = const []);
      return;
    }
    _mentionTimer = Timer(const Duration(milliseconds: 250), () => _searchMentions(q.$2));
  }

  /// 候補を引く: RASQ 指定なら Central のアカウント検索、そうでなければ投稿するアカウントの SNS のユーザー検索
  /// (全 SNS プラグイン共通の `searchUsers`)。別のサーバーの人は `@handle@host` で入れる。
  Future<void> _searchMentions(String q) async {
    final seq = ++_mentionSeq;
    final hits = <({String insert, String name, Uri? avatarUrl})>[];
    // 見守りでユーザーの検索を止めていれば、候補を引かない(呼ぶ直前と結果のあとに今の許可を見る。#24)。
    if (childUserSearchBlockReason(ref.read(childGateProvider)) != null) {
      if (mounted && _mentionHits.isNotEmpty) setState(() => _mentionHits = const []);
      return;
    }
    // 打ったままの文字(表示名に当たる)と、かなをローマ字に読み替えたもの(ハンドルに当たる。D-289)の両方で引いて、合わせる。
    final romaji = kanaToRomaji(q);
    for (final term in [q, if (romaji != null && romaji != q.toLowerCase()) romaji]) {
      try {
        if (_rasqTarget) {
          final api = ref.read(rasqAccountPageApiProvider);
          hits.addAll([for (final a in api == null ? const <RasqPostAuthor>[] : await childSafeUserSearch(() => ref.read(childGateProvider), () => api.searchAccounts(term))) (insert: '@${a.handle}', name: a.label, avatarUrl: a.avatarUrl)]);
        } else {
          final session = _session;
          final me = session?.account;
          final users = session == null ? const <UserSummary>[] : await childSafeSearchUsers(() => ref.read(childGateProvider), session, term, limit: 8);
          hits.addAll([
            for (final u in users)
              (insert: u.account.instance == me?.instance ? '@${u.handle}' : '@${u.handle}@${u.account.instance}', name: u.displayName, avatarUrl: u.avatarUrl),
          ]);
        }
      } catch (_) {
        // 検索できない SNS / 通信の失敗: 候補を出さないだけ。
      }
    }
    // 同じ人は 1 回。
    final seen = <String>{};
    hits.retainWhere((h) => seen.add(h.insert));
    if (!mounted || seq != _mentionSeq) return;
    setState(() => _mentionHits = childUserSearchBlockReason(ref.read(childGateProvider)) == null ? hits : const []);
  }

  /// 打っている途中の `@…` を、選んだメンションに置き換える。
  void _applyMention(String mention) {
    final q = _mentionAtCaret;
    final v = _text.value;
    final start = q?.$1 ?? (v.selection.isValid ? v.selection.start : v.text.length);
    final end = v.selection.isValid ? v.selection.start : v.text.length;
    final next = v.text.replaceRange(start, end, '$mention ');
    _text.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: start + mention.length + 1));
    setState(() => _mentionHits = const []);
    _focus.requestFocus();
  }

  // ── # 補完 (D-475) ── @ 補完と同じ作り。候補は投稿するアカウントの SNS プラグインから(`sns.search {kind: hashtags}`)。
  List<TrendTag> _tagHits = const [];

  /// 道具 [id] のボタン(出さないときは空、D-779)。
  List<Widget> _tool(String id, {required bool top}) {
    switch (id) {
      // RASQ の返信にも添付を付けられる (D-941)。投票だけは Swing のスレッドへの返信のみ (D-421)。押せないときは理由を出す。
      case 'camera':
        return [RasqActionButton.icon(key: const ValueKey('composer.tool.camera'), icon: Icons.photo_camera_outlined, tooltip: context.l10n.composeToolCamera, onTap: _busy || _files.length >= _maxFiles ? null : () => _pick(camera: true))];
      case 'image':
        return [RasqActionButton.icon(key: const ValueKey('composer.tool.image'), icon: Icons.image_outlined, tooltip: context.l10n.composeToolImage, onTap: _busy || _files.length >= _maxFiles ? null : () => _pick())];
      case 'video':
        return [
          Builder(builder: (ctx) => RasqActionButton.icon(key: const ValueKey('composer.tool.video'), icon: Icons.videocam_outlined, tooltip: context.l10n.composeToolVideo, onTap: _busy || _files.length >= _maxFiles ? null : () {
            final box = ctx.findRenderObject() as RenderBox;
            _pickVideo(box.localToGlobal(Offset.zero) & box.size);
          })),
        ];
      case 'cw':
        return [RasqActionButton.icon(key: const ValueKey('composer.tool.cw'), icon: Icons.visibility_outlined, doneIcon: Icons.visibility, done: _cwOn, tooltip: context.l10n.composeToolCw, onTap: () => setState(() => _cwOn = !_cwOn))];
      case 'poll':
        return [
          if (!_isDm) RasqActionButton.icon(key: const ValueKey('composer.tool.poll'), icon: Icons.poll_outlined, doneIcon: Icons.poll, done: _poll != null, tooltip: _rasqNoPollReply ? _rasqTextOnlyTip : context.l10n.composeToolPoll, onTap: _rasqNoPollReply && _poll == null ? null : () => setState(() => _poll = _poll == null ? PollDraft() : null)),
        ];
      case 'emoji':
        return [
          Builder(
            builder: (ctx) => RasqActionButton.icon(
              key: const ValueKey('composer.tool.emoji'),
              icon: Icons.emoji_emotions_outlined,
              tooltip: context.l10n.composeToolEmoji,
              // 絵文字は、**投稿するアカウント**のサーバーのもの (D-278。切り替えに追従する)。
              // ピッカー全体はボタンにつながった形 (D-517)。
              onTap: () => _openEmojiPickerFrom(ctx),
              onLongPress: () => _openEmojiPickerFrom(ctx, compact: true),
            ),
          ),
        ];
      // テキスト加工プラグイン (契約 v0.14 §2.3 → D-474): 入力欄の上のチップから、この行へ(本文を触るボタンの並び)。
      case 'textPlugins':
        return _textPluginButtons(ref.watch(composerTextPluginsProvider));
      // MFM/Markdown ピッカー (D-045/D-046: 起動ボタンはツールバー側)。
      case 'mfm':
        return [
          Builder(builder: (context) {
            // 投稿するアカウントの SNS に合わせる (D-278。切り替えに追従する)。RASQ 指定のときは装飾を送れないので Markdown 側。
            final mfm = !_rasqTarget && (_effectivePostAs?.account ?? ref.watch(currentAccountProvider))?.kind == SnsKind.misskey;
            return RasqActionButton.icon(
              key: const ValueKey('composer.tool.mfm'),
              icon: Icons.code,
              tooltip: mfm ? 'MFM' : 'Markdown',
              onTap: () => openMfmPicker(ref, ownerId: _ownerId, anchor: (context.findRenderObject()! as RenderBox).localToGlobal(Offset.zero) & context.size!, mfm: mfm, column: _column, onApply: (p, s) {
                _wrapSelection(p, s);
                _focus.requestFocus();
              }),
            );
          }),
        ];
      // 投稿のプレビュー (2026-11-26)。
      case 'preview':
        return [Builder(builder: (bctx) => RasqActionButton.icon(key: const ValueKey('composer.preview'), icon: Icons.branding_watermark_outlined, tooltip: context.l10n.composePreview, onTap: () => _openPreview(bctx)))];
      // 投稿オプション (D-052: ヘッダーからツールバーへ移動)。RASQ の返信は公開範囲 / 受け入れを送らないので出さない
      // (D-421。Swing のスレッドへの返信は、Swing を見られる人だけに決まっている)。
      // 選べる公開範囲は投稿先の SNS に合わせる (#8。Bluesky は公開だけ)。
      case 'options':
        return [
          if (!_isDm && !_directReply && !_rasqReply)
            ComposerHeaderControls(ownerId: _ownerId, tetherSide: top ? TetherSide.below : TetherSide.above, visibilities: _memo ? const ['public'] : _rasqTarget ? composeAllVisibilities : composeVisibilitiesFor((_effectivePostAs?.account ?? ref.watch(currentAccountProvider))?.kind)),
        ];
    }
    return const [];
  }

  /// MFM の予測タイル (2026-11-26): 本文で `$[…` を打っている間だけ、関数の候補を @ / # の補完と同じ帯に。
  List<MfmFn> _mfmHits = const [];

  /// 投稿するアカウントで MFM を使えるか(Misskey 系。RASQ 指定は装飾を送れない)。
  bool get _mfmOn => !_rasqTarget && (_effectivePostAs?.account ?? ref.read(currentAccountProvider))?.kind == SnsKind.misskey;

  void _updateMfmHits() {
    final v = _text.value;
    final caret = v.selection.isValid ? v.selection.start : v.text.length;
    final q = _mfmOn ? mfmPredictAt(v.text, caret, functions: mfmFunctions, markup: mfmMarkupFunctions) : null;
    final hits = q?.hits ?? const <MfmFn>[];
    if (hits.length != _mfmHits.length || !hits.every((f) => _mfmHits.any((g) => g.name == f.name))) setState(() => _mfmHits = hits);
  }

  /// 打っている途中の `$…` / `$[…` を置き換える: 関数なら `$[name ` にして閉じの `]` をカーソルの後ろに、書式(`**` など、
  /// D-760)なら前と後ろの印のあいだにカーソル。
  void _applyMfm(MfmFn fn) {
    final v = _text.value;
    final caret = v.selection.isValid ? v.selection.start : v.text.length;
    final q = mfmPredictAt(v.text, caret, functions: mfmFunctions, markup: mfmMarkupFunctions);
    if (q == null) return;
    final head = fn.prefix ?? '\$[${fn.name} ';
    final tail = fn.prefix == null ? ']' : fn.suffix ?? '';
    final text = v.text.replaceRange(q.start, caret, '$head$tail');
    _text.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: q.start + head.length));
    setState(() => _mfmHits = const []);
    _focus.requestFocus();
  }

  /// 投稿のプレビュー (2026-11-26): いまの本文 / 注釈を、TL の投稿と同じ形で、プレビューのボタンにつながった FOW に。
  Future<void> _openPreview(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final anchor = box == null || !box.attached ? null : box.localToGlobal(Offset.zero) & box.size;
    final me = _rasqTarget ? ref.read(rasqAccountProvider) : ref.read(currentUserProvider);
    final account = _rasqTarget ? me.account : _effectivePostAs?.account ?? ref.read(currentAccountProvider) ?? me.account;
    final post = Post(
      id: 'preview',
      account: account,
      author: UserSummary(id: me.id, account: account, displayName: me.displayName, avatarUrl: me.avatarUrl),
      createdAt: DateTime.now(),
      body: _text.text,
      contentWarning: _cwOn && _cw.text.trim().isNotEmpty ? _cw.text.trim() : null,
    );
    final actions = _rasqTarget ? rasqPostBuiltinActions : _session?.actions ?? const <ActionDescriptor>[];
    final files = _files.length;
    await ref.read(overlayManagerProvider).showFow<void>(
      id: 'composer.preview',
      ownerId: _ownerId,
      spec: FowSpec(
        title: context.l10n.composePreview,
        cancelText: context.l10n.composePreviewClose,
        columnIndex: _column,
        anchor: anchor,
        tether: anchor == null ? null : const FowTether(anchorChild: Icon(Icons.branding_watermark_outlined, size: 20), preferredSide: TetherSide.above, width: 420, fitContent: true),
        initialHeightFactor: 0.5,
      ),
      builder: (ctx, _) => SingleChildScrollView(
        key: const ValueKey('composer.preview.body'),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PostRow(post: post, actions: actions, previewOnly: true, onAction: (_, {args = const {}}) async {}),
          if (files > 0) Padding(padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm), child: Text(ctx.l10n.composePreviewAttachments(files), style: RasqTypography.caption)),
        ]),
      ),
    );
  }
  Timer? _tagTimer;
  int _tagSeq = 0;

  /// キャレットの直前の `#…`(打っている途中のハッシュタグ)。無ければ null。戻り = (# の位置, 打った文字)。
  (int, String)? get _tagAtCaret {
    final v = _text.value;
    if (!v.selection.isValid || !v.selection.isCollapsed) return null;
    return hashtagQueryAt(v.text, v.selection.start);
  }

  void _scheduleTagSearch() {
    _tagTimer?.cancel();
    final q = _tagAtCaret;
    // RASQ 指定のときは引く先が無い(Central にタグの検索は無い)。
    if (q == null || q.$2.isEmpty || _rasqTarget) {
      if (_tagHits.isNotEmpty) setState(() => _tagHits = const []);
      return;
    }
    _tagTimer = Timer(const Duration(milliseconds: 250), () => _searchTags(q.$2));
  }

  /// 候補を引く: 投稿するアカウントの SNS の `searchHashtags`。持たない SNS(mixi2 など)/ 古いプラグイン / 通信の失敗は、
  /// 候補を出さないだけ(@ 補完と同じ)。
  Future<void> _searchTags(String q) async {
    final seq = ++_tagSeq;
    var hits = const <TrendTag>[];
    try {
      hits = await _session?.searchHashtags(q, limit: 10) ?? const [];
    } catch (_) {
      // 非対応 / 失敗: 候補なし。
    }
    final seen = <String>{};
    hits = [for (final t in hits) if (seen.add(t.tag.toLowerCase())) t];
    if (!mounted || seq != _tagSeq) return;
    // 打ったままの 1 件だけなら出さない(もう入っている)。
    if (hits.length == 1 && hits.single.tag == q) hits = const [];
    setState(() => _tagHits = hits);
  }

  /// 打っている途中の `#…` を、選んだタグに置き換える。
  void _applyHashtag(String tag) {
    final q = _tagAtCaret;
    final v = _text.value;
    final start = q?.$1 ?? (v.selection.isValid ? v.selection.start : v.text.length);
    final end = v.selection.isValid ? v.selection.start : v.text.length;
    final insert = '#$tag ';
    _text.value = TextEditingValue(text: v.text.replaceRange(start, end, insert), selection: TextSelection.collapsed(offset: start + insert.length));
    setState(() => _tagHits = const []);
    _focus.requestFocus();
  }

  /// @ / # の候補の帯(ツールバーの上)。
  Widget _suggestStrip(Key key, List<Widget> chips) => SizedBox(
        key: key,
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.sm), children: [
          for (final c in chips) Padding(padding: const EdgeInsets.only(right: 6, top: 4, bottom: 4), child: c),
        ]),
      );

  /// 絵文字のピッカー全体を、ツールバーの絵文字のボタン([buttonContext])につながった形で開く (D-517)。
  void _openEmojiPickerFrom(BuildContext buttonContext, {bool compact = false}) {
    final box = buttonContext.mounted ? buttonContext.findRenderObject() as RenderBox? : null;
    openEmojiPicker(
      ref,
      ownerId: _ownerId,
      column: _column,
      compact: compact,
      predictionContext: _text.text,
      accountKey: _effectivePostAs?.account.key,
      anchor: box == null || !box.attached ? null : box.localToGlobal(Offset.zero) & box.size,
      anchorChild: const Icon(Icons.emoji_emotions_outlined, size: 20),
      // ツールバーから入力欄の側に重ねる。
      preferredSide: (widget.spec ?? widget.hostSpec)?.attachTop == true ? TetherSide.below : TetherSide.above,
      onPick: (e) {
        _insert(e);
        _focus.requestFocus();
      },
    );
  }

  void _insert(String s) {
    final v = _text.value;
    final sel = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
    final next = v.text.replaceRange(sel.start, sel.end, s);
    _text.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: sel.start + s.length));
    setState(() {});
  }

  Future<void> _pick({bool camera = false}) async {
    final picker = ImagePicker();
    try {
      final files = camera ? [await picker.pickImage(source: ImageSource.camera)].whereType<XFile>().toList() : await picker.pickMultiImage();
      if (!mounted || _busy) return;
      var added = 0;
      for (final f in files) {
        if (_files.length >= _maxFiles) break;
        final bytes = await f.readAsBytes();
        if (!mounted || _busy) return;
        if (_files.length >= _maxFiles) break;
        _files.add(_Attachment(bytes: bytes, name: f.name, mimeType: f.mimeType));
        added++;
      }
      setState(() => _error = added < files.length ? appL10n.composeAttachmentLimit(_maxFiles) : null);
    } catch (e) {
      if (!mounted) return;
      if (camera) return _pick();
      setState(() => _error = appL10n.composePickImageFailed('$e'));
    }
  }

  /// 投票の選択肢のメディア (D-888): 「+」につながった FOW で画像 / 動画 / ファイルを選ぶ。
  Future<PollChoiceMedia?> _pickPollMedia(Rect anchor, {required bool replacing}) async {
    final from = await ref.read(overlayManagerProvider).showDropdown<PollMediaKind>(id: 'composer.poll.media.source', ownerId: _ownerId, anchor: anchor, dense: true, tetherAnchorChild: Icon(replacing ? Icons.swap_horiz : Icons.add, size: 20), tetherSide: (widget.spec ?? widget.hostSpec)?.attachTop == true ? TetherSide.below : TetherSide.above, items: [
      RasqDropdownItem(context.l10n.pollMediaPickImage, PollMediaKind.image),
      RasqDropdownItem(context.l10n.pollMediaPickVideo, PollMediaKind.video),
      RasqDropdownItem(context.l10n.pollMediaPickFile, PollMediaKind.file),
    ]);
    if (from == null || !mounted) return null;
    try {
      final f = switch (from) {
        PollMediaKind.image => await ImagePicker().pickImage(source: ImageSource.gallery),
        PollMediaKind.video => await ImagePicker().pickVideo(source: ImageSource.gallery),
        PollMediaKind.file => await ref.read(anyFilePickerProvider)(),
      };
      if (!mounted || _busy || f == null) return null;
      final bytes = await f.readAsBytes();
      if (!mounted || bytes.isEmpty) return null;
      final name = f.name.isEmpty ? (from == PollMediaKind.video ? 'video.mp4' : 'file') : f.name;
      // ファイルから選んでも画像なら画像として(印を画素に書ける)。
      final lower = name.toLowerCase();
      final isImage = from == PollMediaKind.image || (f.mimeType?.startsWith('image/') ?? false) || const ['.png', '.jpg', '.jpeg', '.webp', '.bmp'].any(lower.endsWith);
      final kind = isImage ? PollMediaKind.image : (from == PollMediaKind.video || (mediaMimeFor(name, reported: f.mimeType)?.startsWith('video/') ?? false) ? PollMediaKind.video : PollMediaKind.file);
      return PollChoiceMedia(source: bytes, name: name, kind: kind, mimeType: f.mimeType ?? mediaMimeFor(name) ?? (isImage ? 'image/jpeg' : 'application/octet-stream'));
    } catch (e) {
      if (mounted) setState(() => _error = appL10n.composePickMediaFailed('$e'));
      return null;
    }
  }

  /// 付けたメディアのタップ (D-888): 差し替える / 外す。
  Future<PollMediaAction?> _pollMediaMenu(Rect anchor) => ref.read(overlayManagerProvider).showDropdown<PollMediaAction>(id: 'composer.poll.media.menu', ownerId: _ownerId, anchor: anchor, dense: true, tetherAnchorChild: const Icon(Icons.image_outlined, size: 20), tetherSide: (widget.spec ?? widget.hostSpec)?.attachTop == true ? TetherSide.below : TetherSide.above, items: [
        RasqDropdownItem(context.l10n.pollMediaReplace, PollMediaAction.replace),
        RasqDropdownItem(context.l10n.pollMediaRemove, PollMediaAction.remove, destructive: true),
      ]);

  /// 動画 (D-174 → D-250): ライブラリから動画 1 本、またはファイルから動画 / **音声** 1 本。
  /// 音声はそのまま添付になる(加工を開くと Visualizer の動画へ変換される)。
  Future<void> _pickVideo(Rect anchor) async {
    final from = await ref.read(overlayManagerProvider).showDropdown<String>(id: 'composer.video.source', ownerId: _ownerId, anchor: anchor, dense: true, tetherAnchorChild: const Icon(Icons.videocam_outlined, size: 20), tetherSide: (widget.spec ?? widget.hostSpec)?.attachTop == true ? TetherSide.below : TetherSide.above, items: [
      RasqDropdownItem(context.l10n.composePickVideoLibrary, 'library'),
      RasqDropdownItem(context.l10n.composePickVideoFile, 'file'),
    ]);
    if (from == null || !mounted) return;
    try {
      final f = from == 'file' ? await ref.read(mediaFilePickerProvider)() : await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (!mounted || _busy || f == null || _files.length >= _maxFiles) return;
      final name = f.name.isEmpty ? 'video.mp4' : f.name;
      final mime = mediaMimeFor(name, reported: f.mimeType);
      if (mime == null) {
        setState(() => _error = appL10n.composePickNotMedia(name));
        return;
      }
      final bytes = await f.readAsBytes();
      if (!mounted || _busy) return;
      final limit = _fileLimit(hasVideo: mime.startsWith('video/') || _files.any(_videoAttachment));
      if (_files.length >= limit) {
        setState(() => _error = appL10n.composeAttachmentLimit(limit));
        return;
      }
      _files.add(_Attachment(bytes: bytes, name: name, mimeType: mime));
      setState(() {});
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = appL10n.composePickMediaFailed('$e'));
    }
  }

  /// 落としたメディアを添付に入れる (D-571)。上限・種類はボタンから選ぶときと同じ(上限を超えた分 / メディアでないものは入れずに知らせる)。
  Future<void> _addDropped(List<DroppedMediaFile> dropped) async {
    if (_busy || !mounted) return;
    final plan = planMediaDrop(dropped, current: _files.length, max: _maxFiles);
    final notes = <String>[
      if (plan.notMedia.isNotEmpty) appL10n.composeDropNotMedia(plan.notMedia.join(', ')),
      if (plan.overLimit > 0) appL10n.composeDropOverLimit(_maxFiles, plan.overLimit),
    ];
    for (final (f, mime) in plan.accepted) {
      try {
        final bytes = await f.read();
        if (!mounted || _busy) return;
        // 読んでいる間にほかの経路で埋まったら、そこで止める。
        final limit = _fileLimit(hasVideo: mime.startsWith('video/') || _files.any(_videoAttachment));
        if (_files.length >= limit) {
          notes.add(appL10n.composeDropOverLimit(limit, 1));
          continue;
        }
        if (bytes.isEmpty) {
          notes.add(appL10n.composeDropNotMedia(f.name));
          continue;
        }
        _files.add(_Attachment(bytes: bytes, name: f.name, mimeType: mime));
      } catch (e) {
        notes.add(appL10n.composePickMediaFailed('$e'));
      }
    }
    if (!mounted) return;
    setState(() => _error = notes.isEmpty ? null : notes.join('\n'));
  }

  bool get _canSend {
    // RASQ に投稿する / 返すときは SNS のセッションが無くてもよい (D-421)。
    if (_busy || (_session == null && !_rasqTarget && !_memo)) return false;
    // 書き出しが終わるまで送らない (D-742)。
    if (_exporting.isNotEmpty) return false;
    if (_files.length + (_poll?.mediaCount ?? 0) > _maxFiles) return false;
    final hasText = _text.text.trim().isNotEmpty;
    final hasMedia = _files.isNotEmpty;
    final pollOk = _poll == null || _poll!.isValid;
    if (_poll != null && !_poll!.isValid) return false;
    if (_text.text.length > _max) return false;
    return hasText || hasMedia || (_poll != null && pollOk);
  }

  /// 今の入力から送る内容を確定する (#19)。写しなので、あとで入力欄 / 注釈 / 投票 / 公開範囲 / 添付の並び / センシティブの印が
  /// 変わっても、プラグインの遅れた書き換え(`text.changed` の onReplace)が来ても変わらない。
  /// [linked] = 連動の計画(確認のあと)。送る本文は送り先ごとに [regexRules] の加工をここで当てる(判定するのも送るのもこれ)。
  _SendPlan _freezePlan({String primaryLabel = '', Map<String, String>? fallback, List<(AccountSession, Map<String, String>?, String)> linked = const [], List<(String, String, String)> regexRules = const []}) {
    final input = _text.text;
    final text = input.trim();
    final opts = ref.read(composeOptionsProvider);
    final poll = _poll;
    return _SendPlan(
      input: input,
      cwInput: _cwOn ? _cw.text : null,
      poll: poll == null ? null : NewPoll(choices: List.unmodifiable(poll.texts), multiple: poll.multiple, expiresAfter: poll.expiresAfter),
      // 選択肢のメディア (D-888) は本文の添付の後ろに(印を書いた画像 / 名前に印を書いた動画・ファイル)。
      files: List.unmodifiable([
        for (final f in _files) (f, f.sensitive),
        for (final (bytes, name, mime) in poll?.attachments() ?? const <(Uint8List, String, String?)>[]) (_Attachment(bytes: bytes, name: name, mimeType: mime), false),
      ]),
      opts: opts,
      direct: !_isDm && (_directReply || const {'specified', 'direct'}.contains(opts.visibility)),
      fallback: fallback == null ? null : Map.unmodifiable(fallback),
      primaryText: applyComposerRegex(text, primaryLabel, regexRules),
      linked: List.unmodifiable([for (final (s, fb, delivery) in linked) (s, fb, delivery, applyComposerRegex(text, '${s.account}', regexRules))]),
      transformed: regexRules.isNotEmpty,
    );
  }

  /// RASQ アカウントとして投稿する (D-271 → D-275)。作り方は SNS と共通: 注釈 / 公開範囲 / リアクションの受け入れ(いいねのみ)/
  /// センシティブな画像 / 投票。**違うのは、連合に関わるもの(連合なし、リモート向けの受け入れ)が無いことと、上限**
  /// (添付 6 つ / 投票 6 個 / 本文 1000 文字)。動画 / 音声も付けられる(D-276。32 MiB まで)。引用は RASQ の投稿だけ。投稿先の連動は使えない。
  /// メモを保存する (D-837): どこにも送らない(見守りの判定 / 検閲の待ちも無い。端末の外へ出ないので)。本文と注釈だけ。
  Future<void> _sendMemo() async {
    if (_files.isNotEmpty || _poll != null) return setState(() => _error = appL10n.guestBundleMemoTextOnly);
    final rejected = await ref.read(guestMemosProvider.notifier).add(widget.memoOwner!, _text.text, cw: _cwOn ? _cw.text : '');
    if (!mounted) return;
    if (rejected != null) {
      return setState(() => _error = switch (rejected) {
            GuestMemoRejection.empty => appL10n.guestBundleMemoEmpty,
            GuestMemoRejection.tooLong => appL10n.guestBundleMemoTooLong(guestMemoMaxChars),
            GuestMemoRejection.full => appL10n.guestBundleMemoFull(guestMemoMaxCount),
          });
    }
    if (_draftId != null) _drafts.clear(_draftId!);
    _skipDraftOnDispose = true;
    ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(appL10n.guestBundleMemoSaved)));
    widget.onClose?.call();
  }

  Future<void> _sendRasq() async {
    final api = ref.read(rasqAccountPageApiProvider);
    final me = ref.read(orgateAccountProvider).value;
    if (api == null || me == null) return setState(() => _error = appL10n.composeRasqNotLoggedIn);
    // 選択肢のメディアの印を、送るときの番号で書き直す (D-888)。
    await _poll?.prepareMedia();
    if (!mounted) return;
    // 送る内容を確定する (#19): 判定するのも送るのもこの値(判定の待ちのあいだの書き換えは送らない)。
    final plan = _freezePlan();
    final files = plan.files;
    if (files.any((e) => e.$1.bytes.length > rasqPostMaxMediaBytes)) return setState(() => _error = appL10n.composeRasqMediaTooLarge(rasqPostMaxMediaBytes ~/ (1024 * 1024)));
    if (_rasqNoPollReply && plan.poll != null) return setState(() => _error = appL10n.composeRasqReplyTextOnly);
    if (_rasqReply && plan.text.length > rasqReplyMaxChars) return setState(() => _error = appL10n.composeRasqReplyMaxChars(rasqReplyMaxChars));
    if (files.length > rasqPostMaxImages) return setState(() => _error = appL10n.composeRasqMaxImages(rasqPostMaxImages));
    if (plan.text.length > rasqPostMaxChars) return setState(() => _error = appL10n.composeRasqMaxChars(rasqPostMaxChars));
    final poll = plan.poll;
    if (poll != null && poll.choices.length > rasqPostMaxPollChoices) return setState(() => _error = appL10n.composeRasqMaxPollChoices(rasqPostMaxPollChoices));
    final sanctions = ref.read(rasqSanctionsProvider).value ?? RasqSanctions.none;
    final blocked = sanctions.blockedMessage('post') ?? (files.isNotEmpty ? sanctions.blockedMessage('post.media') : null);
    if (blocked != null) return setState(() => _error = blocked);
    if (!await _childSafeAllows(plan, dm: false)) return;
    if (!await _composePolicyAllows(plan)) return;
    // 公開設定は SNS と同じ FOW から。RASQ に無いもの(指名 / リモート向けの受け入れ)は、近いものへ寄せる。
    final opts = plan.opts;
    final visibility = const {'public', 'home', 'followers'}.contains(opts.visibility) ? opts.visibility : 'followers';
    setState(() {
      _busy = true;
      _error = null;
      _progress = appL10n.composeSending;
    });
    try {
      // 返信 (D-292): 公開範囲 / リアクションの受け入れは送らない(Swing のスレッドへの返信は Central が `swing` にする)。
      // 注釈は返信にも付く。添付 / 投票は Swing のスレッドへの返信だけ (D-421 / S-076)。
      final images = [for (final (f, sensitive) in files) (bytes: f.bytes as List<int>, contentType: f.mimeType ?? 'image/jpeg', sensitive: sensitive)];
      if (!_stillAllowed(plan)) return;
      final created = _rasqReply
          ? await api.createPost(
              plan.text,
              replyTo: _replyTo!.id,
              images: images,
              cw: plan.cwInput?.trim() ?? '',
              poll: poll == null ? null : (choices: poll.choices, multiple: poll.multiple, expiresAfter: poll.expiresAfter),
            )
          : await api.createPost(
        plan.text,
        images: images,
        cw: plan.cwInput?.trim() ?? '',
        visibility: visibility,
        likeOnly: opts.reactionAcceptance == 'likeOnly',
        poll: poll == null ? null : (choices: poll.choices, multiple: poll.multiple, expiresAfter: poll.expiresAfter),
        quoteOf: _rasqQuote ? _quoteOf!.id : null,
      );
      ref.invalidate(rasqAccountPageProvider(me.handle));
      // 見えている TL を読み直す (D-507。TL のソース「RASQ の投稿」に出る)。
      ref.read(ownPostsProvider.notifier).posted(post: created.toPost(central: ref.read(centralBaseUrlProvider)), rasq: true);
      await childComposeSent(ref);
      if (_draftId != null) _drafts.clear(_draftId!);
      _skipDraftOnDispose = true;
      ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(appL10n.composeRasqPosted)));
      if (widget.resident) {
        if (mounted) {
          _skipDraftOnDispose = false;
          setState(() {
            _resetDraft();
            // 返信 / 引用は RASQ に固定のまま(常駐の返信コンポーザーは、続けて返信できる)。
            _rasqTarget = _rasqQuote || _rasqReply;
          });
        }
        // スレッド画面が取り直せるように知らせる。
        widget.onSent(created.toPost(central: ref.read(centralBaseUrlProvider)));
      } else if (_rasqReply) {
        widget.onSent(created.toPost(central: ref.read(centralBaseUrlProvider)));
      } else {
        widget.onClose?.call();
      }
    } on OrgateException catch (e) {
      if (mounted) setState(() => _error = e.code.code == '409' && _rasqReply ? appL10n.composeRasqReplyQuota : e.code.code == '409' ? appL10n.composeRasqPostQuota : appL10n.composeRasqPostFailed(e.message));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  /// チャイルドセーフ (D-307): 見守りの制限(DM / メディア / 1 日の数 / 本文の強さ)。止めたら理由を出し、当たった語を選んで印を付ける。
  /// 判定するのは確定した送る内容 [plan] (#19)。実際に送る本文(正規表現の加工のあと、送り先ごと。[20])も。
  /// 本文の判定(強い言葉 / 話題)で止めたときは、**種類だけ**を Central へ知らせる (D-462)。
  /// 印は、入力欄が判定した本文のままのときだけ付ける。
  Future<bool> _childSafeAllows(_SendPlan plan, {required bool dm, bool direct = false}) async {
    final verdict = await childComposeVerdict(ref, text: plan.input, dm: dm, direct: direct, media: plan.files.isNotEmpty, sentTexts: plan.sentTexts);
    if (verdict == null) return true;
    if (verdict.type case final type?) reportComposeTrips(ref, [(type: type, mode: composeModeChildSafe)], surface: _surface);
    if (!mounted) return false;
    setState(() => _error = verdict.message);
    if (verdict.hasRange && _text.text == plan.input && verdict.end! <= _text.text.length) {
      _text.selection = TextSelection(baseOffset: verdict.start!, extentOffset: verdict.end!);
      _focus.requestFocus();
    }
    return false;
  }

  /// 送る面(Central へ知らせる種類に添える。本文は添えない)。
  String get _surface => _isDm || _sendsDirect
      ? 'dm'
      : _replyTo != null
          ? 'reply'
          : _quoteOf != null
              ? 'quote'
              : 'post';

  /// 送る前の判定 (D-462 / Central S-102): 見守り / 制限の閾値(Central が配る。見守りは取れなければ組み込みの既定)で、
  /// **端末が**本文 / 注釈 / 投票の選択肢 / 送る前の加工のあとの本文と添付を判定する。
  /// - `block` に当たれば送らない: 種類の名前を出し、当たった語に印を付け、**種類 / モード / 面だけ**を Central へ知らせる
  ///   (見守りなら「止めた数」も数える)。本文・画像はどこにも送らない。
  /// - `warn` だけなら、送ってよいか聞く(知らせない)。
  /// - 端末で判定できない種類(画像)は、見守りの `block` なら止める側、ほかは通す側([evaluateCompose])。
  /// - 判定するのは確定した送る内容 [plan] (#19)。
  Future<bool> _composePolicyAllows(_SendPlan plan) async {
    final policy = await currentComposePolicy(ref);
    if (!mounted) return false;
    if (policy.rules.isEmpty) return true;
    final verdict = evaluateCompose(
      policy,
      ComposeInput(texts: [plan.input, ?plan.cwInput, ...?plan.poll?.choices, ...plan.sentTexts], mediaCount: plan.files.length),
    );
    final first = verdict.first;
    if (first == null) return true;
    if (verdict.blocked) {
      reportComposeTrips(ref, verdict.blockedTypes, surface: _surface);
      if (verdict.blocks.any((t) => t.mode == composeModeChildSafe)) await childComposeBlocked(ref);
      if (!mounted) return false;
      setState(() => _error = first.message);
      if (first.hasRange && _text.text == plan.input && first.end! <= _text.text.length) {
        _text.selection = TextSelection(baseOffset: first.start!, extentOffset: first.end!);
        _focus.requestFocus();
      }
      return false;
    }
    final ok = await _confirmComposeWarn(verdict.warns);
    return ok && mounted;
  }

  /// 投稿先の SNS が公開範囲を選べない (#8): 公開で送ってよいか聞く。閉じたら送らない。
  Future<bool> _confirmPublicOnly(SnsKind kind) async {
    final manager = ref.read(overlayManagerProvider);
    const id = 'composer.visibility.publicOnly';
    final ok = await manager.showBottomSheet<bool>(
      id: id,
      title: appL10n.composeVisibilityPublicOnlyTitle(kind.label),
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          child: Text(ctx.l10n.composeVisibilityPublicOnlyBody),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          child: FilledButton(key: const ValueKey('composer.visibility.sendPublic'), onPressed: () => manager.close(id, result: true), child: Text(ctx.l10n.composeVisibilityPublicOnlySend)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm),
          child: TextButton(key: const ValueKey('composer.visibility.cancel'), onPressed: () => manager.close(id, result: false), child: Text(ctx.l10n.composePolicyConfirmEdit)),
        ),
      ]),
    );
    return ok == true;
  }

  /// `warn` に当たった: 種類の名前を見せて、このまま送るか聞く。閉じたら送らない。
  Future<bool> _confirmComposeWarn(List<ComposeTrip> warns) async {
    final manager = ref.read(overlayManagerProvider);
    const id = 'composer.policy.warn';
    final ok = await manager.showBottomSheet<bool>(
      id: id,
      title: appL10n.composePolicyConfirmTitle,
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final w in warns)
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
            child: Text(w.message, key: ValueKey('composer.policy.warn.${w.mode}.${w.type}')),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          child: FilledButton(key: const ValueKey('composer.policy.send'), onPressed: () => manager.close(id, result: true), child: Text(ctx.l10n.composePolicyConfirmSend)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.sm),
          child: TextButton(key: const ValueKey('composer.policy.edit'), onPressed: () => manager.close(id, result: false), child: Text(ctx.l10n.composePolicyConfirmEdit)),
        ),
      ]),
    );
    return ok == true;
  }

  Future<void> _send() async {
    if (_memo) return _sendMemo();
    if (_rasqTarget) return _sendRasq();
    final session = _session;
    if (session == null) return;
    // 本体の投稿先と、代わりのフォーマット (D-126) は押したときのもの(待ちのあいだのサジェストの打ち直しで変わらない。#19)。
    final primaryLabel = '${(_effectivePostAs ?? ref.read(currentAccountSessionProvider))?.account ?? ''}';
    final fb = (_postAs == null && _suggestedPostAs != null) ? _suggestedFallback : null;
    // 連動投稿の計画 (D-129): confirm の届け方があれば**送信前(busy に入る
    // 前)に**チェック済み状態のシートで確認する(閉じたら送信自体を中止)。
    var multiPlan = await _buildMultiPlan();
    var removedByConfirm = <String>[]; // 確認で外した連動先 = 負例 (D-132)
    final regexRules = widget.target is ComposeNormal ? await _regexRules() : const <(String, String, String)>[];
    if (multiPlan.any((e) => e.$3 == 'confirm')) {
      final approved = await _confirmLinked(multiPlan);
      if (approved == null) return; // 送信中止
      multiPlan = approved.$1;
      removedByConfirm = approved.$2;
    }
    if (!mounted) return;
    if (!_isDm) {
      await Future.wait([
        for (final destination in _composeSnsSessions(session, multiPlan.map((entry) => entry.$1)))
          destination.ensurePostCapabilities(),
      ]);
      if (!mounted) return;
    }
    // 送る内容を確定する (セキュリティ確認 2026-10-21 の #19): ここから先は入力欄 / 注釈 / 投票 / 公開範囲 / 添付を読まない。
    // 判定するのも送るのもこの値(アップロード / 検閲の待ちのあいだに書き換えても、判定し直していないものは送らない)。
    await _poll?.prepareMedia();
    if (!mounted) return;
    final plan = _freezePlan(primaryLabel: primaryLabel, fallback: fb, linked: multiPlan, regexRules: regexRules);
    final attachmentLimit = _isDm ? 1 : _attachmentLimit(
      session,
      multiPlan.map((entry) => entry.$1),
      hasVideo: plan.files.any((entry) => _videoAttachment(entry.$1)),
    );
    if (plan.files.length > attachmentLimit) {
      setState(() => _error = appL10n.composeAttachmentLimit(attachmentLimit));
      return;
    }
    // アカウントの処置 (D-151): 投稿 / メディア付き投稿 / DM が止まっていれば送らない。
    // 公開範囲がダイレクトになる返信も DM として([_sendsDirect]、[19])。
    final sanctions = ref.read(rasqSanctionsProvider).value ?? RasqSanctions.none;
    final blocked = (plan.direct ? sanctions.blockedMessage('dm') : null) ?? sanctions.blockedMessage(_isDm ? 'dm' : 'post') ?? (plan.files.isNotEmpty ? sanctions.blockedMessage('post.media') : null);
    if (blocked != null) {
      setState(() => _error = blocked);
      return;
    }
    // 見守り ([20]): 判定するのは実際に送る本文。正規表現の加工 (D-130) のあとの本体と、連動先ごと([_SendPlan.sentTexts])。
    if (!await _childSafeAllows(plan, dm: _isDm, direct: plan.direct)) return;
    // 見守り / 制限の閾値 (D-462): 端末で判定して止める(本文は Central に送らない)。
    if (!await _composePolicyAllows(plan)) return;
    // 公開範囲 (#8): 投稿先の SNS が選んだ公開範囲(フォールバックのフォロワー限定も)で送れないなら、黙って公開にしない。
    // 公開で送ってよいか聞き、よいときだけ公開で送る。
    var forcePublic = false;
    if (!_isDm && !plan.direct && !(_replyTo?.isDirect ?? false)) {
      final wanted = plan.fallback?['format'] == 'followers' ? 'followers' : plan.opts.visibility;
      if (!composeVisibilitySupported(session.account.kind, wanted)) {
        if (!await _confirmPublicOnly(session.account.kind)) return;
        if (!mounted) return;
        forcePublic = true;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // 中レベルの制限 (D-151): 発言ごとに検閲による遅延(投稿系はクライアント側で待つ)。
      if (sanctions.moderated) {
        for (var left = sanctions.reviewDelaySeconds; left > 0; left--) {
          if (!mounted) return;
          setState(() => _progress = appL10n.composeModerationDelay(left));
          await Future<void>.delayed(const Duration(seconds: 1));
        }
      }
      final ids = <String>[];
      for (var i = 0; i < plan.files.length; i++) {
        final (f, sensitive) = plan.files[i];
        if (!_stillAllowed(plan, accountKey: session.account.key, dm: _isDm)) return;
        setState(() => _progress = appL10n.composeUploading(i + 1, plan.files.length));
        f.uploaded ??= await session.uploadMedia(f.bytes, f.name, mimeType: f.uploadMimeType, sensitive: sensitive);
        ids.add(f.uploaded!.id);
      }
      // 送る直前 (#9 / #10): 待ちのあいだに止めたものは送らない。
      if (!_stillAllowed(plan, accountKey: session.account.key, dm: _isDm)) return;
      setState(() => _progress = appL10n.composeSending);
      // 投稿オプション (D-045: FOW ヘッダーの公開設定/連合/リアクション受け入れ)。確定したときのもの (#19)。
      final opts = plan.opts;
      final replyTo = _replyTo;
      final quoteOf = switch (widget.target) { ComposeQuote(of: final p) => p, _ => null };
      final parent = replyTo ?? quoteOf;
      // ダイレクトモード (D-047): ダイレクト投稿への返信は specified 固定 +
      // 宛先継承(それ以外だとサーバーがエラーを返す)。連合可視性も親より
      // 広げられない(連合なしの親 → 返信/引用も連合なし)。
      final direct = !_isDm && (replyTo?.isDirect ?? false);
      final myId = ref.read(currentUserProvider).id;
      // 代わりのフォーマットで投稿 (D-126): サジェストがフォールバック経由の
      // アカウントで送るとき、指定のフォーマット(注釈/フォロワー限定/
      // 連合なし)を下書きに適用する。
      final fb = plan.fallback;
      String? cw = plan.cw;
      String? visibility = _isDm ? null : (direct ? 'specified' : opts.visibility);
      var localOnly = !_isDm && ((parent?.localOnly ?? false) || (!direct && opts.localOnly));
      switch (fb?['format']) {
        case 'cw':
          cw ??= (fb!['cw']?.isNotEmpty ?? false) ? fb['cw'] : '別フォーマット'; // l10n-ignore
        case 'followers':
          if (!_isDm && !direct) visibility = 'followers';
        case 'localOnly':
          if (!_isDm) localOnly = true;
      }
      if (forcePublic) visibility = 'public';
      // 投稿加工(正規表現, D-130): 本体の投稿先アカウントにも適用(送る前の判定 [20] と同じ本文。確定したときに作ったもの)。
      final draft = NewPost(
        text: plan.primaryText,
        contentWarning: cw,
        replyToId: replyTo?.id,
        quoteOfId: quoteOf?.id,
        visibility: visibility,
        localOnly: localOnly,
        reactionAcceptance: (_isDm || direct) ? null : opts.reactionAcceptance,
        directToIds: direct ? {replyTo!.author.id, ...replyTo.directToIds}.where((id) => id != myId).toList() : const [],
        mediaIds: ids,
        poll: plan.poll,
      );
      // 知らせ付き (契約 v0.25、D-500): 投稿はできたが利用者に知らせたいこと(引用の代わりに URL を付けた等)。
      final sent = switch (widget.target) {
        ComposeDm(room: final r) => await session.sendDmWithNotice(r, draft),
        _ => await session.createPostWithNotice(draft),
      };
      final post = sent.post;
      // 見えている TL を読み直す (D-507)。連動の投稿の一部に失敗しても、本体は送れているので先に知らせる。DM は TL に出ないので知らせない。
      if (widget.target is! ComposeDm) {
        ref.read(ownPostsProvider.notifier).posted(post: post);
        recordMisskeyPublication(ref, session, post);
      }
      await childComposeSent(ref);
      // 返信 / 引用した相手を、投稿したアカウントの「やりとり」として覚える (D-280: 共有 / リノートに使うアカウントの予測の材料)。
      final talkedTo = replyTo ?? quoteOf;
      if (talkedTo != null) ref.read(accountAffinityProvider.notifier).record(Post(id: talkedTo.id, account: session.account, author: talkedTo.author, createdAt: talkedTo.createdAt, body: '')).ignore();
      // 複数選択モード (D-128/D-129): 計画の実行 — auto/confirm 済みは投稿、
      // draft はそのアカウント宛の下書き。正規表現加工 (D-130) も各送信先に(判定した加工のあとの本文をそのまま)。
      final (linkErrors, linkedPosted, linkedNotices) = await _executeMultiPlan(plan.linked, NewPost(
        text: plan.text,
        contentWarning: cw,
        visibility: visibility,
        localOnly: localOnly,
        reactionAcceptance: (_isDm || direct) ? null : opts.reactionAcceptance,
        poll: plan.poll,
      ), plan.files);
      // 学習ループ (D-132): 確定ラベル(手動切替は強く学習)+ 連動の正負例。
      if (widget.target is ComposeNormal && plan.text.isNotEmpty) {
        final corrected = _postAs != null && _suggestedPostAs != null && _postAs!.account.key != _suggestedPostAs!.account.key;
        await _recordLearning(primaryLabel: primaryLabel, text: plan.text, corrected: corrected, posted: linkedPosted, removed: removedByConfirm);
      }
      if (_draftId != null) _drafts.clear(_draftId!); // 送信済み → 下書き破棄
      _skipDraftOnDispose = true;
      _multiSel.clear();
      // プラグインの知らせ (D-500): 送った後にスナックバーで(シートが閉じても見えるようにルートの messenger へ)。
      // 複数のアカウントへ送ったときは、どのアカウントの話かをアカウント名で添える。
      final noticeText = composePostNoticeText([if (sent.notice != null) (primaryLabel, sent.notice!), ...linkedNotices], multi: linkedPosted.isNotEmpty);
      if (noticeText != null) ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(noticeText)));
      if (linkErrors.isNotEmpty && mounted) {
        // 本体は投稿済み — 閉じずに連動側の失敗だけ知らせる。
        setState(() => _error = appL10n.composeLinkedFailed(linkErrors.join(' / ')));
        return;
      }
      widget.onSent(post);
      if (widget.resident && mounted) {
        _skipDraftOnDispose = false; // 常駐は続投するので自動下書きを再開
        setState(_resetDraft);
      }
    } on SnsApiException catch (e) {
      setState(() => _error = '${e.code.display}${e.code.message == null ? '' : '\n${e.code.message}'}');
    } catch (e) {
      setState(() => _error = appL10n.composeSendFailed('$e'));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _progress = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // 裏で書き出している間は小さく畳んだタイル (D-742)。
    if (_exportCollapsed) return _exportStick(context);
    if (!_rasqTarget && !_isDm) {
      for (final session in _composeSnsSessions(_session, _selectedAttachmentTargets)) {
        ref.watch(_composeCapabilitiesProvider(session));
      }
    }
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    // 投稿先 (D-089): バンドルタイルで選んだ(またはポスト先ノードが
    // サジェストした, D-116)アカウントの顔で書く。
    final postAs = _effectivePostAs;
    final me = postAs == null
        ? ref.watch(currentUserProvider)
        : UserSummary(id: '-', account: postAs.account, displayName: postAs.displayName ?? postAs.account.handle, avatarUrl: postAs.avatarUrl);
    final emojis = ref.watch(emojiCacheProvider);
    final target = widget.target;
    final count = _text.text.length;
    final over = count > _max;
    _scheduleStickFit(); // 高さ段階の実測 (D-049/D-051: 全ターゲット共通)

    // 他のアプリからメディアを落とす (D-571): コンポーザー全体が受け口。ホバー中は枠と「あと n 件」の案内。
    // 上付き(アプリのヘッダーの下)に置いたときは、見出しとアクションバーを入れ替える(ユーザー指定 2026-11-23)。
    // アクションバーが上、見出し(キャンセル / タイトル / 下書き)が下。アクションバーから出すピッカーは下へ出る(stackChildrenOutside)。
    final top = (widget.spec ?? widget.hostSpec)?.attachTop ?? false;
    final header = AnimatedSize(
              key: _stickHeaderAnimKey,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: !_expandedView
                  ? const SizedBox(width: double.infinity)
                  : Column(key: _stickHeaderInnerKey, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      // ヘッダー (D-052): キャンセル(左)/ タイトル(太字・中央)/
                      // 下書き(青文字・右)。投稿オプションは下部ツールバーへ。
                      // FOW 内ヘッダー = 掴んで左右カラム間移動 (D-062)。
                      _grip(Row(children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              key: const ValueKey('composer.cancel'),
                              onPressed: _busy ? null : _handleClose,
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32), alignment: Alignment.centerLeft),
                              child: Text(context.l10n.composeCancel, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)),
                            ),
                          ),
                        ),
                        // 文字サイズは絵文字ピッカー(FOW ヘッダー)に合わせる (D-053)。
                        Text(_headerTitle, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              key: const ValueKey('composer.drafts'),
                              onPressed: _busy ? null : _openDrafts,
                              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32), alignment: Alignment.centerRight),
                              child: Text(context.l10n.composeDraftsButton, style: RasqTypography.bodySmall.copyWith(color: tokens.link)),
                            ),
                          ),
                        ),
                      ])),
                      if (_directReply) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(context.l10n.composeDirectReplyNote, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))),
                      if (_replyTo != null || _quoteOf != null) Padding(padding: const EdgeInsets.only(bottom: RasqSpacing.sm), child: widget.targetPreview ?? _TargetPreview(post: (_replyTo ?? _quoteOf)!, emojis: emojis)),
                    ]),
            );
    // Toolbar (コンポーザーツールバー = アクションバーの左寄せバリエーション)
    // FOW 内フッター = 掴んで左右カラム間移動 (D-062)。
    final toolbar = _grip(Container(
        key: _stickToolbarKey,
        decoration: BoxDecoration(border: Border(top: BorderSide(color: scheme.outlineVariant))),
        padding: const EdgeInsets.fromLTRB(RasqSpacing.sm, 4, RasqSpacing.sm, 4),
        child: Row(children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                // 道具の並び (D-779 → D-780): 保存した順(並び替えは「投稿先のカスタマイズ」で)。
                for (final id in composerToolOrder((ref.watch(settingsAreaProvider(composerPrefsArea)).value ?? const {})['toolOrder'])) ..._tool(id, top: top),
              ]),
            ),
          ),
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: over ? tokens.danger : scheme.primary, width: 1.5)),
            child: Text('$count', style: RasqTypography.caption.copyWith(color: over ? tokens.danger : scheme.primary, fontSize: 10)),
          ),
          const SizedBox(width: 8),
          FilledButton(
            key: const ValueKey('composer.send'),
            onPressed: _canSend ? _send : null,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 16)),
            child: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Text(switch (target) { ComposeReply() => context.l10n.composeSendReply, ComposeDm() => context.l10n.composeSend, _ => context.l10n.composeSend }),
          ),
        ]),
      ));
    return ComposerMediaDropTarget(
      enabled: !_busy,
      remaining: math.max(0, _maxFiles - _files.length),
      max: _maxFiles,
      blockedReason: null,
      onDrop: _addDropped,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
      // 上付きのとき (D-909): iPad の窓の 🚥 に重なるなら、投稿の始まり(道具の並び)を右へ。
      if (top) AvoidWindowControls(child: toolbar),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
          child: Column(key: _stickContentKey, crossAxisAlignment: CrossAxisAlignment.start, children: [
            // パネル内ヘッダー (D-047/D-051): タイトル + 投稿オプション + ✕ と
            // 対象タイル。常駐 stick ではフォーカスで上から割り込んでくる。
            if (!top) header,
            if (_files.length > _maxFiles)
              Text(context.l10n.composeAttachmentLimit(_maxFiles), style: TextStyle(color: scheme.error)),
            // アカウントバンドルタイル (D-089/D-091): **アバターをタップすると
            // 出てくる**(常設だと引用時に場所が取れないため)。行タップで
            // 投稿先切替、設定リンクはノードプログラミングの入口。DM 以外で有効。
            if (_targetsOpen && !_isDm && !_memo) _bundleTile(scheme, tokens),
            // 投稿先のアカウント選択ピル (D-170): 共有 FOW のヘッダーと同じ 200〜300px の
            // ピル(アバター + SNS 色点 + @handle@instance + ▾)。タップでバンドルタイル開閉。
            // メモ (D-837): 投稿先のかわりに「この端末にだけ保存」と出す(選べない)。
            if (_memo)
              Row(key: const ValueKey('composer.pill.memo'), children: [
                Icon(Icons.sticky_note_2_outlined, size: 18, color: tokens.link),
                const SizedBox(width: 6),
                Flexible(child: Text(context.l10n.guestBundleMemoTarget, style: RasqTypography.caption.copyWith(color: tokens.link), overflow: TextOverflow.ellipsis)),
              ])
            else
            AvoidWindowControls(
              enabled: top,
              child: Align(
              alignment: Alignment.centerLeft,
              child: AccountSelectPill(
                key: ValueKey(_rasqTarget ? 'composer.pill.rasq' : 'composer.pill.sns'),
                // RASQ 指定 (D-271) のときは、RASQ アカウントの顔を出す。
                account: _rasqTarget ? ref.watch(rasqAccountProvider).account : me.account,
                displayName: _rasqTarget ? ref.watch(rasqAccountProvider).displayName : me.displayName,
                avatarUrl: _rasqTarget ? ref.watch(rasqAccountProvider).avatarUrl : me.avatarUrl,
                open: _targetsOpen,
                tooltip: _isDm ? '' : context.l10n.composeChooseTargetTooltip,
                onTap: _isDm ? null : () => setState(() => _targetsOpen = !_targetsOpen),
              ),
            )),
            const SizedBox(height: RasqSpacing.xs),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (_cwOn)
                    Row(children: [
                      Icon(Icons.visibility_outlined, size: 18, color: scheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(child: TextField(controller: _cw, readOnly: _busy, decoration: InputDecoration(hintText: context.l10n.composeCwHint, isDense: true), style: RasqTypography.bodySmall)),
                      RasqIconButton(icon: Icons.cancel, size: 20, tooltip: context.l10n.composeCwRemoveTooltip, onPressed: () => setState(() => _cwOn = false)),
                    ]),
                  TextField(
                    key: const ValueKey('composer.input'),
                    controller: _text,
                    focusNode: _focus,
                    // 送っているあいだは書き換えられない(送るのは確定した内容だけ。#19)。
                    readOnly: _busy,
                    // 常駐 stick は縮小状態で置かれる(タップで展開)。
                    autofocus: !widget.resident,
                    // stick の折りたたみ時は 1 行の書き込みバー(展開で伸びる)。
                    minLines: _expandedView ? 3 : 1,
                    maxLines: 10,
                    // 文字サイズは投稿の本文(TL の PostRow = body)に揃える(ユーザー指定 2026-11-26。D-053 では bodySmall だった)。
                    style: RasqTypography.body,
                    decoration: InputDecoration(hintText: _isDm ? context.l10n.composeDmHint : context.l10n.composeTextHint, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none),
                    onChanged: (_) {
                      _scheduleMentionSearch(); // @ 補完 (D-285)
                      _scheduleTagSearch(); // # 補完 (D-475)
                      _updateMfmHits(); // MFM の予測タイル (2026-11-26)
                      _syncStickHeight();
                      _scheduleTargetEval(); // ポスト先の条件を打ち直し毎に再評価 (D-116)
                      _scheduleTextPlugins(); // テキスト加工プラグイン (D-167)
                    },
                  ),
                ]),
              ),
            ]),
            if (_files.isNotEmpty)
              SizedBox(
                height: 88,
                // 並べ替え (D-572): 添付をドラッグして順を変える(送る順 = 投稿のメディアの順)。マウスはそのまま掴んで、
                // タッチは長押ししてから(横のスクロールと取り合わないように)。左右の端へ持っていくと一覧がスクロールする。
                child: ReorderableListView.builder(
                  key: const ValueKey('composer.attachments'),
                  scrollDirection: Axis.horizontal,
                  buildDefaultDragHandles: false,
                  itemCount: _files.length,
                  onReorderItem: (from, to) => setState(() => moveAttachment(_files, from, to)),
                  proxyDecorator: (child, _, _) => Material(color: Colors.transparent, elevation: 6, borderRadius: BorderRadius.circular(8), child: child),
                  itemBuilder: (_, i) {
                    final a = _files[i];
                    final tile = Padding(
                      padding: EdgeInsets.only(right: i == _files.length - 1 ? 0 : 8),
                      // 書き出し中 (D-742): 進み具合を重ね、触れないように。
                      child: _exporting[a] != null
                          ? Stack(key: ValueKey('composer.attachment.exporting.$i'), children: [
                              IgnorePointer(child: _AttachmentTile(a: a, onRemove: () {}, onToggleSensitive: () {})),
                              Positioned.fill(
                                child: ValueListenableBuilder<double?>(
                                  valueListenable: _exporting[a]!,
                                  builder: (_, v, _) => Container(
                                    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                                    alignment: Alignment.center,
                                    child: SizedBox(width: 32, height: 32, child: CircularProgressIndicator(value: v, color: Colors.white, strokeWidth: 3)),
                                  ),
                                ),
                              ),
                            ])
                          : _AttachmentTile(
                              a: a,
                              onRemove: () => setState(() => _files.remove(a)),
                              onToggleSensitive: () => setState(() => a.sensitive = !a.sensitive),
                              // プラグインで加工 (D-167): スロット `composer.media` の登録があるときだけ。
                              onEdit: rasqUltraLowResource ? null : () => _editAttachment(a),
                            ),
                    );
                    return reorderDragListener(key: ObjectKey(a), index: i, child: tile);
                  },
                ),
              ),
            if (_poll != null)
              PollEditor(
                draft: _poll!,
                maxChoices: _rasqTarget ? rasqPostMaxPollChoices : 10,
                onRemove: () => setState(() => _poll = null),
                // 選択肢のメディア (D-888)。
                onPickMedia: _pickPollMedia,
                onMediaMenu: _pollMediaMenu,
                canAddMedia: !_busy && _files.length + _poll!.mediaCount < _maxFiles,
                onChanged: () => setState(() {}),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: RasqSpacing.sm),
                child: Text(_error!, style: RasqTypography.bodySmall.copyWith(color: tokens.danger)),
              ),
            if (_progress != null) Padding(padding: const EdgeInsets.only(top: RasqSpacing.sm), child: Text(_progress!, style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant))),
          ]),
        ),
      ),
      // 子 FOW の回避伸縮 (D-068): アクションバーの**前後**に高さ可変
      // padding を置く。子ピッカーが付いている側の padding が子の高さに
      // 伸びて(いなければ 0px)、入力部・バーが子に被らない。
      if ((widget.spec ?? widget.hostSpec) case final gap?) FowChildGap(spec: gap, top: true),
      // @ 補完の候補 (D-285): 本文で `@…` を打っている間だけ、ツールバーの上に並ぶ。押すと、その場のメンションに置き換わる。
      // 見守りでユーザーの検索を止めたら、出ている候補も消す (#24)。
      if (_mentionHits.isNotEmpty && childUserSearchBlockReason(ref.watch(childGateProvider)) == null)
        _suggestStrip(const ValueKey('composer.mentions'), [
          for (final h in _mentionHits)
            ActionChip(
              key: ValueKey('composer.mention.${h.insert}'),
              avatar: RasqAvatar(imageUrl: h.avatarUrl, size: 20, fallbackLabel: h.name),
              label: Text('${h.name}  ${h.insert}', style: RasqTypography.caption),
              onPressed: () => _applyMention(h.insert),
            ),
        ]),
      // # 補完の候補 (D-475): 本文で `#…` を打っている間だけ、@ 補完と同じ場所に並ぶ。件数は分かる SNS(Mastodon)だけ。
      // MFM の予測タイル (2026-11-26): `$[…` を打っている間だけ、関数の候補。押すと `$[name ` と閉じの `]`。
      if (_mfmHits.isNotEmpty)
        _suggestStrip(const ValueKey('composer.mfmHits'), [
          for (final f in _mfmHits)
            ActionChip(
              key: ValueKey('composer.mfmHit.${f.name}'),
              avatar: Icon(Icons.auto_awesome, size: 16, color: scheme.primary),
              label: Text('${f.name}  ${f.description}', style: RasqTypography.caption),
              onPressed: () => _applyMfm(f),
            ),
        ]),
      if (_tagHits.isNotEmpty)
        _suggestStrip(const ValueKey('composer.hashtags'), [
          for (final t in _tagHits)
            ActionChip(
              key: ValueKey('composer.hashtag.${t.tag}'),
              avatar: Icon(Icons.tag, size: 16, color: scheme.primary),
              label: Text(t.usersCount == null ? t.tag : context.l10n.composeHashtagUsers(t.tag, t.usersCount!), style: RasqTypography.caption),
              onPressed: () => _applyHashtag(t.tag),
            ),
        ]),
      if (!top) toolbar,
      // 子 FOW の回避伸縮 (D-068): バー後ろ側の可変 padding(下ドック時は
      // こちらが伸びて、バーが子ピッカーの上辺に載る)。
      if ((widget.spec ?? widget.hostSpec) case final gap?) FowChildGap(spec: gap),
      if (top) Padding(padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page), child: header),
    ]),
    );
  }
}

class _TargetPreview extends StatelessWidget {
  const _TargetPreview({required this.post, required this.emojis});
  final Post post;
  final Map<String, Uri?> emojis;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(RasqSpacing.sm),
      decoration: BoxDecoration(color: scheme.surfaceContainer, borderRadius: BorderRadius.circular(RasqSizes.radiusSm)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RasqAvatar(imageUrl: post.author.avatarUrl, size: RasqSizes.avatarSm, fallbackLabel: post.author.displayName),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(post.author.displayName, style: RasqTypography.bodySmall.copyWith(fontWeight: FontWeight.w700)),
            RasqRichText(InlineSpans.parse(post.excerpt(context.l10n), emojis: emojis), style: RasqTypography.bodySmall, maxLines: 3, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ]),
    );
  }
}

class _AttachmentTile extends StatelessWidget {
  const _AttachmentTile({required this.a, required this.onRemove, required this.onToggleSensitive, this.onEdit});
  final _Attachment a;
  final VoidCallback onRemove;
  final VoidCallback onToggleSensitive;

  /// プラグインで加工 (D-167)。null なら出さない。
  final VoidCallback? onEdit;
  bool get _isAudio => (a.mimeType ?? '').startsWith('audio/');
  bool get _isVideo => (a.mimeType ?? '').startsWith('video/') || _isAudio;

  @override
  Widget build(BuildContext context) => TooltipTheme(
        // 並べ替え (D-572): タッチの端末では、タイルの隅のボタン(当たりが 48×48 でタイルのほぼ全面を覆う)のツールチップを
        // 長押しで出さない(出すと並べ替えの長押しを取られる)。読み上げのラベルはそのまま。マウスはホバーで出る。
        data: attachmentsDragWithMouse ? TooltipTheme.of(context) : TooltipTheme.of(context).copyWith(triggerMode: TooltipTriggerMode.manual),
        child: Stack(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          // 動画 (D-174) / 音声 (D-250): サムネイルは作らず 再生 / 波形 のアイコン + ファイル名。
          child: _isVideo
              ? Container(
                  width: 88,
                  height: 88,
                  color: Colors.black87,
                  padding: const EdgeInsets.all(6),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(_isAudio ? Icons.graphic_eq : Icons.play_circle_outline, color: Colors.white, size: 28),
                    const SizedBox(height: 4),
                    Text(a.name, style: RasqTypography.caption.copyWith(color: Colors.white70, fontSize: 9), maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
                  ]),
                )
              : Image.memory(a.bytes, width: 88, height: 88, fit: BoxFit.cover, gaplessPlayback: true),
        ),
        Positioned(right: 0, top: 0, child: RasqIconButton(icon: Icons.cancel, size: 18, color: Colors.white, onPressed: onRemove, tooltip: context.l10n.composeAttachmentRemove)),
        if (onEdit != null) Positioned(right: 0, bottom: 0, child: RasqIconButton(icon: Icons.auto_fix_high, size: 18, color: Colors.white, onPressed: onEdit, tooltip: context.l10n.composeAttachmentEdit)),
        Positioned(
          left: 0,
          bottom: 0,
          child: IconButton(
            onPressed: onToggleSensitive,
            tooltip: a.sensitive ? context.l10n.composeAttachmentUnsensitive : context.l10n.composeAttachmentSensitive,
            icon: Icon(a.sensitive ? Icons.visibility_off : Icons.visibility_outlined, size: 18, color: Colors.white),
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
        ),
      ]),
      );
}

/// キャンセル時のポップアップの選択 (D-177)。
enum _CloseChoice { overwrite, saveNew, discard }

/// [caret] の直前で打っている途中のメンション (D-285 → D-289): `(@ の位置, @ のあとの文字)`。
/// - `@` のあとは、**空白と `@` 以外なら何でも**(日本語の表示名で探せるように。以前は英数字だけで、日本語を打つと反応しなかった)。
/// - `@` の前は、行頭 / 空白 / 記号 / **日本語の文字**(日本語は語の間に空白を入れない)。英数字や `.` の直後は拾わない(メールアドレスの途中)。
/// - `@user@host` の host を打っている途中も、まとめて 1 つ(検索には user の部分を使う)。
(int, String)? mentionQueryAt(String text, int caret) {
  if (caret < 0 || caret > text.length) return null;
  final m = RegExp(r'(?:^|[^A-Za-z0-9_.@])@([^\s@]*)(?:@[A-Za-z0-9_.-]*)?$').firstMatch(text.substring(0, caret));
  if (m == null) return null;
  return (text.substring(0, caret).indexOf('@', m.start), m.group(1)!);
}

/// [caret] の直前で打っている途中のハッシュタグ (D-475): `(# の位置, # のあとの文字)`。考え方は [mentionQueryAt] と同じ。
/// - `#` のあとは、空白 / `#` / `@` と、文の区切りの記号(、。,.!?! ?)「」())以外。
/// - `#` の前は、行頭 / 空白 / 日本語の文字 / 記号。英数字・`&`・`/` の直後は拾わない(`C#`、`&#123;`、URL の `#frag`)。
/// MFM の予測 (D-692 → D-760、ユーザー指定 2026-11-29「ハッシュタグと同じ感じで MFM も予測する」): キャレットの直前の
/// `$…`(`#…` と同じく、`$` だけでも出す)か `$[…`。打った文字は関数の名前の頭か、説明(「ゆれる」など)に含まれるもの。
/// `[` を打っていなければ、`**` などの書式([markup])も名前 / 説明で引く。`$` の前が英数字(`US$` など)なら出さない。
/// 戻り = (`$` の位置, 候補 12 件まで)。打っていなければ null。
({int start, List<MfmFn> hits})? mfmPredictAt(String text, int caret, {required List<MfmFn> functions, List<MfmFn> markup = const []}) {
  final before = text.substring(0, caret.clamp(0, text.length));
  final m = RegExp(r'(?<![A-Za-z0-9_$])\$(\[?)([^\s\[\]$]*)$').firstMatch(before);
  if (m == null) return null;
  final bracket = m.group(1)!.isNotEmpty;
  final q = m.group(2)!;
  final lower = q.toLowerCase();
  bool hit(MfmFn f) => f.name.toLowerCase().startsWith(lower) || (q.isNotEmpty && f.description.toLowerCase().contains(lower));
  final hits = [
    for (final f in functions) if (hit(f)) f,
    if (!bracket && q.isNotEmpty) for (final f in markup) if (hit(f)) f,
  ].take(12).toList();
  return (start: m.start, hits: hits);
}

(int, String)? hashtagQueryAt(String text, int caret) {
  if (caret < 0 || caret > text.length) return null;
  final m = RegExp(r'(?:^|[^A-Za-z0-9_&/#])#([^\s#@、。,.!?！？「」()（）]*)$').firstMatch(text.substring(0, caret)); // l10n-ignore
  if (m == null) return null;
  return (caret - m.group(1)!.length - 1, m.group(1)!);
}

/// 連動の計画の中で、RASQ アカウントを表す仮のセッションの pluginId (D-286)。
const rasqLinkPluginId = 'rasq.central';

/// 添付の並べ替え (D-572): [ReorderableListView.onReorderItem] の (from, to) で [list] の中を動かす(to は動かしたあとの位置)。
void moveAttachment<T>(List<T> list, int from, int to) {
  if (from < 0 || from >= list.length) return;
  final target = to.clamp(0, list.length - 1);
  if (target == from) return;
  list.insert(target, list.removeAt(from));
}

/// 添付をマウスで並べ替える端末か(デスクトップ / Web)。それ以外はタッチ(長押しから)。
bool get attachmentsDragWithMouse => kIsWeb || const {TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux}.contains(defaultTargetPlatform);

/// 並べ替えの掴み方 (D-572): マウス(デスクトップ / Web)はそのまま掴んで動かす。タッチの端末は長押しから(横のスクロールと、
/// 添付の上のボタンのタップを邪魔しない)。
Widget reorderDragListener({required Key key, required int index, required Widget child}) {
  return attachmentsDragWithMouse ? ReorderableDragStartListener(key: key, index: index, child: child) : ReorderableDelayedDragStartListener(key: key, index: index, child: child);
}
