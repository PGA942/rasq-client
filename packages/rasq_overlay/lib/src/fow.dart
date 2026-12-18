import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'tethered_panel.dart';

/// FOW の背景の着せ替え (D-335): アプリが OverlayHost の上に置く。[decorate] はパネルの中身を受け取り、背景(色 / 画像の
/// レイヤー)を足して返す。[color] はパネルの地の色(null = テーマの surface)。rasq_overlay は rasq_design に依らないので口だけ持つ。
class FowPanelSkin extends InheritedWidget {
  const FowPanelSkin({super.key, this.color, this.decorate, this.theme, this.columnTheme, required super.child});
  final Color? Function(BuildContext context)? color;
  final Widget Function(BuildContext context, Widget panel)? decorate;

  /// パネル全体(ハンドル / 見出し / 中身)のテーマの上書き([base] = FOW 自身のテーマかアプリのテーマ)。面の文字色 (D-337) など。
  final ThemeData Function(BuildContext context, ThemeData base)? theme;

  /// カラムのテーマ(そのカラムのページが着ているテーマ。スレッドの RASQ Atmos など)。カラムから出した FOW([FowSpec.columnIndex]、
  /// 壁付けでないもの)の地のテーマにする。null = アプリのテーマ。FOW 自身のテーマ([FowSpec.theme])があればそちらが勝つ。
  final ThemeData? Function(BuildContext context, int column)? columnTheme;

  static FowPanelSkin? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<FowPanelSkin>();

  /// [spec] の FOW の地のテーマ: FOW 自身のテーマ → カラムのテーマ → 無し(null)。
  static ThemeData? baseThemeFor(BuildContext context, FowSpec spec) =>
      spec.theme?.call(context) ?? (spec.pinnedWall != 0 ? null : of(context)?.columnTheme?.call(context, spec.columnIndex));

  @override
  bool updateShouldNotify(FowPanelSkin oldWidget) => oldWidget.color != color || oldWidget.decorate != decorate || oldWidget.theme != theme || oldWidget.columnTheme != columnTheme;
}

/// FOW の外側のふち (D-479: 2026-10-19 のユーザーの指摘)。見出し / ハンドルのある FOW のパネル・ボタンにつながったパネル
/// ([TetheredPanel])・RAi のウィジェットで共通。外側の灰色の余白(太い影 / ふちの帯)をやめ、ほぼ線に見える細いふちにする。
/// ここを変えれば 3 つとも揃って変わる。
///
/// ふちの線の太さ(px)。色は [fowRimColor]。
const double kFowRimWidth = 1;

/// 最前面のパネルの影の深さ(Material の elevation)。以前は 8(FOW)/ 6(RAi・つながったパネル)で、外側に灰色の
/// 余白が見えていた。影の有無で最前面を見分ける(D-052)のは変えない(後ろのパネルは 0)。
const double kFowElevation = 2;

/// ふちの線の色: テーマの outlineVariant(FOW の枠線は全パネル共通のグレー、D-052)。
Color fowRimColor(ColorScheme scheme) => scheme.outlineVariant;

/// ふちの線([kFowRimWidth] / [fowRimColor])。
BorderSide fowRimSide(ColorScheme scheme) => BorderSide(color: fowRimColor(scheme), width: kFowRimWidth);

/// FOW のパネルの [Material] のキー(テストがパネルを探す口。以前は elevation 8 で探していたが、D-479 で RAi のウィジェットと
/// 同じ影の深さになったので、キーで見分ける)。
const kFowPanelKey = ValueKey<String>('rasqOverlay.fow.panel');

/// 最前面(影付き)の FOW のパネルか([find.byWidgetPredicate] 用)。
bool isFrontmostFowPanel(Widget w) => w is Material && w.key == kFowPanelKey && w.elevation > 0;

/// ボタンから開く FOW を、**ボタンにつながった形**([TetheredPanel])で出す (D-513)。[FowSpec.anchor] と組で使う。
///
/// 中身(builder)・重ね順(子 FOW は上に積む / ドロップダウンはさらに上)・バリア・カラム (D-481: パネルはボタンのカラムの中に
/// 収める)は FOW のまま。変わるのは見た目と置き方だけ: ドックせず、ボタンの真下(上)に首でつながって出る。ハンドル・掴んで動かす・
/// 閉じる動きの写し (D-476) は無い(動かすとボタンから離れてしまうので)。
@immutable
class FowTether {
  const FowTether({this.anchorChild, this.preferredSide = TetherSide.below, this.width = 320, this.fitContent = false, this.iconExtent = kTetherIconExtent, this.liftOwner = false});

