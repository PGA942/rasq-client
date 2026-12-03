import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_client/app/navigation.dart';
import 'package:rasq_client/app/providers.dart';
import 'package:rasq_client/app/router.dart';
import 'package:rasq_client/features/compose/compose_target.dart';
import 'package:rasq_client/features/compose/composer_sheet.dart';
import 'package:rasq_client/features/device_plans/device_plan_adjustment.dart';
import 'package:rasq_client/features/home/action_bar_edit_sheet.dart';
import 'package:rasq_client/features/home/create_fow.dart';
import 'package:rasq_client/features/home/home_screen.dart';
import 'package:rasq_client/features/notifications/notifications_screen.dart';
import 'package:rasq_client/features/plugins/slot_plugins.dart'
    show rootMessengerKeyProvider;
import 'package:rasq_client/features/post/share_fow.dart';
import 'package:rasq_client/features/post/post_detail_screen.dart';
import 'package:rasq_client/features/trend/tendency_fows.dart';
import 'package:rasq_client/features/vc/astell_fows.dart';
import 'package:rasq_client/shell/rasq_account_fow.dart';
import 'package:rasq_client/shell/third_column.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import 'demo_data.dart';
import 'demo_script.dart';

/// Invokes the app's normal entry points in the isolated recording app.
class DemoActions {
  DemoActions(this.ref, this.data, {Post? post, required this.expectRoute})
    : post = post ?? data.posts.first,
      _overlays = ref.read(overlayManagerProvider);

  final WidgetRef ref;
  final DemoData data;
  final Post post;
  final ValueChanged<String> expectRoute;
  final OverlayManager _overlays;
  final _opened = <RasqOverlayEntry>[];

  void perform(DemoOperation action) {
    _opened.removeWhere((entry) => !identical(_overlays.byId(entry.id), entry));
    if (action == DemoOperation.close) {
      if (_opened.isNotEmpty) _close(_opened.removeLast());
      return;
    }
    if (action == DemoOperation.expand) {
      _opened.lastOrNull?.fow?.resizeBy(-0.2);
      return;
    }
    final page = ref.read(rootMessengerKeyProvider).currentContext;
    if (page == null ||
        (action.overlayId != null && _overlays.contains(action.overlayId!))) {
      return;
    }
    final before = _overlays.entries.toSet();
    if (_overlays.topBlocking case final top? when !_opened.contains(top)) {
      return;
    }
    switch (action) {
      case DemoOperation.compose:
        unawaited(runCreateAction(page, ref, 'post', postText: post.body));
      case DemoOperation.quote:
        unawaited(
          showComposer(ref, ComposeQuote(post), initialText: post.body),
        );
      case DemoOperation.emoji:
        _pressComposer('composer.tool.emoji');
      case DemoOperation.markup:
        _pressComposer('composer.tool.mfm');
      case DemoOperation.poll:
        _pressComposer('composer.tool.poll');
      case DemoOperation.warning:
        _pressComposer('composer.tool.cw');
      case DemoOperation.drafts:
        _pressComposer('composer.drafts');
      case DemoOperation.preview:
        _pressComposer('composer.preview');
      case DemoOperation.share:
        unawaited(showPostShareFow(ref, post));
      case DemoOperation.astell:
        unawaited(
          openAstellPreviewFow(page, ref, data.astell.recommended.first),
        );
      case DemoOperation.astellScheduled:
        unawaited(openAstellPreviewFow(page, ref, data.astell.upcoming.first));
      case DemoOperation.astellCreate:
        unawaited(openAstellCreateFow(page, ref));
      case DemoOperation.calendar:
        unawaited(showDevicePlanAdjustment(page, ref, data.plans.first));
      case DemoOperation.calendarCreate:
        unawaited(
          showDevicePlanCreation(page, ref, initialStart: data.plans.first.end),
        );
      case DemoOperation.accounts:
        unawaited(openRasqAccountFow(ref));
      case DemoOperation.notificationSettings:
        unawaited(showNotificationPrefs(ref));
      case DemoOperation.trendGenres:
        unawaited(openGenreFow(page, ref));
      case DemoOperation.trendTendency:
        unawaited(openTendencyFow(page, ref));
      case DemoOperation.actionBar:
        unawaited(showActionBarEditSheet(ref));
      case DemoOperation.avatarPreview:
        final home = _find(page, (element) => element.widget is HomeScreen);
        final tile = _find(home, (element) {
          final view = element.widget;
          return view is RasqPostTile && view.author.id == post.author.id;
        });
        _press(tile, 'post.avatar', longPress: true);
      case DemoOperation.threadInPane:
        final home = _find(page, (element) => element.widget is HomeScreen);
        if (home != null &&
            MediaQuery.sizeOf(home).width >= RasqSizes.tabletBreakpoint) {
          home.pushPost(post);
        }
      case DemoOperation.authorInPane:
        final thread = _find(
          page,
          (element) =>
              element.widget is PostDetailScreen &&
              element
                      .getInheritedWidgetOfExactType<PaneScope>()
                      ?.entry
                      ?.location !=
                  null,
        );
        final location = thread
            ?.getInheritedWidgetOfExactType<PaneScope>()
            ?.entry
            ?.location;
        if (thread != null && location != null) {
          expectRoute(Uri.parse(location).path);
          thread.pushUser(post.author, account: post.account.key);
        }
      case DemoOperation.paneHistory:
        _press(page, 'thirdColumn.back.button', longPress: true);
      case DemoOperation.backToTimeline:
        if (_opened.any((entry) => entry.id == 'thirdColumn.back')) {
          expectRoute(Routes.home);
          _overlays.close(
            'thirdColumn.back',
            result: (null as ThirdColumnEntry?,),
          );
        }
      case DemoOperation.exEditTools:
        _press(page, 'exedit.genre.object');
      case DemoOperation.exEditShape:
        _press(page, 'exedit.addShape');
      case DemoOperation.expand || DemoOperation.close:
        break;
    }
    _opened.addAll(_overlays.entries.where((entry) => !before.contains(entry)));
  }

  void _pressComposer(String key) {
    final root = _opened
        .where((entry) => entry.id == composerFowId)
        .firstOrNull
        ?.fow
        ?.previewBoundaryKey
        .currentContext;
    _press(root, key);
  }

  void _press(BuildContext? root, String key, {bool longPress = false}) {
    final widget = _find(
      root,
      (element) => element.widget.key == ValueKey(key),
    )?.widget;
    final press = switch (widget) {
      RasqActionButton() => longPress ? widget.onLongPress : widget.onTap,
      GestureDetector() => longPress ? widget.onLongPress : widget.onTap,
      InkWell() when !longPress => widget.onTap,
      TextButton() when !longPress => widget.onPressed,
      _ => null,
    };
    press?.call();
  }

  Element? _find(BuildContext? root, bool Function(Element) matches) {
    Element? result;
    void visit(Element element) {
      if (result != null || !element.mounted) return;
      if (matches(element)) {
        result = element;
      } else {
        element.visitChildren(visit);
      }
    }

    if (root is Element) visit(root);
    return result;
  }

  void clear() {
    for (final entry in _opened.reversed) {
      _close(entry);
    }
    _opened.clear();
  }

  void _close(RasqOverlayEntry entry) {
    if (identical(_overlays.byId(entry.id), entry)) {
      _overlays.close(entry.id, reason: OverlayCloseReason.discard);
    }
  }
}
