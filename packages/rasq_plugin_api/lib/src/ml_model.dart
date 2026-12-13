import 'package:meta/meta.dart';

/// Host-function names (PROTOCOL §4 / rasq-sdk-sample schema/host-fn.schema.json).
/// The plugin_runtime dispatcher switches on these.
abstract final class RasqHostFns {
  static const fowOpen = 'fow.open';
  static const fowClose = 'fow.close';
  static const alert = 'alert';
  static const storageGet = 'storage.get';
  static const storageSet = 'storage.set';
  static const storageDelete = 'storage.delete';
  static const netFetch = 'net.fetch';
  static const mlInfer = 'ml.infer';
  static const wasmCall = 'wasm.call';
  static const storeRead = 'store.read';
  static const geometryLookup = 'geometry.lookup';
  static const gpuCompute = 'gpu.compute';

  /// 契約 v0.32: GPU で描いたコマを端末のエンコーダーへ直接流す(ランタイム内で短絡、門は gpu_ml)。
  /// 答えは call `media.render.next {session, frames}` / `media.render.result {session, ok, durationMs?, error?}`。
  static const mediaRenderBegin = 'media.render.begin';
  static const mediaRenderFrame = 'media.render.frame';
  static const mediaRenderFinish = 'media.render.finish';
  static const mediaRenderFns = {mediaRenderBegin, mediaRenderFrame, mediaRenderFinish};

  // スロット契約 (plugin-sample/CONTRACT.md §4、D-167): すべて fire-and-forget。
  static const toast = 'toast';
  static const soundPlay = 'sound.play';
  static const clipboardSet = 'clipboard.set';
  static const urlOpen = 'url.open';
  static const muteAdd = 'mute.add';
  static const astellShare = 'astell.share';
  static const composerMediaReplace = 'composer.media.replace';
  static const composerMediaPreview = 'composer.media.preview';
  static const composerTextReplace = 'composer.text.replace';
  static const viewerOverlaySet = 'viewer.overlay.set';
  static const composerOpen = 'composer.open';
  static const composerMediaOverlay = 'composer.media.overlay';

  // ページ型(カスタムプラグイン、契約 v0.18 §2.13、D-357)。`token` 必須、fire-and-forget。
  static const pageRender = 'page.render';

  /// v0.19 (D-377): プラグインが自分で終わる。surface `swing` では、その Swing を見終えたことにする。
  static const pageEnd = 'page.end';
  static const sharedSet = 'shared.set';
  static const sharedOp = 'shared.op';
  static const sharedCall = 'shared.call';

  /// v0.22 (D-465): メディア編集画面を SVG モードで開く(`page.event {type: edited | editCancelled}` で返る)。
  static const mediaEditorOpen = 'media.editor.open';

  /// v0.27 (D-634、rasq-sdk-sample docs/slots.md §2.15): 決まった URL を RASQ の Web カラムで開く / 開き直す / 閉じる。
  /// `web.open` の戻りは `{surface}`(ホストが決める id)。ページの中身にも URL にもプラグインは触れない。
  static const webOpen = 'web.open';
  static const webNavigate = 'web.navigate';
  static const webClose = 'web.close';

  /// v0.27 §2.16: 画面の文字を読む / 画像の文字を読む。受け付けて `{requestId}` を返し、答えは後から call で届く
  /// (`web.event {type: read}` / `ocr.result`)。ホストは rasq-client 第4回(それまでは E01)。
  static const webRead = 'web.read';
  static const ocrRead = 'ocr.read';

  /// v0.28 §2.17 (D-642): 入力欄に値を入れるだけ(送信・クリックはしない)。受け付けて `{requestId}`、入った数は後から `web.event {type: fill}`。
  static const webFill = 'web.fill';

  /// Web カラムの口(アプリへ中継するが、[appFns] とは別に検証する: 戻りがあり、`web.hosts` で縛る)。
  static const webFns = {webOpen, webNavigate, webClose, webRead, ocrRead, webFill};

  /// アプリ側へ中継するホスト関数(権限はスロット登録時に決まる)。
  static const appFns = {toast, soundPlay, clipboardSet, urlOpen, muteAdd, astellShare, composerMediaReplace, composerMediaPreview, composerTextReplace, viewerOverlaySet, composerOpen, composerMediaOverlay, pageRender, pageEnd, sharedSet, sharedOp, sharedCall, mediaEditorOpen};
}

/// Where an `ml.infer` call actually ran (returned to the plugin).
enum MlPlacement { device, server }

enum MlTask { classification, embedding, generation, custom }

