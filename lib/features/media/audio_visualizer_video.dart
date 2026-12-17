import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:pro_video_editor/pro_video_editor.dart' as pve;

import '../../l10n/l10n.dart';
import 'plusedit/plusedit_export.dart' show plusEditLog;
import 'direct_encode.dart';
import 'foreground_retry.dart';

/// 音声だけのファイルを動画にする (D-250 → D-251)。
///
/// 加工画面は動画のエディターなので、音声(`audio/*`)は開くときに **2560×1440 の動画**へ変換する。
/// 絵は **その瞬間のスペクトル**(左から右に 低音 → 高音)を 1 フレームごとに描く(既定 25fps)。バーの列の
/// 中央(高さ方向)に**シークバー**(再生位置までバーの色、つまみ付き)。左に絵(既定はアカウントのアイコン / 選んだ画像 /
/// 音符 / なし)+ タイトル・説明(絵の上か下、色と大きさ)。背景は単色か**動画**(その瞬間のコマを取り出して描く。短ければ
/// ループ、上に暗さを掛ける)。先頭 / 末尾にフェード (D-253)。
///
/// 流れ(端末ネイティブ = Android / iOS / macOS だけ。pro_video_editor の 音声の取り出し / StopMotion が要る):
/// 1. `extractAudioToFile` で WAV に → [AudioPcm.parseWav](モノラル、≤ 24kHz に間引き)
/// 2. フレームごとに [spectrumAt](Hann 窓 + FFT → 対数間隔の帯域、前のフレームからの減衰つき)
/// 3. `dart:ui` で描いて PNG に → `renderStopMotionToFile`(無音の動画)
/// 4. `renderVideoToFile` で元の音声を重ねて mp4 に
///
/// 設定([AudioVisualizerConfig]: 背景色 / バーの色 / 形 / 帯域の数 / fps / アイコン・ファイル名 / 描画の細かさ)は
/// 加工画面の下段バーの「Visualizer」から変える(その場のフレームをプレビュー、決定で書き出し直す)。
const audioVideoSize = ui.Size(2560, 1440);

/// フレームの上限(これを超える長さは fps を下げて収める)。25fps で 5 分。
const audioMaxFrames = 7500;

/// 波形の形。
enum AudioVisualizerStyle {
  mirror,
  bars,
  line;

  /// 選択肢の名前(表示の言語)。
  String get label => switch (this) {
        mirror => appL10n.mediaVizStyleMirror,
        bars => appL10n.mediaVizStyleBars,
        line => appL10n.mediaVizStyleLine,
      };
}

/// 左の絵 (D-253)。
enum AudioVisualizerLeft {
  avatar,
  file,
  glyph,
  none;

  /// 選択肢の名前(表示の言語)。
  String get label => switch (this) {
        avatar => appL10n.mediaVizLeftAvatar,
        file => appL10n.mediaVizLeftFile,
        glyph => appL10n.mediaVizLeftGlyph,
        none => appL10n.mediaVizLeftNone,
      };
}

/// タイトル / 説明を左の絵のどちらに付けるか。
enum AudioVisualizerTextPosition {
  below,
  above;

  /// 選択肢の名前(表示の言語)。
  String get label => switch (this) {
        below => appL10n.mediaVizTextBelow,
        above => appL10n.mediaVizTextAbove,
      };
}

/// 線の端 (D-948): 線の形なら線の両端、棒なら棒の端(丸 = 半円、角 / 切りっぱなし = 四角)。
enum AudioVisualizerCap {
  round(StrokeCap.round),
  square(StrokeCap.square),
  butt(StrokeCap.butt);

  const AudioVisualizerCap(this.cap);
  final StrokeCap cap;

  String get label => switch (this) {
        round => appL10n.mediaVizCapRound,
        square => appL10n.mediaVizCapSquare,
        butt => appL10n.mediaVizCapButt,
      };
}

/// タイトル / 説明の書体 (D-948)。アプリは書体を同梱していないので、端末にある書体(無ければ近いもの)か、選んだファイル。
enum AudioVisualizerFont {
  standard(null, []),
  serif('Hiragino Mincho ProN', ['YuMincho', 'Noto Serif JP', 'Noto Serif CJK JP', 'Times New Roman', 'serif']),
  rounded('Hiragino Maru Gothic ProN', ['Rounded Mplus 1c', 'Arial Rounded MT Bold', 'sans-serif']),
  mono('Menlo', ['SF Mono', 'Courier New', 'Courier', 'monospace']),
  file(null, []);

  const AudioVisualizerFont(this.family, this.fallback);
  final String? family;
  final List<String> fallback;

  String get label => switch (this) {
        standard => appL10n.mediaVizFontStandard,
        serif => appL10n.mediaVizFontSerif,
        rounded => appL10n.mediaVizFontRounded,
        mono => appL10n.mediaVizFontMono,
        file => appL10n.mediaVizFontFile,
      };
}

/// 背景(画像 / 動画)の効果 (D-948、ユーザー指定 2026-12-17「揺らすか 3 色グリッチ / 3 色とモノクロを選べるブロックノイズ
/// (サイズは今の振れ幅で変わる)」)。どれもその瞬間の振れ幅で強くなる。
enum AudioBackgroundEffect {
  none,
  shake,
  glitch,
  blocks;

  String get label => switch (this) {
        none => appL10n.mediaVizEffectNone,
        shake => appL10n.mediaVizEffectShake,
        glitch => appL10n.mediaVizEffectGlitch,
        blocks => appL10n.mediaVizEffectBlocks,
      };
}

/// フレームを描く大きさ(出力はいつも 2560×1440。小さく描いて拡大するほど速い)。左の絵と文字は別の 1 枚として
/// いつも 2560×1440 で描くので、ここで変わるのは波形とシークバー(と背景の動画)の細かさだけ (D-254)。
enum AudioVisualizerQuality {
  fast(ui.Size(960, 540)),
  standard(ui.Size(1280, 720)),
  fine(audioVideoSize);

  const AudioVisualizerQuality(this.size);
  final ui.Size size;

  /// 選択肢の名前(表示の言語)。
  String get label => switch (this) {
        fast => appL10n.mediaVizQualityFast,
        standard => appL10n.mediaVizQualityStandard,
        fine => appL10n.mediaVizQualityFine,
      };
}

/// 何を描くか (D-254): 書き出しでは、毎フレーム変わるもの([dynamicOnly])と変わらないもの([staticOnly] = 左の絵と文字、
/// 透明の上に 1 枚だけ)を分ける。プレビューは [all]。
enum AudioFrameLayers { all, dynamicOnly, staticOnly }

@immutable
class AudioVisualizerConfig {
  const AudioVisualizerConfig({
    this.fps = 25,
    this.bands = 64,
    this.style = AudioVisualizerStyle.mirror,
    this.background = const Color(0xFF000000),
    this.barColor = const Color(0xFF4F8DFD),
    this.left = AudioVisualizerLeft.avatar,
    this.leftImagePath,
    this.showTitle = true,
    this.textPosition = AudioVisualizerTextPosition.below,
    this.textColor,
    this.textScale = 1.0,
    this.backgroundVideoPath,
    this.backgroundDim = 0.35,
    this.fadeIn = 0,
    this.fadeOut = 0,
    this.quality = AudioVisualizerQuality.standard,
    this.title,
    this.description = '',
    this.lineWidth = 1,
    this.lineCap = AudioVisualizerCap.round,
    this.font = AudioVisualizerFont.standard,
    this.fontPath,
    this.backgroundImagePath,
    this.backgroundEffect = AudioBackgroundEffect.none,
    this.blockNoiseMono = false,
    this.effectStrength = 0.6,
  });

