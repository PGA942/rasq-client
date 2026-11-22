import 'package:rasq_models/rasq_models.dart';
import 'package:riverpod/riverpod.dart';

/// 投票した後の [Poll] (D-645)。投稿は取ったときの値のまま動かないので、投票の結果は別に持つ。
/// キー = `Post.key`(アカウントごと。別のアカウントの票は混ざらない)。
class PollStateStore extends Notifier<Map<String, Poll>> {
  @override
  Map<String, Poll> build() => const {};

  void apply(String postKey, Poll poll) => state = {...state, postKey: poll};
}

final pollStateProvider = NotifierProvider<PollStateStore, Map<String, Poll>>(PollStateStore.new);

/// 画面に出す投票: 取った値 [fetched] に、この端末で投票した結果 [local] を重ねる。
/// 取り直した値にもう票が載っている・締め切られた(伏せていた票数が開く)なら、新しいそちら。
Poll effectivePoll(Poll fetched, Poll? local, {DateTime? now}) =>
    local == null || fetched.showsResults(now ?? DateTime.now()) ? fetched : local;
