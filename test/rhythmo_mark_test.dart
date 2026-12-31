import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rhythmo/core/design/design.dart';
import 'package:rhythmo/core/widgets/rhythmo_mark.dart';

void main() {
  testWidgets('logo mark displays the small-size artwork at its requested size',
      (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Center(child: RhythmoMark(size: 32)),
      ),
    );

    expect(tester.getSize(find.byType(RhythmoMark)), const Size(32, 32));
    expect(
      find.descendant(
        of: find.byType(RhythmoMark),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Image &&
              w.image is AssetImage &&
              (w.image as AssetImage).assetName ==
                  'assets/icon/rhythmo-mark.png',
        ),
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('ریتمو'), findsOneWidget);
  });

  test('logo tile matches the app icon background', () {
    expect(RhythmoColors.markTile, const Color(0xFF0B0D16));
  });
}