  /// 首の中に描く元のボタンの見た目(アイコン)。パネルがボタンを覆うので、同じアイコンを渡す。
  final Widget? anchorChild;
  final TetherSide preferredSide;

  /// パネルの幅(カラムより広ければカラムの幅)。
  final double width;

  /// true = 中身の高さに合わせる(中身は縮められること: `Column(mainAxisSize: min)` / `shrinkWrap` の ListView)。
  /// false = [FowSpec.heightFactor] の高さ(入りきらなければ空いているぶん)。
  final bool fitContent;

  /// [kTetherIconExtent](ボタンのアイコンの大きさ)。
  final double iconExtent;

  /// 親の FOW(下にドックしている。ownerId)を、このパネルの高さぶん持ち上げる (D-517)。親の中のボタン(コンポーザーの
  /// ツールバーの絵文字)から下に開く子のパネル用: 親は子の高さぶん枠を伸ばし([FowChildGap] が中身を上へ押し出す、D-068)、
  /// パネルは持ち上がったボタンにつながって**下へ**出る(入力欄を覆わない)。開く側は [preferredSide] に固定する。
  final bool liftOwner;
}

/// FOW type (原典: UI_Elements「FOWタイプ（3種）」).
enum FowPanelType { widget, interstitial, system }

/// FOW の横位置 (D-209): 最大幅がカラムより狭いときにどちらへ寄せるか。
enum FowHAlign { start, center, end }

/// FOW confirm modes (原典: UI_status confirmMode + 何をやる.md Stickオプション).
enum FowConfirmMode { immediate, confirm, saveDiscard, stick }

/// Presentation spec for an entry on the `fow` layer.
///
/// FOWs dock to the bottom edge as resizable panels. When several are open
/// they stack bottom-up: the newest is at the very bottom, older ones are
/// pushed above it (ワイヤーフレーム: コンポーザーの下に絵文字パネル).
class FowSpec {
  FowSpec({
    this.type = FowPanelType.widget,
    this.confirmMode = FowConfirmMode.immediate,
    double initialHeightFactor = 0.45,
    this.minHeightFactor = 0.2,
    this.maxHeightFactor = 0.92,
    this.resizable = true,
    this.title,
    this.cancelText,
    this.confirmText,
    this.headerTrailing,
    this.headerLeading,
    this.footer,
    this.showHandle = true,
    this.avoidKeyboard = true,
    this.dockAboveFooter = false,
    this.stackChildrenOutside = false,
    this.columnIndex = 0,
    this.useAnchorColumn = false,
    this.maxWidth,
    this.bodyMove = true,
    List<double> heightStops = const [],
    this.freeAboveStops = false,
    this.freeBelowStops = false,
    this.theme,
    this.attachTop = false,
    this.anchor,
    this.anchorBelow,
    this.hAlign = FowHAlign.center,
    this.aboveSidebar = false,
    this.dimBehind = false,
    this.closeOnOutsideTap = false,
    this.barrierAboveOtherFows = false,
    this.spanColumnsBelow,
    this.stickCollapse = false,
    this.motion = true,
    this.tether,
  })  : heightStops = [...heightStops]..sort(),
        heightFactor = ValueNotifier(initialHeightFactor.clamp(minHeightFactor, maxHeightFactor));

  final FowPanelType type;
  final FowConfirmMode confirmMode;

  /// Current height as a fraction of the host height (mutable via the handle).
  final ValueNotifier<double> heightFactor;
  final double minHeightFactor;
  final double maxHeightFactor;
  final bool resizable;

  /// Header row (キャンセル / タイトル / 決定). Absent for stick / headerless widgets.
  final String? title;
  final String? cancelText;
  final String? confirmText;

  /// ヘッダー右側の空きスペースに置くコントロール (D-045: コンポーザーの
  /// 公開設定など)。[confirmText] より優先して右端に描画される。
  final Widget? headerTrailing;

