import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/app/app.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/features/compose/compose_providers.dart';
import 'package:rasq_client/features/compose/draft_folders.dart';
import 'package:rasq_client/features/compose/drafts_fow.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';

import 'support/fakes.dart';

/// D-919: 下書き / 添付を、この端末の自分の別の RASQ アカウントのフォルダー・この端末のフォルダーへ送って受け取る。
void main() {
  final png = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3]);

  test('ファイルの置き場: 書いて・読んで・消す(添付の中身も)、変な名前は断る', () async {
    final root = await Directory.systemTemp.createTemp('draft-folders');
    addTearDown(() => root.delete(recursive: true));
    final store = FileDraftFolderStore(root);
    final e = DraftFolderEntry(id: 'r-1', sentAt: DateTime(2026, 12, 13, 10), fromLabel: 'はな', fromAccountId: 'local-device', text: '本文', cw: '注意', cwOn: true, files: [ComposerInitialFile(bytes: png, name: 'a.png', mimeType: 'image/png', sensitive: true)]);
    await store.put('account.central-x', e);
    final got = (await store.list('account.central-x')).single;
    expect(got.text, '本文');
    expect(got.cwOn, isTrue);
    expect(got.files.single.bytes, png);
    expect(got.files.single.sensitive, isTrue);
    expect(got.sentAt, DateTime(2026, 12, 13, 10));
    expect(await store.list(draftDeviceFolder), isEmpty);
    await store.remove('account.central-x', 'r-1');
    expect(await store.list('account.central-x'), isEmpty);
    expect(() => store.put('../x', e), throwsArgumentError);
  });

  test('添付だけ: 本文と CW を落とす', () {
    final d = ComposeDraft(text: '秘密の本文', cw: 'cw', cwOn: true, files: [ComposerInitialFile(bytes: png, name: 'a.png')]);
    final e = DraftFolderEntry.fromDraft(d, id: 'r', sentAt: DateTime(2026), fromLabel: 'x', mediaOnly: true);
    expect(e.text, '');
    expect(e.cwOn, isFalse);
    expect(e.files, hasLength(1));
  });

  testWidgets('選んで送る → 送り先のフォルダーへ。受け取ったものは一覧の上に出て、押すと下書きに取り込んで開く', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final a = RasqAccountRecord(id: 'local-device', kind: RasqAccountKind.local, displayName: 'はな', sessionKeys: [fakeSession().account.key], createdAt: DateTime(2026));
    final b = RasqAccountRecord(id: 'central-b', kind: RasqAccountKind.central, handle: 'hana_sub', displayName: 'はな(仕事)', createdAt: DateTime(2026));
    final storage = MemorySessionStorage({
      SessionsNotifier.storageKey: jsonEncode({'sessions': [fakeSession().toJson()], 'current': fakeSession().account.key}),
      RasqAccountsNotifier.storageKey: jsonEncode({'accounts': [a.toJson(), b.toJson()], 'current': a.id, 'onboardingDone': true}),
    });
    final folders = MemoryDraftFolderStore();
    final registry = PluginRegistry()..register(FakeSnsPlugin(posts: (_) => const <Post>[]));
    await tester.pumpWidget(ProviderScope(overrides: [sessionStorageProvider.overrideWithValue(storage), pluginRegistryProvider.overrideWithValue(registry), draftFolderStoreProvider.overrideWithValue(folders)], child: const RasqApp()));
    await tester.pumpAndSettle();
    final c = ProviderScope.containerOf(tester.element(find.byType(RasqApp)));
    final d = ComposeDraft(text: '送る下書き', id: 'd-1', createdAt: DateTime(2026, 12, 13), files: [ComposerInitialFile(bytes: png, name: 'a.png', mimeType: 'image/png')]);
    c.read(composeDraftsProvider.notifier).save('d-1', d);

    await openHomeComposer(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('下書き'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(draftsSelectKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('drafts.item.d-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(draftsSendKey));
    await tester.pumpAndSettle();
    // 送り先: 自分の別のアカウント(いまのアカウントは出ない)と、この端末のフォルダー。
    expect(find.byKey(const ValueKey('drafts.send.to.account.central-b')), findsOneWidget);
    expect(find.byKey(const ValueKey('drafts.send.to.account.local-device')), findsNothing);
    expect(find.byKey(const ValueKey('drafts.send.to.device')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('drafts.send.to.account.central-b')));
    await tester.pumpAndSettle();
    final sent = folders.folders['account.central-b']!.values.single;
    expect(sent.text, '送る下書き');
    expect(sent.fromLabel, 'はな');
    expect(sent.files.single.bytes, png);
    expect(find.text('1 件送りました'), findsOneWidget);
    // 送った側の下書きは残る。
    expect(c.read(composeDraftsProvider.notifier).list, hasLength(1));

    // この端末のフォルダーに別のアカウントから届いた体で 1 件 → 受け取る。
    await folders.put(draftDeviceFolder, DraftFolderEntry(id: 'r-9', sentAt: DateTime(2026, 12, 13, 12), fromLabel: 'はな(仕事)', fromAccountId: b.id, text: '届いた下書き'));
    c.invalidate(draftInboxProvider);
    await tester.pumpAndSettle();
    expect(find.text('受け取った下書き'), findsOneWidget);
    expect(find.byKey(const ValueKey('drafts.inbox.r-9')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('drafts.inbox.r-9')));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField).last).controller!.text, '届いた下書き');
    expect(folders.folders[draftDeviceFolder], isEmpty);
    expect(c.read(composeDraftsProvider.notifier).list.map((d) => d.text), contains('届いた下書き'));
  });
}
