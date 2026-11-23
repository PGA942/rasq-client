import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_client/features/settings/settings_dsl.dart';
import 'package:rasq_client/features/theme/icon_theme/icon_theme_codec.dart';
import 'package:rasq_client/features/theme/icon_theme/rasq_theme_spec.dart';
import 'package:rasq_client/features/theme/icon_theme/theme_colors.dart';
import 'package:rasq_client/features/theme/tag_themes/atmos.dart';
import 'package:rasq_client/features/theme/tag_themes/tag_themes.dart';
import 'package:rasq_client/features/theme/theme_display.dart';
import 'package:rasq_client/features/theme/theme_look.dart';
import 'package:rasq_client/features/theme/theme_packs.dart';
import 'package:rasq_client/features/theme/theme_settings_screen.dart';
import 'package:rasq_client/l10n/gen/app_localizations.dart';
import 'package:rasq_client/session/session_providers.dart';
import 'package:rasq_client/session/session_storage.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

/// ほかの人のテーマの明暗・強調色・ホバー (D-661、docs/TAG_THEMES.md の 1.1)。
void main() {
  List<int> rgb(Color c) => [(c.r * 255).round(), (c.g * 255).round(), (c.b * 255).round()];
  double ratio(Color a, Color b) => themeContrast(rgb(a), rgb(b));
  RasqThemeSpec theme(List<int> bg, List<int> text, List<int> accent, {Object? look, int? grad}) => RasqThemeSpec.fromJson({
        'v': 1,
        'basic': {'bgMode': grad == null ? 'solid' : 'grad', 'grad': grad ?? 0, 'bg': bg, 'text': text, 'accent': accent, 'amount': 0},
        'look': ?look,
      })!;

  final darkTheme = theme([17, 34, 68], [255, 255, 255], [0, 204, 255]);
  final lightTheme = theme([255, 255, 255], [17, 17, 17], [224, 36, 94]);
  final both = theme([16, 20, 24], [242, 245, 247], [0, 204, 255], look: {
    'dark': {'hover': [0, 120, 160]},
    'light': {'bg': [255, 255, 255], 'text': [20, 20, 20], 'accent': [0, 102, 204], 'hover': [140, 200, 255]},
  });

  Widget app(Widget home, {Brightness brightness = Brightness.light, ThemeData? theme}) => ProviderScope(
        overrides: [sessionStorageProvider.overrideWithValue(MemorySessionStorage())],
        child: MaterialApp(
          theme: theme ?? (brightness == Brightness.dark ? RasqTheme.dark() : RasqTheme.light()),
          locale: const Locale('ja'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      );

  group('色の計算', () {
    // rasq-central src/tag_themes/look.rs `stops_match_the_app` と同じ表。
    test('停止点は Central の検査と同じ', () {
      List<List<int>> stops(int v, int? g) => themeBackgroundStops(g == null ? IconThemeBg.solid : IconThemeBg.gradient, g ?? 0, [v, v, v]);
      List<int> grey(int v) => [v, v, v];
      expect(stops(255, null), [grey(255)]);
      expect(stops(255, 0), [grey(255), grey(219)]);
      expect(stops(255, 2), [grey(255), grey(255), grey(235)]);
      expect(stops(0, 0), [grey(0), grey(0)]);
      expect(stops(0, 2), [grey(41), grey(0), grey(0)]);
    });

    test('ずらさなければ、指定した色のまま(真っ白は真っ白)', () {
      for (var r = 0; r < 256; r += 15) {
        for (var g = 0; g < 256; g += 15) {
          for (var b = 0; b < 256; b += 15) {
            expect(themeShiftRgb([r, g, b], 0, 0), [r, g, b]);
          }
        }
      }
    });

    test('強調色は色相を保って寄せる。足りていればそのまま', () {
      const white = [[255, 255, 255]];
      expect(themeReadableShade([0, 0, 160], white, min: 3, lighter: false), [0, 0, 160]);
      final pink = themeReadableShade([255, 170, 204], white, min: 3, lighter: false);
      expect(themeWorstContrast(pink, white), greaterThanOrEqualTo(3));
      expect(iconThemeRgbToHsl(pink).first, closeTo(iconThemeRgbToHsl([255, 170, 204]).first, 2));
    });
  });

  group('データの形', () {
    test('往復する。v は 1 のまま。look の無いテーマの JSON(= ミュートのハッシュ)は変わらない', () {
      final j = both.toJson();
      expect(j['v'], 1);
      expect(RasqThemeSpec.fromJson(jsonDecode(jsonEncode(j))), both);
      expect(darkTheme.toJson().containsKey('look'), isFalse);
      expect(themeValueHash(both), isNot(themeValueHash(theme([16, 20, 24], [242, 245, 247], [0, 204, 255]))));
      expect(both.copyWith(scope: const RasqThemeScope.thread('p')).look, both.look);
    });

    test('読めない所だけ捨てる', () {
      expect(RasqThemeLook.fromJson('dark'), isNull);
      expect(RasqThemeLook.fromJson({'mode': 'sepia'}), isNull);
      expect(RasqThemeLook.fromJson({'mode': 'auto'}), isNull);
      final look = RasqThemeLook.fromJson({
        'mode': 'sepia',
        'dark': {'bg': [0, 0, 256], 'hover': '#112233', 'accent': [1, 2, 3], 'unknown': 1},
        'light': 7,
      })!;
      expect(look.mode, RasqThemeMode.auto);
      expect(look.dark, const RasqThemePalette(accent: [1, 2, 3]));
      expect(look.light, isNull);
    });

    test('配られたコミュハッシュタグ・Atmos のどちらも look を持つ', () {
      for (final kind in TagThemeKind.values) {
        final e = TagThemeEntry.fromJson({'id': 'x', 'kind': kind.name, 'tag': 'rasq', 'theme': both.toJson()})!;
        expect(e.spec.look, both.look, reason: kind.name);
      }
    });

    test('docs/TAG_THEMES.md の例は、どれも補正なしでそのまま出る', () {
      final examples = RegExp(r'```json theme\n(.*?)```', dotAll: true).allMatches(File('docs/TAG_THEMES.md').readAsStringSync()).toList();
      expect(examples, hasLength(3));
      for (final m in examples) {
        final j = jsonDecode(m.group(1)!) as Map;
        final spec = RasqThemeSpec.fromJson(j)!;
        final look = spec.look!;
        expect(look.toJson(), Map.of(j['look'] as Map)..removeWhere((k, v) => k == 'mode' && v == 'auto'));
        for (final (side, p) in [(Brightness.dark, look.dark), (Brightness.light, look.light)]) {
          if (p == null) continue;
          final r = resolveThemeLook(spec, side, followBrightness: false)!;
          expect(r.spec.basic.text, p.text ?? spec.basic.text);
          expect(r.spec.basic.bgMode, spec.basic.bgMode);
          expect(r.hover, p.hover, reason: '読めるホバー');
          final accent = p.accent ?? spec.basic.accent;
          expect(rgb(themeLookData(r, RasqTheme.light()).colorScheme.primary), accent, reason: '寄せなくてよい強調色');
        }
      }
    });
  });

  group('どの明暗で出すか', () {
    const d = Brightness.dark, l = Brightness.light;
    Brightness? shown(RasqThemeSpec s, Brightness viewer, {bool follow = true}) => resolveThemeLook(s, viewer, followBrightness: follow)?.brightness;

    test('両方の色がある: 見る人に合わせる(切っていても同じ)', () {
      for (final follow in [true, false]) {
        expect(shown(both, d, follow: follow), d);
        expect(shown(both, l, follow: follow), l);
      }
      expect(resolveThemeLook(both, l)!.spec.basic.bg, [255, 255, 255]);
      expect(resolveThemeLook(both, d)!.spec.basic.bg, [16, 20, 24]);
    });

    test('mode の指定: そのページだけ従う。切っていれば、合う色があるときだけ出す', () {
      final onlyDark = theme([16, 20, 24], [242, 245, 247], [0, 204, 255], look: {'mode': 'dark'});
      expect(shown(onlyDark, l), d);
      expect(shown(onlyDark, l, follow: false), isNull);
      expect(shown(onlyDark, d, follow: false), d);
      final forced = both.copyWith(look: RasqThemeLook(mode: RasqThemeMode.dark, dark: both.look!.dark, light: both.look!.light));
      expect(shown(forced, l), d);
      expect(shown(forced, l, follow: false), l, reason: '明るい色も持っている');
      final forcedLight = both.copyWith(look: RasqThemeLook(mode: RasqThemeMode.light, light: both.look!.light));
      expect(shown(forcedLight, d), l);
    });

    test('auto で片方だけ: ある方', () {
      final s = theme([16, 20, 24], [242, 245, 247], [0, 204, 255], look: {'dark': <String, Object?>{}});
      expect(shown(s, l), d);
      expect(shown(s, l, follow: false), isNull);
    });

    test('look が無い: 背景と文字の色から', () {
      expect(shown(darkTheme, l), d);
      expect(shown(lightTheme, d), l);
      expect(shown(lightTheme, d, follow: false), isNull);
      expect(shown(lightTheme, l, follow: false), l);
    });

    test('名乗った明暗と色が合わないものは使わない', () {
      final lie = theme([255, 255, 255], [0, 0, 0], [0, 0, 160], look: {'mode': 'dark'});
      expect(shown(lie, d), l);
      expect(shown(lie, d, follow: false), isNull);
    });

    test('読めない文字は白か黒、読めないホバーは既定、どうしても読めないグラデーションは単色', () {
      final bad = resolveThemeLook(theme([20, 20, 20], [30, 30, 30], [0, 204, 255]), l)!;
      expect(bad.spec.basic.text, [255, 255, 255]);
      expect(bad.brightness, d);
      final hover = theme([16, 20, 24], [140, 140, 140], [0, 204, 255], look: {'dark': {'hover': [255, 255, 255]}});
      expect(resolveThemeLook(hover, d)!.hover, isNull);
      for (var v = 0; v < 256; v += 3) {
        for (var g = 0; g < 4; g++) {
          final r = resolveThemeLook(theme([v, v, v], [v, v, v], [v, v, v], grad: g), l)!;
          expect(themeWorstContrast(r.spec.basic.text, r.samples), greaterThanOrEqualTo(themeTextContrast), reason: '$v/$g');
        }
      }
    });
  });

  test('どんな色を配られても、文字・ボタン・リンク・面は読める', () {
    final rnd = math.Random(661);
    List<int> any() => [for (var i = 0; i < 3; i++) rnd.nextInt(256)];
    final light = RasqTheme.light(), dark = RasqTheme.dark();
    for (var i = 0; i < 400; i++) {
      final spec = theme(any(), any(), any(), grad: i % 5 == 4 ? null : i % 5);
      final ambient = i.isEven ? light : dark;
      final look = resolveThemeLook(spec, ambient.brightness)!;
      final data = themeLookData(look, ambient);
      final s = data.colorScheme;
      final why = '${spec.basic.toJson()}';
      expect(data.brightness, look.brightness, reason: why);
      expect(s.brightness, look.brightness, reason: why);
      for (final back in look.samples) {
        expect(themeContrast(rgb(s.onSurface), back), greaterThanOrEqualTo(4.45), reason: '文字 $why');
        expect(themeContrast(rgb(s.primary), back), greaterThanOrEqualTo(2.95), reason: '強調色 $why');
        expect(themeContrast(rgb(data.extension<RasqTokens>()!.link), back), greaterThanOrEqualTo(4.45), reason: 'リンク $why');
        final variant = themeMix(back, rgb(s.onSurfaceVariant), s.onSurfaceVariant.a);
        expect(themeContrast(variant, back), greaterThanOrEqualTo(4.45), reason: '薄い文字 $why');
      }
      for (final panel in [s.surface, s.surfaceContainerLowest, s.surfaceContainerLow, s.surfaceContainer, s.surfaceContainerHigh, s.surfaceContainerHighest]) {
        expect(ratio(s.onSurface, panel), greaterThanOrEqualTo(4.45), reason: '面 $why');
      }
      expect(ratio(s.onPrimary, s.primary), greaterThanOrEqualTo(4.5), reason: '塗りのボタン $why');
      expect(ratio(s.onPrimaryContainer, s.primaryContainer), greaterThanOrEqualTo(4.45), reason: '選択中 $why');
    }
  });

  group('描いたもの', () {
    final root = GlobalKey();

    Future<List<int>> pixel(WidgetTester tester, Offset at) async => (await tester.runAsync(() async {
          final image = await (root.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
          final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          final i = (at.dy.floor() * image.width + at.dx.floor()) * 4;
          image.dispose();
          return [for (var n = 0; n < 3; n++) data.getUint8(i + n)];
        }))!;

    Future<TestGesture> hoverAt(WidgetTester tester, Offset at) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(780, 590));
      await mouse.moveTo(at);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      return mouse;
    }

    int distance(List<num> a, List<num> b) => [for (var i = 0; i < 3; i++) (a[i] - b[i]).abs().round()].reduce(math.max);

    for (final viewer in Brightness.values) {
      for (final (name, spec) in [('暗いテーマ', darkTheme), ('明るいテーマ', lightTheme), ('両方の色', both)]) {
        testWidgets('${viewer.name} の人に$name: 背景は指定の色、ホバーが見え、リンクは読める', (tester) async {
          late BuildContext inner;
          await tester.pumpWidget(RepaintBoundary(
            key: root,
            child: app(
              brightness: viewer,
              MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: ThemedSurface(
                  spec: spec,
                  child: Scaffold(
                    body: Builder(builder: (context) {
                      inner = context;
                      return Align(alignment: Alignment.topLeft, child: InkWell(onTap: () {}, child: const SizedBox(width: 300, height: 120)));
                    }),
                  ),
                ),
              ),
            ),
          ));
          await tester.pump(const Duration(seconds: 1));
          final look = resolveThemeLook(spec, viewer)!;
          final bg = look.spec.basic.bg;
          const at = Offset(40, 40);
          expect(await pixel(tester, at), bg);
          final mouse = await hoverAt(tester, at);
          final hovered = await pixel(tester, at);
          expect(distance(hovered, bg), greaterThanOrEqualTo(8), reason: '$bg → $hovered');
          final want = look.hover == null ? themeMix(bg, look.spec.basic.text, 0.08) : themeMix(bg, look.hover!, themeHoverAlpha);
          expect(distance(hovered, want), lessThanOrEqualTo(2), reason: '$hovered ≠ $want');
          expect(themeContrast(look.spec.basic.text, hovered), greaterThanOrEqualTo(4.5));
          expect(Theme.of(inner).brightness, look.brightness);
          expect(ratio(RasqTokens.of(inner).link, Theme.of(inner).colorScheme.surface), greaterThanOrEqualTo(4.5));
          await mouse.removePointer();
        });
      }
    }

    const red = [255, 0, 0];
    final redHover = theme([0, 0, 0], [255, 255, 255], [0, 204, 255], look: {'dark': {'hover': red}});
    final parts = <String, (Widget Function(), Offset Function(Rect))>{
      '一覧の行': (() => ListTile(title: const Text('行'), onTap: () {}), (r) => r.centerRight - const Offset(40, 0)),
      'アイコンのボタン': (() => RasqIconButton(icon: Icons.more_horiz, onPressed: () {}), (r) => r.center - const Offset(0, 12)),
      '文字のボタン': (() => TextButton(onPressed: () {}, child: const Text('押す')), (r) => r.centerLeft + const Offset(6, 0)),
      '枠のボタン': (() => OutlinedButton(onPressed: () {}, child: const Text('押す')), (r) => r.centerLeft + const Offset(10, 0)),
      'アクションのボタン': (() => RasqActionButton.icon(icon: Icons.repeat, onTap: () {}), (r) => r.center - const Offset(0, 12)),
      'タブ': (() => DefaultTabController(length: 2, child: const TabBar(tabs: [Tab(text: 'A'), Tab(text: 'B')])), (r) => r.topLeft + const Offset(20, 10)),
    };
    for (final MapEntry(key: name, value: (build, point)) in parts.entries) {
      testWidgets('hover は$nameに届く', (tester) async {
        await tester.pumpWidget(RepaintBoundary(
          key: root,
          child: app(ThemedSurface(
            spec: redHover,
            child: Scaffold(body: Align(alignment: Alignment.topLeft, child: KeyedSubtree(key: const ValueKey('part'), child: build()))),
          )),
        ));
        await tester.pump(const Duration(milliseconds: 500));
        final at = point(tester.getRect(find.byKey(const ValueKey('part'))));
        final before = await pixel(tester, at);
        final mouse = await hoverAt(tester, at);
        final after = await pixel(tester, at);
        expect(after[0] - before[0], greaterThanOrEqualTo(40), reason: '$name: $before → $after');
        expect(after[2] - before[2], lessThanOrEqualTo(4), reason: '$name: 赤いホバーだけ ($before → $after)');
        await mouse.removePointer();
      });
    }

    testWidgets('着せ替えの hover(契約 v0.31): #RRGGBB は 24%、#AARRGGBB はそのまま', (tester) async {
      RasqSkin pack(String hover) => RasqSkin.parse(
            id: 'p',
            name: 'p',
            theme: {'colors': {'dark': {'surface': '#000000', 'hover': hover}}},
            image: (_) => null,
            materialIcon: (_) => null,
          );
      expect(pack('#FF0000').colors[Brightness.dark]!['hover']!.a, closeTo(0.24, 0.001));
      expect(pack('#80FF0000').colors[Brightness.dark]!['hover']!.a, closeTo(0.5, 0.01));
      expect(pack('red').colors[Brightness.dark]!.containsKey('hover'), isFalse);
      final base = RasqTheme.dark();
      expect(pack('red').applyTo(base).hoverColor, base.hoverColor, reason: '書かなければ、いままでどおり');
      expect(pack('#FF0000').applyTo(RasqTheme.light()).hoverColor, RasqTheme.light().hoverColor, reason: '明暗ごと');

      await tester.pumpWidget(RepaintBoundary(
        key: root,
        child: app(theme: pack('#FF0000').applyTo(base), Scaffold(body: Align(alignment: Alignment.topLeft, child: InkWell(onTap: () {}, child: const SizedBox(width: 200, height: 100))))),
      ));
      final mouse = await hoverAt(tester, const Offset(40, 40));
      expect(distance(await pixel(tester, const Offset(40, 40)), [0.24 * 255, 0, 0]), lessThanOrEqualTo(2));
      await mouse.removePointer();
    });
  });

  group('届く所', () {
    testWidgets('カラムのページのテーマ(Atmos など)は、そのカラムから出した FOW にも。ほかのカラム・ページを閉じたあとは付かない', (tester) async {
      final manager = OverlayManager();
      final shown = ValueNotifier(true);
      await tester.pumpWidget(app(Consumer(builder: (context, ref, _) {
        final themes = ref.watch(columnThemesProvider);
        return FowPanelSkin(
          columnTheme: (ctx, column) => themes.values.where((e) => e.column == column).lastOrNull?.data,
          child: OverlayHost(
            manager: manager,
            child: ValueListenableBuilder<bool>(
              valueListenable: shown,
              builder: (_, on, _) => on ? ThemedSurface(spec: darkTheme, child: const Scaffold(body: SizedBox.expand())) : const Scaffold(body: SizedBox.expand()),
            ),
          ),
        );
      })));
      await tester.pump(const Duration(milliseconds: 300));
      Future<Brightness> open(int column) async {
        late Brightness b;
        manager.showFow<void>(id: 'f', spec: FowSpec(title: 't', columnIndex: column), builder: (ctx, _) {
          b = Theme.of(ctx).brightness;
          return const SizedBox.expand();
        });
        await tester.pump(const Duration(milliseconds: 400));
        manager.close('f');
        await tester.pump(const Duration(milliseconds: 400));
        return b;
      }

      expect(await open(0), Brightness.dark, reason: 'ページ(カラム 0)が暗いテーマを着ている');
      expect(await open(1), Brightness.light, reason: 'ほかのカラムはアプリのテーマ');
      shown.value = false;
      await tester.pump();
      await tester.pump();
      expect(await open(0), Brightness.light, reason: 'ページを閉じたら外れる');
    });

    testWidgets('明暗を変えたページの見出しの帯・時計の色。明暗は範囲の外に漏れない', (tester) async {
      late BuildContext outer, inner;
      await tester.pumpWidget(app(Builder(builder: (context) {
        outer = context;
        return ThemedSurface(
          spec: darkTheme,
          child: Scaffold(
            appBar: AppBar(title: const Text('見出し')),
            body: Builder(builder: (context) {
              inner = context;
              return const Text('本文');
            }),
          ),
        );
      })));
      expect(Theme.of(outer).brightness, Brightness.light);
      expect(Theme.of(inner).brightness, Brightness.dark);
      expect(tester.widget<Material>(find.descendant(of: find.byType(AppBar), matching: find.byType(Material)).first).color, const Color(0xFF112244));
      final region = tester.widgetList<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>)).map((r) => r.value);
      expect(region, contains(rasqStatusBarStyle(Brightness.dark)));
    });

    testWidgets('テーマの明暗が変わっても中身の状態はそのまま', (tester) async {
      final spec = ValueNotifier<RasqThemeSpec?>(darkTheme);
      await tester.pumpWidget(app(ValueListenableBuilder<RasqThemeSpec?>(
        valueListenable: spec,
        builder: (_, s, _) => ThemedSurface(spec: s, child: const Scaffold(body: TextField())),
      )));
      await tester.enterText(find.byType(TextField), '書きかけ');
      for (final next in [lightTheme, null, both]) {
        spec.value = next;
        await tester.pump();
        expect(find.text('書きかけ'), findsOneWidget);
      }
    });

    testWidgets('帯: 選んだ明暗の文字色。合う色が無ければアプリの色', (tester) async {
      Future<Color?> caption(RasqThemeSpec s, {required bool follow}) async {
        final entry = TagThemeEntry(id: 'x', kind: TagThemeKind.atmos, tag: 'rasq', spec: s);
        await tester.pumpWidget(app(Scaffold(body: TagThemeBanner(entry: entry, caption: '一言', followBrightness: follow))));
        await tester.pump();
        return tester.widget<Text>(find.text('#rasq')).style?.color;
      }

      expect(await caption(both, follow: true), const Color(0xFF141414));
      expect(await caption(darkTheme, follow: true), const Color(0xFFFFFFFF));
      expect(await caption(darkTheme, follow: false), RasqTheme.light().colorScheme.onSurface);
    });
  });

  group('本人の設定', () {
    testWidgets('切ると、合う色の無いテーマは面として出さない(既定は従う)', (tester) async {
      late WidgetRef at;
      final shown = <String, bool>{};
      await tester.pumpWidget(app(Consumer(builder: (_, ref, _) {
        at = ref;
        shown['dark'] = watchThemeVisible(ref, origin: ThemeOrigin.icon, spec: darkTheme);
        shown['both'] = watchThemeVisible(ref, origin: ThemeOrigin.atmos, spec: both);
        shown['badge'] = watchThemeVisible(ref, origin: ThemeOrigin.atmos, spec: darkTheme, surface: false);
        return const SizedBox();
      })));
      await tester.pump();
      expect(at.read(themeFollowBrightnessProvider), isTrue);
      expect(shown, {'dark': true, 'both': true, 'badge': true});
      await setThemeFollowBrightness(at, false);
      await tester.pump();
      expect(shown, {'dark': false, 'both': true, 'badge': true});
    });

    testWidgets('設定の画面の切り替え', (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app(const ThemeSettingsScreen()));
      await tester.pump();
      final tile = find.byKey(const ValueKey('theme.display.followBrightness'));
      expect(find.text('テーマに明暗の切替を任せる'), findsOneWidget);
      await tester.tap(tile);
      await tester.pump();
      final c = ProviderScope.containerOf(tester.element(tile));
      expect(c.read(themeFollowBrightnessProvider), isFalse);
      expect(c.read(settingsAreaProvider(themeSettingsArea)).value?['display.followBrightness'], isFalse);
    });
  });
}
