import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rrl_core/rrl_core.dart';

import 'host.dart';

/// Builds one L2 Standard Component from resolved props.
///
/// [props] are the node's `p` with every Bind already resolved; [children]
/// are the node's rendered children (may be empty — most L2 nodes are
/// Props-only per D-002).
typedef RrlComponentBuilder = Widget Function(RrlL2Context ctx);

/// What an L2 builder gets to work with.
class RrlL2Context {
  RrlL2Context({
    required this.node,
    required this.props,
    required this.children,
    required this.host,
    required this.scope,
    required this.renderChild,
  });

  final RrlNode node;
  final Map<String, Object?> props;
  final List<Widget> children;
  final RrlHost host;
  final RrlScope scope;

  /// Renders an arbitrary child node in this scope (used by composite
  /// builders that pick specific children for their slots).
  final Widget Function(RrlNode) renderChild;

  void emit(String kind, [Map<String, Object?> payload = const {}]) => host.emit(node, scope, kind, payload);

  VoidCallback? tapHandler(String kind) => node.on.containsKey(kind) ? () => emit(kind) : null;
}

/// Host icon registry (plugin icon names → Material glyphs, D-017: bundled
/// defaults; the RASQ icon font replaces this later).
IconData rrlIconFor(String? name, [IconData fallback = Icons.circle_outlined]) => _icons[name] ?? fallback;

const _icons = <String, IconData>{
  'subdirectory_arrow_left': Icons.subdirectory_arrow_left,
  'repeat': Icons.repeat,
  'repeat_on': Icons.repeat_on,
  'add_reaction_outlined': Icons.add_reaction_outlined,
  'add_reaction': Icons.add_reaction,
  'star_border': Icons.star_border,
  'star': Icons.star,
  'favorite_border': Icons.favorite_border,
  'favorite': Icons.favorite,
  'ios_share': Icons.ios_share,
  'bookmark_border': Icons.bookmark_border,
  'bookmark': Icons.bookmark,
  'link': Icons.link,
  'search': Icons.search,
  'settings': Icons.settings_outlined,
};

// ---- prop coercion helpers (wire JSON → typed props) -----------------------

String rrlString(Object? v, [String fallback = '']) => v?.toString() ?? fallback;

Uri? rrlUri(Object? v) => v == null ? null : Uri.tryParse(v.toString());

DateTime rrlTime(Object? v) => switch (v) {
      DateTime d => d,
      int ms => DateTime.fromMillisecondsSinceEpoch(ms),
      String s => DateTime.tryParse(s) ?? DateTime.fromMillisecondsSinceEpoch(0),
      _ => DateTime.fromMillisecondsSinceEpoch(0),
    };

bool rrlTruthy(Object? v) => switch (v) {
      null => false,
      bool b => b,
      num n => n != 0,
      String s => s.isNotEmpty,
      List l => l.isNotEmpty,
      Map m => m.isNotEmpty,
      _ => true,
    };

Map<String, Object?> rrlMap(Object? v) => v is Map ? v.cast<String, Object?>() : const {};

List<Object?> rrlList(Object? v) => v is List ? v : const [];

/// `{displayName, handle, avatarUrl, kind?, instance?, id?, verification?}` →
/// [UserSummary]. SNS adapters ship real models; over the wire we get maps.
UserSummary rrlUser(Object? v) {
  final m = rrlMap(v);
  final kind = SnsKind.values.asNameMap()[rrlString(m['kind'])] ?? SnsKind.other;
  return UserSummary(
    id: rrlString(m['id'], rrlString(m['handle'], '?')),
    account: AccountId(kind: kind, instance: rrlString(m['instance'], '-'), handle: rrlString(m['handle'], '?')),
    displayName: rrlString(m['displayName'], rrlString(m['handle'], '?')),
    avatarUrl: rrlUri(m['avatarUrl']),
    verification: UserVerification.values.asNameMap()[rrlString(m['verification'])] ?? UserVerification.none,
  );
}

MediaItem rrlMediaItem(Object? v) {
  final m = rrlMap(v);
  return MediaItem(
    id: rrlString(m['id'], rrlString(m['url'])),
    type: MediaType.values.asNameMap()[rrlString(m['type'])] ?? MediaType.image,
    url: rrlUri(m['url']) ?? Uri.parse('about:blank'),
    thumbnailUrl: rrlUri(m['thumbnailUrl']),
    alt: m['alt'] as String?,
    sensitive: rrlTruthy(m['sensitive']),
    fileName: m['fileName'] as String?,
    mimeType: m['mimeType'] as String?,
  );
}

