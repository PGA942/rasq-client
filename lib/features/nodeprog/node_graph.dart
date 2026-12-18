import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../app/tag_similarity.dart';
import '../../l10n/l10n.dart';

/// ノードプログラミング (D-090): タイムライン/投稿先のカスタマイズ画面の
/// GUI ノードグラフ。まだ実行系はなく(RAi 未実装)、グラフの編集と保存
/// (KV `nodeprog.<scope>.v1`)まで — 実行は RAi/プラグイン統合側で配線する。
@immutable
class NodePort {
  const NodePort({required this.label, this.value, this.dataType = 'any', this.format, this.options});

  final String label;

  /// 入力欄の値(ドロップダウン/テキスト設定)。null はラベルだけの
  /// 接続ポート(値を持たない)。
  final String? value;

  /// データ形式(大まかなジャンル)。**色分けと接続可否**の単位 —
  /// ジャンルが違うポート同士は接続できない(D-092)。
  final String dataType;

  /// プラグインが細かく指定する形式(例: テキストの `.dic`)。両端が
  /// 指定していて食い違うときは接続できない。
  final String? format;

  /// 値の選択肢 (D-094)。指定されると値ボックスのタップがドロップダウンになる。
  final List<String>? options;

  NodePort copyWith({String? value}) => NodePort(label: label, value: value ?? this.value, dataType: dataType, format: format, options: options);
  Map<String, Object?> toJson() => {
        'label': label,
        if (value != null) 'value': value,
        'dataType': dataType,
        if (format != null) 'format': format,
        if (options != null) 'options': options,
      };
  factory NodePort.fromJson(Map<String, Object?> j) => NodePort(
        label: j['label'] as String? ?? '',
        value: j['value'] as String?,
        dataType: j['dataType'] as String? ?? 'any',
        format: j['format'] as String?,
        options: (j['options'] as List?)?.cast<String>(),
      );

  /// 表示名: `テキスト(.dic)` のように形式を添える。
  String get typeLabel => format == null ? dataType : appL10n.nodeprogCatalogTypeWithFormat(dataType, format!);
}

/// データ形式 → 色(ポートのドットと接続線の色分け)。
Color nodeTypeColor(String dataType) => switch (dataType) {
      'クロック' => const Color(0xFFE57368),
      '数値' => const Color(0xFF26A69A),
      'テキスト' => const Color(0xFFFFB74D),
      'テキスト配列' => const Color(0xFF8D6E63),
      // ベクトル (D-104): SigLIP 埋め込み等のプロファイル(保存/類似度の基準)。
      'ベクトル' => const Color(0xFF5C6BC0),
      '投稿リスト' => const Color(0xFF42A5F5),
      // 投稿 1 件 (D-236): リストの先頭などを取り出して本文をテキストにする経路。
      '投稿' => const Color(0xFF1E88E5),
      // 工程 (D-236): RAi の自動化の手順の並び(工程グラフ)。
      '工程' => const Color(0xFF7E57C2),
      // 条件接続部 (D-094): 上下方向の紫。設定はノード内の値ボックス専用
      // (接続相手が存在しないのでどこにも繋がらない)。
      '条件' => const Color(0xFFAB47BC),
      '設定' => const Color(0xFFBDBDBD),
      _ => const Color(0xFF9E9E9E),
    };

/// 2 ポートが接続可能か (D-092): ジャンル(dataType)一致が必須。
/// 両端が形式(format)を指定していて食い違う場合も不可。
bool portsCompatible(NodePort out, NodePort input) {
  // 何か → 設定 (D-236): テキスト / テキスト配列は設定ポート(JSON の「パラメーター」以外)を駆動できる
  // (実行時に上流の値で置き換える)。
  if (input.dataType == '設定') return settingsPortAccepts(out, input);
  if (out.dataType != input.dataType) return false;
  if (out.format != null && input.format != null && out.format != input.format) return false;
  return true;
}

/// 設定ポートに繋げる出力か (D-236)。
bool settingsPortAccepts(NodePort out, NodePort input) => input.dataType == '設定' && input.label != 'パラメーター' && (out.dataType == 'テキスト' || out.dataType == 'テキスト配列');

@immutable
class GraphNode {
  const GraphNode(
      {required this.id, required this.type, required this.title, required this.x, required this.y, this.inputs = const [], this.outputs = const [], this.hasCondIn = false, this.hasCondOut = false, this.condBranches = const []});

  final String id;

  /// カタログの type(`clock` / `plugin:<id>` …)。アイコン等はカタログから引く。
  final String type;
  final String title;
  final double x;
  final double y;
  final List<NodePort> inputs;
  final List<NodePort> outputs;

  /// 条件接続部 (D-094): 上辺(条件を受ける — 条件/Not ノード)と
  /// 下辺(条件をぶら下げる — 並べ替え/消去/条件/Not)。
  final bool hasCondIn;
  final bool hasCondOut;

  /// 下側分岐のラベル (D-099: カスタム関数)。条件タグを複数選ぶと下側の
  /// 分岐が複数個になる。空なら従来どおり 1 個(hasCondOut のとき)。
  final List<String> condBranches;

  /// 下側の条件接続部の個数。
  int get condOutCount => condBranches.isNotEmpty ? condBranches.length : (hasCondOut ? 1 : 0);

  GraphNode copyWith({double? x, double? y, List<NodePort>? inputs}) => GraphNode(
      id: id,
      type: type,
      title: title,
      x: x ?? this.x,
      y: y ?? this.y,
      inputs: inputs ?? this.inputs,
      outputs: outputs,
      hasCondIn: hasCondIn,
      hasCondOut: hasCondOut,
      condBranches: condBranches);

  Map<String, Object?> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'x': x,
        'y': y,
        'inputs': [for (final p in inputs) p.toJson()],
        'outputs': [for (final p in outputs) p.toJson()],
        if (hasCondIn) 'condIn': true,
        if (hasCondOut) 'condOut': true,
        if (condBranches.isNotEmpty) 'condBranches': condBranches,
      };

  factory GraphNode.fromJson(Map<String, Object?> j) => GraphNode(
        id: j['id'] as String,
        type: j['type'] as String? ?? '',
        title: j['title'] as String? ?? '',
        x: (j['x'] as num?)?.toDouble() ?? 0,
        y: (j['y'] as num?)?.toDouble() ?? 0,
        inputs: [for (final p in (j['inputs'] as List? ?? const [])) NodePort.fromJson((p as Map).cast<String, Object?>())],
        outputs: [for (final p in (j['outputs'] as List? ?? const [])) NodePort.fromJson((p as Map).cast<String, Object?>())],
        hasCondIn: j['condIn'] == true,
        hasCondOut: j['condOut'] == true,
        condBranches: (j['condBranches'] as List?)?.cast<String>() ?? const [],
      );
}

