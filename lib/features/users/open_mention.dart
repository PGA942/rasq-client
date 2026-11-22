import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rasq_models/rasq_models.dart';

import '../../app/navigation.dart';
import '../../app/providers.dart';
import '../../l10n/l10n.dart';

/// 文中の @メンション → その人のページ (D-560 の項目のものを D-657 / D-658 で共通に)。
/// [host] = その文を書いた人のサーバー(`@name` だけのとき)。[account] = 引くのに使うアカウント。
Future<void> openMention(BuildContext context, WidgetRef ref, {required String handle, required String host, String? account}) async {
  final session = ref.read(sessionForAccountProvider(account));
  final messenger = ScaffoldMessenger.maybeOf(context);
  final notFound = context.l10n.usersFieldMentionNotFound('@$handle@$host');
  UserProfile? p;
  try {
    p = await session?.userByHandle(handle, host: host == session.account.instance ? null : host);
  } catch (e) {
    debugPrint('mention: $e');
  }
  if (!context.mounted) return;
  if (p == null) {
    messenger?.showSnackBar(SnackBar(content: Text(notFound)));
    return;
  }
  context.pushUser(p.summary, account: account);
}
