import '../shell/window_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import '../notify/push_fcm.dart' show pushBridgeProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart' show RasqLangOverride;
import 'package:cupertino_ui/cupertino_ui.dart' as cui;
import 'package:material_ui/material_ui.dart' as mui;

import '../backend/rasq_account.dart';
import '../backend/test_endpoints.dart';
import '../features/home/reaction_history.dart';
import '../features/learning/contribution.dart';
import '../features/onboarding/feature_tour.dart' show featureTourProvider;
import '../features/onboarding/screen_glimpse.dart' show notificationTapRouterProvider;
import '../features/plugins/slot_plugins.dart';
import '../features/media/video_player.dart' show VideoPrefs;
import '../features/settings/developer_mode.dart';
import '../features/settings/low_resource_mode.dart';
import '../features/settings/settings_dsl.dart';
import '../features/store/plugin_updates.dart' show pluginAutoUpdateProvider;
import '../features/theme/theme_packs.dart';
import '../l10n/l10n.dart';
import '../l10n/langpack/lang_pack_store.dart';
import '../l10n/locale_sync.dart';
import '../l10n/ui_locale.dart';
import '../notify/central_inbox.dart';
import '../shell/rasq_terms_gate.dart';
import 'app_shortcuts.dart';
import 'share_in.dart' show shareInProvider;
import 'providers.dart';
import 'recording_mode.dart';
import 'router.dart';
import 'safari_redirect_hosts.dart';
import '../features/web/web_extension.dart' show webExtensionOpenListenerProvider;

/// 同意待ちの案内を起動後に 1 度だけ (D-371)。
final _termsPrompt = RasqTermsAutoPrompt();

class RasqApp extends ConsumerStatefulWidget {
  const RasqApp({super.key, this.foreground});

  final Widget? foreground;

  @override
  ConsumerState<RasqApp> createState() => _RasqAppState();
}

class _RasqAppState extends ConsumerState<RasqApp> {
  bool _startupComplete = false;