  /// ヘッダー左側(キャンセルの代わり。共有 FOW のアカウント選択、D-170)。
  final Widget? headerLeading;

  /// フッター (D-517): 中身の下に置く行。ふつうは [FowFooter](上に細い線 + 左に状態の文 + 右に操作)。ドックする FOW では
  /// ハンドルより内側(下付きなら中身とハンドルの間)、ボタンにつながった形([tether])ではパネルの下の辺。
  final Widget? footer;
  final bool showHandle;
  bool chromeHidden = false;

  /// Lift the panel above the soft keyboard.
  final bool avoidKeyboard;

  /// stick FOW (D-047): キーボードが閉じているとき、根本をフッターメニューの
  /// **上**にドックする(通常 FOW は画面最下端まで覆う)。インセット値は
  /// [OverlayHost.fowDockInset] がレイアウトから供給する。
  final bool dockAboveFooter;

  /// 元のボタンを丸い線で囲む(ボタンにつながった FOW の見出しをつかんで離れた場所へ動かしたあと。どのボタンから
  /// 出たかを示す。ユーザー指定 2026-11-23「丸く外側を囲うだけ」)。アンカーがあるときだけ描く。
  bool anchorRing = false;

  /// The button that a detached panel can return to after visiting another column.
  ({Rect anchor, int column, FowTether tether, bool? below})? detachedButton;

  /// 子 FOW を、この FOW の**外側に積む**(下付きなら上へ、上付きなら下へ)。この FOW は持ち上げない(FowChildGap も 0)。
  /// コンポーザーのアクションバーから出すピッカー(ユーザー指定 2026-11-23「下付きの時は上方向、上付きの時は下向きに出現」)。
  final bool stackChildrenOutside;

  /// 高さの段階 (D-049): factor の昇順配列。ドラッグを離すと最も近い段階へ
  /// スナップする。空 = 段階なし(従来のシームレスな連続リサイズ)。
  /// 呼び出し側が実測から動的に差し替えてよい(コンポーザーの
  /// 「全部ピッタリ」段階など)。
  List<double> heightStops;

  /// 最上段より上へ**シームレスに**動かせるか(false = 最上段で止まる)。
  final bool freeAboveStops;

  /// 最下段より下へ**シームレスに**動かせるか(false = 最下段で止まる)。
  final bool freeBelowStops;

  /// パネルのテーマ (D-202): 指定するとクローム(ハンドル / ヘッダー / 背景)と本体をこのテーマで描く
  /// (黒背景のビューワーに置くダークモードの FOW など)。null = アプリのテーマ。
  final ThemeData Function(BuildContext context)? theme;

  /// ユーザーがハンドルでサイズ変更したか(呼び出し側の自動フィットが
  /// 手動調整を上書きしないための印。段階が切り替わったらリセットしてよい)。
  bool userResized = false;

  /// パネル**内部**のハンドル(D-053: リアクションピッカーの外縁ハンドル等、
  /// [showHandle] を消してコンテンツ側に置いたもの)がドラッグ中か。true の
  /// 間はホストが高さを即時反映する(アニメの追従遅延を出さない)。
  final ValueNotifier<bool> dragging = ValueNotifier(false);

  // ---- ドッキング (D-062/D-063/D-065) ----------------------------------
  // FOW はカラムの中心に揃い、**カラム枠内に収まる幅**でドックする。
  // FOW 内ヘッダー/フッター([FowMoveGrip])を掴んで動かすと:
  //  横 = 隣のカラムへ移動(**両端の壁に 50px 以上めり込ませると壁付けピン**)
  //  縦 = 付け先の切り替え(アプリヘッダー下付き ⇄ フッター/画面下端。
  //       アンカー FOW は上付き ⇄ 下付きの反転)— 左右と同じ 1 割で確定。
  // ドラッグハンドルは縦リサイズ専用(+クリックで FOW スイッチャー)。

  /// 本体(ヘッダー/フッター以外)も掴んで動かせるか (D-161)。既定 true。
  /// 本体全面がジェスチャーを取る部品(キャンバス等)なら false にする。
  bool bodyMove;

