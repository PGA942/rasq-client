import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';

/// 「この端末のみ」のアカウントバンドルの名前とアイコン (D-868)。
///
/// - 名前: 空なら、所属する最初の SNS アカウントの名前を借りる(前と同じ)。
/// - アイコン: 選んだ画像を真ん中で正方形に切り、[localBundleIconSize] px の JPEG にして、`data:` の URI で台帳の行に置く
///   (この端末にだけ。サーバーへは送らない)。外すと、最初の SNS アカウントのアイコンを借りる。
/// - 開く所: 仮のアカウントページ(D-836)の右上の鉛筆と、アカウントの FOW の「プロフィールを編集」。

/// アイコンの一辺(px)。台帳はセキュアストレージに置くので小さく(JPEG で十数 KB)。
const localBundleIconSize = 192;

/// 画像を選ぶ口(テストで差し替える)。null = やめた。
final localBundleIconPickerProvider = Provider<Future<Uint8List?> Function()>((ref) => () async {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512, maxHeight: 512);
      return x == null ? null : await x.readAsBytes();
    });

/// 画像を、真ん中で切った正方形の JPEG の `data:` URI に。読めなければ null。
Future<Uri?> localBundleIconDataUri(Uint8List bytes) => compute(encodeLocalBundleIcon, bytes);

/// [localBundleIconDataUri] の中身(isolate で回す)。
Uri? encodeLocalBundleIcon(Uint8List bytes) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    return null; // 壊れた画像は例外になる(RangeError など)
  }
  if (decoded == null) return null;
  final src = img.bakeOrientation(decoded);
  final side = math.min(src.width, src.height);
  var square = img.copyCrop(src, x: (src.width - side) ~/ 2, y: (src.height - side) ~/ 2, width: side, height: side);
  if (side > localBundleIconSize) square = img.copyResize(square, width: localBundleIconSize, height: localBundleIconSize, interpolation: img.Interpolation.average);
  return Uri.dataFromBytes(img.encodeJpg(square, quality: 85), mimeType: 'image/jpeg');
}

/// 名前とアイコンのシート。[recordId] は「この端末のみ」の行(Central の行なら何もしない)。決めたら true。
Future<bool> openLocalBundleLookSheet(BuildContext context, WidgetRef ref, {String recordId = RasqAccountsNotifier.localId}) async {
  final record = ref.read(rasqAccountsProvider).value?.accounts.where((a) => a.id == recordId).firstOrNull;
  if (record == null || record.isCentral) return false;
  final all = ref.read(sessionsProvider).value?.allSessions ?? const [];
  final first = all.where((s) => record.sessionKeys.contains(s.account.key)).firstOrNull;
  final l = context.l10n;
  final name = TextEditingController(text: record.displayName ?? '');
  final ready = ValueNotifier(true);
  var avatar = record.avatarUrl;
  var failed = false;
  try {
    final ok = await ref.read(overlayManagerProvider).showBottomSheet<bool>(
      id: 'guest.bundle.look',
      title: l.guestBundleLookTitle,
      confirmText: l.shellAccountProfileSaveButton,
      confirmEnabled: ready,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
        final scheme = Theme.of(ctx).colorScheme;
        final caption = RasqTypography.caption.copyWith(color: scheme.onSurfaceVariant);
        Future<void> pick() async {
          final bytes = await ref.read(localBundleIconPickerProvider)();
          if (bytes == null) return;
          ready.value = false;
          final uri = await localBundleIconDataUri(bytes);
          ready.value = true;
          if (!ctx.mounted) return;
          setSheet(() {
            failed = uri == null;
            if (uri != null) avatar = uri;
          });
        }

        final shownName = name.text.trim().isNotEmpty ? name.text.trim() : first?.displayName ?? l.guestBundleDefaultName;
        return Padding(
          padding: const EdgeInsets.all(RasqSpacing.page),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              RasqAvatar(key: const ValueKey('guestLook.avatar'), imageUrl: avatar ?? first?.avatarUrl, size: RasqSizes.avatarLg, fallbackLabel: shownName),
              const SizedBox(width: RasqSpacing.md),
              Expanded(
                child: Wrap(spacing: RasqSpacing.xs, runSpacing: RasqSpacing.xs, children: [
                  OutlinedButton.icon(
                    key: const ValueKey('guestLook.pick'),
                    onPressed: pick,
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(l.guestBundleLookIconChange),
                  ),
                  if (avatar != null)
                    TextButton(
                      key: const ValueKey('guestLook.removeIcon'),
                      onPressed: () => setSheet(() {
                        avatar = null;
                        failed = false;
                      }),
                      child: Text(l.guestBundleLookIconRemove),
                    ),
                ]),
              ),
            ]),
            if (failed) ...[
              const SizedBox(height: RasqSpacing.xs),
              Text(l.guestBundleLookIconFailed, key: const ValueKey('guestLook.failed'), style: caption.copyWith(color: scheme.error)),
            ],
            const SizedBox(height: RasqSpacing.md),
            Text(l.guestBundleLookNameLabel, style: caption),
            const SizedBox(height: 4),
            RasqInput(key: const ValueKey('guestLook.name'), controller: name, hintText: l.guestBundleLookNameHint, onChanged: (_) => setSheet(() {})),
            const SizedBox(height: RasqSpacing.xs),
            Text(l.guestBundleLookCaption, style: caption),
          ]),
        );
      }),
    );
    if (ok != true) return false;
    await ref.read(rasqAccountsProvider.notifier).setLocalLook(recordId, displayName: name.text, avatarUrl: avatar);
    return true;
  } finally {
    name.dispose();
    ready.dispose();
  }
}
