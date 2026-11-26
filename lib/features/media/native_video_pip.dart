import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class NativeVideoPip {
  static const _channel = MethodChannel('rasq/native_pip');

  static bool get isMobile => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  static Future<bool> start({Uri? url, String? cachedFile, String? guide,
      Duration position = Duration.zero, double speed = 1}) async {
    try {
      return await _channel.invokeMethod<bool>('start', {
        'url': ?url?.toString(),
        'cachedFile': ?cachedFile,
        'guide': ?guide,
        'position': position.inMilliseconds, 'speed': speed, 'pip': true,
      }) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<bool> openSettings(String guide) async {
    try {
      return await _channel.invokeMethod<bool>('settings', guide) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
