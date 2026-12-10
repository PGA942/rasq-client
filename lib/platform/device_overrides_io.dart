import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:rasq_design/rasq_design.dart' show rasqUltraLowResource;

import '../features/emoji/emoji_image_embedder_onnx.dart';
import '../features/emoji/emoji_index_providers.dart';
import '../features/rai/rai_embedding_model.dart';
import '../features/rai/rai_embedding_model_device.dart';
import '../features/rai/rai_llm.dart';
import '../features/rai/rai_llm_device.dart';
import '../features/relational/post_embeddings.dart';
import '../features/settings/nsfw_check.dart' show nsfwClassifierProvider;
import '../features/settings/nsfw_tflite.dart';
import '../backend/orgate_client.dart' show centralBaseUrlProvider;

/// 端末の実装: RAi の端末内モデル (D-181) は flutter_gemma(LiteRT-LM)、埋め込みは onnxruntime。テストは既定(使えない骨格)か偽物。
/// 極低リソースモード (D-876) では端末内のモデルを載せない(既定の「使えない」のまま。Web 版の極低リソース版と同じ)。
List<Override> deviceOverrides() => rasqUltraLowResource ? [deviceRamReaderProvider.overrideWithValue(deviceRamReader)] : [
      raiLlmProvider.overrideWith((_) => DeviceRaiLlm()),
      deviceRamReaderProvider.overrideWithValue(deviceRamReader),
      // RAi の検索と投稿の本文 (D-390): RASQ MiniLM。Central が配る。
      raiEmbeddingModelProvider.overrideWith((ref) => DeviceRaiEmbeddingModel(central: () => ref.read(centralBaseUrlProvider))),
      // 投稿の画像 (D-390): RASQ MobileNet(文と同じ空間)。
      postVisionModelProvider.overrideWith((ref) => DeviceRaiEmbeddingModel(spec: postVisionEmbeddingSpec, central: () => ref.read(centralBaseUrlProvider))),
      postImageEmbedderLoaderProvider.overrideWithValue((model) async {
        if (model is! DeviceRaiEmbeddingModel) return null;
        final file = await model.installedFile();
        if (file == null) return null;
        final e = await OnnxEmojiImageEmbedder.load(model: file);
        return (embedder: e, dispose: e.dispose);
      }),
      // 絵文字の画像検索 (D-293): SigLIP2 のテキスト側 + 画像側。
      emojiTextModelProvider.overrideWith((_) => DeviceRaiEmbeddingModel(spec: raiSiglip2EmbeddingSpec)),
      emojiVisionModelProvider.overrideWith((_) => DeviceRaiEmbeddingModel(spec: emojiVisionEmbeddingSpec)),
      emojiImageEmbedderLoaderProvider.overrideWithValue((model) async {
        if (model is! DeviceRaiEmbeddingModel) return null;
        final file = await model.installedFile();
        if (file == null) return null;
        final e = await OnnxEmojiImageEmbedder.load(model: file);
        return (embedder: e, dispose: e.dispose);
      }),
      // 画像の自動の閲覧注意 (D-699): GantMan/nsfw_model の TFLite。設定がオンのときに初めて読み込む。
      nsfwClassifierProvider.overrideWith((_) => TfliteNsfwClassifier()),
    ];

/// 起動時の支度。端末では何もしない(Web 版は zstd の wasm を読み込む)。
Future<void> prepareDeviceRuntime() async {}
