import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_store/rasq_store.dart';

import '../../session/session_providers.dart';
import '../settings/settings_dsl.dart';
import 'icon_theme/icon_theme_backdrop.dart' show IconThemeBackdrop, iconThemeBackground;
import 'icon_theme/rasq_theme_spec.dart';
import 'theme_look.dart';
import '../../shell/third_column.dart' show fowColumnOf;
import 'theme_packs.dart' show activeSkinProvider, themeSettingsArea;

/// ほかの人のテーマを、どこに・どれだけ出すか (D-587)。
///
/// - **どこに**: アイコンに埋め込まれたテーマ = その人のユーザーページと、その人が根の投稿を書いたスレッドのページ。
///   RASQ Atmos のスレッドのテーマ = そのスレッドのページ(アイコンのテーマより先)。コミュハッシュタグ = そのタグのページ。
///   アイコンの全画面表示には出さない。
/// - **層**: 色と背景は着せ替え(テーマプラグイン)と同じ層([ThemedSurface] がそのページの範囲だけ ColorScheme を上書きし、
///   一番下に背景を敷く)。エフェクト(テーマフレームの SVG・パーティクル)は**中身の上に**重ねる(触れない。押す / なぞるは届く)。
/// - **設定**(設定 → アプリの外観 → フォントやカラースキーム): 種類ごとに
///   ①着せ替えとどちらを優先するか(既定 = 着せ替え。着せ替えを選んでいないときは、いつも出す)
///   ②どの人のものを出すか(フォローしている人だけ / 全員 / 出さない。既定 = 全員)。
///   Atmos / コミュハッシュタグの「フォローしている人だけ」は、その投稿の作者で決める(タグのページは作者がいないので出す)。
/// - **明暗** (D-661): テーマが明暗を指定していれば、そのページだけ従う(既定)。設定「テーマに明暗の切替を任せる」を切れば、
///   自分の明暗に合う色のあるテーマだけを出す。
/// - **個別ミュート**: テーマの**値**(色・拡張・フレーム・きっかけ)のハッシュで覚える。同じ値のテーマは、誰のものでも出さない。
///   入口はテーマを出しているページの「…」、解除は設定の「ミュートしたテーマ」。
enum ThemeOrigin {
  /// アイコンに埋め込まれたテーマ (D-577)。
  icon,

  /// RASQ Atmos (D-584)。
  atmos,

  /// コミュハッシュタグ (D-582)。
  community,
}

enum ThemeDisplayScope { followees, all, off }

String _scopeKey(ThemeOrigin o) => 'display.${o.name}.scope';
String _overPluginKey(ThemeOrigin o) => 'display.${o.name}.overPlugin';
const _followBrightnessKey = 'display.followBrightness';
const mutedThemesKey = 'mutedThemes';

/// ミュートしておける数(古いものから捨てる)。
const mutedThemesMax = 200;

final themeDisplayScopeProvider = Provider.family<ThemeDisplayScope, ThemeOrigin>((ref, o) {
  final v = ref.watch(settingsAreaProvider(themeSettingsArea)).value?[_scopeKey(o)];
  return ThemeDisplayScope.values.asNameMap()[v] ?? ThemeDisplayScope.all;
});

/// 着せ替えより優先するか。既定は、Atmos 以外(アイコン・コミュハッシュタグ)は true = 着せ替えの色を上書きする、
/// Atmos は false = 着せ替えを選んでいる間は出さない (2026-11-18 ユーザー指定)。設定で切り替えた値があればそれに従う。
final themeOverPluginProvider = Provider.family<bool, ThemeOrigin>((ref, o) {
  final v = ref.watch(settingsAreaProvider(themeSettingsArea)).value?[_overPluginKey(o)];
  return v is bool ? v : o != ThemeOrigin.atmos;
});

/// テーマに、そのページの明暗を変えられてよいか (D-661)。既定 true。種類で分けない。
final themeFollowBrightnessProvider = Provider<bool>((ref) {
  final v = ref.watch(settingsAreaProvider(themeSettingsArea)).value?[_followBrightnessKey];
  return v is bool ? v : true;
});

Future<void> setThemeFollowBrightness(WidgetRef ref, bool v) => ref.read(settingsAreaProvider(themeSettingsArea).notifier).set(_followBrightnessKey, v);

