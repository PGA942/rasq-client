import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_export.dart';
import 'package:rasq_client/features/media/plusedit/plusedit_model.dart';

// D-754: 動画のオブジェクトがあると書き出せない(ユーザー指摘 2026-11-29)。素材のフレーム取りは取れなかった時刻を
// 空のデータで返すので、前後のフレームで埋める。端ちょうどの時刻は取れないので、素材の終わりの少し手前に収める。
void main() {
  Uint8List b(int v) => Uint8List.fromList([v]);

  test('空のフレームは直前 → 直後 → 前の塊の最後の順に借りる', () {
    expect(plusEditFillMissingFrames([b(1), Uint8List(0), b(3)]), [b(1), b(1), b(3)]);
    expect(plusEditFillMissingFrames([Uint8List(0), b(2)]), [b(2), b(2)], reason: '頭が取れなければ直後');
    expect(plusEditFillMissingFrames([Uint8List(0), b(2)], carry: b(9)), [b(9), b(2)], reason: '前の塊の最後があればそれ');
    expect(plusEditFillMissingFrames([Uint8List(0), Uint8List(0)]), [null, null], reason: '何も無ければ描かない');
  });

  test('素材の時刻は素材の終わりの少し手前まで', () {
    const o = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 2), path: '/v.mp4', sourceLength: Duration(seconds: 2));
    final p = PlusEditProject(canvas: const Size(1280, 720), objects: [o]);
    final plan = plusEditFramePlan(p, plusEditFrameTimes(Duration.zero, const Duration(seconds: 2), 30));
    final last = plan['v']!.last.$2;
    expect(last, lessThanOrEqualTo(const Duration(seconds: 2) - plusEditSourceTailGuard));
    expect(plan['v']!.first.$2, Duration.zero);
    expect(plusEditClampSource(o, const Duration(seconds: 5)), const Duration(seconds: 2) - plusEditSourceTailGuard);
    expect(plusEditClampSource(o, const Duration(milliseconds: -3)), Duration.zero);
  });

  test('素材を揃える (D-769): 使う範囲だけを音無しの H.264 1080p に、時刻は揃えた素材の中へ', () {
    const o = PlusEditObject(id: 'v', kind: PlusEditKind.video, layer: 0, start: Duration.zero, length: Duration(seconds: 2), path: '/v.mov', sourceIn: Duration(seconds: 3), sourceLength: Duration(seconds: 10));
    final job = plusEditNormalizeJob(o, id: 'n');
    expect(job.videoSegments!.single.startTime, const Duration(seconds: 3));
    expect(job.videoSegments!.single.endTime, const Duration(seconds: 5));
    expect(job.enableAudio, isFalse);
    expect(job.bitrate, 8000000, reason: 'AVAssetExportPreset1920x1080(H.264)');
    expect(plusEditNormalizedTime(o, const Duration(milliseconds: 3500)), const Duration(milliseconds: 500));
    expect(plusEditNormalizedTime(o, const Duration(seconds: 1)), Duration.zero);
    expect(plusEditNormalizedTime(o, const Duration(seconds: 9)), const Duration(seconds: 2) - plusEditSourceTailGuard);
  });
}