  /// 線の幅(棒の幅 / 線の太さの倍率、0.25〜3)と端 (D-948)。
  final double lineWidth;
  final AudioVisualizerCap lineCap;

  /// タイトル / 説明の書体。[AudioVisualizerFont.file] は [fontPath](アプリの保存領域に写した .ttf / .otf)。
  final AudioVisualizerFont font;
  final String? fontPath;

  /// 背景の画像(アプリの保存領域に写したもの)。背景の動画があればそちらが先。
  final String? backgroundImagePath;

  /// 背景の効果と、その強さ(0〜1)。ブロックノイズは 3 色か白黒か。
  final AudioBackgroundEffect backgroundEffect;
  final bool blockNoiseMono;
  final double effectStrength;

  /// 背景に絵(画像 / 動画)があるか。
  bool get hasBackgroundPicture => backgroundVideoPath != null || backgroundImagePath != null;

  /// 書体のファミリー(選んだファイルは読み込んだときの名前)。
  String? get fontFamily => font == AudioVisualizerFont.file ? (fontPath == null ? null : audioVisualizerFontFamily(fontPath!)) : font.family;

  /// 10〜60。既定 25(30 だと 2 分の音声の書き出しに 3 分ほどかかった、D-253)。
  final int fps;

  /// 帯域(バー)の数。16〜128。
  final int bands;
  final AudioVisualizerStyle style;
  final Color background;
  final Color barColor;

  /// 左の絵。[AudioVisualizerLeft.file] は [leftImagePath](アプリの保存領域に写したもの)。
  final AudioVisualizerLeft left;
  final String? leftImagePath;

  /// タイトル / 説明を出すか、絵の上下どちらか、色(null = 背景に合わせて白 / 黒)、大きさ(0.6〜2.0 倍)。
  final bool showTitle;
  final AudioVisualizerTextPosition textPosition;
  final Color? textColor;
  final double textScale;

  /// 背景の動画(アプリの保存領域に写したもの。音声より短ければループ)と、その上に掛ける暗さ(0〜0.8)。
  final String? backgroundVideoPath;
  final double backgroundDim;

  /// 絵のフェードイン / フェードアウト(秒、0〜5。黒から / 黒へ)。
  final double fadeIn;
  final double fadeOut;

  final AudioVisualizerQuality quality;

  /// タイトル(null = ファイル名)と説明。**保存しない**(その音声ごとの中身)。
  final String? title;
  final String description;

  bool get showLeft => left != AudioVisualizerLeft.none;
  ui.Size get paintSize => quality.size;

  AudioVisualizerConfig copyWith({
    int? fps,
    int? bands,
    AudioVisualizerStyle? style,
    Color? background,
    Color? barColor,
    AudioVisualizerLeft? left,
    String? leftImagePath,
    bool? showTitle,
    AudioVisualizerTextPosition? textPosition,
    Color? textColor,
    bool clearTextColor = false,
    double? textScale,
    String? backgroundVideoPath,
    bool clearBackgroundVideo = false,
    double? backgroundDim,
    double? fadeIn,
    double? fadeOut,
    AudioVisualizerQuality? quality,
    String? title,
    String? description,
    double? lineWidth,
    AudioVisualizerCap? lineCap,
    AudioVisualizerFont? font,
    String? fontPath,
    String? backgroundImagePath,
    bool clearBackgroundImage = false,
    AudioBackgroundEffect? backgroundEffect,
    bool? blockNoiseMono,
    double? effectStrength,
  }) =>
      AudioVisualizerConfig(
        fps: (fps ?? this.fps).clamp(10, 60),
        bands: (bands ?? this.bands).clamp(16, 128),
        style: style ?? this.style,
        background: background ?? this.background,
        barColor: barColor ?? this.barColor,
        left: left ?? this.left,
        leftImagePath: leftImagePath ?? this.leftImagePath,
        showTitle: showTitle ?? this.showTitle,
        textPosition: textPosition ?? this.textPosition,
        textColor: clearTextColor ? null : (textColor ?? this.textColor),
        textScale: (textScale ?? this.textScale).clamp(0.6, 2.0),
        backgroundVideoPath: clearBackgroundVideo ? null : (backgroundVideoPath ?? this.backgroundVideoPath),
        backgroundDim: (backgroundDim ?? this.backgroundDim).clamp(0.0, 0.8),
        fadeIn: (fadeIn ?? this.fadeIn).clamp(0.0, 5.0),
        fadeOut: (fadeOut ?? this.fadeOut).clamp(0.0, 5.0),
        quality: quality ?? this.quality,
        title: title ?? this.title,
        description: description ?? this.description,
        lineWidth: (lineWidth ?? this.lineWidth).clamp(0.25, 3.0),
        lineCap: lineCap ?? this.lineCap,
        font: font ?? this.font,
        fontPath: fontPath ?? this.fontPath,
        backgroundImagePath: clearBackgroundImage ? null : (backgroundImagePath ?? this.backgroundImagePath),
        backgroundEffect: backgroundEffect ?? this.backgroundEffect,
        blockNoiseMono: blockNoiseMono ?? this.blockNoiseMono,
        effectStrength: (effectStrength ?? this.effectStrength).clamp(0.0, 1.0),
      );

  /// 保存する形(タイトル / 説明は入れない)。
  Map<String, Object?> toJson() => {
        'fps': fps,
        'bands': bands,
        'style': style.name,
        'background': background.toARGB32(),
        'barColor': barColor.toARGB32(),
        'left': left.name,
        if (leftImagePath != null) 'leftImagePath': leftImagePath,
        'showTitle': showTitle,
        'textPosition': textPosition.name,
        if (textColor != null) 'textColor': textColor!.toARGB32(),
        'textScale': textScale,
        if (backgroundVideoPath != null) 'backgroundVideoPath': backgroundVideoPath,
        'backgroundDim': backgroundDim,
        'fadeIn': fadeIn,
        'fadeOut': fadeOut,
        'quality': quality.name,
        'lineWidth': lineWidth,
        'lineCap': lineCap.name,
        'font': font.name,
        if (fontPath != null) 'fontPath': fontPath,
        if (backgroundImagePath != null) 'backgroundImagePath': backgroundImagePath,
        'backgroundEffect': backgroundEffect.name,
        'blockNoiseMono': blockNoiseMono,
        'effectStrength': effectStrength,
      };