  @override
  Widget build(BuildContext context) {
    if (!_startupComplete) {
      final sessions = ref.watch(sessionsProvider);
      final accounts = ref.watch(rasqAccountsProvider);
      _startupComplete = !sessions.isLoading && !accounts.isLoading;
    }
    final router = ref.watch(routerProvider);
    final recording = ref.watch(recordingModeProvider);
    if (!recording) {
      ref.watch(safariRedirectHostsSyncProvider);
      // アプリの中の WebView の RASQ 拡張 (D-800): 拡張が RASQ へ飛ばした先をアプリの中の画面で開く。
      ref.watch(webExtensionOpenListenerProvider);
      // Central の受信箱 (D-309): 起動 / アプリへ戻ったとき / ログインの変化で 1 回ずつ読み、`child_safe` などを受け手へ。
      ref.watch(centralInboxProvider);
      // プラグインのアップデート (D-356): 起動後に 1 回、設定どおりに。
      if (!rasqUltraLowResource) ref.watch(pluginAutoUpdateProvider);
      // テスト用の接続先 (D-360): 設定を SNS の接続先の差し替えに反映。
      ref.watch(testEndpointsSyncProvider);
      // 端末の通知のタップ (D-415): 画面の読み取りの通知 → 探す画面で 3 秒読み取る。
      ref.watch(notificationTapRouterProvider);
      // Android のプッシュ (D-449): FCM のトークンが変われば登録し直す / 開いている間に届いたら端末の通知 / 押したら通知のページ。
      ref.watch(pushBridgeProvider);
      // ホーム画面のアプリのショートカット (D-483): 検索 / 新しいポスト / メッセージを作成 / RAiと探す。Web / デスクトップは何もしない。
      ref.watch(appShortcutsProvider);
      // ほかのアプリからの共有 (D-698)。
      ref.watch(shareInProvider);
      // タイムラインのアルゴリズム改良 (D-363): 同意しているあいだ束 / RAi のやりとりを集めて送る(状態の変化でアプリは建て直さない)。
      if (!rasqUltraLowResource) ref.listen(contributionProvider, (_, _) {});
      // RASQ の機能の紹介 (D-471): 起動したときに「入れて最初の起動か」を見て、端末の印を立てておく(ログインより前に)。
      if (!rasqUltraLowResource) ref.listen(featureTourProvider, (_, _) {});
      // 同意待ちの RASQ アカウント (D-371 / S-053): いまの版の利用規約を承諾していなければ、1 度だけ承諾のシート。
      ref.listen(orgateAccountProvider, (_, next) => _termsPrompt.onAccount(ref, next.value));
    }
    // 表示の言語 (D-484): 設定 → 端末の言語 → 日本語。RASQ アカウントにログインしていれば ORGATE にも伝える。
    final locale = ref.watch(uiLocaleProvider);
    if (!recording) ref.watch(langPackProvider);
    final langRevision = RasqLangOverride.revision;
    if (!recording) ref.watch(localeSyncProvider);
    final developerMode = ref.watch(developerModeProvider);
    final mode = ref.watch(themeModeProvider);
    final skin = rasqUltraLowResource ? null : ref.watch(activeSkinProvider);
    // DSL 設定の実適用 (D-031): 表示サイズ / モーション抑制。
    // reduceMotion は MediaQuery.disableAnimations に流す — MFM の
    // spin/rainbow 等は既にこれを見て静止画に縮退する。
    final textScale = (settingValue(ref, 'appearance.display', 'textScale', 100) as num).toDouble() / 100.0;
    // 低リソースモード (D-827〜D-829): 画像は表示の大きさで 1 コマだけ・画像のキャッシュを小さく・動きを止める
    // (モーションの抑制と同じ。MFM の動き / 画面遷移 / RAi の 3D → 2D)・動画を自動で再生しない。
    final lowResource = ref.watch(lowResourceModeProvider);
    applyLowResourceImageCache(lowResource);
    final reduceMotion = lowResource || settingValue(ref, 'appearance.motion', 'reduceMotion', false) == true;
    // MFM の動き / 動画の既定 (D-238): 描画側の静的な設定へ流す。
    final mfm = (enabled: settingValue(ref, 'appearance.mfm', 'animations', true) != false, speed: ((settingValue(ref, 'appearance.mfm', 'speed', 100) as num).toDouble() / 100.0).clamp(0.25, 4.0));
    if (RasqMfmTransform.motion.value != mfm) WidgetsBinding.instance.addPostFrameCallback((_) => RasqMfmTransform.motion.value = mfm);
    ReactionPrefs.predictWhenEmpty = settingValue(ref, reactionSettingsArea, 'predictWhenEmpty', false) == true;
    VideoPrefs.autoplay = !lowResource && settingValue(ref, 'appearance.video', 'autoplay', true) != false;
    VideoPrefs.defaultSpeed = double.tryParse('${settingValue(ref, 'appearance.video', 'defaultSpeed', '1.0')}') ?? 1.0;
    // アイコンの見た目 (D-885): カラー / モノクロ(色は選べる、空ならテーマの色)/ レガシー(元の Material)。
    final iconStyle = RasqIconStyle.byName(settingValue(ref, 'appearance.icons', 'style', 'color'));
    final monoHex = '${settingValue(ref, 'appearance.icons', 'monoColor', '')}';
    // Misskey の Cat の猫耳 (D-891) とアイコンフレーム (D-892) を出すか(設定「タイムラインの表示」)。
    final avatarCat = settingValue(ref, 'appearance.timeline', 'catEars', true) != false;
    final avatarFrames = settingValue(ref, 'appearance.timeline', 'avatarDecorations', true) != false;
    final monoColor = int.tryParse(monoHex, radix: 16) == null || monoHex.length != 6 ? null : Color(0xFF000000 | int.parse(monoHex, radix: 16));
    VideoPrefs.pipKeepPosition = settingValue(ref, 'appearance.video', 'pipKeepPosition', true) != false;
    return MaterialApp.router(
      title: 'RASQ',
      // 表示の言語 (D-484): アプリの文言(lib/l10n)・部品の文言(rasq_design)・Material / Cupertino / Widgets の訳。
      locale: locale,
      // 言語パック (D-592) が足した言語も含む。
      supportedLocales: supportedUiLocales,
      // スロットプラグインのトースト出口 (D-167)。
      scaffoldMessengerKey: ref.watch(rootMessengerKeyProvider),
      debugShowCheckedModeBanner: false,
      // pro_image_editor (D-173) は material_ui の AppBar/Scaffold を使うので、その MaterialLocalizations も要る。
      // iOS / macOS では閉じるときの確認が cupertino_ui のダイアログ(showAdaptiveDialog)になるので、その
      // CupertinoLocalizations も要る (D-253: 無いと × / 戻るで例外になり、閉じられなかった)。
      // 言語パック (D-592): アプリと部品の文言は、パックの文を先に引く層を返す delegate(パックが変われば読み直す)。
      localizationsDelegates: [
        AppL10nDelegate(langRevision, extraLocales: langPackAddedLocales),
        ...AppLocalizations.localizationsDelegates.where((d) => d.type != AppLocalizations),
        RasqDesignL10nDelegate(langRevision, extraLocales: langPackAddedLocales),
        // material_ui / cupertino_ui の訳も表示の言語で(Default は英語だけで、ja では「対応していない」警告になる)。
        mui.GlobalMaterialLocalizations.delegate,
        cui.GlobalCupertinoLocalizations.delegate,
      ],
      // 着せ替え (D-335): 色の上書き(効く明るさだけ)。面とアイコンは RasqSkinScope 経由で各部品が描く。
      theme: skin?.applyTo(RasqTheme.light()) ?? RasqTheme.light(),
      darkTheme: skin?.applyTo(RasqTheme.dark()) ?? RasqTheme.dark(),
      themeMode: switch (mode) {
        ThemeModeSetting.system => ThemeMode.system,
        ThemeModeSetting.light => ThemeMode.light,
        ThemeModeSetting.dark => ThemeMode.dark,
      },
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final splashDark = mq.platformBrightness == Brightness.dark;
        final app = RasqWindowControlsScope(child: MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(mq.textScaler.scale(1.0) * textScale),
            disableAnimations: mq.disableAnimations || reduceMotion,
          ),
          // 着せ替え (D-335): アプリの一番下に `app` の面(背景色 + 画像のレイヤー。Scaffold は透明になっている)。
          // 開発者モード (D-362): 部品が細かい説明を出すかを読む。
          child: RasqDeveloperMode(
            enabled: developerMode,
            // 時計・電池の既定 (D-661): 明暗を変えたテーマのページ([ThemedSurface])から戻ったとき、その色が残らないように。
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: rasqStatusBarStyle(Theme.of(context).brightness),
              child: RasqLowResourceScope(
                enabled: lowResource,
                child: RasqIconStyleScope(style: iconStyle, monoColor: monoColor, child: RasqAvatarExtrasScope(cat: avatarCat, frames: avatarFrames, child: RasqSkinScope(skin: skin, child: RasqSkinned(surface: RasqSkinSurfaceId.app, stable: true, child: child!)))),
              ),
            ),
          ),
        ));
        return Stack(fit: StackFit.expand, children: [
          Offstage(offstage: !_startupComplete, child: app),
          if (_startupComplete) ?widget.foreground,
          if (!_startupComplete)
            AnnotatedRegion<SystemUiOverlayStyle>(
              value: splashDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
              child: ColoredBox(
                key: const ValueKey('app.startupSplash'),
                color: splashDark ? Colors.black : Colors.white,
                child: Center(
                  child: Image(
                    image: splashDark
                        ? const AssetImage('assets/brand/launcher/splash_dark.png')
                        : const AssetImage(RasqBrandAssets.icon, package: RasqBrandAssets.package),
                    width: 96,
                    height: 96,
                    semanticLabel: 'RASQ',
                  ),
                ),
              ),
            ),
        ]);
      },
      routerConfig: router,
    );
  }
}
