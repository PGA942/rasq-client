import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import 'package:share_plus/share_plus.dart';

import '../plugins/slot_plugins.dart' show rootMessengerKeyProvider;
import '../post/share_fow.dart' show ShareChip;
import 'compose_providers.dart';
import 'draft_folders.dart';

/// 下書き FOW (D-176): コンポーザーの「下書き」から。複数の下書きを一覧し、選んで開く / 消す。
///
/// - ヘッダー: 「キャンセル　**下書き**」。フッターの「選択」で複数選択モード(チェックボックス)になり、
///   ヘッダー右に「削除」が出る。
/// - 先頭行: 今の内容を保存して閉じる(開いている下書きがあれば「上書き」/「新しい下書きにして」の 2 行)。
/// - 行(通常)= 右に > 、タップでそのまま編集画面へ(その下書きを開く)。
const composerDraftsFowId = 'fow.composer.drafts';
const draftsSelectKey = Key('drafts.select');
const draftsConfirmKey = Key('drafts.confirm');
const draftsSendKey = Key('drafts.send');
const draftSendFowId = 'fow.composer.drafts.send';

sealed class DraftsResult {
  const DraftsResult();
}

/// 今の内容を保存して閉じる([asNew] = 開いている下書きとは別に新しく)。

/// 下書きを OS の共有ピッカーへ渡す口 (D-949、ユーザー指定 2026-12-17「下書き右スワイプで共有ピッカーが開く」)。テストで差し替える。
typedef DraftSharer = Future<void> Function({required String text, required List<ComposerInitialFile> files, Rect? origin});

final draftSharerProvider = Provider<DraftSharer>((ref) => ({required String text, required List<ComposerInitialFile> files, Rect? origin}) async {
      await SharePlus.instance.share(ShareParams(
        text: text.isEmpty ? null : text,
        sharePositionOrigin: origin,
        files: files.isEmpty ? null : [for (final f in files) XFile.fromData(f.bytes, name: f.name, mimeType: f.mimeType)],
      ));
    });

const draftShareFowId = 'fow.composer.drafts.share';

/// 下書きの共有 FOW (D-968、ユーザー指定 2026-12-17「下書きを共有するときに共有 FOW を一回挟む」): 右スワイプで、いきなり OS の
/// 共有ピッカーを開かず、投稿の共有 FOW (D-170) と同じ形の FOW を一度出す。上に下書きの中身(文面の先頭と添付の数)、下に
/// 「内容をコピー」「他のアプリ」(= OS の共有ピッカー、文面と添付)。下書き FOW の子(下書き FOW を閉じると一緒に閉じる)。
Future<void> showDraftShareFow(WidgetRef ref, ComposeDraft d, {int column = 0, Rect? origin}) async {
  final manager = ref.read(overlayManagerProvider);
  final text = draftShareText(d);
  await manager.showFow<void>(
    id: draftShareFowId,
    ownerId: composerDraftsFowId,
    spec: FowSpec(
      type: FowPanelType.widget,
      title: appL10n.composeDraftShareTitle,
      cancelText: appL10n.postShareClose,
      initialHeightFactor: 0.42,
      minHeightFactor: 0.25,
      maxHeightFactor: 0.8,
      dockAboveFooter: true,
      closeOnOutsideTap: true,
      columnIndex: column,
    ),
    builder: (ctx, handle) {
      final scheme = Theme.of(ctx).colorScheme;
      final l = ctx.l10n;
      return ListView(key: const ValueKey('drafts.share.fow'), padding: const EdgeInsets.all(RasqSpacing.page), children: [
        Container(
          key: const ValueKey('drafts.share.preview'),
          padding: const EdgeInsets.all(RasqSpacing.md),
          decoration: BoxDecoration(color: scheme.surfaceContainerHighest.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text.isEmpty ? l.composeDraftShareEmptyText : text, maxLines: 6, overflow: TextOverflow.ellipsis, style: RasqTypography.body.copyWith(color: text.isEmpty ? scheme.onSurfaceVariant : null)),
            if (d.files.isNotEmpty) ...[
              const SizedBox(height: RasqSpacing.xs),
              Text(l.composeDraftsAttachmentCount(d.files.length), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ]),
        ),
        const SizedBox(height: RasqSpacing.md),
        Wrap(spacing: RasqSpacing.sm, runSpacing: RasqSpacing.sm, children: [
          if (text.isNotEmpty)
            ShareChip(
              key: const ValueKey('drafts.share.copy'),
              icon: Icons.content_copy,
              label: l.postShareCopyContent,
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: text));
                ref.read(rootMessengerKeyProvider).currentState?.showSnackBar(SnackBar(content: Text(appL10n.composeDraftsCopied)));
                handle.close();
              },
            ),
          ShareChip(
            key: const ValueKey('drafts.share.external'),
            icon: Icons.ios_share,
            label: l.postShareExternal,
            onTap: () async {
              handle.close();
              try {
                await ref.read(draftSharerProvider)(text: text, files: d.files, origin: origin);
              } catch (e) {
                debugPrint('drafts: share failed: $e');
              }
            },
          ),
        ]),
      ]);
    },
  );
}

