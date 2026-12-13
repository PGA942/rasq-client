import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/backend/rasq_account_page_api.dart' show isRasqPost;
import 'package:rasq_client/backend/rasq_collections_api.dart';
import 'package:rasq_client/features/lists/list_member_picker.dart';
import 'package:rasq_client/features/vc/astell_models.dart';
import 'package:rasq_models/rasq_models.dart';

void main() {
  test('RASQ アカウントの項目 (D-903): key は rasq:rasq:<id>、利用者は RASQ のアカウント', () {
    final item = RasqListMemberTarget.itemOf(const PickedMember.rasq(AstellFollowEntry(id: 'a1', handle: 'hana', displayName: 'はな')));
    expect(item.key, 'rasq:rasq:a1');
    expect(item.toJson()['kind'], 'rasq');
    expect(item.toJson()['instance'], 'rasq');
    expect(item.isRasq, isTrue);
    expect(item.homeHost, isNull, reason: 'サーバーのタブには出さない');
    expect(item.user.displayName, 'はな');
    expect(item.user.account.instance, 'rasq');
  });

  test('その人のサーバー (D-903): user@host の host、無ければ項目のサーバー', () {
    RasqCollectionItem it(String? handle) => RasqCollectionItem(key: 'k', kind: 'misskey', instance: 'mk.example', refId: 'u', handle: handle);
    expect(it('taro@Far.Example').homeHost, 'far.example');
    expect(it('hana').homeHost, 'mk.example');
  });

  test('RASQ メンバーの投稿 (D-903): RASQ の投稿の形のまま Post に', () {
    final p = RasqCollectionPost.fromJson({
      'key': 'rasq:p1',
      'memberKey': 'rasq:rasq:a1',
      'post': {'id': 'p1', 'body': 'こんにちは', 'visibility': 'public', 'author': {'id': 'a1', 'handle': 'hana', 'displayName': 'はな'}, 'createdAt': '2026-12-13T00:00:00Z'},
    });
    final post = p.toPost(null);
    expect(isRasqPost(post), isTrue);
    expect(post.body, 'こんにちは');
  });

  test('名前の下の id (D-903): 同じ @id の人が並ぶときだけサーバーを付ける', () {
    MemberCandidate c(String handle, String host) =>
        MemberCandidate.sns(UserSummary(id: '$handle@$host', account: AccountId(kind: SnsKind.misskey, instance: host, handle: handle), displayName: handle));
    final a = c('kai', 'a.example'), b = c('kai', 'b.example'), d = c('hana', 'a.example');
    expect(memberIdLabel(a, [a, b, d]), '@kai@a.example');
    expect(memberIdLabel(b, [a, b, d]), '@kai@b.example');
    expect(memberIdLabel(d, [a, b, d]), '@hana');
    expect(memberIdLabel(a, [a, d]), '@kai');
  });

  test('入れてよい人の設定 (D-904): 知らない値は「全員」', () {
    expect(RasqCollectionAddPolicy.fromJson({'policy': 'followees', 'allowed': []}).policy, RasqAddPolicy.followees);
    expect(RasqAddPolicy.fromWire('???'), RasqAddPolicy.everyone);
  });
}
