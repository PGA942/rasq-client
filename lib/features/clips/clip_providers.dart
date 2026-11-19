import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../app/providers.dart';
import '../child_safe/child_safe_collections.dart';
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../settings/settings_dsl.dart';
import 'host_clips.dart';
import '../settings/blocked_collections.dart';

/// 自分のネイティブクリップ(SNS 非対応なら空 — タブ/メニューは自動非表示)。
final myNativeClipsProvider = FutureProvider.autoDispose<List<ClipInfo>>((ref) async {
  final s = ref.watch(currentSnsSessionProvider);
  if (s == null) return const [];
  try {
    // ブロックしたクリップ (D-616) は出さない。
    return withoutBlockedCollections(ref.watch(blockedCollectionKeysProvider), await s.clips(), kind: BlockedCollectionKind.snsClip, idOf: (c) => c.id, scope: s.account.instance);
  } on UnsupportedError {
    return const [];
  }
});

/// 指定ユーザーの公開クリップ(ユーザーページのクリップタブ)。
final userClipsProvider = FutureProvider.autoDispose.family<List<ClipInfo>?, String>((ref, userId) async {
  final s = ref.watch(currentSnsSessionProvider);
  if (s == null) return const [];
  try {
    return withoutBlockedCollections(ref.watch(blockedCollectionKeysProvider), await s.clips(userId: userId), kind: BlockedCollectionKind.snsClip, idOf: (c) => c.id, scope: s.account.instance);
  } on UnsupportedError {
    return null; // 非対応 → タブごと隠す判断に使う
  }
});

/// 指定ユーザーの Play(外部リンク表示、D-039)。非対応 SNS は null。
final userPlaysProvider = FutureProvider.autoDispose.family<List<PlayInfo>?, String>((ref, userId) async {
  final s = ref.watch(currentSnsSessionProvider);
  if (s == null) return const [];
  try {
    return await s.userPlays(userId);
  } on UnsupportedError {
    return null;
  }
});

/// リスト欄の表示設定 KV(D-035 規約: `lists.view.v1`)。
const listsViewArea = 'lists.view';

/// リスト欄に出すクリップ: **公開ネイティブクリップのみが既定**。
/// 非公開はブックマーク欄が置き場(検索ボックスのフィルタで表示に切替可)。
/// ホスト横断クリップは SNS 側に記録されないためリスト欄には出さない。
final listsClipsProvider = Provider.autoDispose<List<ClipInfo>>((ref) {
  final showPrivate = ref.watch(settingsAreaProvider(listsViewArea)).value?['showPrivateClips'] == true;
  final native = ref.watch(myNativeClipsProvider).value ?? const <ClipInfo>[];
  return _childSafeVisible(ref, [for (final c in native) if (c.isPublic || showPrivate) c]);
});

/// チャイルドセーフ (D-314): 保護者の止める例に近い中身のクリップは出さない。
List<ClipInfo> _childSafeVisible(Ref ref, List<ClipInfo> clips) {
  final gate = ref.watch(childGateProvider);
  if (!gate.hasDenyExamples) return clips;
  final hidden = ref.watch(childSafeHiddenCollectionsProvider).value;
  return [for (final c in clips) if (!childSafeCollectionHidden(gate, hidden, kind: 'clip', id: c.id, name: c.name, description: c.description)) c];
}

/// ブックマーク欄に出すクリップ: RASQ 横断クリップ + 非公開ネイティブ
/// クリップ(どちらも「自分のための保存」なのでブックマークと同じ置き場)。
final bookmarkClipsProvider = Provider.autoDispose<List<ClipInfo>>((ref) {
  final native = ref.watch(myNativeClipsProvider).value ?? const <ClipInfo>[];
  final host = ref.watch(hostClipsProvider).value ?? const <HostClip>[];
  return _childSafeVisible(ref, [for (final c in host) c.info, for (final c in native) if (!c.isPublic) c]);
});