  factory AudioVisualizerConfig.fromJson(Map<String, Object?> j) => const AudioVisualizerConfig().copyWith(
        fps: (j['fps'] as num?)?.toInt(),
        bands: (j['bands'] as num?)?.toInt(),
        style: AudioVisualizerStyle.values.where((s) => s.name == j['style']).firstOrNull,
        background: j['background'] is int ? Color(j['background'] as int) : null,
        barColor: j['barColor'] is int ? Color(j['barColor'] as int) : null,
        // 旧形 (D-251) の showIcon: false = なし。
        left: AudioVisualizerLeft.values.where((s) => s.name == j['left']).firstOrNull ?? (j['showIcon'] == false ? AudioVisualizerLeft.none : null),
        leftImagePath: j['leftImagePath'] as String?,
        showTitle: j['showTitle'] as bool?,
        textPosition: AudioVisualizerTextPosition.values.where((s) => s.name == j['textPosition']).firstOrNull,
        textColor: j['textColor'] is int ? Color(j['textColor'] as int) : null,
        textScale: (j['textScale'] as num?)?.toDouble(),
        backgroundVideoPath: j['backgroundVideoPath'] as String?,
        backgroundDim: (j['backgroundDim'] as num?)?.toDouble(),
        fadeIn: (j['fadeIn'] as num?)?.toDouble(),
        fadeOut: (j['fadeOut'] as num?)?.toDouble(),
        // 旧形 (D-251) の fine: true = 細かい。
        quality: AudioVisualizerQuality.values.where((q) => q.name == j['quality']).firstOrNull ?? (j['fine'] == true ? AudioVisualizerQuality.fine : null),
        lineWidth: (j['lineWidth'] as num?)?.toDouble(),
        lineCap: AudioVisualizerCap.values.where((c) => c.name == j['lineCap']).firstOrNull,
        font: AudioVisualizerFont.values.where((f) => f.name == j['font']).firstOrNull,
        fontPath: j['fontPath'] as String?,
        backgroundImagePath: j['backgroundImagePath'] as String?,
        backgroundEffect: AudioBackgroundEffect.values.where((e) => e.name == j['backgroundEffect']).firstOrNull,
        blockNoiseMono: j['blockNoiseMono'] as bool?,
        effectStrength: (j['effectStrength'] as num?)?.toDouble(),
      );

  static AudioVisualizerConfig decode(String? raw) {
    if (raw == null) return const AudioVisualizerConfig();
    try {
      return AudioVisualizerConfig.fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      return const AudioVisualizerConfig();
    }
  }

  @override
  bool operator ==(Object other) => other is AudioVisualizerConfig && jsonEncode(other.toJson()) == jsonEncode(toJson()) && other.title == title && other.description == description;
  @override
  int get hashCode => Object.hash(jsonEncode(toJson()), title, description);
}

/// フェードの明るさ(0 = 真っ黒、1 = そのまま): 先頭 [AudioVisualizerConfig.fadeIn] 秒で上がり、末尾 fadeOut 秒で下がる。
double audioFadeAt(Duration at, Duration total, AudioVisualizerConfig config) {
  final t = at.inMicroseconds / 1e6, end = total.inMicroseconds / 1e6;
  var v = 1.0;
  if (config.fadeIn > 0) v = math.min(v, t / config.fadeIn);
  if (config.fadeOut > 0) v = math.min(v, (end - t) / config.fadeOut);
  return v.clamp(0.0, 1.0);
}

/// 背景の動画のどこを出すか: 音声より短ければループ。
Duration audioBackgroundTimeAt(Duration at, Duration videoDuration) => videoDuration <= Duration.zero ? Duration.zero : Duration(microseconds: at.inMicroseconds % videoDuration.inMicroseconds);

/// フレームの割り当て: 設定の fps、長すぎる音声は [audioMaxFrames] 枚に収まるまで fps を下げる。
({int frames, Duration each, double fps}) audioFramePlan(Duration total, {int fps = 25}) {
  final seconds = math.max(total.inMicroseconds / 1e6, 1.0);
  final want = (seconds * fps).ceil();
  final frames = want.clamp(1, audioMaxFrames);
  return (frames: frames, each: Duration(microseconds: (seconds * 1e6 / frames).round()), fps: frames / seconds);
}

/// 音声の標本(モノラル、16bit)。
class AudioPcm {
  AudioPcm({required this.samples, required this.sampleRate});
  final Int16List samples;
  final int sampleRate;

  Duration get duration => Duration(microseconds: sampleRate == 0 ? 0 : (samples.length * 1e6 / sampleRate).round());

  /// WAV(RIFF、PCM 8 / 16 / 24 / 32bit か float32)→ モノラル。[maxRate] を超える標本化周波数は整数分の 1 に間引く。
  static AudioPcm parseWav(Uint8List bytes, {int maxRate = 24000}) {
    final d = ByteData.sublistView(bytes);
    String tag(int o) => String.fromCharCodes(bytes.sublist(o, o + 4));
    if (bytes.length < 12 || tag(0) != 'RIFF' || tag(8) != 'WAVE') throw FormatException(appL10n.mediaWavInvalid);
    int? format, channels, rate, bits;
    var dataAt = -1, dataLen = 0;
    for (var o = 12; o + 8 <= bytes.length;) {
      final id = tag(o);
      final len = d.getUint32(o + 4, Endian.little);
      if (id == 'fmt ' && o + 8 + 16 <= bytes.length) {
        format = d.getUint16(o + 8, Endian.little);
        channels = d.getUint16(o + 10, Endian.little);
        rate = d.getUint32(o + 12, Endian.little);
        bits = d.getUint16(o + 22, Endian.little);
        // WAVE_FORMAT_EXTENSIBLE: 実際の形式はサブフォーマットの先頭 2 バイト。
        if (format == 0xFFFE && len >= 26) format = d.getUint16(o + 8 + 24, Endian.little);
      } else if (id == 'data') {
        dataAt = o + 8;
        dataLen = math.min(len, bytes.length - dataAt);
        break;
      }
      o += 8 + len + (len & 1);
    }
    if (format == null || channels == null || rate == null || bits == null || dataAt < 0 || channels == 0 || rate == 0) throw FormatException(appL10n.mediaWavMissingChunks);
    if (!((format == 1 && const [8, 16, 24, 32].contains(bits)) || (format == 3 && bits == 32))) throw FormatException(appL10n.mediaWavUnsupported(format, bits));
    final width = bits ~/ 8;
    final step = math.max(1, (rate / maxRate).ceil());
    final frames = dataLen ~/ (width * channels);
    final out = Int16List((frames / step).ceil());
    double read(int o) => switch ((format, bits)) {
          (3, _) => d.getFloat32(o, Endian.little).clamp(-1.0, 1.0).toDouble(),
          (_, 8) => (bytes[o] - 128) / 128,
          (_, 16) => d.getInt16(o, Endian.little) / 32768,
          (_, 24) => ((bytes[o] | (bytes[o + 1] << 8) | (d.getInt8(o + 2) << 16))) / 8388608,
          _ => d.getInt32(o, Endian.little) / 2147483648,
        };
    for (var i = 0, k = 0; i < frames; i += step, k++) {
      var sum = 0.0;
      // 間引く区間の平均(簡単な低域通過)× チャンネルの平均。
      final n = math.min(step, frames - i);
      for (var s = 0; s < n; s++) {
        for (var c = 0; c < channels; c++) {
          sum += read(dataAt + ((i + s) * channels + c) * width);
        }
      }
      out[k] = (sum / (n * channels) * 32767).round().clamp(-32768, 32767);
    }
    return AudioPcm(samples: out, sampleRate: rate ~/ step);
  }
}

