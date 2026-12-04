import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_client/session/sns_diagnostics.dart';

void main() {
  test(
    'Opt-in diagnostics keep request metadata without credentials or payloads',
    () async {
      final storage = MemorySessionStorage();
      final diagnostics = SnsDiagnostics(storage);
      addTearDown(diagnostics.dispose);
      final transport = MockClient(
        (_) async => http.Response('private-response', 403),
      );
      await http.runWithClient(() async {
        final client = SnsDiagnosticsClient(diagnostics, 'test.sns');
        addTearDown(client.close);
        Future<void> request() => client.post(
          Uri.parse('https://example.test/api/notes/create?user=private-user'),
          headers: const {'authorization': 'Bearer private-token'},
          body: 'private-body',
        );
        await request();
        expect(diagnostics.hasEntries('test.sns'), isFalse);
        await diagnostics.setEnabled('test.sns', true);
        await request();
        await diagnostics.setEnabled('test.sns', false);
        await request();
      }, () => transport);

      final export = diagnostics.export('test.sns');
      final events = (jsonDecode(export) as Map)['events'] as List;
      expect(events.single, containsPair('operation', 'http.notes'));
      expect(events.single, containsPair('result', 'HTTP 403'));
      expect(export, isNot(contains('private-')));
      expect(export, isNot(contains('example.test')));
      expect(diagnostics.hasEntries('test.other'), isFalse);
      await diagnostics.setEnabled('test.other', true);
      final restarted = SnsDiagnostics(storage);
      addTearDown(restarted.dispose);
      await restarted.ready;
      expect(restarted.enabled('test.other'), isTrue);
      expect(restarted.hasEntries('test.sns'), isFalse);
    },
  );
}
