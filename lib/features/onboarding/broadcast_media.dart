import 'dart:convert';
import 'dart:io';
import 'dart:math' show min;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart' show snsUri;
import 'package:sns_misskey/sns_misskey.dart' show MisskeyApi;

import '../../backend/limited_http.dart';
import '../../backend/rasq_account_page_api.dart' show rasqPostMaxMediaBytes;
import 'screen_glimpse.dart';

/// The capture ID scopes every command to the broadcast the person chose.
class IosBroadcastMedia {
  const IosBroadcastMedia();
  static const channel = MethodChannel(screenGlimpseChannelName);

  Future<void> probe() => channel.invokeMethod<void>('probeBroadcast');

  Future<bool> select(String id, String mode) async =>
      await channel.invokeMethod<bool>(mode, {'id': id}) ?? false;

  Future<int> _exportLimit(AccountId? account) async {
    const timeout = Duration(seconds: 3);
    const maxMeta = 512 * 1024;
    try {
      Object? limit;
      if (account?.kind == SnsKind.mastodon) {
        final response = await getLimited(snsUri(account!.instance, '/api/v2/instance'), maxBytes: maxMeta, timeout: timeout);
        if (response.statusCode == 200) {
          final meta = jsonDecode(utf8.decode(response.bodyBytes));
          if (meta case {'configuration': {'media_attachments': {'video_size_limit': final int bytes}}}) limit = bytes;
        }
      } else if (account?.kind == SnsKind.misskey) {
        final api = MisskeyApi(account!.instance, timeout: timeout, bodyTimeout: timeout, maxResponseBytes: maxMeta);
        try {
          final meta = await api.call('meta', {'detail': true});
          if (meta case {'maxFileSize': final int bytes}) limit = bytes;
          if (meta case {'policies': {'maxFileSizeMb': final int mb}}) {
            if (mb > 0) limit = min(limit is int && limit > 0 ? limit : rasqPostMaxMediaBytes, mb * 1024 * 1024);
          }
        } finally {
          api.close();
        }
      }
      if (limit is int && limit > 0) return min(limit, rasqPostMaxMediaBytes);
    } catch (_) {
      // An offline instance still allows preparing a local draft.
    }
    return rasqPostMaxMediaBytes;
  }

  Future<Uint8List?> movie(String id, AccountId? account) async {
    final maxBytes = await _exportLimit(account);
    final path = await channel.invokeMethod<String>('takeMovie', {'id': id, 'maxBytes': maxBytes});
    if (path == null) return null;
    final file = File(path);
    try {
      if (await file.length() > maxBytes) return null;
      return await file.readAsBytes();
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> acknowledge(String id) => channel.invokeMethod<void>('ackMovie', {'id': id});
}

final iosBroadcastMediaProvider = Provider<IosBroadcastMedia?>((ref) =>
    isBroadcastGlimpse(ref.watch(screenGlimpseProvider)) ? const IosBroadcastMedia() : null);
