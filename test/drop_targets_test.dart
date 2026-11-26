import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/rai/rai_widgets.dart' show raiDroppableText;

// D-712: RAi に落として読める文字のファイル。
void main() {
  test('拡張子か MIME で文字のファイルだけ', () {
    expect(raiDroppableText('memo.txt', null), isTrue);
    expect(raiDroppableText('README.MD', null), isTrue);
    expect(raiDroppableText('data', 'application/json'), isTrue);
    expect(raiDroppableText('note', 'text/plain'), isTrue);
    expect(raiDroppableText('photo.jpg', 'image/jpeg'), isFalse);
    expect(raiDroppableText('archive.zip', null), isFalse);
    expect(raiDroppableText('noext', null), isFalse);
  });
}
