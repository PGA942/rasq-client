import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'session_storage.dart';

/// Bounded, opt-in diagnostics. Keep request metadata only, with no payloads,
/// headers, hosts, identifiers, or server error messages.
class SnsDiagnostics extends ChangeNotifier {
  SnsDiagnostics(this._storage);

  final SessionStorage _storage;
  static const _storageKey = 'snsDiagnostics.v1';
  static const _limit = 300;
  final _enabled = <String>{};
  Future<void> _pendingWrite = Future<void>.value();
  bool _disposed = false;
  final _logs = <String, Queue<Map<String, Object?>>>{};

  late final Future<void> ready = _load();

  Future<void> _load() async {
    try {
      final raw = jsonDecode(await _storage.read(_storageKey) ?? '[]');
      if (raw is List) _enabled.addAll(raw.whereType<String>());
    } catch (_) {
      // Malformed or unavailable settings default to disabled.
    }
  }

  bool enabled(String pluginId) => _enabled.contains(pluginId);
  bool hasEntries(String pluginId) => _logs[pluginId]?.isNotEmpty ?? false;

  Future<void> setEnabled(String pluginId, bool enabled) {
    final save = _pendingWrite.then((_) async {
      await ready;
      final updated = {..._enabled};
      enabled ? updated.add(pluginId) : updated.remove(pluginId);
      await _storage.write(_storageKey, jsonEncode(updated.toList()));
      _enabled
        ..clear()
        ..addAll(updated);
      if (!_disposed) notifyListeners();
    });
    _pendingWrite = save.catchError((Object _) {});
    return save;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void record(
    String pluginId,
    String operation,
    String result,
    Duration elapsed,
  ) {
    if (_disposed || !enabled(pluginId)) return;
    final queue = _logs.putIfAbsent(pluginId, Queue.new);
    if (queue.length == _limit) queue.removeFirst();
    final wasEmpty = queue.isEmpty;
    queue.add({
      'at': DateTime.now().toUtc().toIso8601String(),
      'operation': operation,
      'result': result,
      'elapsedMs': elapsed.inMilliseconds,
    });
    if (wasEmpty) notifyListeners();
  }

  String export(String pluginId) => const JsonEncoder.withIndent('  ').convert({
    'plugin': pluginId,
    'events': _logs[pluginId]?.toList() ?? const [],
  });
}

class SnsDiagnosticsClient extends http.BaseClient {
  SnsDiagnosticsClient(this._diagnostics, this._pluginId);

  final _client = http.Client();
  final SnsDiagnostics _diagnostics;
  final String _pluginId;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (!_diagnostics.enabled(_pluginId)) return _client.send(request);
    final elapsed = Stopwatch()..start();
    var result = 'error';
    try {
      final response = await _client.send(request);
      result = 'HTTP ${response.statusCode}';
      return response;
    } finally {
      // Report only known operation groups, independent of the instance URL.
      final parts = request.url.pathSegments;
      final apiIndex = parts.indexOf('api');
      final group = apiIndex >= 0 && apiIndex + 1 < parts.length
          ? parts[apiIndex + 1]
          : '';
      final operation = switch (group) {
        'notes' ||
        'users' ||
        'following' ||
        'drive' ||
        'notifications' ||
        'chat' ||
        'messaging' ||
        'clips' ||
        'emojis' ||
        'i' => 'http.$group',
        _ => 'http.request',
      };
      _diagnostics.record(_pluginId, operation, result, elapsed.elapsed);
    }
  }

  @override
  void close() => _client.close();
}