Future<void> setThemeDisplayScope(WidgetRef ref, ThemeOrigin o, ThemeDisplayScope s) => ref.read(settingsAreaProvider(themeSettingsArea).notifier).set(_scopeKey(o), s.name);
Future<void> setThemeOverPlugin(WidgetRef ref, ThemeOrigin o, bool v) => ref.read(settingsAreaProvider(themeSettingsArea).notifier).set(_overPluginKey(o), v);

// ── 値でのミュート ──────────────────────────────────────

/// テーマの値のハッシュ: 見た目に効く部分(基本・拡張・フレーム・きっかけ)だけを、キーを並べた JSON にして SHA-256(16 進 32 桁)。
/// どこに出すか(`scope`)・出どころ(`source`)は入れない(同じ見た目なら、アイコンでも Atmos でも同じ値)。
String themeValueHash(RasqThemeSpec spec) {
  final j = Map<String, Object?>.of(spec.toJson())
    ..remove('scope')
    ..remove('source');
  return crypto.sha256.convert(utf8.encode(_canonicalJson(j))).toString().substring(0, 32);
}

String _canonicalJson(Object? v) => switch (v) {
      Map() => '{${(v.keys.map((k) => '$k').toList()..sort()).map((k) => '${jsonEncode(k)}:${_canonicalJson(v[k])}').join(',')}}',
      List() => '[${v.map(_canonicalJson).join(',')}]',
      _ => jsonEncode(v),
    };

/// ミュートしたテーマ 1 件(設定の一覧で見本を出すため、値そのものも持つ)。
@immutable
class MutedTheme {
  const MutedTheme({required this.hash, this.spec, this.origin, this.mutedAt});
  final String hash;
  final RasqThemeSpec? spec;
  final ThemeOrigin? origin;
  final DateTime? mutedAt;

  Map<String, Object?> toJson() => {'h': hash, if (spec != null) 'theme': spec!.toJson(), if (origin != null) 'origin': origin!.name, if (mutedAt != null) 'at': mutedAt!.toUtc().toIso8601String()};
  static MutedTheme? fromJson(Object? j) {
    if (j is! Map || j['h'] is! String) return null;
    return MutedTheme(
      hash: j['h'] as String,
      spec: RasqThemeSpec.fromJson(j['theme']),
      origin: ThemeOrigin.values.asNameMap()[j['origin']],
      mutedAt: j['at'] is String ? DateTime.tryParse(j['at'] as String) : null,
    );
  }
}

final mutedThemesProvider = Provider<List<MutedTheme>>((ref) {
  final raw = ref.watch(settingsAreaProvider(themeSettingsArea)).value?[mutedThemesKey];
  return [for (final e in (raw is List ? raw : const [])) ?MutedTheme.fromJson(e)];
});

final mutedThemeHashesProvider = Provider<Set<String>>((ref) => {for (final m in ref.watch(mutedThemesProvider)) m.hash});

Future<void> muteTheme(WidgetRef ref, RasqThemeSpec spec, ThemeOrigin origin, {DateTime? now}) async {
  final h = themeValueHash(spec);
  final list = [for (final m in ref.read(mutedThemesProvider)) if (m.hash != h) m];
  final next = [MutedTheme(hash: h, spec: spec, origin: origin, mutedAt: now ?? DateTime.now()), ...list].take(mutedThemesMax);
  await ref.read(settingsAreaProvider(themeSettingsArea).notifier).set(mutedThemesKey, [for (final m in next) m.toJson()]);
}

Future<void> unmuteTheme(WidgetRef ref, String hash) => ref
    .read(settingsAreaProvider(themeSettingsArea).notifier)
    .set(mutedThemesKey, [for (final m in ref.read(mutedThemesProvider)) if (m.hash != hash) m.toJson()]);

// ── フォローしているか(「フォローしている人だけ」のため)──────────────────

/// テーマの持ち主: 見ているアカウントと、そのアカウントのサーバーでの相手の id。
typedef ThemeAuthor = ({AccountId viewer, String userId});

/// その人をフォローしているか。端末の控え(フォロー状態)に無ければ、まとめて問い合わせて(200ms ごとに最大 40 人)、分かるまでは null。
final authorFollowedProvider = Provider.family<bool?, ThemeAuthor>((ref, a) {
  final key = followKey(a.viewer.key, followUserKey(a.viewer, a.userId));
  final st = ref.watch(followStateProvider.select((m) => m[key]));
  if (st != null) return st.following;
  ref.read(_followLookupProvider).request(a);
  return null;
});

final _followLookupProvider = Provider<_FollowLookup>((ref) {
  final l = _FollowLookup(ref);
  ref.onDispose(l.dispose);
  return l;
});

