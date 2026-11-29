import 'dart:math';

/// SNS に作るアクセストークンの名前 (D-762、ユーザー指定 2026-11-29「アクセストークン名を変更({RASQ_yymmdd_ランダムな英単語})」):
/// `RASQ_<年の下 2 桁><月><日>_<英単語>`(例: `RASQ_261129_maple`)。SNS の「連携しているアプリ」の一覧で、いつのどの
/// ログインの鍵かを見分けられるように。日付は端末の現地時刻。
String rasqTokenName({DateTime? now, Random? random}) {
  final d = now ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final word = rasqTokenWords[(random ?? Random.secure()).nextInt(rasqTokenWords.length)];
  return 'RASQ_${two(d.year % 100)}${two(d.month)}${two(d.day)}_$word';
}

/// 名前に使う英単語(短く、誰にでも読める自然のものなど)。
const rasqTokenWords = [
  'acorn', 'amber', 'anchor', 'apple', 'arrow', 'aurora', 'bamboo', 'basil', 'beacon', 'berry', //
  'birch', 'bloom', 'breeze', 'brook', 'cedar', 'cherry', 'cloud', 'clover', 'comet', 'coral', //
  'cotton', 'crystal', 'daisy', 'dawn', 'delta', 'dune', 'ember', 'fern', 'flint', 'forest', //
  'frost', 'garnet', 'ginger', 'glacier', 'harbor', 'hazel', 'honey', 'island', 'ivy', 'jade', //
  'lagoon', 'lantern', 'lemon', 'lily', 'lotus', 'maple', 'meadow', 'mint', 'moss', 'nebula', //
  'oasis', 'olive', 'orbit', 'pebble', 'pepper', 'pine', 'planet', 'plum', 'prairie', 'quartz', //
  'rain', 'raven', 'reef', 'river', 'saffron', 'sage', 'shell', 'sierra', 'spruce', 'star', //
  'stone', 'summit', 'sunset', 'thistle', 'thunder', 'tide', 'tulip', 'valley', 'violet', 'willow',
];
