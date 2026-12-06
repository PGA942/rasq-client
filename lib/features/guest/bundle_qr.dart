
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:qr_flutter/qr_flutter.dart' show QrCode, QrErrorCorrectLevel, QrImage;
import 'package:rasq_models/rasq_models.dart' show AccountId, SnsKind;
import 'package:zxing2/qrcode.dart';

import '../../backend/rasq_account_page_api.dart' show RasqSnsTile;

/// 複数アカウントの QR を 1 枚の画像に (D-838)。
///
/// 未ログインのアカウントバンドル (D-836) の共有の「画像に複数アカウントの QR を埋め込む」。共有の見本の QR(D-604 / D-741 /
/// D-763、`qr_flutter` の `qr`)と同じく、白地に黒の四角いマスで描く。Flutter の描画に依らない素の Dart なので、別の isolate
/// (`compute`)でも、テストでも同じ画素になる。
///
/// - **目次の QR**(左上、下に「RASQ」): `rasq://bundle?a=<kind:instance:handle>&a=…`。RASQ で読むと、そのアカウントたちを
///   一度に出す(`rasq://` のリンク → `/bundle-qr`、または「友だちの QR から探す」で画像を読む)。
/// - **アカウントごとの QR**(下に `@handle@instance`): その SNS のプロフィールのページ(D-763 と同じ考え方)。RASQ の無い
///   端末のカメラでも開ける。
/// - 誤り訂正は QR 自身のリード・ソロモン(レベル M)。テーマの埋め込み (D-577) の色ブロックは、アイコンの四隅に小さく書く
///   ためのもので、ここでは使わない(QR はどのカメラでも読めるので)。
@immutable
class BundleQrAccount {
  const BundleQrAccount({required this.kind, required this.instance, required this.handle, this.displayName});

  factory BundleQrAccount.of(AccountId a, {String? displayName}) => BundleQrAccount(kind: a.kind, instance: a.instance, handle: a.handle, displayName: displayName);

  final SnsKind kind;
  final String instance;
  final String handle;

  /// 画面に出す名前(QR には入れない)。
  final String? displayName;

  String get key => '${kind.name}:$instance:$handle';

  /// 画像の QR の下に書く文字(ASCII だけ。画像の字は ASCII しか描けない)。
  String get label => _ascii('@$handle@$instance');

  /// その SNS 上のプロフィールのページ(アカウントごとの QR の中身)。Bluesky は bsky.app、ほかはそのサーバーの `/@handle`。
  Uri get profileUrl => kind == SnsKind.bluesky ? Uri.https('bsky.app', '/profile/$handle') : Uri.https(instance, '/@$handle');

  /// アカウントページのタイル (D-270) の形にする(タップでアプリ内のユーザーページか、ブラウザ)。
  RasqSnsTile toTile() => RasqSnsTile(kind: kind.name, instance: instance, handle: handle, displayName: displayName, profileUrl: profileUrl);

  @override
  bool operator ==(Object other) => other is BundleQrAccount && other.key.toLowerCase() == key.toLowerCase();

  @override
  int get hashCode => key.toLowerCase().hashCode;
}

String _ascii(String s) => String.fromCharCodes(s.runes.map((r) => r >= 0x20 && r < 0x7f ? r : 0x3f));

/// `rasq://bundle` のリンクの host (D-838)。
const bundleQrLinkHost = 'bundle';

/// 1 枚に載せるアカウントの上限(目次の QR の大きさと、画像の大きさを抑える)。
const bundleQrMaxAccounts = 12;

final _host = RegExp(r'^[A-Za-z0-9]([A-Za-z0-9.-]{0,251}[A-Za-z0-9])?(:\d{1,5})?$');
final _handleChars = RegExp(r'^[A-Za-z0-9_.-]{1,253}$');

/// 目次の QR の中身。
String bundleQrPayload(Iterable<BundleQrAccount> accounts) =>
    Uri(scheme: 'rasq', host: bundleQrLinkHost, queryParameters: {'a': [for (final a in accounts.take(bundleQrMaxAccounts)) a.key]}).toString();