  /// ドラッグ中の横追従量([FowMoveGrip] が書く。離すとホストが精算)。
  final ValueNotifier<double> moveDx = ValueNotifier(0);

  /// ドラッグ中の縦追従量 (D-065)。
  final ValueNotifier<double> moveDy = ValueNotifier(0);

  /// 所属カラム(ホストの列スロット index。範囲外は clamp される)。
  int columnIndex;

  /// Resolve [columnIndex] from the anchor while the FOW is tethered.
  final bool useAnchorColumn;

  /// パネルの最大幅 (D-185): カラムより狭ければ [hAlign] の側に置く(既定は中央。RAi の入力ウィジェット幅に揃える等)。
  final double? maxWidth;

  /// サイドバーより前に出す (D-274)。サイドバーから開く FOW(RASQ アカウント)用: サイドバーは FOW のレイヤーより前にあるので、
  /// そのままだとサイドバーの下に隠れる。1 つでもこれが立った FOW があれば、FOW 群ごとサイドバーの前に描く。
  final bool aboveSidebar;

  /// パネルの外を押したら閉じる(キャンセルと同じ、D-607)。ふつうの FOW は後ろを触れるまま開いておくが、共有の FOW のように
  /// 用が済めば閉じるものは外を押して閉じる。上に別の FOW / ドロップダウン / シート / ダイアログが出ている間は閉じない
  /// (そこを押したのはこのパネルの続き)。
  final bool closeOnOutsideTap;

  /// Show this FOW's transparent barrier immediately behind its panel, above
  /// earlier FOWs. The entry must have a dismissible barrier behavior.
  final bool barrierAboveOtherFows;

  /// 後ろを暗くする(インタースティシャルでなくても)。[aboveSidebar] と組にして「ブラックアウトさせながら被さる」。
  final bool dimBehind;

  /// カラムの幅がこれより狭ければ、**全カラムにまたがって**出す (D-274)。2 カラムで、左カラムに入りきらない FOW 用。
  final double? spanColumnsBelow;

  /// 最大幅がカラムより狭いときの横位置 (D-209): 左 / 中央 / 右。アンカー付きなら [anchor] の横位置に寄せる。
  final FowHAlign hAlign;

  /// アプリヘッダーへの下付き (D-065)。false = 従来のフッター上/画面下端。
  /// FOW 内ヘッダー/フッターを縦へウィンドウ高さの 1 割以上動かすと切替。
  bool attachTop;

  /// 実物アクションボタン/バーへのアンカー (D-065、グローバル矩形)。
  /// 基本は下付き(ボタンの下辺に FOW 上辺)、下の余白が足りなければ
  /// 上付き。**別カラムへ動かした時点で壁付き表示に変更**(anchor は
  /// 解除され [pinnedWall] になる)。
  Rect? anchor;

  /// ボタンにつながった形で出す (D-513)。[anchor] があるときだけ効く(別カラムへ動かして anchor が外れたら、ふつうの FOW)。
  FowTether? tether;

  /// アンカーの下(true)/上(false)。null = 自動(余白で判定)。
  /// 縦ドラッグで確定する。
  bool? anchorBelow;

  /// 壁付けピン (D-063): -1 = 左の壁 / 1 = 右の壁 / 0 = なし。壁へ 50px
  /// 以上めり込ませると確定し、壁側に**最大高さ・検索ホーム幅**で張り付く
  /// (元画面を覆う中央最大化はしない)。内側へしきい値以上動かすと
  /// カラム揃えへ戻る。
  int pinnedWall = 0;

  /// カラム/最大化の変更をホストのレイアウトへ伝えるカウンター。
  final ValueNotifier<int> geometryRev = ValueNotifier(0);

  /// ホストが最後に置いた矩形(ホスト座標、目標の高さ。D-215: ビューワーがメディアを空きへ寄せるのに読む)。
  Rect? laidOut;

  /// 離したときの精算(ホストが列スロット幾何を知っているので毎ビルド
  /// 差し込む)。[FowMoveGrip] が onPanEnd で呼ぶ(dx = 横、dy = 縦)。
  void Function(double dx, double dy)? settleMove;

