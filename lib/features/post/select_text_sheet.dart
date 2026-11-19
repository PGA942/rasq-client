import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_design/rasq_design.dart';
import 'package:rasq_overlay/rasq_overlay.dart';

import '../../app/providers.dart';
import '../../l10n/l10n.dart';
import '../../text/inline_spans.dart';

/// シートの id。
const selectTextSheetId = 'post.selectText';

/// 「テキストを選択」(D-599): 投稿の本文**だけ**を選べるシート。TL のタイルは押す(スレッドへ)・長押し・スワイプと取り合うので
/// 直接は選ばせず、投稿のメニューからここを開く(§5 Q6)。リンク・ハッシュタグは押せない(選ぶための表示)。
Future<void> showSelectTextSheet(WidgetRef ref, String text) {
  final manager = ref.read(overlayManagerProvider);
  return manager.showBottomSheet<void>(
    id: selectTextSheetId,
    title: appL10n.postSelectTextTitle,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(RasqSpacing.page, 0, RasqSpacing.page, RasqSpacing.page),
      child: SelectionArea(
        key: const ValueKey('post.selectText.area'),
        child: RasqRichText(InlineSpans.parse(text, emojis: ref.read(emojiCacheProvider)), style: RasqTypography.body),
      ),
    ),
  );
}
