import 'package:http/http.dart' as http;
import 'package:rasq_ml/rasq_ml.dart' show MlHttpPost;

/// クラウドのカルクレーター (D-820、`orgate-question/cloud-calculator`) へ送る ML の要求に、RASQ のアクセストークン
/// (ORGATE が出す Ed25519 の JWT。Central と同じもの)を付ける。カルクレーターは公開鍵で確かめるだけで、アカウントごとの
/// 上限の単位にする。
///
/// トークンを付けるのは、接続先が `https` かループバックで、要求の宛先が接続先と同じ origin のときだけ
/// (平文の通信や、ほかのホストへトークンを出さない)。[client] は `TokenRefreshingClient` にすると、期限の前と 401 の
/// ときに取り直す。
MlHttpPost calculatorPost({required http.Client client, required String? Function() token, required Uri base, Duration timeout = const Duration(seconds: 30)}) {
  return (Uri url, {Map<String, String>? headers, Object? body}) {
    final t = token();
    final attach = t != null && t.isNotEmpty && mlCalculatorMaySeeToken(base) && url.origin == base.origin;
    return client.post(url, headers: {...?headers, if (attach) 'authorization': 'Bearer $t'}, body: body).timeout(timeout);
  };
}

/// トークンを送ってよい接続先か: `https`、または開発用のループバック。
bool mlCalculatorMaySeeToken(Uri base) {
  if (base.scheme == 'https') return true;
  return base.scheme == 'http' && const {'localhost', '127.0.0.1', '::1'}.contains(base.host);
}