/// One ML model a plugin uses through `ml.infer`, parsed from
/// `model-manifest.schema.json`. The manifest lists every runtime the model
/// ships for — on-device (`onnx` = onnx runtime, `llama` = llama.cpp) and
/// server (`server` = Triton Inference Server / vLLM) — and the **host**
/// resolves placement per device/policy (D-018). Plugins reference models by
/// [id] only; they never see endpoints or files.
@immutable
class MlModelManifest {
  const MlModelManifest({
    required this.id,
    required this.version,
    required this.task,
    required this.inputKind,
    required this.outputKind,
    this.labels = const [],
    this.onnx,
    this.llama,
    this.server,
    this.preferredPlacements = const [],
    this.minDeviceRamMb,
    this.allowMeteredDownload = false,
    this.license,
  });

  final String id;
  final String version;
  final MlTask task;

  /// Logical IO (`io.input` / `io.output`): text | texts | tokens | tensors | chat
  /// → labels | text | vector | tensors.
  final String inputKind;
  final String outputKind;
  final List<String> labels;

  final OnnxRuntimeSpec? onnx;
  final LlamaRuntimeSpec? llama;
  final ServerRuntimeSpec? server;

  final List<MlPlacement> preferredPlacements;
  final int? minDeviceRamMb;
  final bool allowMeteredDownload;
  final String? license;

  bool get runsOnDevice => onnx != null || llama != null;
  bool get runsOnServer => server != null;

  factory MlModelManifest.fromJson(Map<String, Object?> json) {
    final io = (json['io'] as Map?)?.cast<String, Object?>() ?? const {};
    final runtimes = (json['runtimes'] as Map?)?.cast<String, Object?>() ?? const {};
    final placement = (json['placement'] as Map?)?.cast<String, Object?>() ?? const {};
    return MlModelManifest(
      id: json['id'] as String,
      version: json['version'] as String,
      task: MlTask.values.asNameMap()[json['task']] ?? MlTask.custom,
      inputKind: io['input'] as String? ?? 'text',
      outputKind: io['output'] as String? ?? 'text',
      labels: [for (final l in (io['labels'] as List? ?? const [])) l as String],
      onnx: runtimes['onnx'] == null ? null : OnnxRuntimeSpec.fromJson((runtimes['onnx'] as Map).cast()),
      llama: runtimes['llama'] == null ? null : LlamaRuntimeSpec.fromJson((runtimes['llama'] as Map).cast()),
      server: runtimes['server'] == null ? null : ServerRuntimeSpec.fromJson((runtimes['server'] as Map).cast()),
      preferredPlacements: [
        for (final p in (placement['prefer'] as List? ?? const []))
          if (MlPlacement.values.asNameMap()[p] != null) MlPlacement.values.asNameMap()[p]!,
      ],
      minDeviceRamMb: (placement['minDeviceRamMb'] as num?)?.toInt(),
      allowMeteredDownload: placement['allowMeteredDownload'] == true,
      license: json['license'] as String?,
    );
  }
}

/// A tensor binding of an ONNX (or Triton) model. [shape] entries are `int`
/// for fixed dims or `String` for symbolic ones ('batch', 'seq', 'labels');
/// [semantic] tells the host how to fill/read it from the logical IO.
@immutable
class MlTensorSpec {
  const MlTensorSpec({required this.name, required this.dtype, required this.shape, this.semantic});

  final String name;
  final String dtype;
  final List<Object> shape;
  final String? semantic;

  factory MlTensorSpec.fromJson(Map<String, Object?> json) => MlTensorSpec(
        name: json['name'] as String,
        dtype: json['dtype'] as String,
        shape: [for (final d in (json['shape'] as List? ?? const [])) d as Object],
        semantic: json['semantic'] as String?,
      );
}

/// Tokenizer declaration for on-device text models.
@immutable
class MlTokenizerSpec {
  const MlTokenizerSpec({
    required this.type,
    this.file,
    this.maxTokens,
    this.lowercase = false,
    this.addBos = false,
    this.addEos = false,
    this.padding = 'none',
    this.special = const {},
  });

  /// sentencepiece | bpe | wordpiece | hf-tokenizer-json | none.
  final String type;
  final String? file;
  final int? maxTokens;
  final bool lowercase;
  final bool addBos;
  final bool addEos;

  /// none | max | longest.
  final String padding;

  /// bos/eos/pad/unk/cls/sep/mask → token text.
  final Map<String, String> special;