/// FFT の窓(標本数、2 のべき)。24kHz で約 85ms。
const audioFftSize = 2048;

final Float64List _hann = Float64List.fromList([for (var i = 0; i < audioFftSize; i++) 0.5 - 0.5 * math.cos(2 * math.pi * i / (audioFftSize - 1))]);

/// 基数 2 の FFT(その場)。
void _fft(Float64List re, Float64List im) {
  final n = re.length;
  for (var i = 1, j = 0; i < n; i++) {
    var bit = n >> 1;
    for (; j & bit != 0; bit >>= 1) {
      j ^= bit;
    }
    j ^= bit;
    if (i < j) {
      final tr = re[i], ti = im[i];
      re[i] = re[j];
      im[i] = im[j];
      re[j] = tr;
      im[j] = ti;
    }
  }
  for (var len = 2; len <= n; len <<= 1) {
    final ang = -2 * math.pi / len;
    final wr = math.cos(ang), wi = math.sin(ang);
    for (var i = 0; i < n; i += len) {
      var cr = 1.0, ci = 0.0;
      for (var k = 0; k < len ~/ 2; k++) {
        final a = i + k, b = a + len ~/ 2;
        final xr = re[b] * cr - im[b] * ci, xi = re[b] * ci + im[b] * cr;
        re[b] = re[a] - xr;
        im[b] = im[a] - xi;
        re[a] += xr;
        im[a] += xi;
        final nr = cr * wr - ci * wi;
        ci = cr * wi + ci * wr;
        cr = nr;
      }
    }
  }
}

/// その瞬間のスペクトル: [at] を中心にした窓 → 対数間隔の [bands] 帯域(40Hz〜ナイキスト、左 = 低音)の高さ 0..1。
/// dB(-60〜0)で目盛る。[previous](前のフレーム)があれば、下がるときだけゆっくり(× [decay])。
List<double> spectrumAt(AudioPcm pcm, Duration at, {int bands = 64, List<double>? previous, double decay = 0.82}) {
  final re = Float64List(audioFftSize), im = Float64List(audioFftSize);
  final center = (at.inMicroseconds * pcm.sampleRate / 1e6).round();
  final start = center - audioFftSize ~/ 2;
  for (var i = 0; i < audioFftSize; i++) {
    final k = start + i;
    re[i] = k < 0 || k >= pcm.samples.length ? 0 : pcm.samples[k] / 32768 * _hann[i];
  }
  _fft(re, im);
  final nyquist = pcm.sampleRate / 2;
  final lo = math.min(40.0, nyquist / 4);
  final out = List<double>.filled(bands, 0);
  for (var b = 0; b < bands; b++) {
    final f0 = lo * math.pow(nyquist / lo, b / bands), f1 = lo * math.pow(nyquist / lo, (b + 1) / bands);
    final k0 = (f0 / nyquist * (audioFftSize / 2)).floor().clamp(1, audioFftSize ~/ 2 - 1);
    final k1 = math.max(k0 + 1, (f1 / nyquist * (audioFftSize / 2)).ceil().clamp(1, audioFftSize ~/ 2));
    var peak = 0.0;
    for (var k = k0; k < k1; k++) {
      peak = math.max(peak, re[k] * re[k] + im[k] * im[k]);
    }
    // 窓の利得(Hann の和 = N/2)で正規化した振幅 → dB。
    final amp = math.sqrt(peak) / (audioFftSize / 4);
    final db = 20 * math.log(math.max(amp, 1e-9)) / math.ln10;
    var v = ((db + 60) / 60).clamp(0.0, 1.0);
    final p = previous != null && b < previous.length ? previous[b] * decay : 0.0;
    if (p > v) v = p;
    out[b] = v;
  }
  return out;
}

/// 画像を枠いっぱいに(cover)描く。
void _drawCover(Canvas canvas, ui.Image image, Rect dst, {Paint? paint}) {
  final iw = image.width.toDouble(), ih = image.height.toDouble();
  final scale = math.max(dst.width / iw, dst.height / ih);
  final sw = dst.width / scale, sh = dst.height / scale;
  canvas.drawImageRect(image, Rect.fromLTWH((iw - sw) / 2, (ih - sh) / 2, sw, sh), dst, paint ?? (Paint()..filterQuality = FilterQuality.medium));
}

/// 選んだ書体のファイルのファミリーの名前(パスごとに 1 つ)。
String audioVisualizerFontFamily(String path) => 'rasq_viz_font_${path.hashCode.toUnsigned(32).toRadixString(16)}';

final _loadedFonts = <String>{};

/// 選んだ書体のファイルを読み込む (D-948)。描く前に 1 度(読めなければ標準の書体のまま描く)。
Future<void> ensureAudioVisualizerFont(AudioVisualizerConfig config) async {
  final path = config.fontPath;
  if (config.font != AudioVisualizerFont.file || path == null) return;
  final family = audioVisualizerFontFamily(path);
  if (_loadedFonts.contains(family)) return;
  try {
    final bytes = await File(path).readAsBytes();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    _loadedFonts.add(family);
  } catch (e) {
    debugPrint('audio visualizer font: $e');
  }
}

/// その瞬間の振れ幅(0〜1): 帯域の高さの二乗平均の平方根を少し持ち上げたもの。
double audioLevelOf(List<double> spectrum) {
  if (spectrum.isEmpty) return 0;
  var sum = 0.0;
  for (final v in spectrum) {
    sum += v * v;
  }
  return math.min(1, math.sqrt(sum / spectrum.length) * 1.4);
}

/// 決まった乱数(同じフレームでは同じ値、0〜1)。
double _hash(int a, int b, int c) {
  final v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453;
  return v - v.floorToDouble();
}