BundleQrAccount? _fromKey(String key) {
  final p = key.split(':');
  if (p.length < 3) return null;
  final kind = SnsKind.values.where((k) => k.name == p.first).firstOrNull;
  final instance = p[1];
  final handle = p.sublist(2).join(':');
  if (kind == null || !_host.hasMatch(instance) || !_handleChars.hasMatch(handle)) return null;
  return BundleQrAccount(kind: kind, instance: instance, handle: handle);
}

/// QR の文字 → アカウント。目次(`rasq://bundle?a=…`)なら全部、プロフィールのページ(`https://<host>/@handle` /
/// `https://bsky.app/profile/<handle>`)なら 1 件。どれでもなければ空。
List<BundleQrAccount> bundleAccountsOfQr(String text) {
  final u = Uri.tryParse(text.trim());
  if (u == null) return const [];
  if (u.scheme == 'rasq' && u.host == bundleQrLinkHost) {
    final out = <BundleQrAccount>[];
    for (final k in u.queryParametersAll['a'] ?? const <String>[]) {
      final a = _fromKey(k);
      if (a != null && !out.contains(a)) out.add(a);
    }
    return out.take(bundleQrMaxAccounts).toList();
  }
  if (u.scheme != 'https') return const [];
  final segs = u.pathSegments.where((s) => s.isNotEmpty).toList();
  // Bluesky のプロフィール。PDS は QR から分からないので bsky.social とみなす(開くときはハンドルで引く)。
  if (u.host == 'bsky.app' && segs.length == 2 && segs.first == 'profile' && _handleChars.hasMatch(segs[1])) {
    return [BundleQrAccount(kind: SnsKind.bluesky, instance: 'bsky.social', handle: segs[1])];
  }
  // Misskey / Mastodon などの `/@handle`。どちらの SNS かは URL から分からない(other のまま。タップはそのページへ)。
  if (segs.length == 1 && segs.first.startsWith('@') && _host.hasMatch(u.host)) {
    final h = segs.first.substring(1);
    if (_handleChars.hasMatch(h)) return [BundleQrAccount(kind: SnsKind.other, instance: u.host, handle: h)];
  }
  return const [];
}

/// 読んだ QR の文字をまとめる: 目次があればそれ(種類まで分かる)を先に、プロフィールのページはまだ無いものだけ足す。
List<BundleQrAccount> bundleAccountsOfQrTexts(Iterable<String> texts) {
  final out = <BundleQrAccount>[];
  final sorted = [...texts]..sort((a, b) => (a.startsWith('rasq:') ? 0 : 1).compareTo(b.startsWith('rasq:') ? 0 : 1));
  for (final t in sorted) {
    for (final a in bundleAccountsOfQr(t)) {
      // 同じ人の `other`(URL だけから読んだもの)は、種類の分かっている目次の行があれば足さない。
      final dup = out.any((o) => o == a || (a.kind == SnsKind.other && o.instance.toLowerCase() == a.instance.toLowerCase() && o.handle.toLowerCase() == a.handle.toLowerCase()));
      if (!dup) out.add(a);
    }
  }
  return out.take(bundleQrMaxAccounts).toList();
}

// ---- 書き出し -----------------------------------------------------------------

/// 1 マスの画素。
const _scale = 4;

/// QR の周りの余白(マス)。
const _quiet = 4;
const _labelHeight = 22;
const _gap = 12;
const _columns = 3;

QrImage _qr(String data) => QrImage(QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.M));

