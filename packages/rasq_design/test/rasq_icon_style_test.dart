import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasq_design/rasq_design.dart';

Widget _wrap(RasqIconStyle style, Widget child) => MaterialApp(home: RasqIconStyleScope(style: style, monoColor: const Color(0xFFEC6C58), child: Scaffold(body: child)));

void main() {
  testWidgets('legacy style swaps glyphs, search and ASTell for Material icons (D-885)', (tester) async {
    await tester.pumpWidget(_wrap(RasqIconStyle.legacy, const Row(children: [RasqGlyphIcon(RasqGlyph.home, selected: true), RasqGlyphIcon(RasqGlyph.bookmark), RasqSearchIcon(), RasqAsTellIcon(selected: false)])));
    expect(find.byIcon(Icons.home), findsOneWidget);
    expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
    expect(find.byIcon(Icons.travel_explore), findsOneWidget);
    expect(find.byIcon(Icons.settings_input_antenna_outlined), findsOneWidget);
  });

  testWidgets('colour and mono styles keep the custom glyphs', (tester) async {
    for (final style in [RasqIconStyle.color, RasqIconStyle.mono]) {
      await tester.pumpWidget(_wrap(style, const RasqGlyphIcon(RasqGlyph.home, selected: true)));
      expect(find.byType(Icon), findsNothing);
      expect(find.descendant(of: find.byType(RasqGlyphIcon), matching: find.byType(CustomPaint)), findsOneWidget);
    }
    expect(RasqIconStyle.byName('nope'), RasqIconStyle.color);
  });
}
