import 'dart:io';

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

  test('どのコードの絵もパッケージにある(30 枚)、同じコードはいつも同じカット', () {
    final files = Directory('assets/error_banners').listSync().whereType<File>().map((f) => f.uri.pathSegments.last).toSet();
    expect(files.length, 30);
    for (final c in ['401', '404', '405', '408', '500', 'A00', 'A01', 'A02', 'B11', 'C22', 'D33', 'E44', '503', '400']) {
      final a = RasqErrorBanner.assetOf(ErrorCode.tryParse(c)!);
      expect(files, contains(a.split('/').last), reason: c);
      expect(RasqErrorBanner.assetOf(ErrorCode.tryParse(c)!), a);
    }
  });

  testWidgets('エラーの表示は既定でバナーの絵、404 は小さく', (t) async {
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RasqErrorView(code: ErrorCode.tryParse('500')!))));
    expect(find.byKey(const ValueKey('errorBanner.500')), findsOneWidget);
    expect(t.getSize(find.byType(RasqErrorBanner)).width, 160);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: RasqErrorView(code: ErrorCode.tryParse('404')!))));
    expect(t.getSize(find.byType(RasqErrorBanner)).width, 96);
  });
}