  // ---- 親子 FOW の回避伸縮 (D-068) --------------------------------------
  // 子 FOW(ownerId = この FOW の entry id)が付いている側と高さを
  // ホストのレイアウトがリアルタイムに書く。FOW ウィジェット内に置いた
  // [FowChildGap](高さ可変 padding)がこれを高さにして、アクションバーや
  // 入力部を子の反対側へ押し出す。子がいないときは 0。

  /// 上側(ヘッダー側)に付いている子 FOW の高さ。
  final ValueNotifier<double> childGapTop = ValueNotifier(0);

  /// 下側(フッター側)に付いている子 FOW の高さ。
  final ValueNotifier<double> childGapBottom = ValueNotifier(0);

  // ---- FOW スイッチャーのプレビュー (D-066) -----------------------------

  /// パネルを包む RepaintBoundary のキー。スイッチャーを開く直前にホストが
  /// ここからキャプチャする(名前だけでは判別しづらい、の対応)。
  final GlobalKey previewBoundaryKey = GlobalKey();

  /// 直近のキャプチャ。スイッチャーのカードに縮小表示される。
  ui.Image? switcherPreview;

  /// ✕/キャンセルの割り込み (D-066): 設定時、クロームのキャンセルボタンは
  /// **閉じずに**これを呼ぶ。プラグイン FOW が「画面そのままの確認
  /// ポップアップ」を出すための口(PROTOCOL `fow.open` の `onCancel` —
  /// プラグインは確認 FOW を開き、自分で `fow.close` する)。
  VoidCallback? interceptCancel;

  // ---- stick の展開 (D-340) ----------------------------------------------

  /// 最小段で stick に変形する FOW(AsTell のルーム FOW、TL の一時変更 FOW)。[confirmMode] が stick なら既定で stick 扱い。
  final bool stickCollapse;

  /// 本体が自分の状態で stick かどうかを答える口(常駐コンポーザーはフォーカスで展開する)。null = 最小段にいれば stick。
  bool Function()? stickState;

  /// stick → 展開モード(ハンドル / 空いたところのタップ)。null = 最上段へ。
  VoidCallback? onExpandStick;

  // ---- 出入りの動き (D-476) ----------------------------------------------

  /// 開く / 閉じるときにホストが動かすか(付け先の側からすべり込み + フェード、アンカーは少し拡大)。既定 true。
  /// **自分で出入りを動かす FOW は false**(二重に動かさない)。モーションの抑制(`MediaQuery.disableAnimations`)では常に動かさない。
  final bool motion;

  bool get canStick => stickCollapse || confirmMode == FowConfirmMode.stick;

  /// いま stick(畳まれている)か。
  bool get isStick => canStick && (stickState?.call() ?? (heightStops.length >= 2 && heightFactor.value <= heightStops.first + 0.01));

  /// stick を展開モードへ(ハンドル / 空いたところのタップ、D-340)。
  void expandStick() {
    if (onExpandStick case final f?) return f();
    if (heightStops.isEmpty) return;
    userResized = false;
    heightFactor.value = heightStops.last.clamp(minHeightFactor, maxHeightFactor);
  }

  bool get hasHeader => title != null || cancelText != null || confirmText != null || headerLeading != null || headerTrailing != null;

  /// Interstitial FOWs take the screen: scrim + barrier discard. Widget/system FOWs
  /// leave the content behind them interactive.
  bool get blocksContent => type == FowPanelType.interstitial;

  void resizeBy(double deltaFactor) {
    userResized = true;
    var lo = minHeightFactor;
    var hi = maxHeightFactor;
    if (heightStops.isNotEmpty) {
      // 段階の外側: free 指定が無い側は端の段階で止まる (D-049)。
      if (!freeBelowStops) lo = math.max(lo, heightStops.first);
      if (!freeAboveStops) hi = math.min(hi, heightStops.last);
    }
    heightFactor.value = (heightFactor.value - deltaFactor).clamp(lo, hi);
  }

  /// ドラッグ終了時: 段階の**間**にいるなら最も近い段階へスナップする。
  /// free 側の外側にいる場合はそのまま(シームレス)。
  void snapToStops() {
    if (heightStops.isEmpty) return;
    final v = heightFactor.value;
    if (freeBelowStops && v < heightStops.first) return;
    if (freeAboveStops && v > heightStops.last) return;
    var best = heightStops.first;
    for (final s in heightStops) {
      if ((v - s).abs() < (v - best).abs()) best = s;
    }
    heightFactor.value = best.clamp(minHeightFactor, maxHeightFactor);
  }
}