class _FollowLookup {
  _FollowLookup(this.ref);
  final Ref ref;
  final _pending = <String, (AccountId, Set<String>)>{};
  final _asked = <String>{};
  Timer? _timer;

  void request(ThemeAuthor a) {
    final k = '${a.viewer.key}|${a.userId}';
    if (!_asked.add(k)) return;
    (_pending[a.viewer.key] ??= (a.viewer, <String>{})).$2.add(a.userId);
    _timer ??= Timer(const Duration(milliseconds: 200), _flush);
  }

  Future<void> _flush() async {
    _timer = null;
    final batch = Map.of(_pending);
    _pending.clear();
    for (final (viewer, ids) in batch.values) {
      final s = ref.read(sessionForAccountProvider(viewer.key));
      if (s == null) continue;
      final all = ids.toList();
      for (var i = 0; i < all.length; i += 40) {
        final chunk = all.sublist(i, (i + 40).clamp(0, all.length));
        try {
          final rel = await s.relationships(chunk);
          ref.read(followStateProvider.notifier).applyAll({for (final e in rel.entries) followKey(viewer.key, followUserKey(viewer, e.key)): e.value});
        } catch (e) {
          // 取れない(未対応の SNS など)ときは分からないまま = 「フォローしている人だけ」では出さない。
          debugPrint('theme display: relationships unavailable: $e');
        }
      }
    }
  }

  void dispose() => _timer?.cancel();
}

// ── 出すかどうか ──────────────────────────────────────

/// このテーマを、いまこの場所に出すか。[author] = 持ち主(タグのページなど、持ち主のいないものは null = 「フォローしている人だけ」でも出す)。
/// [surface] = ページの色と背景を替えるもの(着せ替えとの優先と、明暗 (D-661) を見る)。Atmos の名前の横のアイコン・アニメーションは false。
bool watchThemeVisible(WidgetRef ref, {required ThemeOrigin origin, required RasqThemeSpec spec, ThemeAuthor? author, bool surface = true}) {
  final scope = ref.watch(themeDisplayScopeProvider(origin));
  if (scope == ThemeDisplayScope.off) return false;
  if (ref.watch(mutedThemeHashesProvider).contains(themeValueHash(spec))) return false;
  if (surface && ref.watch(activeSkinProvider) != null && !ref.watch(themeOverPluginProvider(origin))) return false;
  if (surface && !ref.watch(themeFollowBrightnessProvider) && resolveThemeLook(spec, Theme.of(ref.context).brightness, followBrightness: false) == null) return false;
  if (scope == ThemeDisplayScope.followees && author != null && ref.watch(authorFollowedProvider(author)) != true) return false;
  return true;
}

/// テーマ → 着せ替えと同じ形の、一番下の面。色は [themeLookData] が [ThemeData] で届ける。
RasqSkin _lookSkin(ResolvedThemeLook look) {
  final deco = iconThemeBackground(look.spec.basic) as BoxDecoration;
  return RasqSkin(
    id: 'rasq.theme.${themeValueHash(look.spec)}',
    name: '',
    surfaces: {
      RasqSkinSurfaceId.app: RasqSkinSurface(color: deco.gradient == null ? deco.color : null, layers: [if (deco.gradient case final g?) RasqSkinLayer(gradient: g)]),
    },
  );
}

/// テーマをそのページの範囲に付ける(出すかどうかは呼び元が決めた後)。[spec] が null なら何もしない。
///
/// テーマの有無が後から変わっても(アイコンの読み取りは非同期)、中身(ページの状態・スクロール位置)は作り直さない。
/// [followBrightness] = [themeFollowBrightnessProvider](false で、見る人の明暗に合う色が無ければ何もしない)。
/// カラムのページが着ているテーマ (ユーザー指定 2026-11-23「Atmos テーマはそのカラムから呼び出された FOW にも適用する」)。
/// [ThemedSurface] が、見えている間(ナビゲーターの下に隠れていない間)だけ自分のカラムに登録する。同じカラムに
/// 2 つあれば後から登録したもの(上に積んだページ)。FOW の地のテーマになる(`FowPanelSkin.columnTheme`)。
class ColumnThemes extends Notifier<Map<Object, ({int column, ThemeData data})>> {
  @override
  Map<Object, ({int column, ThemeData data})> build() => const {};

