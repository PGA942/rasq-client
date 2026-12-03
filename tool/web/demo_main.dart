// Start with tool/run_preview.sh --offline [--autoplay] -d <device>.
// This entrypoint is also usable with flutter build web -t tool/web/demo_main.dart.
import 'package:flutter/material.dart';
import 'package:rasq_client/features/demo/demo_backend.dart';
import 'package:rasq_client/features/demo/demo_data.dart';
import 'package:rasq_client/features/demo/recording_demo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final data = DemoData.fromEnvironment(DateTime.now());
  if (!const bool.fromEnvironment('RASQ_DEMO_DUMMY_API')) {
    runApp(DemoApp(data: data));
    return;
  }
  try {
    final backend = await DemoBackend.connect();
    runApp(DemoApp(data: data, backend: backend));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('ダミーSNSに接続できません。録画用APIサーバーと接続先を確認してください。')),
        ),
      ),
    );
  }
}