  factory MlTokenizerSpec.fromJson(Map<String, Object?> json) => MlTokenizerSpec(
        type: json['type'] as String,
        file: json['file'] as String?,
        maxTokens: (json['maxTokens'] as num?)?.toInt(),
        lowercase: json['lowercase'] == true,
        addBos: json['addBos'] == true,
        addEos: json['addEos'] == true,
        padding: json['padding'] as String? ?? 'none',
        special: (json['special'] as Map?)?.cast<String, String>() ?? const {},
      );
}

/// seq2seq 生成の設定。KV キャッシュ無しの単発 forward で export された
/// モデル(例: ASTell の mt5_copy.onnx)は、ホストがこの設定でデコーダー
/// ループ(decoder_input_ids を伸ばしながら再実行)を回す。
@immutable
class MlGenerationSpec {
  const MlGenerationSpec({required this.decoderStartTokenId, required this.eosTokenId, this.padTokenId, this.maxNewTokens = 64, this.strategy = 'greedy'});

  final int decoderStartTokenId;
  final int eosTokenId;
  final int? padTokenId;
  final int maxNewTokens;

  /// 現状 greedy のみ(サンプリングは server 側に任せる)。
  final String strategy;

  factory MlGenerationSpec.fromJson(Map<String, Object?> json) => MlGenerationSpec(
        decoderStartTokenId: (json['decoderStartTokenId'] as num).toInt(),
        eosTokenId: (json['eosTokenId'] as num).toInt(),
        padTokenId: (json['padTokenId'] as num?)?.toInt(),
        maxNewTokens: (json['maxNewTokens'] as num?)?.toInt() ?? 64,
        strategy: json['strategy'] as String? ?? 'greedy',
      );
}

/// On-device execution via onnx runtime.
@immutable
class OnnxRuntimeSpec {
  const OnnxRuntimeSpec({required this.file, this.quantization, required this.inputs, required this.outputs, this.tokenizer, this.labelsFile, this.executionProviders = const ['cpu'], this.generation});

  final String file;
  final String? quantization;
  final List<MlTensorSpec> inputs;
  final List<MlTensorSpec> outputs;
  final MlTokenizerSpec? tokenizer;
  final String? labelsFile;

  /// 実行プロバイダの希望順(GPU/NPU: cuda / tensorrt / coreml / nnapi / qnn / cpu)。
  final List<String> executionProviders;

  /// generation タスクのデコーダーループ設定(null = 単発推論)。
  final MlGenerationSpec? generation;

  factory OnnxRuntimeSpec.fromJson(Map<String, Object?> json) => OnnxRuntimeSpec(
        file: json['file'] as String,
        quantization: json['quantization'] as String?,
        inputs: [for (final t in (json['inputs'] as List? ?? const [])) MlTensorSpec.fromJson((t as Map).cast())],
        outputs: [for (final t in (json['outputs'] as List? ?? const [])) MlTensorSpec.fromJson((t as Map).cast())],
        tokenizer: json['tokenizer'] == null ? null : MlTokenizerSpec.fromJson((json['tokenizer'] as Map).cast()),
        labelsFile: json['labelsFile'] as String?,
        executionProviders: [for (final e in (json['executionProviders'] as List? ?? const ['cpu'])) e as String],
        generation: json['generation'] == null ? null : MlGenerationSpec.fromJson((json['generation'] as Map).cast()),
      );
}

/// On-device execution via llama.cpp (GGUF).
@immutable
class LlamaRuntimeSpec {
  const LlamaRuntimeSpec({required this.file, this.promptTemplate, this.contextTokens, this.sampling = const {}});

  final String file;
  final String? promptTemplate;
  final int? contextTokens;

  /// temperature / topP / topK / maxTokens / stop.
  final Map<String, Object?> sampling;

  factory LlamaRuntimeSpec.fromJson(Map<String, Object?> json) => LlamaRuntimeSpec(
        file: json['file'] as String,
        promptTemplate: json['promptTemplate'] as String?,
        contextTokens: (json['contextTokens'] as num?)?.toInt(),
        sampling: (json['sampling'] as Map?)?.cast<String, Object?>() ?? const {},
      );
}

/// Server-side execution. The host owns endpoints and credentials.
@immutable
class ServerRuntimeSpec {
  const ServerRuntimeSpec({required this.engine, required this.model, this.openaiCompatible = false});

  /// triton | vllm.
  final String engine;

  /// Model name as registered on the serving stack.
  final String model;
  final bool openaiCompatible;

  factory ServerRuntimeSpec.fromJson(Map<String, Object?> json) => ServerRuntimeSpec(
        engine: json['engine'] as String,
        model: json['model'] as String,
        openaiCompatible: json['openaiCompatible'] == true,
      );
}
