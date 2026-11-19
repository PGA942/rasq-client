import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart' show RasqMediaArrangement;

import '../../settings/settings_dsl.dart' show settingsAreaProvider, timelineDisplayArea;
import 'icon_theme_codec.dart' show IconThemeHint;
import 'icon_theme_reader.dart' show iconThemeProvider;

/// アイコンの予約 3 ビット (D-580) が無い人に使う、見る側の既定 (D-613)。設定「タイムラインの表示」の
/// `defaultIconShape`(`circle` / `rounded`)と `defaultMediaArrangement`(`auto` / `horizontal` / `horizontalPacked` /
/// `vertical` / `verticalPacked`)。アイコンに 3 ビットが埋め込まれていれば、そちらが勝つ。
typedef IconHintDefaults = ({bool rounded, RasqMediaArrangement arrangement});

const defaultIconShapeKey = 'defaultIconShape';
const defaultMediaArrangementKey = 'defaultMediaArrangement';

final iconHintDefaultsProvider = Provider<IconHintDefaults>((ref) {
  final v = ref.watch(settingsAreaProvider(timelineDisplayArea)).value ?? const {};
  final arrangement = RasqMediaArrangement.values.where((a) => a.name == v[defaultMediaArrangementKey]).firstOrNull ?? RasqMediaArrangement.auto;
  return (rounded: v[defaultIconShapeKey] == 'rounded', arrangement: arrangement);
});

/// 予約 3 ビット (無ければ見る側の既定) からアイコンの枠と添付の並び。
IconHintDefaults resolveIconHints(IconThemeHint? hints, IconHintDefaults defaults) => hints == null
    ? defaults
    : (rounded: hints.roundedFrame, arrangement: RasqMediaArrangement.of(vertical: hints.verticalMedia, packed: hints.packMedia));

/// その人のアイコンを角丸で切るか(アイコンの 3 ビット → 無ければ既定)。
bool watchAvatarRounded(WidgetRef ref, Uri? avatarUrl) {
  final hints = avatarUrl == null ? null : ref.watch(iconThemeProvider(avatarUrl.toString())).value?.basic.hints;
  return resolveIconHints(hints, ref.watch(iconHintDefaultsProvider)).rounded;
}

/// [watchAvatarRounded] の読むだけ(押したときなど)。
bool readAvatarRounded(WidgetRef ref, Uri? avatarUrl) {
  final hints = avatarUrl == null ? null : ref.read(iconThemeProvider(avatarUrl.toString())).value?.basic.hints;
  return resolveIconHints(hints, ref.read(iconHintDefaultsProvider)).rounded;
}