/// 目次 + アカウントごとの QR を 1 枚の PNG に並べる(3 列、各 QR の下に名前、いちばん下に「Share by RASQ」)。
/// [accounts] は [bundleQrMaxAccounts] まで(超えたぶんは載せない)。
Uint8List renderBundleQrPng(List<BundleQrAccount> accounts) {
  final list = accounts.take(bundleQrMaxAccounts).toList();
  final cells = <(QrImage, String)>[
    (_qr(bundleQrPayload(list)), 'RASQ'),
    for (final a in list) (_qr(a.profileUrl.toString()), a.label),
  ];
  var cellSide = 0;
  for (final (q, _) in cells) {
    final side = (q.moduleCount + _quiet * 2) * _scale;
    if (side > cellSide) cellSide = side;
  }
  // 名前が収まる幅(arial14 は 1 文字おおよそ 8 画素)。
  for (final (_, label) in cells) {
    final w = label.length * 8 + 8;
    if (w > cellSide) cellSide = w;
  }
  final cols = cells.length < _columns ? cells.length : _columns;
  final rows = (cells.length + cols - 1) ~/ cols;
  final cellH = cellSide + _labelHeight;
  final width = cols * cellSide + (cols + 1) * _gap;
  final footer = 28;
  final height = rows * cellH + (rows + 1) * _gap + footer;
  final image = img.Image(width: width, height: height)..clear(img.ColorRgb8(255, 255, 255));
  final black = img.ColorRgb8(0, 0, 0);
  for (var i = 0; i < cells.length; i++) {
    final (q, label) = cells[i];
    final cx = _gap + (i % cols) * (cellSide + _gap);
    final cy = _gap + (i ~/ cols) * (cellH + _gap);
    final side = (q.moduleCount + _quiet * 2) * _scale;
    final ox = cx + (cellSide - side) ~/ 2 + _quiet * _scale;
    final oy = cy + (cellSide - side) ~/ 2 + _quiet * _scale;
    for (var r = 0; r < q.moduleCount; r++) {
      for (var c = 0; c < q.moduleCount; c++) {
        if (q.isDark(r, c)) img.fillRect(image, x1: ox + c * _scale, y1: oy + r * _scale, x2: ox + (c + 1) * _scale - 1, y2: oy + (r + 1) * _scale - 1, color: black);
      }
    }
    final tx = cx + (cellSide - label.length * 8) ~/ 2;
    img.drawString(image, label, font: img.arial14, x: tx < cx ? cx : tx, y: cy + cellSide + 2, color: black);
  }
  img.drawString(image, 'Share by RASQ', font: img.arial14, x: _gap, y: height - footer + 4, color: img.ColorRgb8(80, 80, 80));
  return img.encodePng(image);
}

// ---- 読み取り -----------------------------------------------------------------

/// 画像の中の QR を**全部**読む(D-553 の [decodeQrText] は 1 つだけ)。zxing2 は 1 回に 1 つしか読まないので、画像全体 →
/// 縦横 2〜4 分割の窓(半分ずつずらす)の順に読み、読めた文字を集める。目次(`rasq://bundle`)が読めたら、そこで止める
/// (目次にアカウントが全部入っている)。読めなければ空。
List<String> decodeQrTexts(Uint8List bytes) {
  img.Image? image;
  try {
    image = img.decodeImage(bytes);
  } catch (_) {}
  if (image == null) return const [];
  image = img.bakeOrientation(image);
  final long = image.width > image.height ? image.width : image.height;
  if (long > 1600) image = img.copyResize(image, width: image.width >= image.height ? 1600 : null, height: image.height > image.width ? 1600 : null);
  final pixels = image.convert(numChannels: 4).getBytes(order: img.ChannelOrder.abgr).buffer.asInt32List();
  final source = RGBLuminanceSource(image.width, image.height, pixels);
  final found = <String>[];
  bool done() => found.any((t) => t.startsWith('rasq://$bundleQrLinkHost'));
  void tryRegion(int x, int y, int w, int h) {
    if (w < 21 || h < 21) return;
    final region = (x == 0 && y == 0 && w == image!.width && h == image.height) ? source : source.crop(x, y, w, h);
    for (final bitmap in [BinaryBitmap(HybridBinarizer(region)), BinaryBitmap(GlobalHistogramBinarizer(region))]) {
      try {
        final text = QRCodeReader().decode(bitmap).text;
        if (!found.contains(text)) found.add(text);
        return;
      } catch (_) {}
    }
  }

  tryRegion(0, 0, image.width, image.height);
  for (var k = 2; k <= 4 && !done(); k++) {
    for (var ky = 1; ky <= k && !done(); ky++) {
      // 窓の縦横の分け方: 横 k 分割 × 縦 ky 分割(と、その逆)。
      for (final (nx, ny) in {(k, ky), (ky, k)}) {
        final w = image.width ~/ nx;
        final h = image.height ~/ ny;
        for (var j = 0; j <= (ny - 1) * 2 && !done(); j++) {
          for (var i = 0; i <= (nx - 1) * 2 && !done(); i++) {
            tryRegion(i * w ~/ 2, j * h ~/ 2, w, h);
          }
        }
      }
    }
  }
  return found;
}