Poll rrlPoll(Object? v) {
  final m = rrlMap(v);
  return Poll(
    options: [
      for (final o in rrlList(m['options']))
        PollOption(text: rrlString(rrlMap(o)['text']), votes: (rrlMap(o)['votes'] as num?)?.toInt() ?? 0),
    ],
    multiple: rrlTruthy(m['multiple']),
    expiresAt: m['expiresAt'] == null ? null : rrlTime(m['expiresAt']),
    // `$.post.poll` をそのまま渡すと投票ワイヤの `voted`(番号の並び)で来る。
    votedIndices: {for (final i in rrlList(m['votedIndices'] ?? (m['voted'] is List ? m['voted'] : null))) if (i is num) i.toInt()},
    canVote: m['canVote'] != false,
    countsHidden: m['countsHidden'] == true,
  );
}

/// The default L2 registry: type name → host implementation in `rasq_design`.
/// Hosts can override / extend via `RrlHost.components`. Types without an
/// entry render as an inline "unsupported" box (never a crash).
abstract final class RrlComponentRegistry {
  static final Map<String, RrlComponentBuilder> standard = {
    'Avatar': (ctx) {
      final user = rrlUser(ctx.props['user']);
      return RasqAvatar(imageUrl: user.avatarUrl, fallbackLabel: user.displayName, onTap: ctx.tapHandler('tap'));
    },
    'Badge': (ctx) => RasqBadge(count: (ctx.props['count'] as num?)?.toInt(), dot: rrlTruthy(ctx.props['dot'])),
    // `source` = raw string (host parses MFM/plain) OR a structured RSL span
    // array (rsl-span.schema.json) the plugin pre-parsed.
    'RichText': (ctx) {
      final source = ctx.props['source'];
      final spans = source is List ? rslSpansFromJson(source) : ctx.host.parseRsl(rrlString(source));
      final text = RasqRichText(spans, style: RasqTypography.body);
      // 余白 (D-372): 文書ページの段落。`pad` = 左右の余白(上下はその 1/4)。
      final pad = (ctx.props['pad'] as num?)?.toDouble();
      return pad == null ? text : Padding(padding: EdgeInsets.symmetric(horizontal: pad, vertical: pad / 4), child: text);
    },
    'Timestamp': (ctx) => RasqTimestamp(rrlTime(ctx.props['time'])),
    'Button': (ctx) => FilledButton(onPressed: ctx.tapHandler('tap'), child: Text(rrlString(ctx.props['label']))),
    // 入力欄(ページ型のカスタムプラグイン、rasq-client D-357)。`change {text}`(打つたび)/ `submit {text}`(送信)。
    // 値は手元が持ち、`p.value` が変わったときだけ書き戻す(打っている途中の再描画で消えない)。
    // `label` = 欄の名前 / `allowEmpty` = 空でも送れる / `pad` = 左右の余白(上下はその 1/4)(設定ページの文字の欄、D-482)。
    'Input': (ctx) {
      final input = _RrlInput(
          key: ValueKey('rrl.input.${ctx.node.k ?? ''}'),
          hint: ctx.props['hint'] == null ? null : rrlString(ctx.props['hint']),
          label: ctx.props['label'] == null ? null : rrlString(ctx.props['label']),
          allowEmpty: rrlTruthy(ctx.props['allowEmpty']),
          value: ctx.props['value'] == null ? '' : rrlString(ctx.props['value']),
          multiline: rrlTruthy(ctx.props['multiline']),
          maxLength: (ctx.props['maxLength'] as num?)?.toInt(),
          submitLabel: ctx.props['submitLabel'] == null ? null : rrlString(ctx.props['submitLabel']),
          clearOnSubmit: ctx.props['clearOnSubmit'] != false,
          onChanged: ctx.node.on.containsKey('change') ? (t) => ctx.emit('change', {'text': t}) : null,
          onSubmit: ctx.node.on.containsKey('submit') ? (t) => ctx.emit('submit', {'text': t}) : null,
        );
      final pad = (ctx.props['pad'] as num?)?.toDouble();
      return pad == null ? input : Padding(padding: EdgeInsets.symmetric(horizontal: pad, vertical: pad / 4), child: input);
    },
    'ActionButton': (ctx) => RasqActionButton.iconCount(
          icon: rrlIconFor(rrlString(ctx.props['icon'])),
          doneIcon: ctx.props['doneIcon'] == null ? null : rrlIconFor(rrlString(ctx.props['doneIcon'])),
          done: rrlTruthy(ctx.props['done']),
          count: (ctx.props['count'] as num?)?.toInt() ?? 0,
          tooltip: ctx.props['label'] as String?,
          onTap: ctx.tapHandler('tap'),
          onLongPress: ctx.node.on.containsKey('longPress') ? () => ctx.emit('longPress') : null,
        ),
    'MediaGrid': (ctx) => RasqMediaGrid(
          items: [for (final m in rrlList(ctx.props['items'])) rrlMediaItem(m)],
          onTapTile: ctx.node.on.containsKey('tap') ? (i) => ctx.emit('tap', {'index': i}) : null,
        ),
    'PollWidget': (ctx) => RasqPollWidget(
          poll: rrlPoll(ctx.props['poll']),
          onVote: ctx.node.on.containsKey('confirm') ? (choices) => ctx.emit('confirm', {'choices': choices.toList()}) : null,
        ),
    'CollapsedPost': (ctx) => RasqCollapsedPost(
          spans: ctx.host.parseRsl(rrlString(ctx.props['source'])),
          onExpand: ctx.tapHandler('tap'),
        ),
    'SectionHeader': (ctx) => RasqSectionHeader(title: rrlString(ctx.props['title'])),
    'ListTile': (ctx) => RasqListTile(
          title: rrlString(ctx.props['title']),
          subtitle: ctx.props['subtitle'] as String?,
          onTap: ctx.tapHandler('tap'),
        ),
    // ---- 設定タイル (D-031: 設定DSL = RRL サブセット) ----------------------
    'SwitchListTile': (ctx) => RasqSwitchListTile(
          title: rrlString(ctx.props['title']),
          subtitle: ctx.props['subtitle'] as String?,
          value: rrlTruthy(ctx.props['value']),
          enabled: ctx.props['enabled'] == null || rrlTruthy(ctx.props['enabled']),
          onChanged: ctx.node.on.containsKey('change') ? (v) => ctx.emit('change', {'value': v}) : null,
        ),
    'RadioListTile': (ctx) => RasqRadioListTile<Object?>(
          title: rrlString(ctx.props['title']),
          subtitle: ctx.props['subtitle'] as String?,
          value: ctx.props['value'],
          groupValue: ctx.props['group'],
          enabled: ctx.props['enabled'] == null || rrlTruthy(ctx.props['enabled']),
          onChanged: ctx.node.on.containsKey('change') ? (v) => ctx.emit('change', {'value': v}) : null,
        ),
    'ValueListTile': (ctx) => RasqValueListTile(
          title: rrlString(ctx.props['title']),
          value: rrlString(ctx.props['value']),
          onTap: ctx.tapHandler('tap'),
        ),
    'WarningListTile': (ctx) => RasqWarningListTile(
          title: rrlString(ctx.props['title']),
          subtitle: ctx.props['subtitle'] as String?,
          onTap: ctx.tapHandler('tap'),
        ),
    // 水色(ℹ️)/ 赤(⚠️)の注意書き (D-362)。`kind` = info | warning、`detail` は開発者モードのときだけ。
    'Notice': (ctx) => RasqNotice(
          text: rrlString(ctx.props['text']),
          title: ctx.props['title'] as String?,
          detail: ctx.props['detail'] as String?,
          kind: ctx.props['kind'] == 'warning' ? RasqNoticeKind.warning : RasqNoticeKind.info,
        ),
    'DestructiveListTile': (ctx) => RasqDestructiveListTile(title: rrlString(ctx.props['title']), onTap: ctx.tapHandler('tap')),
    'SliderListTile': (ctx) => _OptimisticSlider(
          key: ValueKey('rrl.slider.${ctx.node.k ?? ctx.node.hashCode}'),
          title: rrlString(ctx.props['title']),
          subtitle: ctx.props['subtitle'] as String?,
          value: (ctx.props['value'] as num?)?.toDouble() ?? 0,
          min: (ctx.props['min'] as num?)?.toDouble() ?? 0,
          max: (ctx.props['max'] as num?)?.toDouble() ?? 100,
          divisions: (ctx.props['divisions'] as num?)?.toInt(),
          unit: ctx.props['unit'] as String?,
          onChanged: ctx.node.on.containsKey('change') ? (v) => ctx.emit('change', {'value': v}) : null,
        ),
    'RangeSliderListTile': (ctx) {
      final start = (ctx.props['start'] as num?)?.toDouble() ?? 0;
      final end = (ctx.props['end'] as num?)?.toDouble() ?? 0;
      final unit = ctx.props['unit'] as String? ?? '';
      return RasqRangeSliderListTile(
        title: rrlString(ctx.props['title']),
        subtitle: ctx.props['subtitle'] as String?,
        values: RangeValues(start, end),
        min: (ctx.props['min'] as num?)?.toDouble() ?? 0,
        max: (ctx.props['max'] as num?)?.toDouble() ?? 100,
        divisions: (ctx.props['divisions'] as num?)?.toInt(),
        valueLabel: rasqDesignL10n.designRrlRange(start.round(), end.round(), unit),
        onChanged: ctx.node.on.containsKey('change') ? (v) => ctx.emit('change', {'value': {'start': v.start, 'end': v.end}}) : null,
      );
    },
    'UserRow': (ctx) => RasqUserRow(user: rrlUser(ctx.props['user']), onTap: ctx.tapHandler('tap')),
    'ActionBar': _actionBar,
    'PostTile': _postTile,
  };

