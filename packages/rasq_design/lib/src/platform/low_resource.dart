import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

const _ultraLowBuild = bool.fromEnvironment('RASQ_ULTRA_LOW_RESOURCE');
bool _ultraLowDevice = false;

/// 極低リソース版か。
///
/// - Web 版: ビルドで決まる(`RASQ_ULTRA_LOW_RESOURCE`)。`kIsWeb` で定数に畳まれるので、使わない機能をビルドから落とせる (D-875)。
/// - 端末のアプリ (D-876): ビルドの印か、電話 / タブレット(iOS / Android)の設定「極低リソースモード」。設定は起動のとき
///   ([setRasqUltraLowResourceOnDevice]、`runApp` の前)に一度だけ読み、切り替えは次の起動から効く(プロバイダーの作り方や
///   読み込む機能が起動のときに決まるため)。
bool get rasqUltraLowResource => kIsWeb ? _ultraLowBuild : (_ultraLowBuild || _ultraLowDevice);

/// 端末のアプリの極低リソースモードを決める (D-876)。`runApp` の前に一度だけ。Web 版では何もしない(ビルドで決まる)。
void setRasqUltraLowResourceOnDevice(bool on) {
  if (!kIsWeb) _ultraLowDevice = on;
}

/// 低リソースモード (rasq-client D-827 / D-829)。アプリが一番上に置き、画像を出す部品([rasqMediaImage])が読む。
/// 切り替えると、読んでいる部品は作り直される(見えている画像も次の組み立てで縮んだ / 止まった絵に替わる)。
class RasqLowResourceScope extends InheritedWidget {
  const RasqLowResourceScope({super.key, required this.enabled, required super.child});

  final bool enabled;

  /// いま低リソースモードか(包みが無ければ切)。
  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<RasqLowResourceScope>()?.enabled ?? false;

  @override
  bool updateShouldNotify(RasqLowResourceScope oldWidget) => enabled != oldWidget.enabled;
}

/// 動く画像(GIF / APNG / WebP)を最初の 1 コマだけにする (D-827)。中身の [image] のデコードの結果を包み、
/// 1 コマの画像として渡す(次のコマを読まない = 毎コマのデコードと描き直しが無くなる)。
/// Web 版で `<img>` に落ちた絵(CORS の無いサーバー、D-298)はブラウザが描くので止まらない。
@immutable
class RasqStillImage extends ImageProvider<RasqStillImageKey> {
  const RasqStillImage(this.image);

  final ImageProvider image;

  @override
  Future<RasqStillImageKey> obtainKey(ImageConfiguration configuration) {
    final completer = Completer<RasqStillImageKey>();
    RasqStillImageKey? sync;
    image.obtainKey(configuration).then((Object key) {
      final k = RasqStillImageKey._(key);
      if (completer.isCompleted) return;
      sync = k;
      completer.complete(k);
    });
    // 中身の鍵がその場で出たら(NetworkImage / ResizeImage は同期)、同期で返す(1 フレーム遅れて出ないように)。
    if (sync != null) return SynchronousFuture<RasqStillImageKey>(sync!);
    return completer.future;
  }

  @override
  ImageStreamCompleter loadImage(RasqStillImageKey key, ImageDecoderCallback decode) {
    Future<ui.Codec> still(ui.ImmutableBuffer buffer, {ui.TargetImageSizeCallback? getTargetSize}) async =>
        _FirstFrameCodec(await decode(buffer, getTargetSize: getTargetSize));
    // ignore: invalid_use_of_protected_member
    return image.loadImage(key._inner, still);
  }

  @override
  bool operator ==(Object other) => other is RasqStillImage && other.image == image;

  @override
  int get hashCode => Object.hash(RasqStillImage, image);

  @override
  String toString() => '${objectRuntimeType(this, 'RasqStillImage')}($image)';
}

/// [RasqStillImage] のキャッシュの鍵(動く版と同じ鍵にしない)。
@immutable
class RasqStillImageKey {
  const RasqStillImageKey._(this._inner);
  final Object _inner;

  @override
  bool operator ==(Object other) => other is RasqStillImageKey && other._inner == _inner;

  @override
  int get hashCode => Object.hash(RasqStillImageKey, _inner);
}

/// 1 コマ目だけを返す [ui.Codec]。
class _FirstFrameCodec implements ui.Codec {
  _FirstFrameCodec(this._codec);
  final ui.Codec _codec;

  @override
  int get frameCount => 1;

  @override
  int get repetitionCount => 0;

  @override
  Future<ui.FrameInfo> getNextFrame() => _codec.getNextFrame();

  @override
  void dispose() => _codec.dispose();
}