/// FOW の標準のフッター (D-517)。見出し(キャンセル / タイトル / 決定)と対になる下の行: 上に細い線([fowRimSide])、
/// 左に状態の文([leading]。件数など。小さい灰色の字)、右に操作([actions]。リセット / 閉じる などの文字のボタン)。
/// [FowSpec.footer] / `showTetheredPanel(footer:)` に渡す。ドックする FOW とボタンにつながったパネルで同じ見た目。
class FowFooter extends StatelessWidget {
  const FowFooter({super.key, this.leading, this.actions = const []});

  /// 左の状態の文(null なら空き)。
  final Widget? leading;

  /// 右の操作(左から順)。
  final List<Widget> actions;

  /// フッターの行の高さ(線を除く)。
  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final caption = (Theme.of(context).textTheme.bodySmall ?? const TextStyle()).copyWith(color: scheme.onSurfaceVariant);
    return Container(
      key: const ValueKey('rasqOverlay.fow.footer'),
      constraints: const BoxConstraints(minHeight: height),
      padding: const EdgeInsets.only(left: 16, right: 4),
      decoration: BoxDecoration(border: Border(top: fowRimSide(scheme))),
      child: Row(children: [
        Expanded(child: DefaultTextStyle.merge(style: caption, maxLines: 1, overflow: TextOverflow.ellipsis, child: leading ?? const SizedBox.shrink())),
        ...actions,
      ]),
    );
  }
}

/// FOW ウィジェット内に置く**高さ可変 padding** (D-068)。子 FOW がその側に
/// 付いている間はその高さに伸び(いなければ 0px)、アクションバーや入力部を
/// 子の反対側へ押し出して被らないようにする。コンポーザーはアクションバーの
/// 前後に 1 つずつ置く(子の付く方向は親側指定 — 親の付け先が変われば
/// 伸びる側も切り替わる)。
class FowChildGap extends StatelessWidget {
  const FowChildGap({super.key, required this.spec, this.top = false});
  final FowSpec spec;

  /// true = 上側(ヘッダー側)の子に反応する。false = 下側(フッター側)。
  final bool top;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
        valueListenable: top ? spec.childGapTop : spec.childGapBottom,
        builder: (context, gap, _) => AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOutCubic,
          height: gap,
        ),
      );
}

/// FOW の列スロット (D-062): ホストのカラム幾何(左端 x とカラム幅)。
/// アプリのレイアウト([OverlayHost.fowColumns])が供給する。
class FowColumnSlot {
  const FowColumnSlot({required this.x, required this.width});
  final double x;
  final double width;
}

/// FOW 内ヘッダー/フッターに被せる「掴んで移動」グリップ (D-062/D-065)。
/// pan で縦横どちらも拾う(タップは子へ通す)。離すとホストが精算し、
/// 横 = カラム中心へスナップ / 壁へ 50px 以上で壁付けピン、
/// 縦 = 付け先の切り替え(ヘッダー下付き ⇄ 下側 / アンカーの上付き ⇄
/// 下付き)。ハンドルの縦**リサイズ**とは掴む場所で役割分担する。
class FowMoveGrip extends StatelessWidget {
  const FowMoveGrip({super.key, required this.spec, required this.child});
  final FowSpec spec;
  final Widget child;

  void _reset() {
    spec.dragging.value = false;
    spec.moveDx.value = 0;
    spec.moveDy.value = 0;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onPanStart: (_) {
          spec.dragging.value = true;
          spec.moveDx.value = 0;
          spec.moveDy.value = 0;
        },
        onPanUpdate: (d) {
          spec.moveDx.value += d.delta.dx;
          spec.moveDy.value += d.delta.dy;
        },
        onPanEnd: (_) {
          final dx = spec.moveDx.value;
          final dy = spec.moveDy.value;
          _reset();
          spec.settleMove?.call(dx, dy);
        },
        onPanCancel: _reset,
        child: child,
      );
}
