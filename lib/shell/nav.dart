import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart' show RasqGlyph, RasqSizes, rasqUltraLowResource;

import '../features/child_safe/child_safe_providers.dart' show childGateProvider;
import '../l10n/l10n.dart';
import '../session/session_providers.dart' show sessionsProvider;

/// カラム幅と FOW の表示位置を計算するときも、ナビゲーションの実寸を使う。
const rasqNavRailWidth = 72.0;
const rasqNavFooterBorder = 1.2;

bool usesTabletShell(double width) => !rasqUltraLowResource && width >= RasqSizes.tabletBreakpoint;

final settingsNavigationVisibleProvider = Provider<bool>((ref) =>
    !ref.watch(childGateProvider).locked &&
    ref.watch(sessionsProvider).value?.isLoggedIn == true);

/// Global navigation destinations (ホーム / 検索・トレンド / AsTell / 通知 / DM).
/// ホーム・通知・DM は RASQ 独自のアイコン([RasqGlyph])、検索・ASTell は画像のアイコン。
enum RasqNavTab {
  home(Icons.home_outlined, Icons.home, RasqGlyph.home),
  search(Icons.travel_explore_outlined, Icons.travel_explore),
  vc(Icons.settings_input_antenna_outlined, Icons.settings_input_antenna),
  notifications(Icons.notifications_none, Icons.notifications, RasqGlyph.notify),
  dm(Icons.mail_outline, Icons.mail, RasqGlyph.dm);

  const RasqNavTab(this.icon, this.selectedIcon, [this.glyph]);

  String get label => switch (this) {
        RasqNavTab.home => appL10n.shellNavHome,
        RasqNavTab.search => appL10n.shellNavSearch,
        RasqNavTab.vc => 'ASTell',
        RasqNavTab.notifications => appL10n.shellNavNotifications,
        RasqNavTab.dm => 'DM',
      };

  String get path => switch (this) {
        RasqNavTab.home => '/home',
        RasqNavTab.search => '/search',
        RasqNavTab.vc => '/vc',
        RasqNavTab.notifications => '/notifications',
        RasqNavTab.dm => '/dm',
      };

  final IconData icon;
  final IconData selectedIcon;

  /// RASQ 独自のアイコン (2026-12-10)。あれば [icon] / [selectedIcon] の代わりに出す。
  final RasqGlyph? glyph;
}