/// 共有する文面: CW があれば CW の行のあとに本文。
String draftShareText(ComposeDraft d) => [if (d.cwOn && d.cw.trim().isNotEmpty) d.cw.trim(), d.text].where((t) => t.isNotEmpty).join('\n');

class DraftsSaveAndClose extends DraftsResult {
  const DraftsSaveAndClose({this.asNew = false});
  final bool asNew;
}

class DraftsLoad extends DraftsResult {
  const DraftsLoad(this.draft);
  final ComposeDraft draft;
}

Future<DraftsResult?> showDraftsFow(WidgetRef ref, {required String? currentDraftId, required bool hasContent, int column = 0, String? ownerId}) async {
  final manager = ref.read(overlayManagerProvider);
  final selectMode = ValueNotifier(false);
  final selected = ValueNotifier<Set<String>>(const {});
  final store = ref.read(composeDraftsProvider.notifier);
  final spec = FowSpec(
    type: FowPanelType.widget,
    title: appL10n.composeDraftsTitle,
    cancelText: appL10n.composeDraftsCancel,
    initialHeightFactor: 0.6,
    minHeightFactor: 0.3,
    maxHeightFactor: 0.92,
    dockAboveFooter: true,
    columnIndex: column,
    headerTrailing: ValueListenableBuilder<bool>(
      valueListenable: selectMode,
      builder: (context, select, _) => ValueListenableBuilder<Set<String>>(
        valueListenable: selected,
        builder: (context, sel, _) {
          final scheme = Theme.of(context).colorScheme;
          // 通常モードは行タップで直接開くので右側は空、選択モードで「削除」。
          if (!select) return const SizedBox(width: 80);
          return TextButton(
            key: draftsConfirmKey,
            onPressed: sel.isEmpty
                ? null
                : () {
                    store.clearAll(sel);
                    selected.value = const {};
                    selectMode.value = false;
                  },
            child: Text(context.l10n.composeDraftsDelete, style: TextStyle(color: sel.isEmpty ? scheme.onSurfaceVariant.withValues(alpha: 0.5) : scheme.error)),
          );
        },
      ),
    ),
  );
  try {
    // 出る位置はフッター (D-740、ユーザー指定 2026-11-27「下書き FOW の生成位置をフッターに」): コンポーザーの子にすると
    // コンポーザーの外側(上)に積まれるので、子にしない(いちばん新しい FOW として下に出て、コンポーザーが上へ寄る)。
    // コンポーザーを閉じるときは、コンポーザーの側でこの FOW も閉じる。
    return await manager.showFow<DraftsResult>(
      id: composerDraftsFowId,
      spec: spec,
      builder: (ctx, handle) => _DraftsBody(currentDraftId: currentDraftId, hasContent: hasContent, column: column, selectMode: selectMode, selected: selected, onSave: (asNew) => handle.close(result: DraftsSaveAndClose(asNew: asNew)), onOpen: (d) => handle.close(result: DraftsLoad(d))),
    );
  } finally {
    selectMode.dispose();
    selected.dispose();
  }
}