/// 出力ポート(from の outputs[fromPort])→ 入力ポート(to の inputs[toPort])。
/// [cond] のとき (D-094) は**縦方向の条件接続**: from の下辺 → to の上辺で、
/// fromPort/toPort は使わない(0 固定)。
/// [toIcon] のとき (D-095) は**ノードのアイコンへの接続**(クロック):
/// from のクロック出力 → to のヘッダーアイコンで、toPort は使わない。
@immutable
class GraphEdge {
  const GraphEdge({required this.from, required this.fromPort, required this.to, required this.toPort, this.cond = false, this.toIcon = false});
  final String from;
  final int fromPort;
  final String to;
  final int toPort;
  final bool cond;
  final bool toIcon;

  Map<String, Object?> toJson() => {'from': from, 'fromPort': fromPort, 'to': to, 'toPort': toPort, if (cond) 'cond': true, if (toIcon) 'toIcon': true};
  factory GraphEdge.fromJson(Map<String, Object?> j) => GraphEdge(
      from: j['from'] as String,
      fromPort: (j['fromPort'] as num?)?.toInt() ?? 0,
      to: j['to'] as String,
      toPort: (j['toPort'] as num?)?.toInt() ?? 0,
      cond: j['cond'] == true,
      toIcon: j['toIcon'] == true);
}

@immutable
class NodeGraph {
  const NodeGraph({this.nodes = const [], this.edges = const []});
  final List<GraphNode> nodes;
  final List<GraphEdge> edges;

  Map<String, Object?> toJson() => {'nodes': [for (final n in nodes) n.toJson()], 'edges': [for (final e in edges) e.toJson()]};

  factory NodeGraph.fromJson(Map<String, Object?> j) => NodeGraph(
        nodes: [for (final n in (j['nodes'] as List? ?? const [])) GraphNode.fromJson((n as Map).cast<String, Object?>())],
        edges: [for (final e in (j['edges'] as List? ?? const [])) GraphEdge.fromJson((e as Map).cast<String, Object?>())],
      );
}

/// パレット(プラグインノード検索)のカタログ項目。
@immutable
class NodeCatalogEntry {
  const NodeCatalogEntry({
    required this.type,
    required this.title,
    required this.icon,
    required this.genre,
    this.author,
    this.description,
    this.detail,
    this.inputs = const [],
    this.outputs = const [],
    this.hasCondIn = false,
    this.hasCondOut = false,
    this.condBranches = const [],
  });

  final String type;
  final String title;
  final IconData icon;
  final String genre;

  /// 提供元(プラグイン名)。組み込みノードは null。
  final String? author;
  final String? description;

  /// 開発者モードで [description] の代わりに出す詳しい説明 (D-362)。
  final String? detail;
  final List<NodePort> inputs;
  final List<NodePort> outputs;
  final bool hasCondIn;
  final bool hasCondOut;

  /// 下側分岐のラベル (D-099: カスタム関数の条件タグ)。
  final List<String> condBranches;

  GraphNode instantiate(String id, Offset at) => GraphNode(
      id: id, type: type, title: title, x: at.dx, y: at.dy, inputs: inputs, outputs: outputs, hasCondIn: hasCondIn, hasCondOut: hasCondOut, condBranches: condBranches);

  /// パレットタイルの 1 行入出力表示(例: `入力: 間隔(数値) → 出力: クロック(クロック)`)。
  String get ioSummary {
    String side(List<NodePort> ps, {bool cond = false}) {
      final l = appL10n;
      final parts = [for (final p in ps) l.nodeprogCatalogPortWithType(p.label, p.typeLabel), if (cond) l.nodeprogCatalogIoCond];
      return parts.isEmpty ? l.nodeprogCatalogIoNone : parts.join(l.nodeprogCatalogListSeparator);
    }

    return appL10n.nodeprogCatalogIoSummary(side(inputs, cond: hasCondIn), side(outputs, cond: hasCondOut));
  }

  /// タイルの先頭に付ける形式色ドット(重複なし・登場順)。
  List<Color> get typeDots {
    final seen = <String>{};
    return [
      for (final p in [...inputs, ...outputs])
        if (p.dataType != '設定' && seen.add(p.dataType)) nodeTypeColor(p.dataType),
      if (hasCondIn || hasCondOut) if (seen.add('条件')) nodeTypeColor('条件'),
    ];
  }
}

/// 条件ノードの設定候補 (D-094)。「タグ」は RRL の意味タグに合わせた
/// 投稿の見どころ、「演算」はその内容への述語。
const condTagOptions = ['本文', '名前', '注釈', 'リアクション', '画像'];
const condOpOptions = ['含む', '等しい', '以上', '以下'];

/// カスタム関数ノードの定義 (D-099)。キャンバスの空白の長押しで作成し、
/// KV `nodeprog.functions.v1` に保存 → 全スコープのパレットに載る。
///
/// - 入力元が**条件以外(データ)**: 入出力のデータ形式をリストから選ぶ。
/// - 入力元が**条件**: 条件タグを選ぶ。**複数選ぶと下側の分岐が複数個**になる
///   (分岐 = 選んだタグ)。実行 v1 は「各分岐の評価(または)を全分岐で
///   かつ」— 関数の中身(タグ内容をどう使うか)はプラグイン/RAi 配線で
///   置き換える予定。
@immutable
class CustomFunctionDef {
  const CustomFunctionDef({required this.id, required this.name, required this.kind, this.tags = const [], this.inputs = const [], this.outputs = const []});

  /// ノード type(`fn:<連番>`)。
  final String id;
  final String name;

  /// 'cond'(入力元が条件)| 'data'(それ以外)。
  final String kind;
  final List<String> tags;
  final List<String> inputs;
  final List<String> outputs;

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'kind': kind, 'tags': tags, 'inputs': inputs, 'outputs': outputs};
  factory CustomFunctionDef.fromJson(Map<String, Object?> j) => CustomFunctionDef(
        id: j['id'] as String,
        name: j['name'] as String? ?? appL10n.nodeprogCatalogCustomFunctionDefaultName,
        kind: j['kind'] as String? ?? 'data',
        tags: (j['tags'] as List?)?.cast<String>() ?? const [],
        inputs: (j['inputs'] as List?)?.cast<String>() ?? const [],
        outputs: (j['outputs'] as List?)?.cast<String>() ?? const [],
      );

  NodeCatalogEntry toCatalogEntry() {
    final l = appL10n;
    return kind == 'cond'
      ? NodeCatalogEntry(
          type: id,
          title: name,
          icon: Icons.auto_fix_high_outlined,
          genre: l.nodeprogCatalogGenreFunction,
          author: l.nodeprogCatalogCustomFunctionAuthor,
          description: l.nodeprogCatalogCustomFunctionCondDescription(tags.join(l.nodeprogCatalogListSeparator)),
          detail: l.nodeprogCatalogCustomFunctionCondDetail(tags.join(l.nodeprogCatalogListSeparator)),
          hasCondIn: true,
          hasCondOut: true,
          condBranches: tags.isEmpty ? const ['条件'] : tags,
        )
      : NodeCatalogEntry(
          type: id,
          title: name,
          icon: Icons.auto_fix_high_outlined,
          genre: l.nodeprogCatalogGenreFunction,
          author: l.nodeprogCatalogCustomFunctionAuthor,
          description: l.nodeprogCatalogCustomFunctionDataDescription,
          detail: l.nodeprogCatalogCustomFunctionDataDetail,
          inputs: [for (final t in inputs) NodePort(label: t, dataType: t)],
          outputs: [for (final t in outputs) NodePort(label: t, dataType: t)],
        );
  }
}

