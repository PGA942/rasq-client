import 'package:flutter/material.dart';
import 'package:rasq_design/rasq_design.dart';

import '../../l10n/l10n.dart';

/// 通報・異議申立ての任意の連絡先の欄と、運営の鍵で包んで送ることの説明 (D-824)。中身は送る前に
/// `sendWithOptionalContact`(lib/backend/staff_pii/staff_pii_keys.dart)が包む。
class StaffPiiContactField extends StatelessWidget {
  const StaffPiiContactField({super.key, required this.controller});
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(RasqSpacing.page, RasqSpacing.sm, RasqSpacing.page, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.staffPiiContactLabel, style: RasqTypography.bodySmall),
        const SizedBox(height: 4),
        RasqInput(key: const ValueKey('staffPii.contact'), controller: controller, hintText: l.staffPiiContactHint, keyboardType: TextInputType.emailAddress),
        const SizedBox(height: 4),
        Text(l.staffPiiContactCaption, style: RasqTypography.caption.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ]),
    );
  }
}
