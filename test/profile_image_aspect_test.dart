import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pro_image_editor/pro_image_editor.dart';
import 'package:rasq_client/features/plugins/pro_media_editor_screen.dart';
import 'package:rasq_client/features/profile/profile_image_flow.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

/// プロフィールの画像の切り抜きの比率 (D-598、§5 Q4)。
void main() {
  test('ヘッダーはアプリの中の表(どの SNS も RASQ も 3:1)、SNS プラグインのマニフェストで上書きできる', () {
    for (final k in [SnsKind.mastodon, SnsKind.misskey, SnsKind.bluesky, SnsKind.mixi2, null]) {
      expect(profileHeaderAspectOf(k), 3.0, reason: '$k');
    }
    expect(profileAvatarAspect, 1.0);
    final manifest = PluginManifest.fromJson({'id': 'x.sns', 'name': 'X', 'version': '1.0.0', 'kind': 'sns', 'profileImages': {'header': '2:1'}});
    expect(manifest.profileHeaderAspect, 2.0);
    expect(profileHeaderAspectOf(SnsKind.misskey, manifest: manifest), 2.0);
    // 往復しても残る。
    expect(PluginManifest.fromJson(manifest.toJson()).profileHeaderAspect, 2.0);
    // 宣言が無ければ表のまま。
    expect(profileHeaderAspectOf(SnsKind.misskey, manifest: PluginManifest.fromJson({'id': 'y', 'name': 'Y', 'version': '1.0.0'})), 3.0);
  });

  test('比率の読み方', () {
    expect(parseAspectRatio('3:1'), 3.0);
    expect(parseAspectRatio(' 16 / 9 '), 16 / 9);
    expect(parseAspectRatio(1.5), 1.5);
    expect(parseAspectRatio('2.5'), 2.5);
    for (final bad in ['0:1', '3:0', '-1', 'abc', null, 0]) {
      expect(parseAspectRatio(bad), isNull, reason: '$bad');
    }
  });

  test('加工画面の切り抜き: 比率を渡すと、その比率で始めて選択肢を 1 つに(比率の道具なし)。null は今まで通り', () {
    final icon = proCropRotateConfigsFor(1.0);
    expect(icon.initAspectRatio, 1.0);
    expect(icon.aspectRatios.map((a) => (a.text, a.value)), [('1:1', 1.0)]);
    expect(icon.tools, isNot(contains(CropRotateTool.aspectRatio)));
    final header = proCropRotateConfigsFor(3.0);
    expect(header.aspectRatios.single.text, '3:1');
    final free = proCropRotateConfigsFor(null);
    expect(free.initAspectRatio, isNull);
    expect(free.tools, contains(CropRotateTool.aspectRatio));
    expect(ProMediaEditorArgs(bytes: Uint8List(0), name: 'a.png', mimeType: 'image/png', cropAspectRatio: 1.0).cropAspectRatio, 1.0);
    expect(ProMediaEditorArgs(bytes: Uint8List(0), name: 'a.png', mimeType: 'image/png').cropAspectRatio, isNull);
  });
}