  /// `p.actions` = list of descriptor maps, `p.states` = `{actionId: {done,
  /// count, enabled, iconUrl}}` (both usually Binds into host data).
  static Widget _actionBar(RrlL2Context ctx) {
    final states = rrlMap(ctx.props['states']);
    final items = <RasqActionBarItem>[];
    for (final raw in rrlList(ctx.props['actions'])) {
      final a = rrlMap(raw);
      final id = rrlString(a['id']);
      final st = rrlMap(states[id]);
      items.add(RasqActionBarItem(
        id: id,
        label: rrlString(a['label'], id),
        icon: rrlIconFor(a['icon'] as String?),
        doneIcon: a['doneIcon'] == null ? null : rrlIconFor(a['doneIcon'] as String?),
        done: rrlTruthy(st['done']),
        count: (st['count'] as num?)?.toInt() ?? (a['count'] as num?)?.toInt(),
        showCount: rrlString(a['countSource'], 'self') != 'none',
        enabled: st['enabled'] == null || rrlTruthy(st['enabled']),
        iconUrl: rrlUri(st['iconUrl']),
        onTap: () => ctx.emit('tap', {'actionId': id}),
        onLongPress: () => ctx.emit('longPress', {'actionId': id}),
      ));
    }
    return RasqActionBar(items: items, trailing: [for (final w in ctx.children) w]);
  }

