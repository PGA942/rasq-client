import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:rasq_client/features/guest/bundle_qr.dart';
import 'package:rasq_client/features/onboarding/qr_discover_screen.dart' show decodeQrText;
import 'package:rasq_models/rasq_models.dart' show SnsKind;

// 複数アカウントの QR を 1 枚の画像に (D-838)。

const _accounts = [
  BundleQrAccount(kind: SnsKind.misskey, instance: 'misskey.io', handle: 'hana'),
  BundleQrAccount(kind: SnsKind.mastodon, instance: 'mastodon.social', handle: 'hana_m'),
  BundleQrAccount(kind: SnsKind.bluesky, instance: 'bsky.social', handle: 'hana.bsky.social'),
  BundleQrAccount(kind: SnsKind.misskey, instance: 'example.test', handle: 'neko'),
];

void main() {
  test('目次の QR の中身と、その読み戻し。形の合わない行は捨てる', () {
    final payload = bundleQrPayload(_accounts);
    expect(payload, startsWith('rasq://bundle?a='));
    expect(bundleAccountsOfQr(payload).map((a) => a.key), [for (final a in _accounts) a.key]);
    expect(bundleAccountsOfQr('rasq://bundle?a=misskey:misskey.io:hana&a=nope:x:y&a=misskey:bad host:z&a=misskey:misskey.io:hana').map((a) => a.key), ['misskey:misskey.io:hana']);
    expect(bundleAccountsOfQr('rasq://account/hana'), isEmpty);
    expect(bundleAccountsOfQr('こんにちは'), isEmpty);
  });

  test('アカウントごとの QR はプロフィールのページ。URL からも読み戻せる(種類の分からないものは other)', () {
    expect(_accounts[0].profileUrl.toString(), 'https://misskey.io/@hana');
    expect(_accounts[2].profileUrl.toString(), 'https://bsky.app/profile/hana.bsky.social');
    expect(bundleAccountsOfQr('https://bsky.app/profile/hana.bsky.social').single.kind, SnsKind.bluesky);
    final m = bundleAccountsOfQr('https://misskey.io/@hana').single;
    expect((m.kind, m.instance, m.handle), (SnsKind.other, 'misskey.io', 'hana'));
    expect(bundleAccountsOfQr('https://misskey.io/@hana/notes'), isEmpty);
    expect(bundleAccountsOfQr('http://misskey.io/@hana'), isEmpty);
    // 目次と URL の両方が読めたら、種類の分かる目次の行を残す。
    final merged = bundleAccountsOfQrTexts(['https://misskey.io/@hana', bundleQrPayload(_accounts.take(1))]);
    expect(merged.map((a) => a.key), ['misskey:misskey.io:hana']);
  });

  test('書き出した 1 枚の画像から、目次の QR でアカウントを全部読める', () {
    final png = renderBundleQrPng(_accounts);
    final image = img.decodePng(png)!;
    // 目次 + 4 件 = 5 つの QR が 3 列 × 2 行。
    expect(image.width, greaterThan(image.height));
    final texts = decodeQrTexts(png);
    expect(texts, contains(bundleQrPayload(_accounts)));
    expect(bundleAccountsOfQrTexts(texts).map((a) => a.key), [for (final a in _accounts) a.key]);
  });

  test('アカウントごとの QR も 1 つずつ読める(RASQ の無い端末のカメラ向け)', () {
    final png = renderBundleQrPng(_accounts);
    final image = img.decodePng(png)!;
    // 2 行目のまん中(4 つ目のセル = 3 件目のアカウント)だけを切り出して、ふつうの 1 つ読みで読む。
    final cellW = image.width ~/ 3;
    final cellH = (image.height - 28) ~/ 2;
    final crop = img.copyCrop(image, x: 0, y: cellH, width: cellW, height: cellH);
    expect(decodeQrText(img.encodePng(crop)), _accounts[2].profileUrl.toString());
  });

  test('写真のように縮めても読める / QR の無い画像は空', () {
    final png = renderBundleQrPng(_accounts.take(2).toList());
    final small = img.copyResize(img.decodePng(png)!, width: (img.decodePng(png)!.width * 0.8).round());
    expect(bundleAccountsOfQrTexts(decodeQrTexts(img.encodePng(small))).length, 2);
    expect(decodeQrTexts(img.encodePng(img.Image(width: 80, height: 80)..clear(img.ColorRgb8(220, 220, 220)))), isEmpty);
    expect(decodeQrTexts(Uint8List.fromList([1, 2, 3])), isEmpty);
  });

  test('上限を超えたアカウントは載せない', () {
    final many = [for (var i = 0; i < bundleQrMaxAccounts + 3; i++) BundleQrAccount(kind: SnsKind.misskey, instance: 'misskey.io', handle: 'u$i')];
    expect(bundleAccountsOfQr(bundleQrPayload(many)).length, bundleQrMaxAccounts);
  });
}
