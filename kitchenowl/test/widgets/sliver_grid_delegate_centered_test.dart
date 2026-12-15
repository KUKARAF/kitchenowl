import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenowl/widgets/sliver_grid_delegate_centered.dart';

void main() {
  // The test surface is 800 wide, so 4 columns are 200 wide each.
  Future<void> pumpGrid(
    WidgetTester tester,
    int count, {
    TextDirection textDirection = TextDirection.ltr,
    double spacing = 0,
    bool centered = true,
  }) =>
      tester.pumpWidget(Directionality(
        textDirection: textDirection,
        child: CustomScrollView(
          slivers: [
            SliverGrid(
              gridDelegate: centered
                  ? SliverGridDelegateCenteredLastRow(
                      childCount: count,
                      crossAxisCount: 4,
                      crossAxisSpacing: spacing,
                    )
                  : SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: spacing,
                    ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => SizedBox.expand(key: ValueKey(i)),
                childCount: count,
              ),
            ),
          ],
        ),
      ));

  List<Rect> rects(WidgetTester tester, int count) => [
        for (int i = 0; i < count; i++) tester.getRect(find.byKey(ValueKey(i))),
      ];

  testWidgets('builds without children', (tester) async {
    await pumpGrid(tester, 0);
    expect(tester.takeException(), isNull);
    expect(find.byType(SizedBox), findsNothing);
  });

  testWidgets('centers a single item', (tester) async {
    await pumpGrid(tester, 1);
    expect(rects(tester, 1), [const Rect.fromLTWH(300, 0, 200, 200)]);
  });

  testWidgets('centers only the partial last row', (tester) async {
    await pumpGrid(tester, 6);
    expect(rects(tester, 6), [
      for (int i = 0; i < 4; i++) Rect.fromLTWH(i * 200, 0, 200, 200),
      const Rect.fromLTWH(200, 200, 200, 200),
      const Rect.fromLTWH(400, 200, 200, 200),
    ]);
  });

  testWidgets('keeps the order when centering in RTL', (tester) async {
    await pumpGrid(tester, 6, textDirection: TextDirection.rtl);
    expect(rects(tester, 6), [
      for (int i = 0; i < 4; i++) Rect.fromLTWH(600 - i * 200, 0, 200, 200),
      const Rect.fromLTWH(400, 200, 200, 200),
      const Rect.fromLTWH(200, 200, 200, 200),
    ]);
  });

  for (final textDirection in TextDirection.values) {
    testWidgets('full rows match the stock grid (${textDirection.name})',
        (tester) async {
      await pumpGrid(tester, 8,
          textDirection: textDirection, spacing: 8, centered: false);
      final stock = rects(tester, 8);
      await pumpGrid(tester, 8, textDirection: textDirection, spacing: 8);
      expect(rects(tester, 8), stock);
    });

    testWidgets('centers with spacing (${textDirection.name})', (tester) async {
      await pumpGrid(tester, 3, textDirection: textDirection, spacing: 8);
      final row = rects(tester, 3);
      expect(row[1].center.dx, 400);
      expect(row[0].center.dx + row[2].center.dx, 800);
    });
  }

  testWidgets('recenters when the number of items changes', (tester) async {
    await pumpGrid(tester, 2);
    expect(rects(tester, 2).map((r) => r.left), [200, 400]);
    await pumpGrid(tester, 3);
    expect(rects(tester, 3).map((r) => r.left), [100, 300, 500]);
    await pumpGrid(tester, 1);
    expect(rects(tester, 1).map((r) => r.left), [300]);
  });
}