/// 背景の絵を、効果 (D-948) を掛けて枠いっぱいに描く。[level] = 振れ幅、[time] = 秒(揺れ・ノイズの乱数の種)。
void _drawBackground(Canvas canvas, ui.Image image, Rect full, AudioVisualizerConfig config, double level, double time) {
  final strength = config.effectStrength;
  final k = (level * strength).clamp(0.0, 1.0);
  final frame = (time * 30).floor();
  final w = full.width, h = full.height;
  switch (config.backgroundEffect) {
    case AudioBackgroundEffect.none:
      _drawCover(canvas, image, full);
    case AudioBackgroundEffect.shake:
      // 少し拡大して(端が見えないように)、振れ幅ぶん上下左右に揺らし、わずかに傾ける。
      final dx = (_hash(frame, 1, 7) * 2 - 1) * k * w * 0.035;
      final dy = (_hash(frame, 2, 7) * 2 - 1) * k * h * 0.035;
      final turn = (_hash(frame, 3, 7) * 2 - 1) * k * 0.025;
      canvas
        ..save()
        ..clipRect(full)
        ..translate(full.center.dx + dx, full.center.dy + dy)
        ..rotate(turn)
        ..scale(1.06 + 0.06 * strength)
        ..translate(-full.center.dx, -full.center.dy);
      _drawCover(canvas, image, full);
      canvas.restore();
    case AudioBackgroundEffect.glitch:
      // 3 色(赤 / 緑 / 青)を別々にずらして足し合わせる。振れ幅が大きいほど大きくずれ、横の帯がちぎれる。
      final shift = w * (0.002 + 0.03 * k);
      void channels(double extra) {
        for (final (i, matrix) in _rgbMatrices.indexed) {
          final o = (i - 1) * shift + extra;
          canvas.save();
          canvas.translate(o, 0);
          _drawCover(canvas, image, full, paint: Paint()
            ..filterQuality = FilterQuality.medium
            ..colorFilter = ColorFilter.matrix(matrix)
            ..blendMode = BlendMode.plus);
          canvas.restore();
        }
      }

      canvas.save();
      canvas.clipRect(full);
      canvas.drawRect(full, Paint()..color = const Color(0xFF000000));
      channels(0);
      final slices = (k * 10).round();
      for (var i = 0; i < slices; i++) {
        final y = _hash(frame, i, 11) * h;
        final sh = h * (0.01 + 0.06 * _hash(frame, i, 13));
        final band = Rect.fromLTWH(full.left, full.top + y, w, sh);
        canvas.save();
        canvas.clipRect(band);
        canvas.drawRect(band, Paint()..color = const Color(0xFF000000));
        channels((_hash(frame, i, 17) * 2 - 1) * w * 0.08 * k);
        canvas.restore();
      }
      canvas.restore();
    case AudioBackgroundEffect.blocks:
      _drawCover(canvas, image, full);
      // ブロックの大きさは振れ幅で変わる(静かなら細かく、大きい音ほど大きなブロック)。
      final size = h * (0.012 + 0.11 * k);
      final cols = (w / size).ceil(), rows = (h / size).ceil();
      final chance = 0.04 + 0.32 * k;
      final cover = _coverSource(image, full);
      var drawn = 0;
      for (var y = 0; y < rows && drawn < 500; y++) {
        for (var x = 0; x < cols && drawn < 500; x++) {
          if (_hash(x, y, frame) > chance) continue;
          drawn++;
          final cell = Rect.fromLTWH(full.left + x * size, full.top + y * size, size, size);
          // その場所の絵を、横にずらした所から持ってくる。
          final from = cell.shift(Offset((_hash(x, y, frame + 1) * 2 - 1) * size * 3, 0));
          canvas.drawImageRect(image, cover(from), cell, Paint()..filterQuality = FilterQuality.low);
          final pick = _hash(y, x, frame + 2);
          final tint = config.blockNoiseMono
              ? Color.fromARGB(255, (pick * 255).round(), (pick * 255).round(), (pick * 255).round())
              : const [Color(0xFFFF2A2A), Color(0xFF2AFF5A), Color(0xFF2A6BFF)][(pick * 3).floor().clamp(0, 2)];
          canvas.drawRect(cell, Paint()
            ..color = tint.withValues(alpha: config.blockNoiseMono ? 0.55 : 0.45)
            ..blendMode = config.blockNoiseMono ? BlendMode.srcOver : BlendMode.screen);
        }
      }
  }
}

/// 1 色だけ残す行列(赤 / 緑 / 青)。
const _rgbMatrices = [
  [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0],
  [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0],
  [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0],
];

/// cover で描いたときの、画面の矩形 → 画像の矩形。
Rect Function(Rect) _coverSource(ui.Image image, Rect dst) {
  final iw = image.width.toDouble(), ih = image.height.toDouble();
  final scale = math.max(dst.width / iw, dst.height / ih);
  final ox = (iw - dst.width / scale) / 2, oy = (ih - dst.height / scale) / 2;
  return (r) => Rect.fromLTRB(ox + (r.left - dst.left) / scale, oy + (r.top - dst.top) / scale, ox + (r.right - dst.left) / scale, oy + (r.bottom - dst.top) / scale);
}

