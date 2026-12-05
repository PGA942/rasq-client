import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_ml/rasq_ml.dart';
import 'package:rasq_client/features/relational/ml_calculator_auth.dart';

/// D-820: カルクレーターへの ML の要求に RASQ のアクセストークンを付ける。
void main() {
  test('TritonExecutor の要求に Bearer が付き、本文は変わらない', () async {
    http.Request? seen;
    final client = MockClient((req) async {
      seen = req;
      return http.Response(
        jsonEncode({
          'outputs': [
            {
              'name': 'OUTPUT',
              'data': [
                jsonEncode({'ok': true}),
              ],
            },
          ],
        }),
        200,
      );
    });
    final base = Uri.parse('https://calc.example');
    final triton = TritonExecutor(
      baseUrl: base,
      post: calculatorPost(client: client, token: () => 'tok-1', base: base),
    );
    final out = await triton.inferJson('affine', {'tensors': {}});
    expect(out, {'ok': true});
    expect(seen!.headers['authorization'], 'Bearer tok-1');
    expect(seen!.url.path, '/v2/models/affine/infer');
    final body = jsonDecode(seen!.body) as Map;
    expect(((body['inputs'] as List).first as Map)['name'], 'INPUT');
  });

  test('平文の遠いホスト・トークン無し・ほかの origin には付けない', () async {
    final seen = <http.Request>[];
    final client = MockClient((req) async {
      seen.add(req);
      return http.Response('{}', 200);
    });
    Future<void> send(String base, String url, String? token) =>
        calculatorPost(client: client, token: () => token, base: Uri.parse(base))(Uri.parse(url), body: '{}');
    await send('http://calc.example', 'http://calc.example/v2/models/m/infer', 'tok');
    await send('https://calc.example', 'https://calc.example/v2/models/m/infer', null);
    await send('https://calc.example', 'https://other.example/v2/models/m/infer', 'tok');
    expect(seen.map((r) => r.headers['authorization']), everyElement(isNull));
    await send('http://127.0.0.1:8090', 'http://127.0.0.1:8090/v2/models/m/infer', 'tok');
    expect(seen.last.headers['authorization'], 'Bearer tok');
  });
}