class _DraftsBody extends ConsumerWidget {
  const _DraftsBody({required this.currentDraftId, required this.hasContent, this.column = 0, required this.selectMode, required this.selected, required this.onSave, required this.onOpen});
  final String? currentDraftId;
  final bool hasContent;
  final int column;
  final ValueNotifier<bool> selectMode;
  final ValueNotifier<Set<String>> selected;
  final ValueChanged<bool> onSave;
  final ValueChanged<ComposeDraft> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = RasqTokens.of(context);
    final drafts = ref.watch(composeDraftsProvider.notifier).list;
    ref.watch(composeDraftsProvider);
    // 別のアカウント / この端末のフォルダーから受け取ったもの (D-919)。
    final inbox = ref.watch(draftInboxProvider).value ?? const <DraftInboxItem>[];
    return ValueListenableBuilder<bool>(
      valueListenable: selectMode,
      builder: (context, select, _) => ValueListenableBuilder<Set<String>>(
        valueListenable: selected,
        builder: (context, sel, _) => Column(children: [
          Expanded(
            child: ListView(padding: EdgeInsets.zero, children: [
              if (!select && hasContent) ...[
                if (currentDraftId == null)
                  RasqListTile(key: const ValueKey('drafts.save'), leading: Icon(Icons.save_outlined, size: 20, color: tokens.link), title: context.l10n.composeDraftsSaveAndClose, titleColor: tokens.link, onTap: () => onSave(false))
                else ...[
                  RasqListTile(key: const ValueKey('drafts.save'), leading: Icon(Icons.save_outlined, size: 20, color: tokens.link), title: context.l10n.composeDraftsOverwriteAndClose, titleColor: tokens.link, onTap: () => onSave(false)),
                  RasqListTile(key: const ValueKey('drafts.saveNew'), leading: Icon(Icons.note_add_outlined, size: 20, color: tokens.link), title: context.l10n.composeDraftsSaveNewAndClose, titleColor: tokens.link, onTap: () => onSave(true)),
                ],
              ],
              if (!select && inbox.isNotEmpty) ...[
                RasqSectionHeader(title: context.l10n.composeDraftFolderInbox),
                for (final item in inbox)
                  RasqListTile(
                    key: ValueKey('drafts.inbox.${item.entry.id}'),
                    leading: Icon(Icons.move_to_inbox_outlined, size: 20, color: tokens.link),
                    title: item.entry.title,
                    subtitle: [
                      item.folder == draftDeviceFolder ? context.l10n.composeDraftFolderViaDevice(item.entry.fromLabel) : context.l10n.composeDraftFolderFrom(item.entry.fromLabel),
                      _fmt(item.entry.sentAt),
                      if (item.entry.files.isNotEmpty) context.l10n.composeDraftsAttachmentCount(item.entry.files.length),
                    ].join(' · '),
                    trailing: IconButton(
                      key: ValueKey('drafts.inbox.discard.${item.entry.id}'),
                      icon: const Icon(Icons.delete_outline, size: 20),
                      tooltip: context.l10n.composeDraftFolderDiscard,
                      onPressed: () => discardDraftFromFolder(ref, item),
                    ),
                    // 受け取る = 下書きに取り込んで、そのまま開く。
                    onTap: () async => onOpen(await takeDraftFromFolder(ref, item)),
                  ),
                RasqSectionHeader(title: context.l10n.composeDraftsTitle),
              ],
              if (drafts.isEmpty)
                Padding(padding: const EdgeInsets.all(RasqSpacing.page), child: Text(context.l10n.composeDraftsEmpty, style: RasqTypography.bodySmall.copyWith(color: scheme.onSurfaceVariant)))
              else
                for (final d in drafts)
                  // 左へスワイプ = 削除、右へ = 共有ピッカー(文面と添付、行は残す。D-949 で「内容をコピー」から替えた。コピーは共有ピッカーの中にある)。
                  // 長押し = 選ぶモードへ(その行を選んだ状態で)。2026-11-26。
                  Dismissible(
                    key: ValueKey('drafts.swipe.${d.id}'),
                    direction: select ? DismissDirection.none : DismissDirection.horizontal,
                    background: _swipeBg(context, Icons.ios_share, context.l10n.composeDraftsSwipeShare, tokens.link, Alignment.centerLeft),
                    secondaryBackground: _swipeBg(context, Icons.delete_outline, context.l10n.composeDraftsSwipeDelete, scheme.error, Alignment.centerRight),
                    confirmDismiss: (dir) async {
                      if (dir == DismissDirection.startToEnd) {
                        final box = context.findRenderObject() as RenderBox?;
                        final origin = box == null || !box.hasSize ? null : box.localToGlobal(Offset.zero) & box.size;
                        // D-968: OS の共有ピッカーの前に、共有 FOW を一度挟む(コピー / 他のアプリ)。
                        unawaited(showDraftShareFow(ref, d, column: column, origin: origin));
                        return false;
                      }
                      return true;
                    },
                    onDismissed: (_) => ref.read(composeDraftsProvider.notifier).clear(d.id),
                    child: GestureDetector(
                      onLongPress: select
                          ? null
                          : () {
                              selected.value = {d.id};
                              selectMode.value = true;
                            },
                      child: RasqListTile(
                    key: ValueKey('drafts.item.${d.id}'),
                    leading: select ? Icon(sel.contains(d.id) ? Icons.check_box : Icons.check_box_outline_blank, size: 22, color: sel.contains(d.id) ? RasqColors.accent : scheme.onSurfaceVariant) : null,
                    title: d.title,
                    subtitle: [d.targetLabel, if (d.createdAt != null) _fmt(d.createdAt!), if (d.files.isNotEmpty) context.l10n.composeDraftsAttachmentCount(d.files.length), if (d.id == currentDraftId) context.l10n.composeDraftsOpenNow].join(' · '),
                    chevron: !select,
                    onTap: () {
                      if (select) {
                        selected.value = sel.contains(d.id) ? ({...sel}..remove(d.id)) : {...sel, d.id};
                      } else {
                        onOpen(d); // そのまま編集画面へ
                      }
                    },
                  ),
                    ),
                  ),
            ]),
          ),
          // フッター: 選択(複数選択モードの切り替え。ヘッダーの決定が削除に変わる)。
          Padding(
            padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 4, RasqSpacing.page, RasqSpacing.sm),
            child: Row(children: [
              TextButton.icon(
                key: draftsSelectKey,
                onPressed: drafts.isEmpty
                    ? null
                    : () {
                        selected.value = const {};
                        selectMode.value = !select;
                      },
                icon: Icon(select ? Icons.close : Icons.checklist, size: 18),
                label: Text(select ? context.l10n.composeDraftsSelectOff : context.l10n.composeDraftsSelect),
              ),
              const Spacer(),
              if (select) Text(context.l10n.composeDraftsSelectedCount(sel.length), style: RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant)),
              // 選んだ下書きを、この端末の別の自分のアカウント / この端末のフォルダーへ (D-919)。
              if (select)
                TextButton.icon(
                  key: draftsSendKey,
                  onPressed: sel.isEmpty
                      ? null
                      : () async {
                          final picked = [for (final d in drafts) if (sel.contains(d.id)) d];
                          final messenger = ScaffoldMessenger.maybeOf(context);
                          final sent = await showDraftSendFow(ref, picked, column: column);
                          if (sent != null) {
                            messenger?.showSnackBar(SnackBar(content: Text(appL10n.composeDraftFolderSent(sent))));
                            selected.value = const {};
                            selectMode.value = false;
                          }
                        },
                  icon: const Icon(Icons.send_to_mobile_outlined, size: 18),
                  label: Text(context.l10n.composeDraftFolderSend),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  static Widget _swipeBg(BuildContext context, IconData icon, String label, Color color, Alignment align) => Container(
        color: color.withValues(alpha: 0.12),
        alignment: align,
        padding: const EdgeInsets.symmetric(horizontal: RasqSpacing.page),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 18, color: color), const SizedBox(width: 6), Text(label, style: RasqTypography.bodySmall.copyWith(color: color))]),
      );

  static String _fmt(DateTime t) => '${t.month}/${t.day} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// 送り先を選ぶ FOW (D-919): この端末の自分の別の RASQ アカウント / この端末のフォルダー。「添付だけ」を選べる。送った数(やめたら null)。
Future<int?> showDraftSendFow(WidgetRef ref, List<ComposeDraft> drafts, {int column = 0}) async {
  final manager = ref.read(overlayManagerProvider);
  final mediaOnly = ValueNotifier(false);
  try {
    final sent = await manager.showFow<int>(
      id: draftSendFowId,
      spec: FowSpec(
        type: FowPanelType.widget,
        title: appL10n.composeDraftFolderSendTitle(drafts.length),
        cancelText: appL10n.composeDraftsCancel,
        initialHeightFactor: 0.5,
        minHeightFactor: 0.3,
        maxHeightFactor: 0.85,
        columnIndex: column,
      ),
      builder: (ctx, handle) => Consumer(builder: (context, ref, _) {
        final targets = ref.watch(draftFolderTargetsProvider);
        final hasFiles = drafts.any((d) => d.files.isNotEmpty);
        return ValueListenableBuilder<bool>(
          valueListenable: mediaOnly,
          builder: (context, only, _) => ListView(padding: EdgeInsets.zero, children: [
            if (hasFiles)
              SwitchListTile(
                key: const ValueKey('drafts.send.mediaOnly'),
                title: Text(context.l10n.composeDraftFolderMediaOnly),
                value: only,
                onChanged: (v) => mediaOnly.value = v,
              ),
            for (final t in targets)
              RasqListTile(
                key: ValueKey('drafts.send.to.${t.folder}'),
                leading: Icon(t.isDevice ? Icons.folder_outlined : Icons.account_circle_outlined, size: 22),
                title: t.label,
                subtitle: t.isDevice ? context.l10n.composeDraftFolderDeviceNote : null,
                onTap: () async => handle.close(result: await sendDraftsToFolder(ref, drafts, t, mediaOnly: only)),
              ),
            RasqCaption(context.l10n.composeDraftFolderNote, padding: const EdgeInsets.all(RasqSpacing.page)),
          ]),
        );
      }),
    );
    return sent;
  } finally {
    mediaOnly.dispose();
  }
}

