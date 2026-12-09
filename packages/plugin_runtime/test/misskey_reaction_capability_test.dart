import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_runtime/plugin_runtime.dart';
import 'package:rasq_models/rasq_models.dart';

void main() {
  test(
    'legacy Misskey actions can pick an emoji and keep explicit declarations',
    () async {
      for (final (kind, declared, expected) in [
        (SnsKind.misskey, null, true),
        (SnsKind.misskey, false, false),
        (SnsKind.mastodon, null, false),
      ]) {
        final session = WasmSnsSession(
          account: AccountId(
            kind: kind,
            instance: 'example.test',
            handle: 'me',
          ),
          invoke: (fn, args) async {
            if (fn == 'sns.performAction') {
              expect(args['args'], {'reaction': ':blobcat:'});
              return {
                'ok': true,
                'value': {
                  'result': {'done': true},
                },
              };
            }
            return {
              'ok': true,
              'value': {
                'actions': [
                  {
                    'id': 'reaction',
                    'genreTag': 'Reaction',
                    'label': 'Reaction',
                    'iconPerPost': ?declared,
                  },
                ],
              },
            };
          },
        );
        await session.loadActions();
        expect(session.actions.single.iconPerPost, expected);
        if (expected) {
          expect(
            (await session.performAction(
              'reaction',
              'note',
              args: {'reaction': ':blobcat:'},
            )).done,
            isTrue,
          );
        }
      }
    },
  );
}
