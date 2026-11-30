import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../app/providers.dart';
import '../../app/rasq_links.dart' show rasqDeepLinkLocation;
import '../../app/rasq_open_link.dart';
import '../../backend/orgate_client.dart' show centralBaseUrlProvider;
import '../child_safe/child_safe_providers.dart' show childGateProvider;
import '../home/post_row.dart' show InlinePostFrame;
import '../post/open_link.dart' show openLinkFromPost;
import '../post/share_out.dart' show canShareExternally;
import '../profile/rasq_pages.dart' show RasqMarkdownView;
import '../vc/astell_actions.dart' show AstellRoomTile;
import '../vc/astell_links.dart';
import '../vc/astell_post_share.dart'
    show astellAccountForPost, parseSnsPostUrl;

final _singleLink = RegExp(r'^\S+$');

Uri? devicePlanBodyLink(String text) {
  if (!_singleLink.hasMatch(text)) return null;
  final url = Uri.tryParse(text);
  if (url == null || url.host.isEmpty || url.userInfo.isNotEmpty) return null;
  if (url.isScheme('https') || url.isScheme('http')) return url;
  if (!url.isScheme('rasq')) return null;
  if (url.host == 'astell' && astellRoomIdIn(text) != null) return url;
  return _appPostTarget(url) == null ? null : url;
}

RasqOpenTarget? _appPostTarget(Uri url) {
  if (!url.isScheme('rasq') || url.host != openLinkHost) return null;
  final target = RasqOpenTarget.parse(url.fragment);
  return target?.isPost == true ? target : null;
}

List<({String kind, String text, String? extra})> devicePlanBodyBlocks(
  String body,
) => RasqMarkdownView.blocks(
  body,
  linkBanners: true,
  bareBannerUrl: devicePlanBodyLink,
);

final _planPostProvider = FutureProvider.autoDispose.family<Post?, Uri>((
  ref,
  url,
) async {
  final target =
      _appPostTarget(url) ??
      rasqOpenTargetIn(url, ref.watch(centralBaseUrlProvider));
  final parsed = target == null ? parseSnsPostUrl(url.toString()) : null;
  final id = target?.postId ?? parsed?.id;
  if (id == null) return null;
  final account = astellAccountForPost(
    {
      'sns': target?.kind.name ?? parsed?.sns,
      'instance': target?.host ?? parsed?.instance,
    },
    ref.watch(usableSessionsProvider),
    prefer: ref.watch(currentAccountProvider),
  );
  final session = account == null
      ? null
      : ref.watch(sessionForAccountProvider(account.key));
  if (session == null) return null;
  final gate = ref.watch(childGateProvider);
  final post = await session.post(id).timeout(const Duration(seconds: 8));
  return !post.localOnly &&
          canShareExternally(post) &&
          gate.filterPosts([post]).isNotEmpty
      ? post
      : null;
});

class DevicePlanBody extends StatelessWidget {
  const DevicePlanBody(this.body, {super.key});
  final String body;

  @override
  Widget build(BuildContext context) => RasqMarkdownView(
    body,
    linkBanners: true,
    bareBannerUrl: devicePlanBodyLink,
    bannerBuilder: (_, url, label) => _PlanLinkPreview(url: url, label: label),
  );
}

class _PlanLinkPreview extends ConsumerWidget {
  const _PlanLinkPreview({required this.url, required this.label});
  final Uri url;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roomId = astellRoomIdIn(url.toString());
    final isRoomLink =
        roomId != null &&
        (url.host == 'astell' ||
            url.host.startsWith('astell.') ||
            url.pathSegments.firstOrNull == 'astell');
    if (isRoomLink) {
      if (ref.watch(childGateProvider).routeBlockReason('/astell/room') ==
          null) {
        final room = ref.watch(astellRoomProvider(roomId)).asData?.value;
        if (room != null && canShareAstellRoomExternally(room)) {
          return SizedBox(height: 216, child: AstellRoomTile(room: room));
        }
      }
    } else if (url.userInfo.isEmpty) {
      final post = ref.watch(_planPostProvider(url)).asData?.value;
      if (post != null) return InlinePostFrame(post: post);
    }
    return RasqLinkBanner(
      url: url,
      title: label.isEmpty ? null : label,
      onTap: () {
        if (url.isScheme('rasq')) {
          final location = rasqDeepLinkLocation(url);
          if (location != null) unawaited(context.push<void>(location));
        } else if (url.userInfo.isEmpty) {
          unawaited(openLinkFromPost(context, url));
        }
      },
    );
  }
}
