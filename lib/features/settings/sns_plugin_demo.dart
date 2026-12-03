import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_plugin_api/rasq_plugin_api.dart';
import 'package:rrl_core/rrl_core.dart';
import 'package:rrl_renderer/rrl_renderer.dart';

import '../../app/providers.dart' show pluginRegistryProvider;
import '../../l10n/l10n.dart';
import '../../mock/mock_data.dart';
import '../../shell/column_layout.dart';
import '../../shell/headers.dart';
import '../home/post_row.dart' show PostRow;
import 'settings_dsl.dart';
import 'settings_sections.dart';

typedef _SettingEntry = ({SettingsPageSpec spec, String label});

final snsPluginDemoPreviewsProvider = FutureProvider.autoDispose
    .family<List<SnsPluginDemoPreview>, String?>((ref, pluginId) async {
      final plugins = ref
          .watch(pluginRegistryProvider)
          .plugins
          .where((p) => pluginId == null || p.manifest.id == pluginId)
          .toList();
      final settings = await Future.wait([
        for (final plugin in plugins)
          ref.watch(snsPluginSettingsPagesProvider(plugin.manifest.id).future),
      ]);
      return [
        for (final (index, plugin) in plugins.indexed)
          ..._pluginScenes(plugin, settings[index]),
      ];
    });

List<SnsPluginDemoPreview> _pluginScenes(
  SnsPlugin plugin,
  Map<String, SettingsPageSpec> settings,
) {
  final rootRows = settingsSectionsOf(appL10n)['sns']!.rows;
  final entries = <String, _SettingEntry>{};
  for (final row in rootRows) {
    final area = snsSettingsAreaOf(row.route);
    if (settings[area] case final spec?) {
      entries[spec.area] = (spec: spec, label: row.title);
    }
  }
  for (final spec in settings.values) {
    entries.putIfAbsent(spec.area, () => (spec: spec, label: spec.title));
  }
  final pages = entries.values.toList();
  SnsPluginDemoPreview page(_SnsDemoScene scene, [SettingsPageSpec? spec]) =>
      SnsPluginDemoPreview._(
        plugin.manifest,
        plugin.kind,
        scene,
        pages,
        spec: spec,
      );
  return [
    page(_SnsDemoScene.root),
    for (final entry in pages) page(_SnsDemoScene.settings, entry.spec),
    page(_SnsDemoScene.timeline),
    page(_SnsDemoScene.profile),
  ];
}

enum _SnsDemoScene { root, timeline, profile, settings }

/// Uses the plugin's declarations and sample content without opening a session.
class SnsPluginDemoPreview extends ConsumerWidget {
  const SnsPluginDemoPreview._(
    this.manifest,
    this.kind,
    this._scene,
    this._settings, {
    this.spec,
  });

  final PluginManifest manifest;
  final SnsKind kind;
  final _SnsDemoScene _scene;
  final List<_SettingEntry> _settings;
  final SettingsPageSpec? spec;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final title = switch (_scene) {
      _SnsDemoScene.root => l.settingsSectionsSnsTitle,
      _SnsDemoScene.timeline => l.settingsSectionsSnsTimelineTitle,
      _SnsDemoScene.profile => l.customPluginsProfile,
      _SnsDemoScene.settings => spec!.title,
    };
    final layout = ref.watch(columnLayoutProvider);
    return Scaffold(
      appBar: RasqPageHeader(title: title),
      body: RasqMediaPolicyScope(
        policy: RasqMediaPolicy.localOnly,
        child: ExcludeFocus(
          child: IgnorePointer(
            child: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= RasqSizes.tabletBreakpoint;
                final scene = ListView(
                  key: ValueKey(
                    'snsPluginDemo.${manifest.id}.${_scene.name}${spec == null ? '' : '.${spec!.area}'}',
                  ),
                  children: switch (_scene) {
                    _SnsDemoScene.root => [
                      RasqValueListTile(
                        title: l.settingsLegalVersionTitle,
                        value: manifest.version,
                      ),
                      if (manifest.description case final description?)
                        Padding(
                          padding: const EdgeInsets.all(RasqSpacing.page),
                          child: Text(description),
                        ),
                    ],
                    _SnsDemoScene.settings => [
                      RrlRenderer(
                        node: spec!.root,
                        host: RrlHost(
                          instanceScope:
                              'rasq.demo:${manifest.id}:${spec!.area}',
                          scope: RrlScope({'settings': spec!.defaults}),
                        ),
                      ),
                    ],
                    _ => _samplePosts(),
                  },
                );
                final split = splitColumns(box.maxWidth, layout);
                return Row(
                  key: const ValueKey('snsPluginDemo.columns'),
                  children: [
                    SizedBox(
                      width: wide ? split.small : box.maxWidth / 3,
                      child: ListView(
                        key: ValueKey('snsPluginDemo.${manifest.id}.index'),
                        children: _indexRows(),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    Expanded(child: scene),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _pluginHeader() => RasqSectionHeader(
    title: manifest.name,
    trailing: RasqSnsMark(kind: kind),
  );

  List<Widget> _indexRows() => [
    _pluginHeader(),
    for (final entry in _settings)
      RasqListTile(
        title: entry.label,
        trailing: entry.spec.area == spec?.area
            ? const Icon(Icons.play_arrow, size: 18)
            : null,
      ),
  ];

  List<Widget> _samplePosts() {
    final viewer = AccountId(
      kind: kind,
      instance: '${kind.name}.example',
      handle: 'demo',
    );
    final posts = MockData.timeline(viewer).take(2).toList();
    UserSummary authorOf(Post post) => UserSummary(
      id: post.author.id,
      account: AccountId(
        kind: kind,
        instance: viewer.instance,
        handle: post.author.account.handle,
      ),
      displayName: post.author.displayName,
    );
    final visible = _scene == _SnsDemoScene.profile ? posts.take(1) : posts;
    return [
      if (_scene == _SnsDemoScene.profile)
        RasqUserRow(user: authorOf(posts.first)),
      for (final post in visible)
        RasqPostTile(
          author: authorOf(post),
          createdAt: post.createdAt,
          content: Text(post.body),
          actionBar: RasqActionBar(
            items: [
              for (final action in manifest.actions.take(5))
                RasqActionBarItem(
                  id: action.id,
                  label: action.label,
                  icon: PostRow.iconFor(action.icon, Icons.bolt_outlined),
                  count: post.counts[action.id] ?? post.counts[action.genreTag],
                  showCount: action.countSource != CountSource.none,
                ),
            ],
          ),
        ),
    ];
  }
}
