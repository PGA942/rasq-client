import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import 'settings_dsl.dart';

/// **画像の自動の閲覧注意** (D-697)。
///
/// - 設定(`safety.nsfw` の `enabled`、既定 = オフ)がオンなら、TL の**スクロールが止まって** 0.4 秒たったときに、画面にある投稿の
///   添付(閲覧注意の印が無いもの)を端末の中の判定器にかけ、しきい値(`threshold`)以上なら**閲覧注意として隠す**(CW と同じクッション)。
/// - 判定器は [nsfwClassifierProvider] で差し替える。いまは入っていない([NoNsfwClassifier]: 何もしない)。モデルを入れるときに、
///   この口へつなぐ(端末の中だけで判定し、画像を外へ送らない)。
/// - 判定は 1 枚ずつ順に、同じ画像は 1 回だけ(覚えるのはアプリを閉じるまで)。

/// 判定器。[score] は 0〜1 の「閲覧注意らしさ」、判定できなければ null。
abstract class NsfwClassifier {
  const NsfwClassifier();
  bool get available;
  Future<double?> score(Uri image);
}

/// 判定器が入っていないとき。
class NoNsfwClassifier extends NsfwClassifier {
  const NoNsfwClassifier();
  @override
  bool get available => false;
  @override
  Future<double?> score(Uri image) async => null;
}

final nsfwClassifierProvider = Provider<NsfwClassifier>((ref) => const NoNsfwClassifier());

const nsfwSettingsArea = 'safety.nsfw';

/// 設定: オン / オフと、しきい値(`strict` 0.85 / `moderate` 0.7 / `permissive` 0.5)。
class NsfwPrefs {
  const NsfwPrefs({this.enabled = false, this.threshold = 0.7});
  final bool enabled;
  final double threshold;

  factory NsfwPrefs.of(Map<String, Object?> v) => NsfwPrefs(
        enabled: v['enabled'] == true,
        threshold: switch (v['threshold']) {
          'strict' => 0.85,
          'permissive' => 0.5,
          _ => 0.7,
        },
      );
}

final nsfwPrefsProvider = Provider<NsfwPrefs>((ref) => NsfwPrefs.of(ref.watch(settingsAreaProvider(nsfwSettingsArea)).value ?? const {}));

/// 判定にかける添付(画像・動画のサムネイル・GIF。閲覧注意の印が無いもの)。
Uri? nsfwTarget(MediaItem m) {
  if (m.sensitive) return null;
  return switch (m.type) {
    MediaType.image || MediaType.gif => m.thumbnailUrl ?? m.url,
    MediaType.video => m.thumbnailUrl,
    _ => null,
  };
}

/// 閲覧注意と判定した添付の URL([MediaItem.url] の文字列)。
class NsfwVerdicts extends Notifier<Set<String>> {
  final _done = <String>{};
  Future<void> _tail = Future.value();

  @override
  Set<String> build() => const {};

  /// まだ判定していない添付を順に判定する。設定がオフ・判定器が無ければ何もしない。
  Future<void> check(Post post) {
    final prefs = ref.read(nsfwPrefsProvider);
    final classifier = ref.read(nsfwClassifierProvider);
    if (!prefs.enabled || !classifier.available) return Future.value();
    final todo = <(String, Uri)>[];
    for (final m in post.media) {
      final target = nsfwTarget(m);
      final id = m.url.toString();
      if (target == null || !_done.add(id)) continue;
      todo.add((id, target));
    }
    if (todo.isEmpty) return Future.value();
    return _tail = _tail.then((_) async {
      for (final (id, target) in todo) {
        double? s;
        try {
          s = await classifier.score(target);
        } catch (_) {
          s = null;
        }
        if (s != null && s >= ref.read(nsfwPrefsProvider).threshold && !state.contains(id)) state = {...state, id};
      }
    });
  }
}

final nsfwVerdictsProvider = NotifierProvider<NsfwVerdicts, Set<String>>(NsfwVerdicts.new);

/// 添付の上に置く: スクロールが止まって 0.4 秒たったら、その投稿の添付を判定にかける。設定がオフなら何もしない。
class NsfwIdleCheck extends ConsumerStatefulWidget {
  const NsfwIdleCheck({super.key, required this.post, required this.child});
  final Post post;
  final Widget child;

  @override
  ConsumerState<NsfwIdleCheck> createState() => _NsfwIdleCheckState();
}

class _NsfwIdleCheckState extends ConsumerState<NsfwIdleCheck> {
  ValueListenable<bool>? _scrolling;
  Timer? _dwell;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = Scrollable.maybeOf(context)?.position.isScrollingNotifier;
    if (s != _scrolling) {
      _scrolling?.removeListener(_onScroll);
      _scrolling = s;
      s?.addListener(_onScroll);
      _onScroll();
    }
  }

  void _onScroll() {
    _dwell?.cancel();
    if (_scrolling?.value == true) return;
    if (!ref.read(nsfwPrefsProvider).enabled) return;
    _dwell = Timer(const Duration(milliseconds: 400), () {
      if (mounted) unawaited(ref.read(nsfwVerdictsProvider.notifier).check(widget.post));
    });
  }

  @override
  void dispose() {
    _dwell?.cancel();
    _scrolling?.removeListener(_onScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 同梱の判定のモデル(GantMan/nsfw_model、MIT、D-699)をライセンスの一覧に載せる。起動のときに 1 度。
void registerNsfwModelLicense() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const ['nsfw_model (GantMan)'], await rootBundle.loadString('assets/models/nsfw_model_LICENSE.txt'));
  });
}