/// 1 フレームを描く。[spectrum] = 帯域の高さ(0..1、左 = 低音)、[progress] = 再生位置(0..1)。
/// [background] = 背景の動画のその瞬間の 1 枚、[leftImage] = 左の絵(アイコン / 選んだ画像)、[fade] = 明るさ(0..1)。
void paintAudioFrame(Canvas canvas, ui.Size size, {required List<double> spectrum, required double progress, AudioVisualizerConfig config = const AudioVisualizerConfig(), IconData icon = Icons.music_note_rounded, String? title, ui.Image? background, ui.Image? leftImage, double fade = 1, AudioFrameLayers layers = AudioFrameLayers.all, bool hasBackgroundVideo = false, double time = 0}) {
  final w = size.width, h = size.height;
  final bg = config.background;
  final full = Offset.zero & size;
  final drawDynamic = layers != AudioFrameLayers.staticOnly, drawStatic = layers != AudioFrameLayers.dynamicOnly;
  if (drawDynamic) canvas.drawRect(full, Paint()..color = bg);
  var onBg = bg.computeLuminance() > 0.5 ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
  if (background != null || hasBackgroundVideo) {
    if (background != null && drawDynamic) {
      _drawBackground(canvas, background, full, config, audioLevelOf(spectrum), time);
      if (config.backgroundDim > 0) canvas.drawRect(full, Paint()..color = const Color(0xFF000000).withValues(alpha: config.backgroundDim));
    }
    onBg = const Color(0xFFFFFFFF);
  }
  final textColor = config.textColor ?? onBg;
  var areaLeft = h * 0.08;
  if (config.showLeft) areaLeft = w * 0.34;
  if (config.showLeft && drawStatic) {
    // 左: 絵(角丸)+ タイトル / 説明(絵の上か下)。
    final left = Rect.fromLTWH(0, 0, w * 0.34, h);
    final heading = config.title ?? title ?? '';
    final lines = <TextPainter>[
      if (config.showTitle && heading.isNotEmpty)
        TextPainter(text: TextSpan(text: heading, style: TextStyle(fontSize: h * 0.036 * config.textScale, fontWeight: FontWeight.w700, color: textColor, fontFamily: config.fontFamily, fontFamilyFallback: config.font.fallback)), textDirection: TextDirection.ltr, textAlign: TextAlign.center, maxLines: 2, ellipsis: '…')..layout(maxWidth: left.width - h * 0.08),
      if (config.showTitle && config.description.isNotEmpty)
        TextPainter(text: TextSpan(text: config.description, style: TextStyle(fontSize: h * 0.026 * config.textScale, color: textColor.withValues(alpha: 0.78), fontFamily: config.fontFamily, fontFamilyFallback: config.font.fallback)), textDirection: TextDirection.ltr, textAlign: TextAlign.center, maxLines: 3, ellipsis: '…')..layout(maxWidth: left.width - h * 0.08),
    ];
    final gap = h * 0.018;
    final textH = lines.fold(0.0, (s, t) => s + t.height) + (lines.isEmpty ? 0 : gap * lines.length);
    final side = math.min(h * 0.36, h * 0.8 - textH);
    final blockH = side + textH;
    final top = (h - blockH) / 2;
    final above = config.textPosition == AudioVisualizerTextPosition.above;
    final badge = Rect.fromLTWH(left.center.dx - side / 2, above ? top + textH : top, side, side);
    final rr = RRect.fromRectAndRadius(badge, Radius.circular(side * 0.14));
    if (leftImage != null && config.left != AudioVisualizerLeft.glyph) {
      canvas.save();
      canvas.clipRRect(rr);
      _drawCover(canvas, leftImage, badge);
      canvas.restore();
    } else {
      canvas.drawRRect(rr, Paint()..color = onBg.withValues(alpha: 0.09));
      final glyph = TextPainter(
        text: TextSpan(text: String.fromCharCode(icon.codePoint), style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: side * 0.6, color: config.barColor)),
        textDirection: TextDirection.ltr,
      )..layout();
      glyph.paint(canvas, badge.center - Offset(glyph.width / 2, glyph.height / 2));
    }
    var y = above ? top : badge.bottom + gap;
    for (final t in lines) {
      t.paint(canvas, Offset(left.center.dx - t.width / 2, y));
      y += t.height + gap;
    }
  }
  if (!drawDynamic) return;
  final area = Rect.fromLTRB(areaLeft, h * 0.16, w - h * 0.08, h * 0.84);
  final n = spectrum.length;
  final p = progress.clamp(0.0, 1.0);
  final mirror = config.style == AudioVisualizerStyle.mirror;
  // シークバーの高さ: 対称なら列の中央、ほかは列の下。
  final seekY = mirror ? area.center.dy : area.bottom;
  final reach = mirror ? area.height / 2 - h * 0.02 : area.height - h * 0.03;
  final bar = Paint()..color = config.barColor;
  if (n > 0) {
    final step = area.width / n;
    if (config.style == AudioVisualizerStyle.line) {
      final path = Path();
      for (var i = 0; i < n; i++) {
        final x = area.left + (i + 0.5) * step, y = seekY - h * 0.02 - reach * spectrum[i].clamp(0.0, 1.0);
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = config.barColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = h * 0.008 * config.lineWidth
            ..strokeJoin = config.lineCap == AudioVisualizerCap.round ? StrokeJoin.round : StrokeJoin.miter
            ..strokeCap = config.lineCap.cap);
    } else {
      // 棒の幅 = 間隔 × 0.64 × 線の幅(間隔の 95% まで)、端は線の端の指定 (D-948)。
      final bw = math.min(step * 0.95, step * 0.64 * config.lineWidth);
      final radius = config.lineCap == AudioVisualizerCap.round ? Radius.circular(bw / 2) : Radius.zero;
      for (var i = 0; i < n; i++) {
        final x = area.left + i * step + (step - bw) / 2;
        final len = math.max(h * 0.006, reach * spectrum[i].clamp(0.0, 1.0));
        final r = mirror ? Rect.fromLTRB(x, seekY - h * 0.02 - len, x + bw, seekY + h * 0.02 + len) : Rect.fromLTRB(x, seekY - h * 0.02 - len, x + bw, seekY - h * 0.02);
        canvas.drawRRect(RRect.fromRectAndRadius(r, radius), bar);
      }
    }
  }
  // シークバー: 溝 + 再生済み + つまみ(背景が動画のときは溝を背景色で抜かない)。
  final track = Rect.fromLTRB(area.left, seekY - h * 0.006, area.right, seekY + h * 0.006);
  if (background == null) canvas.drawRect(track.inflate(h * 0.012), Paint()..color = bg);
  canvas.drawRRect(RRect.fromRectAndRadius(track, Radius.circular(h * 0.006)), Paint()..color = onBg.withValues(alpha: background == null ? 0.22 : 0.4));
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(track.left, track.top, track.left + track.width * p, track.bottom), Radius.circular(h * 0.006)), bar);
  canvas.drawCircle(Offset(track.left + track.width * p, seekY), h * 0.016, Paint()..color = onBg);
  // フェード(黒から / 黒へ)。
  if (fade < 1) canvas.drawRect(full, Paint()..color = const Color(0xFF000000).withValues(alpha: (1 - fade).clamp(0.0, 1.0)));
}

/// 1 フレームを絵に(GPU で描く。D-918 の直接の道はこれをそのままエンコーダーへ)。
Future<ui.Image> renderAudioFrameImage({required List<double> spectrum, required double progress, AudioVisualizerConfig config = const AudioVisualizerConfig(), ui.Size? size, String? title, ui.Image? background, ui.Image? leftImage, double fade = 1, AudioFrameLayers layers = AudioFrameLayers.all, bool hasBackgroundVideo = false, double time = 0}) async {
  final s = size ?? config.paintSize;
  final rec = ui.PictureRecorder();
  paintAudioFrame(Canvas(rec), s, spectrum: spectrum, progress: progress, config: config, title: title, background: background, leftImage: leftImage, fade: fade, layers: layers, hasBackgroundVideo: hasBackgroundVideo, time: time);
  final pic = rec.endRecording();
  try {
    return await pic.toImage(s.width.round(), s.height.round());
  } finally {
    pic.dispose();
  }
}

/// 1 フレームを PNG に(本番は設定の [AudioVisualizerConfig.paintSize]。テストは小さく描ける)。
Future<Uint8List> renderAudioFramePng({required List<double> spectrum, required double progress, AudioVisualizerConfig config = const AudioVisualizerConfig(), ui.Size? size, String? title, ui.Image? background, ui.Image? leftImage, double fade = 1, AudioFrameLayers layers = AudioFrameLayers.all, bool hasBackgroundVideo = false, double time = 0}) async {
  final img = await renderAudioFrameImage(spectrum: spectrum, progress: progress, config: config, size: size, title: title, background: background, leftImage: leftImage, fade: fade, layers: layers, hasBackgroundVideo: hasBackgroundVideo, time: time);
  try {
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    img.dispose();
  }
}

/// この端末で変換できるか(pro_video_editor の 音声の取り出し / StopMotion は Android / iOS / macOS)。
bool get audioVideoSupported => debugAudioVideoSupportedOverride ?? (!kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS));

/// テストで [audioVideoSupported] を決め打ちにする(null = 動かしている OS で決める)。`flutter test` は開発の Mac でも
/// CI の Linux でも動くが、OS で分かれると Mac では変換を始めようとして待ち続け、同じテストが Mac でだけ落ちる。
@visibleForTesting
bool? debugAudioVideoSupportedOverride;

/// 音声ファイル → 標本(WAV ならそのまま読む。ほかは端末ネイティブで WAV に取り出す)。
Future<AudioPcm> loadAudioPcm(File audio, Directory workDir) async {
  if (audio.path.toLowerCase().endsWith('.wav')) {
    try {
      return AudioPcm.parseWav(await audio.readAsBytes());
    } on FormatException {
      // 圧縮入りの WAV など: 取り出しへ。
    }
  }
  await workDir.create(recursive: true);
  final wav = '${workDir.path}/rasq_audio_${DateTime.now().microsecondsSinceEpoch}.wav';
  try {
    await pve.ProVideoEditor.instance.extractAudioToFile(wav, pve.AudioExtractConfigs(video: pve.EditorVideo.file(audio.path), format: pve.AudioFormat.wav));
    return AudioPcm.parseWav(await File(wav).readAsBytes());
  } finally {
    try {
      await File(wav).delete();
    } catch (_) {}
  }
}