  void put(Object token, int column, ThemeData data) {
    final cur = state[token];
    if (cur != null && cur.column == column && identical(cur.data, data)) return;
    state = {...Map.of(state)..remove(token), token: (column: column, data: data)};
  }

  void remove(Object token) {
    if (!state.containsKey(token)) return;
    state = Map.of(state)..remove(token);
  }
}

final columnThemesProvider = NotifierProvider<ColumnThemes, Map<Object, ({int column, ThemeData data})>>(ColumnThemes.new);

class ThemedSurface extends StatefulWidget {
  const ThemedSurface({super.key, required this.spec, required this.child, this.followBrightness = true});
  final RasqThemeSpec? spec;
  final bool followBrightness;
  final Widget child;

  @override
  State<ThemedSurface> createState() => _ThemedSurfaceState();
}

class _ThemedSurfaceState extends State<ThemedSurface> {
  final _content = GlobalKey(debugLabel: 'themedSurface.content');

  /// カラムのテーマの登録 ([ColumnThemes])。build の中では書けないので、描いたあとに合わせる。
  ProviderContainer? _container;
  ({int column, ThemeData data})? _registered;

  void _syncColumnTheme(({int column, ThemeData data})? want) {
    if (want?.column == _registered?.column && identical(want?.data, _registered?.data)) return;
    _registered = want;
    final container = _container;
    if (container == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_registered, want)) return;
      final themes = container.read(columnThemesProvider.notifier);
      if (want == null) {
        themes.remove(this);
      } else {
        themes.put(this, want.column, want.data);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container ??= ProviderScope.containerOf(context, listen: false);
  }

  @override
  void dispose() {
    final container = _container;
    // 破棄の最中に状態を書かない(次のマイクロタスクで外す)。
    if (container != null && _registered != null) {
      Future.microtask(() {
        try {
          container.read(columnThemesProvider.notifier).remove(this);
        } on StateError {
          // アプリごと閉じた(入れ物が先に捨てられた)。外すものは残っていない。
        }
      });
    }
    super.dispose();
  }

  // 色の計算とテーマの組み立ては、元が変わったときだけ(毎回作ると、中身がテーマの変化として組み立て直される)。
  ({RasqThemeSpec spec, bool follow, ThemeData ambient})? _from;
  ({ResolvedThemeLook look, RasqSkin skin, ThemeData data})? _made;

  void _update(RasqThemeSpec spec, ThemeData ambient) {
    final from = _from;
    if (from != null && from.spec == spec && from.follow == widget.followBrightness && identical(from.ambient, ambient)) return;
    _from = (spec: spec, follow: widget.followBrightness, ambient: ambient);
    final look = resolveThemeLook(spec, ambient.brightness, followBrightness: widget.followBrightness);
    _made = look == null ? null : (look: look, skin: _lookSkin(look), data: themeLookData(look, ambient));
  }

  @override
  Widget build(BuildContext context) {
    final content = KeyedSubtree(key: _content, child: widget.child);
    final spec = widget.spec;
    // ナビゲーターの下に隠れたページ(上に別のページを積んだ)は、カラムのテーマを手放す。
    final visible = TickerMode.valuesOf(context).enabled;
    if (spec == null) {
      _syncColumnTheme(null);
      return content;
    }
    _update(spec, Theme.of(context));
    final made = _made;
    if (made == null) {
      _syncColumnTheme(null);
      return content;
    }
    final (:look, :skin, :data) = made;
    _syncColumnTheme(visible ? (column: fowColumnOf(context), data: data) : null);
    final app = skin.surfaces[RasqSkinSurfaceId.app]!;
    final on = data.colorScheme.onSurface;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // 時計・電池の色: ページの明暗に合わせる(外に出たら RasqApp の既定へ戻る)。
      value: rasqStatusBarStyle(look.brightness),
      child: Theme(
        data: data,
        child: RasqSkinScope(
          skin: skin,
          // マークアップで色を指定していない文字・アイコンは、テーマの文字色に(外側の Material が決めた既定の文字色を上書き)。
          child: DefaultTextStyle.merge(
            style: TextStyle(color: on),
            child: IconTheme.merge(
              data: IconThemeData(color: on),
              child: Stack(key: ValueKey('themedSurface.${themeValueHash(look.spec)}'), fit: StackFit.passthrough, children: [
                if (app.color != null) Positioned.fill(child: IgnorePointer(child: ColoredBox(color: app.color!))),
                for (final l in app.layers) l.build(),
                IconThemeBackdrop.effects(spec: look.spec, child: content),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
