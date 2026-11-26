import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/rai/rai_reference.dart';

import '../tool/rai_reference_eval.dart';

// D-702 (HANDOFF 2026-11-26): RAi の案内の更新と追加。
void main() {
  const ops = ['react-pick', 'react-pick-search', 'viewer-pip', 'third-column', 'thread-sort', 'thread-replies-settings', 'rai-redirect-settings', 'safari-extension', 'notification-style', 'read-on-origin', 'nsfw-auto', 'launcher-icon', 'screen-record-draft', 'screen-astell-broadcast'];

  const added = {'送らずに絵文字を検索したい', 'リアクションの絵文字を名前で探したい', '長押しした絵文字の候補で指を離して送りたい', '通知設定を見ながら動画を見たい', '動画を小窓にして別のアプリを使いたい', 'Safari の RASQ 拡張を有効にしたい', 'Safariの機能拡張を入れたい', '通知をバナーにしたい', 'ロック画面に通知を出したい', '右のカラムに通知を出したい', '第3カラムに通知を表示', '返信をリアクション数で並べる', '引用に切り替える', '返信欄の最初の欄を設定で変えたい', '元SNSの投稿を探す', '元のサーバーで読みたい', '画像の自動判定をオンにしたい', 'エロ画像を自動で隠したい', 'ホーム画面のアイコンを替える', 'アプリのアイコンを変えたい', '自分の画面を録画して下書きに付けたい', '画面収録して投稿に添付', '画面を配信したい', 'ASTellで画面共有したい', 'RAiに渡すアクションのモデルを変えたい', 'プラグインのRAi連携で自動送信したい'};

  Future<RaiReferenceIndex> load() => RaiReferenceIndex.fromJsonl(
        functionsJsonl: File('assets/rai/functions.jsonl').readAsStringSync(),
        operationsJsonl: File('assets/rai/operations.jsonl').readAsStringSync(),
        embedder: const NgramRaiEmbedder(),
      );

  test('どの操作も手順が展開でき、関数が引ける', () async {
    final index = await load();
    for (final id in ops) {
      final op = index.operation(id);
      expect(op, isNotNull, reason: id);
      expect(index.expand(op!), isNotEmpty, reason: id);
      for (final s in op.steps) {
        if (s.fn != null) expect(index.function(s.fn!), isNotNull, reason: '$id: ${s.fn}');
      }
    }
  });

  test('評価の問い(どの操作にも 1 つ以上)は n-gram の代わりでも上位 3 つに 8 割以上', () async {
    final index = await load();
    // 足した問い(言い換えの多い既存の問いは埋め込みモデルの仕事なので、ここでは見ない)。
    final evals = [for (final j in parseJsonl(File('assets/rai/eval.jsonl').readAsStringSync())) if (ops.contains(j['op']) && added.contains(j['q'])) j];
    for (final id in ops) {
      expect(evals.where((e) => e['op'] == id), isNotEmpty, reason: id);
    }
    final r = await evaluate(index, evals);
    expect(r.topK, greaterThanOrEqualTo(0.8), reason: r.misses.map((m) => '${m.query} → ${m.got}').join('; '));
  });
}
