import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../platform/device_memory.dart';
import 'settings_dsl.dart';

/// 低リソースモード (D-829)。Web 版がメモリーと描画で重い(ユーザー報告 2026-12-06)ので、効き目を測って選んだものだけを
/// まとめて切る(測った数字は台帳 D-826、中身は D-827 / D-828)。
///
/// 置き場は「モーションの抑制」のページ(`appearance.motion` の `lowResource`)。保存が無ければ端末で決める
/// ([lowResourceDeviceDefaultProvider]: Web で `navigator.deviceMemory` が 4 GiB 以下か、iPhone / iPad の WebKit なら入れる)。一度でも切り替えたら、
/// その値を守る(端末の既定は見ない)。端末のアプリでも選べる(既定は切)。
const lowResourceArea = 'appearance.motion';
const lowResourceKey = 'lowResource';

/// 保存が無いときの既定(端末で見る)。
final lowResourceDeviceDefaultProvider = Provider<bool>((ref) => lowResourceDefaultFor(web: kIsWeb, memoryGiB: deviceMemoryGiB(), appleTouch: kIsWeb && appleTouchWebKit()));

/// Web で、メモリーの量が分かり 4 GiB 以下なら入れる。iPhone / iPad の WebKit も入れる (D-859): `deviceMemory` を出さず、
/// タブのメモリーの上限が小さく、iPad の Safari が読み込みの途中で落ちることがあった(ユーザー報告 2026-12-06〜07)。
/// ほかの分からないブラウザ(Mac の Safari / Firefox)と端末のアプリは切。
bool lowResourceDefaultFor({required bool web, double? memoryGiB, bool appleTouch = false}) => web && (appleTouch || (memoryGiB != null && memoryGiB <= 4));

/// いま低リソースモードか。
final lowResourceModeProvider = Provider<bool>((ref) {
  final v = ref.watch(settingsAreaProvider(lowResourceArea)).value?[lowResourceKey];
  return v is bool ? v : ref.watch(lowResourceDeviceDefaultProvider);
});

/// 低リソースモードの画像のキャッシュの上限 (D-827)。Flutter の既定は 100 MiB / 1000 枚。
const lowResourceImageCacheBytes = 32 << 20;
const lowResourceImageCacheCount = 200;
const _defaultImageCacheBytes = 100 << 20;
const _defaultImageCacheCount = 1000;

/// 画像のキャッシュの上限をモードに合わせる(同じなら何もしない)。下げると、上限を超えた古い絵はその場で捨てられる。
void applyLowResourceImageCache(bool low) {
  final cache = PaintingBinding.instance.imageCache;
  final bytes = low ? lowResourceImageCacheBytes : _defaultImageCacheBytes;
  final count = low ? lowResourceImageCacheCount : _defaultImageCacheCount;
  if (cache.maximumSizeBytes != bytes) cache.maximumSizeBytes = bytes;
  if (cache.maximumSize != count) cache.maximumSize = count;
}
