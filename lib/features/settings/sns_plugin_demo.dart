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
import '../../shell/headers.dart';
import '../home/post_row.dart' show PostRow;
import 'settings_dsl.dart';

final snsPluginDemoPreviewsProvider = FutureProvider.autoDispose((ref) async {
  final plugins = ref.watch(pluginRegistryProvider).plugins.toList();
  final settings = await Future.wait([
    for (final plugin in plugins)
      ref
          .watch(snsPluginSettingsPagesProvider(plugin.manifest.id).future)
          .timeout(
            const Duration(seconds: 3),
            onTimeout: () => const <String, SettingsPageSpec>{},
          )
          .catchError((Object _) => const <String, SettingsPageSpec>{}),
  ]);
  return [
    for (final (index, plugin) in plugins.indexed) ...[
      SnsPluginDemoPreview._(
        plugin.manifest,
        plugin.kind,
        _SnsDemoScene.timeline,
      ),
      SnsPluginDemoPreview._(
        plugin.manifest,
        plugin.kind,
        _SnsDemoScene.profile,
      ),
      for (final spec in settings[index].values)
        SnsPluginDemoPreview._(
          plugin.manifest,
          plugin.kind,
          _SnsDemoScene.settings,
          spec: spec,
        ),
    ],
  ];
});

enum _SnsDemoScene { timeline, profile, settings }

/// Uses the plugin's declarations and sample content without opening a session.
class SnsPluginDemoPreview extends StatelessWidget {
  const SnsPluginDemoPreview._(
    this.manifest,
    this.kind,
    this._scene, {
    this.spec,
  });

  final PluginManifest manifest;
  final SnsKind kind;
  final _SnsDemoScene _scene;
  final SettingsPageSpec? spec;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final title = switch (_scene) {
      _SnsDemoScene.timeline => l.settingsSectionsSnsTimelineTitle,
      _SnsDemoScene.profile => l.customPluginsProfile,
      _SnsDemoScene.settings => spec!.title,
    };
    return Scaffold(
      appBar: RasqPageHeader(title: title),
      body: RasqMediaPolicyScope(
        policy: RasqMediaPolicy.localOnly,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RasqSectionHeader(
              title: manifest.name,
              trailing: RasqSnsMark(kind: kind),
            ),
            Expanded(
              child: ExcludeFocus(
                child: IgnorePointer(
                  child: ListView(
                    key: ValueKey(
                      'snsPluginDemo.${manifest.id}.${spec?.area ?? _scene.name}',
                    ),
                    children: spec == null
                        ? _samplePosts()
                        : [
                            RrlRenderer(
                              node: spec!.root,
                              host: RrlHost(
                                instanceScope:
                                    'rasq.demo:${manifest.id}:${spec!.area}',
                                scope: RrlScope({'settings': spec!.defaults}),
                              ),
                            ),
                          ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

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