/// 画像のバイト列 → [ui.Image](失敗は null)。
Future<ui.Image?> decodeUiImage(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  } catch (_) {
    return null;
  }
}

/// 書き出しにかかった時間の内訳(どこが重いかを設定 FOW に出す。端末ごとに違うので、調整の手がかり)。
@immutable
class AudioBuildTimings {
  const AudioBuildTimings({required this.frameCount, required this.frames, required this.encode, required this.mux});
  final int frameCount;

  /// フレームを描いて PNG にする / 無音の動画にエンコードする / 音声と左の絵を重ねて 2560×1440 で出す。
  final Duration frames;
  final Duration encode;
  final Duration mux;
  Duration get total => frames + encode + mux;

  static String _s(AppLocalizations l, Duration d) => l.mediaSeconds((d.inMilliseconds / 1000).toStringAsFixed(1));

  /// 内訳の文(表示の言語)。設定 FOW の「書き出し」の節とログに出る。
  @override
  String toString() {
    final l = appL10n;
    return l.mediaVizTimings(_s(l, total), frameCount, _s(l, frames), _s(l, encode), _s(l, mux));
  }
}

/// 出力のビットレート(平らな絵なので 2560×1440 でも控えめでよい。小さいほどエンコードもアップロードも軽い)。
const audioVideoBitrate = 6000000;

/// 同時に PNG 化 / 書き込みするフレーム数 (D-254)。エンジン側の描画と圧縮は別スレッドなので、待ちを重ねるだけで速くなる。
const audioRenderParallel = 4;

/// 背景の動画のコマを、まとめて取り出す単位と、取り出す間隔(背景は毎フレームでなくてよい: 最大 15fps)。
const _bgBatch = 48;
const audioBackgroundMaxFps = 15.0;

/// 標本 + 設定 → 動画ファイル(mp4)。[workDir] に途中のファイル(フレーム / 無音の動画)を作り、終わったら消す。
/// [leftImage] = 左の絵(呼び出し側が用意。null なら音符)。背景の動画は設定のパスから、その瞬間のコマを取り出して描く
/// (短ければループ)。[onProgress] = 0..1(フレーム作り 0〜0.7、書き出し 0.7〜1)。
/// 編集中に見るための軽い動画 (ノートの優先 2): 同じ設定を、小さく([AudioVisualizerQuality.fast])・コマを減らして
/// ([audioPreviewMaxFps] まで)描き、拡大せずに音声を重ねる。本番の 2560×1440 は「完了」のときだけ作る。
const audioPreviewMaxFps = 15;
const audioPreviewBitrate = 2500000;

/// 下見の設定(大きさとコマの数だけ変える)。
AudioVisualizerConfig audioPreviewConfig(AudioVisualizerConfig c) => c.copyWith(quality: AudioVisualizerQuality.fast, fps: math.min(c.fps, audioPreviewMaxFps));

Future<File> buildAudioVisualizerVideo({required File audio, required AudioPcm pcm, required Directory workDir, AudioVisualizerConfig config = const AudioVisualizerConfig(), String? title, ui.Image? leftImage, void Function(double progress)? onProgress, void Function(AudioBuildTimings timings)? onTimings, bool Function()? cancelled, bool preview = false}) async {
  if (!audioVideoSupported) throw UnsupportedError(appL10n.mediaAudioVideoUnsupported);
  if (preview) config = audioPreviewConfig(config);
  await ensureAudioVisualizerFont(config);
  final outSize = preview ? config.paintSize : audioVideoSize;
  final outBitrate = preview ? audioPreviewBitrate : audioVideoBitrate;
  // 直接の道 (D-918) が途中で失敗したら、前の道(PNG の連番)で頭からやり直す。
  try {
    return await _buildAudioVisualizerVideo(audio: audio, pcm: pcm, workDir: workDir, config: config, title: title, leftImage: leftImage, onProgress: onProgress, onTimings: onTimings, cancelled: cancelled, direct: true, outSize: outSize, outBitrate: outBitrate);
  } on DirectEncodeFailure catch (e) {
    plusEditLog('audio: direct encode failed ($e), retry with PNG frames');
    return _buildAudioVisualizerVideo(audio: audio, pcm: pcm, workDir: workDir, config: config, title: title, leftImage: leftImage, onProgress: onProgress, onTimings: onTimings, cancelled: cancelled, direct: false, outSize: outSize, outBitrate: outBitrate);
  }
}

