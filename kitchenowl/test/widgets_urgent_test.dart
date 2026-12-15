import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/services/urgent_service.dart';
import 'package:kitchenowl/widgets/shopping_item.dart';
import 'package:kitchenowl/widgets/urgent.dart';
import 'package:material_ui/material_ui.dart';

import 'services/urgent_service_test.dart' show FakeStorage;

void main() {
  const milk = ShoppinglistItem(id: 17, name: 'Milk', description: '2');
  final red = Colors.red.shade700;

  Future<void> pump(WidgetTester tester, {required bool grid}) async {
    UrgentService.setInstance(UrgentService(
      client: MockClient((r) async => http.Response('{}', 200)),
      storage: FakeStorage(),
    ));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          const UrgentCategoryTitle(name: 'Dairy', items: [milk]),
          SizedBox(
            width: 150,
            height: 150,
            child: ShoppingItemWidget<ShoppinglistItem>(
              item: milk,
              selected: grid,
              gridStyle: grid,
            ),
          ),
        ]),
      ),
    ));
  }

  Future<void> mark(WidgetTester tester) async {
    await tester.runAsync(() => UrgentService.getInstance()
        .setUrgent(const Household(id: 1, name: 'Home'), milk, true));
    await tester.pumpAndSettle();
  }

  testWidgets('urgent card and category turn red', (tester) async {
    await pump(tester, grid: true);
    expect(tester.widget<Card>(find.byType(Card)).color, isNot(red));
    expect(tester.widget<Text>(find.text('Dairy')).style?.color, isNull);

    await mark(tester);
    expect(tester.widget<Card>(find.byType(Card)).color, red);
    expect(tester.widget<Text>(find.text('Dairy')).style?.color, red);
  });

  testWidgets('urgent list tile turns red', (tester) async {
    await pump(tester, grid: false);
    await mark(tester);
    final color = tester.widget<Text>(find.text('Milk')).style!.color!;
    expect(color.withAlpha(255), red.withAlpha(255));
  });
}
