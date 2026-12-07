import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/features/theme/icon_theme/theme_frames.dart';

/// D-865: テーマフレームの SVG を Central の置き場(`GET /api/v1/theme-svgs/{id}`)から引く。
void main() {
  const svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 10 10"><circle cx="5" cy="5" r="4"/></svg>';

  test('Central の口から SVG を受け、形・型・大きさが違えば受けない', () async {
    final asked = <Uri>[];
    final client = MockClient((req) async {
      asked.add(req.url);
      return switch (req.url.pathSegments.last) {
        'moon' => http.Response(svg, 200, headers: {'content-type': 'image/svg+xml'}),
        'html' => http.Response(svg, 200, headers: {'content-type': 'text/html'}),
        'big' => http.Response('<svg>${'x' * (themeSvgMaxBytes + 1)}</svg>', 200, headers: {'content-type': 'image/svg+xml'}),
        _ => http.Response('', 404),
      };
    });
    final remote = CentralThemeSvgRemote(Uri.parse('https://api.example/base/'), client: client);
    expect(await remote.fetch('moon'), svg);
    expect(asked.single.toString(), 'https://api.example/base/api/v1/theme-svgs/moon');
    expect(await remote.fetch('html'), isNull, reason: 'SVG でない型は受けない');
    expect(await remote.fetch('big'), isNull, reason: '16 KiB を超えるものは読まない');
    expect(await remote.fetch('gone'), isNull, reason: '404 は描かない');
    asked.clear();
    expect(await remote.fetch('../admin'), isNull, reason: 'ID の形が違えば引かない');
    expect(asked, isEmpty);
    expect(sanitizeThemeSvg(await remote.fetch('moon')), isNotNull);
  });
}