  /// Composite realize step: maps the PostTile node's children onto
  /// [RasqPostTile]'s slots (D-004/D-005). The tile owns geometry + header,
  /// so header rows / avatars in the RRL tree are absorbed:
  ///
  /// - child with `role: actionBar` → action slot
  /// - `MediaGrid` (or `tag: pic` container) → media slot
  /// - `Avatar` → avatar slot override
  /// - header `Row` (contains `user_name`/`user_handle`/`time` tags) → dropped
  /// - everything else, in order → content slot
  static Widget _postTile(RrlL2Context ctx) {
    final post = rrlMap(ctx.props['post']);
    final author = rrlUser(post['author']);
    Widget? avatar, media, actionBar;
    final content = <Widget>[];
    for (final child in ctx.node.c) {
      if (child.role == 'actionBar' || child.t == 'ActionBar') {
        actionBar = ctx.renderChild(child);
      } else if (child.t == 'MediaGrid' || child.tag == 'pic') {
        media = ctx.renderChild(child);
      } else if (child.t == 'Avatar') {
        avatar = ctx.renderChild(child);
      } else if (child.t == 'Row' && (child.containsTag('user_name') || child.containsTag('user_handle') || child.containsTag('time'))) {
        // Header row — RasqPostTile renders its own header from props.
      } else {
        content.add(ctx.renderChild(child));
      }
    }
    final variant = switch (rrlString(ctx.props['variant'], 'normal')) {
      'embedded' => RasqPostTileVariant.embedded,
      'threadSummary' => RasqPostTileVariant.threadSummary,
      _ => RasqPostTileVariant.normal,
    };
    return RasqPostTile(
      variant: variant,
      author: author,
      createdAt: rrlTime(post['createdAt']),
      avatar: avatar,
      content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: content),
      media: media,
      actionBar: actionBar,
      // 上付きバナー行 (D-085): RT 行と同スタイル。プラグインはアイコン名 +
      // テキストの Props で渡す(完全置き換えタイル側の口)。
      bannerIcon: ctx.props['bannerIcon'] == null ? null : rrlIconFor(ctx.props['bannerIcon'] as String?),
      bannerText: ctx.props['bannerText'] as String?,
      onTap: ctx.tapHandler('tap'),
    );
  }
}

