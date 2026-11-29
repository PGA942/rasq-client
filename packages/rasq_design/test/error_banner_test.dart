import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

// D-700: RAi のエラーバナー。
void main() {
  test('コード → ジャンル', () {
    String g(String c) => RasqErrorBanner.genreOf(ErrorCode.tryParse(c)!);
    expect(g('401'), 'http_401');
    expect(g('403'), 'http_401');
    expect(g('404'), 'http_404');
    expect(g('405'), 'http_405');
    expect(g('429'), 'http_405');
    expect(g('408'), 'http_408');
    expect(g('504'), 'http_408');
    expect(g('000'), 'http_408');
    expect(g('500'), 'http_500');
    expect(g('A25'), 'app_a_settings');
    expect(g('B01'), 'app_b_affected_settings');
    expect(g('C10'), 'app_c_plugin_transfer');
    expect(g('D2F'), 'app_d_data_corruption');
    expect(g('E00'), 'app_e_regulation');
    expect(g('F00'), 'http_500');
  });

  test('どのコードの絵もパッケージにある(30 枚、各 3 カット)', () {
    final files = Directory('assets/error_banners').listSync().whereType<File>().map((f) => f.uri.pathSegments.last).toSet();
    expect(files.length, 30);
    for (final c in ['401', '404', '405', '408', '500', 'A00', 'A01', 'A02', 'B11', 'C22', 'D33', 'E44', '503', '400']) {
      for (var cut = 1; cut <= RasqErrorBanner.cuts; cut++) {
        expect(files, contains(RasqErrorBanner.assetOf(ErrorCode.tryParse(c)!, cut: cut).split('/').last), reason: '$c / $cut');
      }
    }
  });

  testWidgets('カットは出すたびに 3 つから抽選、描き直しでは変わらない (D-758)', (t) async {
    final seen = <String>{};
    String shown() => (t.widget<Image>(find.byType(Image)).image as AssetImage).assetName;
    for (var seed = 0; seed < 30; seed++) {
      RasqErrorBanner.random = math.Random(seed);
      await t.pumpWidget(MaterialApp(key: ValueKey(seed), home: Scaffold(body: RasqErrorBanner(code: ErrorCode.tryParse('500')!))));
      final first = shown();
      await t.pumpWidget(MaterialApp(key: ValueKey(seed), home: Scaffold(body: RasqErrorBanner(code: ErrorCode.tryParse('500')!))));
      expect(shown(), first, reason: '描き直しでは同じ');
      seen.add(first);
    }
    expect(seen, {for (var i = 1; i <= 3; i++) 'assets/error_banners/http_500_0$i.webp'});
    RasqErrorBanner.random = math.Random();
  });

  testWidgets('エラーの表示は既定でバナーの絵、404 は小さく', (t) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RasqErrorView(code: ErrorCode.tryParse('500')!))));
    expect(find.byKey(const ValueKey('errorBanner.500')), findsOneWidget);
    expect(t.getSize(find.byType(RasqErrorBanner)).width, 160);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RasqErrorView(code: ErrorCode.tryParse('404')!))));
    expect(t.getSize(find.byType(RasqErrorBanner)).width, 96);
  });
}
