import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/rasq_links.dart';
import 'package:rasq_client/app/router.dart';

void main() {
  test('rasq://post/<UUID> は RASQ の投稿へ (D-935)。形の合わないものはホーム', () {
    const id = '0193a1b2-c3d4-7e5f-8a9b-0c1d2e3f4a5b';
    expect(rasqDeepLinkLocation(Uri.parse('rasq://post/$id')), Routes.rasqPost(id));
    expect(rasqDeepLinkLocation(Uri.parse('rasq://post/${id.toUpperCase()}')), Routes.rasqPost(id));
    expect(rasqDeepLinkLocation(Uri.parse('rasq://post/../settings')), Routes.home);
    expect(rasqDeepLinkLocation(Uri.parse('rasq://post/')), Routes.home);
  });
}