/// スライダーの楽観更新 (D-171): プラグイン / 設定 DSL の `SliderListTile` は props 駆動
/// なので、`change` を出しても相手が `value` を書き戻すまでつまみと数値が動かなかった。
/// ローカルに「いま触っている値」を持ち、props の `value` が変わったらそちらに合わせる。
class _RrlInput extends StatefulWidget {
  const _RrlInput({super.key, this.hint, this.label, required this.value, this.multiline = false, this.maxLength, this.submitLabel, this.clearOnSubmit = true, this.allowEmpty = false, this.onChanged, this.onSubmit});
  final String? hint;

  /// 欄の名前(枠の上に残る。設定ページの「名前」「自己紹介」、D-482)。
  final String? label;

  /// 空のまま送れる(設定ページで項目を消すとき、D-482)。
  final bool allowEmpty;
  final String value;
  final bool multiline;
  final int? maxLength;
  final String? submitLabel;
  final bool clearOnSubmit;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmit;
  @override
  State<_RrlInput> createState() => _RrlInputState();
}

class _RrlInputState extends State<_RrlInput> {
  late final _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_RrlInput old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && widget.value != _controller.text) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text;
    if ((text.trim().isEmpty && !widget.allowEmpty) || widget.onSubmit == null) return;
    widget.onSubmit!(text);
    if (widget.clearOnSubmit) _controller.clear();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _controller,
        minLines: 1,
        maxLines: widget.multiline ? 5 : 1,
        maxLength: widget.maxLength,
        textInputAction: widget.multiline ? TextInputAction.newline : TextInputAction.send,
        decoration: InputDecoration(
          hintText: widget.hint,
          labelText: widget.label,
          isDense: true,
          suffixIcon: widget.onSubmit == null
              ? null
              : (widget.submitLabel == null
                  ? IconButton(icon: const Icon(Icons.send), tooltip: context.designL10n.designRrlSend, onPressed: _submit)
                  : TextButton(onPressed: _submit, child: Text(widget.submitLabel!))),
        ),
        onChanged: widget.onChanged,
        onSubmitted: widget.multiline ? null : (_) => _submit(),
      );
}

class _OptimisticSlider extends StatefulWidget {
  const _OptimisticSlider({super.key, required this.title, this.subtitle, required this.value, required this.min, required this.max, this.divisions, this.unit, this.onChanged});
  final String title;
  final String? subtitle;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String? unit;
  final ValueChanged<double>? onChanged;
  @override
  State<_OptimisticSlider> createState() => _OptimisticSliderState();
}

class _OptimisticSliderState extends State<_OptimisticSlider> {
  late double _value = widget.value;

  @override
  void didUpdateWidget(_OptimisticSlider old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _value = widget.value; // 相手が書き戻した値が優先
  }

  @override
  Widget build(BuildContext context) => RasqSliderListTile(
        title: widget.title,
        subtitle: widget.subtitle,
        value: _value,
        min: widget.min,
        max: widget.max,
        divisions: widget.divisions,
        valueLabel: widget.unit == null ? null : '${_value.round()}${widget.unit}',
        onChanged: widget.onChanged == null
            ? null
            : (v) {
                setState(() => _value = v);
                widget.onChanged!(v);
              },
      );
}