Future<File> _buildAudioVisualizerVideo({required File audio, required AudioPcm pcm, required Directory workDir, required AudioVisualizerConfig config, String? title, ui.Image? leftImage, void Function(double progress)? onProgress, void Function(AudioBuildTimings timings)? onTimings, bool Function()? cancelled, required bool direct, required ui.Size outSize, required int outBitrate}) async {
  final id = DateTime.now().microsecondsSinceEpoch;
  final dir = Directory('${workDir.path}/rasq_audio_$id');
  await dir.create(recursive: true);
  ui.Image? bgImage;
  ui.Image? bgStill;
  final clock = Stopwatch()..start();
  try {
    final total = pcm.duration;
    final plan = audioFramePlan(total, fps: config.fps);
    // 背景の動画: 長さを調べて、取り出す時刻(ループ込み)を決める。読めなければ背景なしで続ける。
    final bgPath = config.backgroundVideoPath;
    pve.EditorVideo? bgVideo;
    var bgDuration = Duration.zero;
    if (bgPath != null && File(bgPath).existsSync()) {
      try {
        bgVideo = pve.EditorVideo.file(bgPath);
        bgDuration = (await pve.ProVideoEditor.instance.getMetadata(bgVideo)).duration;
      } catch (_) {
        bgVideo = null;
      }
    }
    // 背景の画像 (D-948): 動画が無ければ 1 枚を読んで、毎フレームその上に効果を掛ける。
    final stillPath = config.backgroundImagePath;
    if (bgVideo == null && stillPath != null && File(stillPath).existsSync()) {
      try {
        bgStill = await decodeUiImage(await File(stillPath).readAsBytes());
      } catch (_) {}
    }
    final bgEvery = bgVideo == null ? 1 : math.max(1, (plan.fps / audioBackgroundMaxFps).ceil());
    var bgQueue = <Uint8List>[];
    var bgNext = 0; // 次に取り出す「背景のコマ番号」(= フレーム番号 / bgEvery)

    // 毎フレーム変わるもの(背景 + 波形 + シークバー + フェード)だけをフレームに描く。PNG 化と書き込みは [audioRenderParallel] 枚
    // ぶん並べて待つ(スペクトルは前のフレームに依るので、計算だけは順番に)。
    final frames = List<pve.StopMotionFrame?>.filled(plan.frames, null);
    final hasBg = bgVideo != null || bgStill != null;
    final silent = '${dir.path}/silent.mp4';
    // 直接の道 (D-918): 描いた絵をそのままハードウェアエンコーダーへ(PNG も一時ファイルも作らない)。
    final sink = direct ? await DirectFrameSink.open(silent, config.paintSize, plan.fps) : null;
    plusEditLog('audio: ${sink == null ? 'PNG frames' : 'direct encode'} ${plan.frames} frames');
    List<double>? prev;
    final inFlight = <Future<void>>[];
    var done = 0;
    for (var i = 0; i < plan.frames; i++) {
      if (cancelled?.call() ?? false) throw StateError('cancelled');
      final at = plan.each * i;
      if (bgVideo != null && i % bgEvery == 0) {
        // 背景のコマを差し替える前に、前のコマを使っている描画を終わらせる。
        await Future.wait(inFlight);
        inFlight.clear();
        if (bgQueue.isEmpty) {
          final count = math.min(_bgBatch, ((plan.frames - i) / bgEvery).ceil());
          final stamps = [for (var k = 0; k < count; k++) audioBackgroundTimeAt(plan.each * ((bgNext + k) * bgEvery), bgDuration)];
          try {
            bgQueue = await pve.ProVideoEditor.instance.getThumbnails(pve.ThumbnailConfigs(video: bgVideo, outputSize: config.paintSize, timestamps: stamps, boxFit: pve.ThumbnailBoxFit.cover, outputFormat: pve.ThumbnailFormat.jpeg));
          } catch (_) {
            bgQueue = [];
            bgVideo = null; // 取り出せなければ、以降は背景なし
          }
          bgNext += count;
        }
        if (bgQueue.isNotEmpty) {
          final next = await decodeUiImage(bgQueue.removeAt(0));
          if (next != null) {
            bgImage?.dispose();
            bgImage = next;
          }
        }
      }
      final spectrum = prev = spectrumAt(pcm, at, bands: config.bands, previous: prev);
      final index = i;
      if (sink != null) {
        try {
          await sink.add(await renderAudioFrameImage(spectrum: spectrum, progress: plan.frames == 1 ? 0 : index / (plan.frames - 1), config: config, background: bgImage ?? bgStill, fade: audioFadeAt(at, total, config), layers: AudioFrameLayers.dynamicOnly, hasBackgroundVideo: hasBg, time: at.inMicroseconds / 1e6));
        } on DirectEncodeFailure {
          await sink.cancel();
          rethrow;
        }
        done++;
        if (done % 10 == 0) onProgress?.call(0.7 * done / plan.frames);
        continue;
      }
      inFlight.add(() async {
        final png = await renderAudioFramePng(spectrum: spectrum, progress: plan.frames == 1 ? 0 : index / (plan.frames - 1), config: config, background: bgImage ?? bgStill, fade: audioFadeAt(at, total, config), layers: AudioFrameLayers.dynamicOnly, hasBackgroundVideo: hasBg, time: at.inMicroseconds / 1e6);
        final f = File('${dir.path}/f_${index.toString().padLeft(5, '0')}.png');
        await f.writeAsBytes(png);
        frames[index] = pve.StopMotionFrame(image: pve.EditorLayerImage.file(f), duration: plan.each);
        done++;
        if (done % 10 == 0) onProgress?.call(0.7 * done / plan.frames);
      }());
      if (inFlight.length >= audioRenderParallel) {
        await Future.wait(inFlight);
        inFlight.clear();
      }
    }
    await Future.wait(inFlight);
    if (sink != null) {
      try {
        await sink.finish();
      } on DirectEncodeFailure {
        await sink.cancel();
        rethrow;
      }
    }
    final framesTime = clock.elapsed;
    // 変わらないもの(左の絵 + 文字): 透明の上に 2560×1440 で 1 枚だけ描き、書き出しのときに重ねる
    // (毎フレームに写真を描き込むと PNG 化が重くなる。1 枚ならいつも細かく描ける)。フェードは同じ秒数で付ける。
    File? overlay;
    if (config.showLeft) {
      final png = await renderAudioFramePng(spectrum: const [], progress: 0, config: config, size: outSize, title: title, leftImage: leftImage, layers: AudioFrameLayers.staticOnly, hasBackgroundVideo: hasBg);
      overlay = File('${dir.path}/overlay.png');
      await overlay.writeAsBytes(png);
    }
    // 裏に回っている間に落ちたら、前に戻ってからやり直す (D-778)。直接の道ならもう書けている。
    if (sink == null) {
      plusEditLog('audio: encode ${plan.frames} frames');
      await runInForeground(() => pve.ProVideoEditor.instance.renderStopMotionToFile(silent, // 1 回目(無音の動画)は**描いた大きさのまま**エンコードする (D-254): 2560×1440 のエンコードを 2 回やらない。
        // 拡大は 2 回目(音声と左の絵を重ねる回)に任せる。中間なのでビットレートは高め。
        pve.StopMotionRenderData(id: 'rasq-audio-$id', frames: [for (final f in frames) f!], frameRate: plan.fps, resolution: config.paintSize, fit: pve.StopMotionFit.stretch, outputFormat: pve.VideoOutputFormat.mp4, bitrate: 12000000)), log: (m) => plusEditLog('audio encode: $m'));
    }
    final encodeTime = clock.elapsed - framesTime;
    onProgress?.call(0.88);
    final out = '${workDir.path}/rasq_audio_$id.mp4';
    plusEditLog('audio: mux');
    await runInForeground(() => pve.ProVideoEditor.instance.renderVideoToFile(
      out,
      pve.VideoRenderData(
        id: 'rasq-audio-mux-$id',
        videoSegments: [pve.VideoSegment(video: pve.EditorVideo.file(silent))],
        imageLayers: [
          if (overlay != null)
            pve.ImageLayer(image: pve.EditorLayerImage.file(overlay), animations: [
              if (config.fadeIn > 0) pve.LayerAnimation(type: pve.LayerAnimationType.fade, phase: pve.AnimationPhase.animateIn, duration: Duration(milliseconds: (config.fadeIn * 1000).round())),
              if (config.fadeOut > 0) pve.LayerAnimation(type: pve.LayerAnimationType.fade, phase: pve.AnimationPhase.animateOut, duration: Duration(milliseconds: (config.fadeOut * 1000).round())),
            ]),
        ],
        audioTracks: [pve.VideoAudioTrack(path: audio.path)],
        enableAudio: true,
        outputFormat: pve.VideoOutputFormat.mp4,
        // 出力の大きさ = 2560×1440(custom の resolution は「その大きさのキャンバスに収めて出す」指定)。
        // 下見は描いた大きさのまま(拡大しない)。
        qualityConfig: pve.VideoQualityConfig(bitrate: outBitrate, resolution: outSize, preset: pve.VideoQualityPreset.custom),
      ),
    ), log: (m) => plusEditLog('audio mux: $m'));
    plusEditLog('audio: done');
    onProgress?.call(1);
    final timings = AudioBuildTimings(frameCount: plan.frames, frames: framesTime, encode: encodeTime, mux: clock.elapsed - framesTime - encodeTime);
    debugPrint('audio visualizer: $timings');
    onTimings?.call(timings);
    return File(out);
  } finally {
    bgImage?.dispose();
    bgStill?.dispose();
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  }
}