/// 組み込みノード(ワイヤーフレーム「GUIノードの例」より)。データ形式は
/// クロック/数値/テキスト/投稿リスト — 色分けと接続可否の単位 (D-092)。
/// 文言は [AppLocalizations] から (D-486)。画面の外では [builtinNodeCatalog](いまの表示の言語)。
List<NodeCatalogEntry> builtinNodeCatalogOf(AppLocalizations l) => <NodeCatalogEntry>[
  NodeCatalogEntry(
    type: 'clock',
    title: l.nodeprogCatalogClockTitle,
    icon: Icons.schedule,
    genre: l.nodeprogCatalogGenreGenerate,
    description: l.nodeprogCatalogClockDescription,
    inputs: [NodePort(label: '間隔', value: '15秒', dataType: '数値')],
    outputs: [NodePort(label: 'クロック', dataType: 'クロック')],
  ),
  // 変換 (D-235): 型を噛ませるためのノード。テキスト定数 → ML の基準 / キーワード、
  // 分割(テキスト → テキスト配列)、結合(テキスト配列 → テキスト)。
  NodeCatalogEntry(
    type: 'text.const',
    title: l.nodeprogCatalogTextConstTitle,
    icon: Icons.short_text,
    genre: l.nodeprogCatalogGenreConvert,
    description: l.nodeprogCatalogTextConstDescription,
    inputs: [NodePort(label: '文', value: '', dataType: '設定')],
    outputs: [NodePort(label: 'テキスト', dataType: 'テキスト')],
  ),
  NodeCatalogEntry(
    type: 'convert.split',
    title: l.nodeprogCatalogConvertSplitTitle,
    icon: Icons.call_split,
    genre: l.nodeprogCatalogGenreConvert,
    description: l.nodeprogCatalogConvertSplitDescription,
    inputs: [
      NodePort(label: 'テキスト', dataType: 'テキスト'),
      NodePort(label: '区切り', value: '改行', dataType: '設定', options: ['改行', 'カンマ', '空白']),
    ],
    outputs: [NodePort(label: 'テキスト配列', dataType: 'テキスト配列')],
  ),
  NodeCatalogEntry(
    type: 'convert.join',
    title: l.nodeprogCatalogConvertJoinTitle,
    icon: Icons.call_merge,
    genre: l.nodeprogCatalogGenreConvert,
    description: l.nodeprogCatalogConvertJoinDescription,
    inputs: [
      NodePort(label: 'テキスト配列', dataType: 'テキスト配列'),
      NodePort(label: '区切り', value: '改行', dataType: '設定', options: ['改行', 'カンマ', '空白']),
    ],
    outputs: [NodePort(label: 'テキスト', dataType: 'テキスト')],
  ),
  NodeCatalogEntry(
    type: 'list.first',
    title: l.nodeprogCatalogListFirstTitle,
    icon: Icons.filter_1_outlined,
    genre: l.nodeprogCatalogGenreConvert,
    description: l.nodeprogCatalogListFirstDescription,
    inputs: [
      NodePort(label: '投稿リスト', dataType: '投稿リスト'),
      NodePort(label: '番号', value: '1', dataType: '設定'),
    ],
    outputs: [NodePort(label: '投稿', dataType: '投稿')],
  ),
  NodeCatalogEntry(
    type: 'post.text',
    title: l.nodeprogCatalogPostTextTitle,
    icon: Icons.notes,
    genre: l.nodeprogCatalogGenreConvert,
    description: l.nodeprogCatalogPostTextDescription,
    inputs: [NodePort(label: '投稿', dataType: '投稿')],
    outputs: [NodePort(label: 'テキスト', dataType: 'テキスト')],
  ),
  NodeCatalogEntry(
    type: 'random',
    title: l.nodeprogCatalogRandomTitle,
    icon: Icons.casino_outlined,
    genre: l.nodeprogCatalogGenreGenerate,
    description: l.nodeprogCatalogRandomDescription,
    inputs: [
      NodePort(label: 'シード', value: 'randomseed', dataType: '設定'),
      // 範囲 (D-097): ユーザー指定。整数なら両端含む整数、小数点を含む
      // 書き方(例: 0-1.5)なら小数も出す。
      NodePort(label: '範囲', value: '1-7', dataType: '設定'),
    ],
    outputs: [NodePort(label: '乱数', dataType: '数値')],
  ),
  NodeCatalogEntry(
    type: 'file',
    title: l.nodeprogCatalogFileTitle,
    icon: Icons.description_outlined,
    genre: l.nodeprogCatalogGenreInput,
    description: l.nodeprogCatalogFileDescription,
    inputs: [NodePort(label: 'パス', value: '~/Documents/sample.dic', dataType: 'テキスト')],
    outputs: [NodePort(label: 'テキスト', dataType: 'テキスト')],
  ),
  NodeCatalogEntry(
    type: 'timeline',
    title: l.nodeprogCatalogTimelineTitle,
    icon: Icons.view_agenda_outlined,
    genre: l.nodeprogCatalogGenreTimeline,
    description: l.nodeprogCatalogTimelineDescription,
    inputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  // ---- 実行系 (D-094) — TL 取得 → 加工 → タイムライン、で実際に動く。
  NodeCatalogEntry(
    type: 'tl.source',
    title: l.nodeprogCatalogTlSourceTitle,
    icon: Icons.download_outlined,
    genre: l.nodeprogCatalogGenreTimeline,
    description: l.nodeprogCatalogTlSourceDescription,
    detail: l.nodeprogCatalogTlSourceDetail,
    inputs: [
      NodePort(label: 'TL', value: 'home', dataType: '設定', options: ['home', 'social', 'local', 'global']),
      NodePort(label: 'アカウント', value: '', dataType: '設定'),
    ],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  // タイムラインバンドル (D-840): バンドルの全アカウントの TL。アカウントごとの取得ノード(id = `<ハブ>.a<番号>`)を
  // 左に並べてつなぎ、アカウントの追加 / 削除で並べ直す([relayoutBundleNodes])。入力の 2 つ目からは、つないだ取得の口。
  NodeCatalogEntry(
    type: bundleNodeType,
    title: l.guestBundleNodeTitle,
    icon: Icons.account_tree_outlined,
    genre: l.nodeprogCatalogGenreTimeline,
    description: l.guestBundleNodeDescription,
    inputs: [
      NodePort(label: 'TL', value: 'home', dataType: '設定', options: ['home', 'social', 'local', 'global']),
    ],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  NodeCatalogEntry(
    type: 'sort',
    title: l.nodeprogCatalogSortTitle,
    icon: Icons.swap_vert,
    genre: l.nodeprogCatalogGenreProcess,
    description: l.nodeprogCatalogSortDescription,
    inputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
    hasCondOut: true,
  ),
  NodeCatalogEntry(
    type: 'remove',
    title: l.nodeprogCatalogRemoveTitle,
    icon: Icons.delete_sweep_outlined,
    genre: l.nodeprogCatalogGenreProcess,
    description: l.nodeprogCatalogRemoveDescription,
    inputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
    hasCondOut: true,
  ),
  NodeCatalogEntry(
    type: 'cond',
    title: l.nodeprogCatalogCondTitle,
    icon: Icons.filter_alt_outlined,
    genre: l.nodeprogCatalogGenreCondition,
    description: l.nodeprogCatalogCondDescription,
    inputs: [
      NodePort(label: 'タグ', value: '本文', dataType: '設定', options: condTagOptions),
      NodePort(label: '演算', value: '含む', dataType: '設定', options: condOpOptions),
      NodePort(label: '値', value: '', dataType: '設定'),
    ],
    hasCondIn: true,
    hasCondOut: true,
  ),
  NodeCatalogEntry(
    type: 'not',
    title: 'Not',
    icon: Icons.block_outlined,
    genre: l.nodeprogCatalogGenreCondition,
    description: l.nodeprogCatalogNotDescription,
    hasCondIn: true,
    hasCondOut: true,
  ),
  // 関数の中身 (D-118): カスタム関数のサブグラフ専用の境界ノード。
  // 「関数入力」に呼び出し元の入力(v1 は投稿リスト)が束縛され、
  // 「関数出力」に繋いだ鎖の結果が関数ノードの出力になる。
  NodeCatalogEntry(
    type: 'fn.input',
    title: l.nodeprogCatalogFnInputTitle,
    icon: Icons.login,
    genre: l.nodeprogCatalogGenreFunction,
    description: l.nodeprogCatalogFnInputDescription,
    outputs: [NodePort(label: '入力', dataType: '投稿リスト')],
  ),
  NodeCatalogEntry(
    type: 'fn.output',
    title: l.nodeprogCatalogFnOutputTitle,
    icon: Icons.logout,
    genre: l.nodeprogCatalogGenreFunction,
    description: l.nodeprogCatalogFnOutputDescription,
    inputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  // 検索絞り込み (D-125): このページの検索ワード/タグ(または指定ワード)に
  // 合う投稿だけ通す。検索/トレンド系 TL の既定チェーンに置かれる。
  NodeCatalogEntry(
    type: 'filter.query',
    title: l.nodeprogCatalogFilterQueryTitle,
    icon: Icons.manage_search,
    genre: l.nodeprogCatalogGenreProcess,
    description: l.nodeprogCatalogFilterQueryDescription,
    detail: l.nodeprogCatalogFilterQueryDetail,
    inputs: [
      NodePort(label: '投稿リスト', dataType: '投稿リスト'),
      NodePort(label: '検索ワード', value: '', dataType: '設定'),
      NodePort(label: '除外', value: 'false', dataType: '設定', options: ['false', 'true']),
    ],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  // マージ (D-106): 複数の投稿リストを 1 本のタイムラインへ合流。
  NodeCatalogEntry(
    type: 'merge',
    title: l.nodeprogCatalogMergeTitle,
    icon: Icons.merge_type,
    genre: l.nodeprogCatalogGenreProcess,
    description: l.nodeprogCatalogMergeDescription,
    detail: l.nodeprogCatalogMergeDetail,
    inputs: [
      NodePort(label: '投稿リスト1', dataType: '投稿リスト'),
      NodePort(label: '投稿リスト2', dataType: '投稿リスト'),
      NodePort(label: '投稿リスト3', dataType: '投稿リスト'),
    ],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  // 関連プラグインノード (D-102): 関連 TL の**前段絞り込み**の終端。
  // 処理系(会話イベント構築)はそのまま — 繋いだ投稿リストがフォロイー
  // 入力の代わりになるだけ(通常 TL のタイムラインノードの置き換え)。
  NodeCatalogEntry(
    type: 'timeline.relational',
    title: l.nodeprogCatalogTimelineRelationalTitle,
    icon: Icons.hub_outlined,
    genre: l.nodeprogCatalogGenreTimeline,
    description: l.nodeprogCatalogTimelineRelationalDescription,
    detail: l.nodeprogCatalogTimelineRelationalDetail,
    inputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  // ---- 取得系 (D-097): リスト/検索/DM/トレンド。
  NodeCatalogEntry(
    type: 'tl.list',
    title: l.nodeprogCatalogTlListTitle,
    icon: Icons.list_alt_outlined,
    genre: l.nodeprogCatalogGenreFetch,
    description: l.nodeprogCatalogTlListDescription,
    inputs: [
      NodePort(label: 'リスト', value: '', dataType: '設定'),
      NodePort(label: 'アカウント', value: '', dataType: '設定'),
    ],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  NodeCatalogEntry(
    type: 'tl.search',
    title: l.nodeprogCatalogTlSearchTitle,
    icon: Icons.search,
    genre: l.nodeprogCatalogGenreFetch,
    description: l.nodeprogCatalogTlSearchDescription,
    inputs: [
      NodePort(label: '検索ワード', value: '', dataType: '設定'),
      NodePort(label: 'アカウント', value: '', dataType: '設定'),
    ],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  NodeCatalogEntry(
    type: 'tl.dm',
    title: l.nodeprogCatalogTlDmTitle,
    icon: Icons.mail_outline,
    genre: l.nodeprogCatalogGenreFetch,
    description: l.nodeprogCatalogTlDmDescription,
    inputs: [
      NodePort(label: '相手', value: '', dataType: '設定'),
      NodePort(label: 'アカウント', value: '', dataType: '設定'),
    ],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  NodeCatalogEntry(
    type: 'trend.tags',
    title: l.nodeprogCatalogTrendTagsTitle,
    icon: Icons.trending_up,
    genre: l.nodeprogCatalogGenreFetch,
    description: l.nodeprogCatalogTrendTagsDescription,
    outputs: [NodePort(label: 'タグ', dataType: 'テキスト配列')],
  ),
  // トレンド検索結果取得 (D-106): トレンド上位タグを検索して投稿リストに。
  NodeCatalogEntry(
    type: 'tl.feed',
    title: l.nodeprogCatalogTlFeedTitle,
    icon: Icons.rss_feed,
    genre: l.nodeprogCatalogGenreFetch,
    description: l.nodeprogCatalogTlFeedDescription,
    detail: l.nodeprogCatalogTlFeedDetail,
    inputs: [
      NodePort(label: 'フィード', value: '', dataType: '設定'),
      NodePort(label: 'アカウント', value: '', dataType: '設定'),
    ],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  // RASQ リスト (D-346): SNS を跨いだ人のリスト(Central)。リスト内の人の情報を取れるリストだけ選べる。
  NodeCatalogEntry(
    type: 'tl.rasqlist',
    title: l.nodeprogCatalogTlRasqlistTitle,
    icon: Icons.people_alt_outlined,
    genre: l.nodeprogCatalogGenreFetch,
    description: l.nodeprogCatalogTlRasqlistDescription,
    detail: l.nodeprogCatalogTlRasqlistDetail,
    inputs: [NodePort(label: 'リスト', value: '', dataType: '設定')],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  NodeCatalogEntry(
    type: 'trend.posts',
    title: l.nodeprogCatalogTrendPostsTitle,
    icon: Icons.travel_explore,
    genre: l.nodeprogCatalogGenreFetch,
    description: l.nodeprogCatalogTrendPostsDescription,
    inputs: [
      NodePort(label: 'タグ数', value: '3', dataType: '設定'),
      NodePort(label: 'アカウント', value: '', dataType: '設定'),
    ],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  // ポスト先 (D-106/D-116): 投稿コンポーザーのスコープ専用。下書き内容で
  // 条件を評価し、成立したポスト先が投稿先のサジェストになる。
  NodeCatalogEntry(
    type: 'composer.target',
    title: l.nodeprogCatalogComposerTargetTitle,
    icon: Icons.send_outlined,
    genre: l.nodeprogCatalogGenreComposer,
    description: l.nodeprogCatalogComposerTargetDescription,
    detail: l.nodeprogCatalogComposerTargetDetail,
    inputs: [NodePort(label: 'アカウント', value: '', dataType: '設定')],
    hasCondOut: true,
  ),
  // 代わりのフォーマットで投稿 (D-126): 絞り込みで投稿が無くなった(下書きが
  // 条件に合わなかった)場合のバイパス — 直前の比較を Not で受けて、代替
  // フォーマットでこのアカウントに投稿する。
  NodeCatalogEntry(
    type: 'composer.fallback',
    title: l.nodeprogCatalogComposerFallbackTitle,
    icon: Icons.alt_route,
    genre: l.nodeprogCatalogGenreComposer,
    description: l.nodeprogCatalogComposerFallbackDescription,
    detail: l.nodeprogCatalogComposerFallbackDetail,
    inputs: [
      NodePort(label: 'アカウント', value: '', dataType: '設定'),
      NodePort(label: 'フォーマット', value: '注釈を付ける', dataType: '設定', options: ['注釈を付ける', 'フォロワー限定', '連合なし']),
      NodePort(label: '注釈', value: '', dataType: '設定'),
    ],
    hasCondOut: true,
  ),
  // 連動の絞り込み (D-131: 検討メモの F_target): 連動投稿だけに掛かる関門。
  // 下の条件が成立しないと、このアカウントへの連動投稿は送られない
  // (サジェストのポスト先判定には影響しない)。
  NodeCatalogEntry(
    type: 'composer.linkgate',
    title: l.nodeprogCatalogComposerLinkgateTitle,
    icon: Icons.fork_right,
    genre: l.nodeprogCatalogGenreComposer,
    description: l.nodeprogCatalogComposerLinkgateDescription,
    detail: l.nodeprogCatalogComposerLinkgateDetail,
    inputs: [NodePort(label: 'アカウント', value: '', dataType: '設定')],
    hasCondOut: true,
  ),
  // 投稿加工(正規表現, D-130): 送信時に本文へ正規表現の置換をかける。
  // アカウント空 = すべての投稿先に適用。コンポーザースコープ専用。
  NodeCatalogEntry(
    type: 'composer.regex',
    title: l.nodeprogCatalogComposerRegexTitle,
    icon: Icons.find_replace,
    genre: l.nodeprogCatalogGenreComposer,
    description: l.nodeprogCatalogComposerRegexDescription,
    detail: l.nodeprogCatalogComposerRegexDetail,
    inputs: [
      NodePort(label: 'アカウント', value: '', dataType: '設定'),
      NodePort(label: 'パターン', value: '', dataType: '設定'),
      NodePort(label: '置換', value: '', dataType: '設定'),
    ],
  ),
  NodeCatalogEntry(
    type: 'tl.myreactions',
    title: l.nodeprogCatalogTlMyreactionsTitle,
    icon: Icons.favorite_border,
    genre: l.nodeprogCatalogGenreFetch,
    description: l.nodeprogCatalogTlMyreactionsDescription,
    inputs: [NodePort(label: 'アカウント', value: '', dataType: '設定')],
    outputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
  ),
  // トレンド枠 (D-113): トレンドホームの「トレンド」一覧の終端。繋いだ
  // テキスト配列(トレンド取得/読み出し等)がそのまま一覧になる。
  NodeCatalogEntry(
    type: 'trend.frame',
    title: l.nodeprogCatalogTrendFrameTitle,
    icon: Icons.tag,
    genre: l.nodeprogCatalogGenreTimeline,
    description: l.nodeprogCatalogTrendFrameDescription,
    inputs: [NodePort(label: 'タグ', dataType: 'テキスト配列')],
  ),
  // ---- 生成系 ML (D-097): 類似度/キーワード一致 + 演算子条件。
  NodeCatalogEntry(
    type: 'ml.similar',
    title: l.nodeprogCatalogMlSimilarTitle,
    icon: Icons.auto_awesome_outlined,
    genre: 'ML',
    description: l.nodeprogCatalogMlSimilarDescription,
    detail: l.nodeprogCatalogMlSimilarDetail,
    inputs: [
      NodePort(label: '基準', value: '', dataType: 'テキスト'),
      NodePort(label: '基準リスト', dataType: 'テキスト配列'),
      // 基準ベクトル (D-104): SigLIP 埋め込み/保存済みプロファイルを基準に。
      NodePort(label: '基準ベクトル', dataType: 'ベクトル'),
    ],
    outputs: [NodePort(label: '類似度', dataType: '数値')],
  ),
  // ---- 結果ノード + storage.safe (D-104)。
  NodeCatalogEntry(
    type: 'ml.gliner',
    title: l.nodeprogCatalogMlGlinerTitle,
    icon: Icons.sell_outlined,
    genre: 'ML',
    description: l.nodeprogCatalogMlGlinerDescription,
    inputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
    outputs: [NodePort(label: '特徴語', dataType: 'テキスト配列')],
  ),
  NodeCatalogEntry(
    type: 'ml.siglip',
    title: l.nodeprogCatalogMlSiglipTitle,
    icon: Icons.grain,
    genre: 'ML',
    description: l.nodeprogCatalogMlSiglipDescription,
    detail: l.nodeprogCatalogMlSiglipDetail,
    inputs: [NodePort(label: '投稿リスト', dataType: '投稿リスト')],
    outputs: [NodePort(label: '埋め込み', dataType: 'ベクトル')],
  ),
  NodeCatalogEntry(
    type: 'storage.save',
    title: l.nodeprogCatalogStorageSaveTitle,
    icon: Icons.save_outlined,
    genre: l.nodeprogCatalogGenreStorage,
    description: l.nodeprogCatalogStorageSaveDescription,
    detail: l.nodeprogCatalogStorageSaveDetail,
    inputs: [
      NodePort(label: 'スロット', value: '', dataType: '設定'),
      NodePort(label: 'テキスト配列', dataType: 'テキスト配列'),
      NodePort(label: 'ベクトル', dataType: 'ベクトル'),
    ],
  ),
  NodeCatalogEntry(
    type: 'storage.load',
    title: l.nodeprogCatalogStorageLoadTitle,
    icon: Icons.file_open_outlined,
    genre: l.nodeprogCatalogGenreStorage,
    description: l.nodeprogCatalogStorageLoadDescription,
    inputs: [NodePort(label: 'スロット', value: '', dataType: '設定')],
    outputs: [
      NodePort(label: 'テキスト配列', dataType: 'テキスト配列'),
      NodePort(label: 'ベクトル', dataType: 'ベクトル'),
    ],
  ),
  NodeCatalogEntry(
    type: 'ml.keyword',
    title: l.nodeprogCatalogMlKeywordTitle,
    icon: Icons.label_important_outline,
    genre: 'ML',
    description: l.nodeprogCatalogMlKeywordDescription,
    inputs: [
      NodePort(label: 'キーワード', value: '', dataType: 'テキスト'),
      NodePort(label: 'キーワードリスト', dataType: 'テキスト配列'),
    ],
    outputs: [NodePort(label: '一致度', dataType: '数値')],
  ),
  NodeCatalogEntry(
    type: 'ml.tendency',
    title: l.nodeprogCatalogMlTendencyTitle,
    icon: Icons.tune,
    genre: 'ML',
    description: l.nodeprogCatalogMlTendencyDescription,
    detail: l.nodeprogCatalogMlTendencyDetail,
    inputs: [
      NodePort(label: '投稿リスト', dataType: '投稿リスト'),
      NodePort(label: 'プロファイル', value: 'trend.profile', dataType: '設定'),
    ],
    outputs: [NodePort(label: '適合度', dataType: '数値')],
  ),
  NodeCatalogEntry(
    type: 'compare',
    title: l.nodeprogCatalogCompareTitle,
    icon: Icons.functions,
    genre: l.nodeprogCatalogGenreCondition,
    description: l.nodeprogCatalogCompareDescription,
    detail: l.nodeprogCatalogCompareDetail,
    inputs: [
      NodePort(label: '値元', dataType: '数値'),
      NodePort(label: '演算', value: '以上', dataType: '設定', options: ['以上', '以下', '等しい']),
      NodePort(label: '値', value: '0.5', dataType: '設定'),
    ],
    hasCondIn: true,
    hasCondOut: true,
  ),
];

/// いまの表示の言語の [builtinNodeCatalogOf](`BuildContext` の無いところ・テスト用)。
List<NodeCatalogEntry> get builtinNodeCatalog => builtinNodeCatalogOf(appL10n);

/// 保存済みノードをカタログの最新形に追従させる (D-113)。追加された入力
/// (「アカウント」等)や選択肢(リスト名/アカウント一覧)を既存グラフにも
/// 反映する — 既存の設定値はラベルで引き継ぐ。カタログに無い type
/// (削除された関数など)はそのまま。入力はカタログ末尾追加が前提なので
/// エッジのポート番号は保たれる。
NodeGraph upgradeGraphNodes(NodeGraph g, Map<String, NodeCatalogEntry> catalog) {
  GraphNode upgrade(GraphNode n) {
    final e = catalog[n.type];
    if (e == null) return n;
    final inputs = [
      for (final ci in e.inputs)
        NodePort(
          label: ci.label,
          value: n.inputs.where((x) => x.label == ci.label).firstOrNull?.value ?? ci.value,
          dataType: ci.dataType,
          format: ci.format,
          options: ci.options,
        ),
      // タイムラインバンドル (D-840): アカウントの数だけ足した取得の口はそのまま。
      if (n.type == bundleNodeType) ...n.inputs.skip(e.inputs.length),
    ];
    return GraphNode(
      id: n.id,
      type: n.type,
      title: e.title,
      x: n.x,
      y: n.y,
      inputs: inputs,
      outputs: e.outputs,
      hasCondIn: e.hasCondIn,
      hasCondOut: e.hasCondOut,
      condBranches: e.condBranches.isNotEmpty ? e.condBranches : n.condBranches,
    );
  }

  return NodeGraph(nodes: [for (final n in g.nodes) upgrade(n)], edges: g.edges);
}

/// 総合(バンドル)スコープの自動構成 (D-114): 各アカウントの
/// タイムライン取得 → マージ(3 口を段組み)→ タイムライン。
NodeGraph buildBundleGraph(List<String> accountLabels) {
  GraphNode inst(String type, String id, Offset at, {Map<String, String> values = const {}}) {
    final e = builtinNodeCatalog.firstWhere((x) => x.type == type);
    final n = e.instantiate(id, at);
    return n.copyWith(inputs: [
      for (final p in n.inputs) values.containsKey(p.label) ? p.copyWith(value: values[p.label]) : p,
    ]);
  }

  final nodes = <GraphNode>[];
  final edges = <GraphEdge>[];
  for (var i = 0; i < accountLabels.length; i++) {
    nodes.add(inst('tl.source', 's$i', Offset(24, 40 + i * 170), values: {'TL': 'home', 'アカウント': accountLabels[i]}));
  }
  // マージ段組み: 最初の段は取得×3、以降は前段のマージ + 取得×2。
  var mergeIndex = 0;
  String? currentOut; // 直近の出力ノード id
  var consumed = 0;
  if (accountLabels.length == 1) {
    currentOut = 's0';
    consumed = 1;
  }
  while (consumed < accountLabels.length) {
    final id = 'm$mergeIndex';
    nodes.add(inst('merge', id, Offset(260.0 + mergeIndex * 40, 120.0 + mergeIndex * 150)));
    var port = 0;
    if (currentOut != null) {
      edges.add(GraphEdge(from: currentOut, fromPort: 0, to: id, toPort: port++));
    }
    while (port < 3 && consumed < accountLabels.length) {
      edges.add(GraphEdge(from: 's$consumed', fromPort: 0, to: id, toPort: port++));
      consumed++;
    }
    currentOut = id;
    mergeIndex++;
  }
  nodes.add(builtinNodeCatalog.firstWhere((x) => x.type == 'timeline').instantiate('t0', Offset(520.0 + mergeIndex * 20, 160)));
  if (currentOut != null) edges.add(GraphEdge(from: currentOut, fromPort: 0, to: 't0', toPort: 0));
  return NodeGraph(nodes: nodes, edges: edges);
}

/// タイムラインバンドルのノードの type (D-840)。
const bundleNodeType = 'tl.bundle';

/// タイムラインバンドルのハブ [hub] が持つ取得ノードか(id が `<ハブ>.a<番号>`)。
bool isBundleMemberOf(GraphNode hub, String id) => id.startsWith('${hub.id}.a') && int.tryParse(id.substring(hub.id.length + 2)) != null;

/// アカウントごとの取得ノードの縦の間隔。
const _bundleRowGap = 110.0;

/// バンドルの 1 アカウント (D-981): 表記(`@handle@instance`)と、そのアカウントの SNS が持つ TL((id, 名前))。
/// [timelines] が null = 分からない(前と同じく、ハブの TL 種別をそのまま使う)。
@immutable
class BundleAccount {
  const BundleAccount(this.account, {this.timelines});
  final String account;
  final List<(String, String)>? timelines;

  @override
  bool operator ==(Object other) =>
      other is BundleAccount && other.account == account && listEquals(other.timelines, timelines);
  @override
  int get hashCode => Object.hash(account, timelines == null ? null : Object.hashAll(timelines!));
}

/// TL 種別の別名 (D-981)。SNS ごとに id / 名前が違う TL(Mastodon の `federated` = 連合 など)を、ハブの TL 種別に寄せる。
const bundleTlAliases = <String, List<String>>{
  'home': ['home', 'following', 'ホーム', 'フォロー中', 'タイムライン', 'timeline'],
  'local': ['local', 'ローカル', 'server', 'サーバー', 'instance'],
  'social': ['social', 'ソーシャル', 'hybrid'],
  'global': ['global', 'グローバル', 'federated', '連合', 'public', 'fediverse'],
};

/// 同じ TL とみなす近さ(アクションバーのスロットの既定 0.85 と同じ)。
const bundleTlThreshold = 0.85;

/// ハブの TL 種別 [tl] に、[timelines] のどれがいちばん近いか(id と近さ)。どれも [bundleTlThreshold] に届かなければ null
/// = **そのアカウントはこのハブに入れない**(前は種別をそのまま渡し、その TL の無い SNS で関係ない TL が混ざっていた)。
({String id, double score})? matchBundleTl(String tl, List<(String, String)> timelines) {
  final wants = {tl, ...?bundleTlAliases[tl]};
  ({String id, double score})? best;
  for (final (id, label) in timelines) {
    final tags = {id, label, ...?bundleTlAliases[id]};
    var score = 0.0;
    for (final w in wants) {
      for (final t in tags) {
        final x = tagSimilarity(w, t);
        if (x > score) score = x;
      }
    }
    if (best == null || score > best.score) best = (id: id, score: score);
  }
  return best == null || best.score < bundleTlThreshold ? null : best;
}

/// ハブの TL 種別 [tl] に入るアカウントと、それぞれの TL の id(入らないアカウントは除く。順は [accounts] のまま)。
List<(String, String)> bundleMembersFor(String tl, List<BundleAccount> accounts) => [
      for (final a in accounts)
        if (a.timelines == null)
          (a.account, tl)
        else if (matchBundleTl(tl, a.timelines!) case final m?)
          (a.account, m.id),
    ];

/// タイムラインバンドルのハブ (D-840) ごとに、アカウントごとの取得ノードを [accounts] で**並べ直す**:
/// 前の取得ノードとその辺を外し、ハブの左にアカウントの順で縦に並べてハブの口 1, 2, … につなぐ。
/// D-981: アカウントごとの TL は、ハブの TL 種別にいちばん近いそのアカウントの TL(アクションバーのスロットと同じタグの近さ)。
/// 近い TL の無いアカウントは入れない。アカウントが増えても減っても同じ形になる。並びが変わらなければ
/// [g] をそのまま返す(呼ぶ側は `identical` で保存の要否を見る)。並べた結果が左にはみ出したら、全体を右へずらす。
NodeGraph relayoutBundleNodes(NodeGraph g, List<BundleAccount> accounts) {
  final hubs = [for (final n in g.nodes) if (n.type == bundleNodeType) n];
  if (hubs.isEmpty) return g;
  String input(GraphNode n, String label) => n.inputs.where((p) => p.label == label).firstOrNull?.value?.trim() ?? '';
  String tlOf(GraphNode hub) => input(hub, 'TL').isEmpty ? 'home' : input(hub, 'TL');
  // 変わらないか: 各ハブの取得ノードが、アカウントの順・TL・つなぎ先の口まで同じ。
  bool settled(GraphNode hub) {
    final want = bundleMembersFor(tlOf(hub), accounts);
    final members = [for (final n in g.nodes) if (isBundleMemberOf(hub, n.id)) n];
    if (members.length != want.length || hub.inputs.length != want.length + 1) return false;
    for (var j = 0; j < want.length; j++) {
      final m = members.where((n) => n.id == '${hub.id}.a$j').firstOrNull;
      if (m == null || m.type != 'tl.source' || input(m, 'アカウント') != want[j].$1 || input(m, 'TL') != want[j].$2) return false;
      if (!g.edges.any((e) => e.from == m.id && e.to == hub.id && e.toPort == j + 1 && !e.cond && !e.toIcon)) return false;
    }
    return true;
  }

  if (hubs.every(settled)) return g;
  final source = builtinNodeCatalog.firstWhere((x) => x.type == 'tl.source');
  var nodes = [for (final n in g.nodes) if (!hubs.any((h) => isBundleMemberOf(h, n.id))) n];
  final keptIds = {for (final n in nodes) n.id};
  final edges = [for (final e in g.edges) if (keptIds.contains(e.from) && keptIds.contains(e.to) && !(hubs.any((h) => h.id == e.to) && !e.cond && !e.toIcon && e.toPort > 0)) e];
  for (final hub in hubs) {
    final want = bundleMembersFor(tlOf(hub), accounts);
    final top = hub.y - (want.length - 1) * _bundleRowGap / 2;
    for (var j = 0; j < want.length; j++) {
      final n = source.instantiate('${hub.id}.a$j', Offset(hub.x - 230, top + j * _bundleRowGap));
      nodes.add(n.copyWith(inputs: [
        for (final p in n.inputs)
          switch (p.label) {
            'TL' => p.copyWith(value: want[j].$2),
            'アカウント' => p.copyWith(value: want[j].$1),
            _ => p,
          },
      ]));
      edges.add(GraphEdge(from: '${hub.id}.a$j', fromPort: 0, to: hub.id, toPort: j + 1));
    }
    final ports = [hub.inputs.first, for (var j = 0; j < want.length; j++) const NodePort(label: '投稿リスト', dataType: '投稿リスト')];
    nodes = [for (final n in nodes) n.id == hub.id ? n.copyWith(inputs: ports) : n];
  }
  // 左へはみ出したら、全体を右へ(キャンバスの左上は 24)。
  final minX = nodes.map((n) => n.x).reduce((a, b) => a < b ? a : b);
  if (minX < 24) nodes = [for (final n in nodes) n.copyWith(x: n.x + (24 - minX))];
  return NodeGraph(nodes: nodes, edges: edges);
}

/// ユーザーが編集済みの総合グラフへ新アカウントの取得ノードを差し込む
/// (D-114)。終端タイムラインの 1 段前がマージで空き口があればそこへ。
/// 差し込めない形(マージ以外/満杯)は null — 手動に任せる。
NodeGraph? insertAccountIntoBundleGraph(NodeGraph g, String accountLabel) {
  final byId = {for (final n in g.nodes) n.id: n};
  for (final t in g.nodes.where((n) => n.type == 'timeline')) {
    final edge = g.edges.where((e) => !e.cond && !e.toIcon && e.to == t.id && e.toPort == 0).firstOrNull;
    final up = edge == null ? null : byId[edge.from];
    if (up == null || up.type != 'merge') continue;
    final used = {for (final e in g.edges) if (!e.cond && !e.toIcon && e.to == up.id) e.toPort};
    final free = [0, 1, 2].where((p) => !used.contains(p)).firstOrNull;
    if (free == null) continue;
    var seq = 0;
    for (final n in g.nodes) {
      final m = RegExp(r'^n?s?(\d+)$').firstMatch(n.id);
      if (m != null) seq = seq < int.parse(m.group(1)!) ? int.parse(m.group(1)!) : seq;
    }
    final src = builtinNodeCatalog.firstWhere((x) => x.type == 'tl.source').instantiate('s${seq + 1}', Offset(up.x - 230, up.y + 120));
    final withValues = src.copyWith(inputs: [
      for (final p in src.inputs)
        switch (p.label) {
          'TL' => p.copyWith(value: 'home'),
          'アカウント' => p.copyWith(value: accountLabel),
          _ => p,
        },
    ]);
    return NodeGraph(nodes: [...g.nodes, withValues], edges: [...g.edges, GraphEdge(from: withValues.id, fromPort: 0, to: up.id, toPort: free)]);
  }
  return null;
}

/// 整理整頓 (D-235): データの流れ(出力 → 入力、クロック → アイコン)で層(左から右)を決め、層の中は
/// 縦に等間隔で並べる。条件ノード(条件接続でぶら下がるもの)は親の下に置く。座標以外は変えない。
NodeGraph tidyGraph(NodeGraph g, {double gapX = 60, double gapY = 24}) {
  if (g.nodes.isEmpty) return g;
  final byId = {for (final n in g.nodes) n.id: n};
  // 条件の子(cond で親に付くノード)は層の計算から外し、親の下に置く。
  final condChildren = <String, List<String>>{};
  final isCondChild = <String>{};
  for (final e in g.edges) {
    if (e.cond && byId.containsKey(e.from) && byId.containsKey(e.to)) {
      condChildren.putIfAbsent(e.from, () => []).add(e.to);
      isCondChild.add(e.to);
    }
  }
  final data = [for (final e in g.edges) if (!e.cond && byId.containsKey(e.from) && byId.containsKey(e.to)) e];
  // 層 = 最長経路(入ってくる辺の層 + 1)。循環は無視。
  final layer = <String, int>{};
  int depthOf(String id, Set<String> seen) {
    final cached = layer[id];
    if (cached != null) return cached;
    if (!seen.add(id)) return 0;
    var d = 0;
    for (final e in data) {
      if (e.to == id && !isCondChild.contains(e.from)) {
        final up = depthOf(e.from, seen) + 1;
        if (up > d) d = up;
      }
    }
    layer[id] = d;
    return d;
  }
  for (final n in g.nodes) {
    if (!isCondChild.contains(n.id)) depthOf(n.id, {});
  }
  final columns = <int, List<GraphNode>>{};
  for (final n in g.nodes) {
    if (isCondChild.contains(n.id)) continue;
    columns.putIfAbsent(layer[n.id] ?? 0, () => []).add(n);
  }
  final placed = <String, GraphNode>{};
  final cols = columns.keys.toList()..sort();
  var x = 0.0;
  for (final c in cols) {
    final list = columns[c]!..sort((a, b) => a.y.compareTo(b.y));
    var y = 0.0;
    for (final n in list) {
      placed[n.id] = n.copyWith(x: x, y: y);
      y += _tidyHeight(n) + gapY;
      // 条件の子を下に(深さ優先で縦に積む)。
      final stack = [...(condChildren[n.id] ?? const <String>[])];
      while (stack.isNotEmpty) {
        final cid = stack.removeAt(0);
        final child = byId[cid];
        if (child == null || placed.containsKey(cid)) continue;
        placed[cid] = child.copyWith(x: x, y: y);
        y += _tidyHeight(child) + gapY;
        stack.insertAll(0, condChildren[cid] ?? const <String>[]);
      }
    }
    x += 190 + gapX;
  }
  return NodeGraph(nodes: [for (final n in g.nodes) placed[n.id] ?? n], edges: g.edges);
}

double _tidyHeight(GraphNode n) {
  final inputsBlock = n.inputs.isEmpty ? 0.0 : 18 + n.inputs.length * 26;
  final outputsBlock = n.outputs.isEmpty ? 0.0 : 18 + n.outputs.length * 26;
  return (n.hasCondIn ? 14 : 0) + 34 + inputsBlock + outputsBlock + (n.condOutCount > 0 ? 14 : 6);
}
