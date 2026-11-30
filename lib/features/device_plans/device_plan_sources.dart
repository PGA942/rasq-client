import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../l10n/l10n.dart';
import '../child_safe/child_safe_providers.dart';
import '../post/share_out.dart';
import '../vc/astell_links.dart';
import '../vc/astell_models.dart';
import '../vc/astell_post_share.dart' show postWebUrl;
import 'device_plan_widgets.dart';
import 'device_plans.dart';

String _planTitle(String text, String fallback) {
  final line = text.trim().split(RegExp(r'[\r\n]')).first;
  return line.isEmpty ? fallback : String.fromCharCodes(line.runes.take(100));
}

String? _publicUrl(Uri? url) =>
    url != null &&
        url.userInfo.isEmpty &&
        url.host.isNotEmpty &&
        (url.scheme == 'https' || url.scheme == 'http')
    ? url.toString()
    : null;

DevicePlanDraft astellPlanDraft(AstellRoom room) {
  final shareable = canShareAstellRoomExternally(room);
  final link = shareable ? _publicUrl(Uri.tryParse(room.shareUrl ?? '')) : null;
  return DevicePlanDraft(
    source: 'astell:${room.id}',
    title: room.visibility == 'public'
        ? _planTitle(room.title, appL10n.devicePlansAstell)
        : appL10n.devicePlansAstell,
    at: room.scheduledAt,
    body: shareable ? astellRoomLink(room) : '',
    link: link,
  );
}

DevicePlanDraft postPlanDraft(Post post) {
  final approved = !post.localOnly && canShareExternally(post);
  final link = approved ? _publicUrl(post.url) : null;
  final inline = approved ? _publicUrl(postWebUrl(post)) : null;
  return DevicePlanDraft(
    source: 'post:${link ?? post.key}',
    title: approved
        ? _planTitle(post.body, appL10n.devicePlansPost)
        : appL10n.devicePlansPost,
    at: devicePlanDateIn(post.body, now: DateTime.now()),
    body: inline ?? '',
    link: link,
  );
}

bool postHasPlanDate(Post post) =>
    devicePlanDateIn(post.body, now: DateTime.now()) != null ||
    _sharedAstellRoom(post) != null;

// Do not resolve room references contained in a non-public post.
String? _sharedAstellRoom(Post post) =>
    !post.localOnly && canShareExternally(post)
    ? astellRoomIdIn(post.body)
    : null;

Future<void> showPostDevicePlanEditor(
  BuildContext context,
  WidgetRef ref,
  Post post,
) async {
  final draft = postPlanDraft(post);
  final existing =
      ref
          .read(devicePlansProvider)
          .value
          ?.any((plan) => plan.source == draft.source) ??
      false;
  final roomId = _sharedAstellRoom(post);
  if (!existing &&
      roomId != null &&
      ref.read(childGateProvider).routeBlockReason('/astell/room') == null) {
    try {
      final room = await ref
          .read(astellRoomProvider(roomId).future)
          .timeout(const Duration(seconds: 3));
      if (!context.mounted) return;
      if (room != null && room.scheduledAt != null) {
        await showDevicePlanEditor(context, astellPlanDraft(room));
        return;
      }
    } catch (_) {
      // The date written in the post is still available offline.
    }
  }
  if (context.mounted) await showDevicePlanEditor(context, draft);
}
