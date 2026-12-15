import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kitchenowl/models/category.dart';
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/storage/storage.dart';
import 'package:kitchenowl/services/urgent_service.dart';

class FakeStorage extends Storage {
  final values = <String, String>{'URGENT_TOKEN': 'secret'};
  @override
  Future<void> delete({required String key}) async => values.remove(key);
  @override
  Future<String?> read({required String key}) async => values[key];
  @override
  Future<void> write({required String key, required String value}) async =>
      values[key] = value;
}

/// Behaves like /api/produce/urgent.
class FakeServer {
  final items = <int, Map<String, dynamic>>{};
  final requests = <String>[];
  bool down = false;

  Future<http.Response> handle(http.Request request) async {
    requests.add('${request.method} ${request.url.path}');
    expect(request.headers['Authorization'], 'Bearer secret');
    if (down) return http.Response('', 500);
    switch (request.method) {
      case 'GET':
        return http.Response(
          jsonEncode({'categories': [], 'items': items.values.toList()}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      case 'POST':
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        items[body['item_id']] = body;
        return http.Response(jsonEncode(body), 200,
            headers: {'content-type': 'application/json; charset=utf-8'});
      default:
        items.remove(int.parse(request.url.pathSegments.last));
        return http.Response('', 204);
    }
  }
}

void main() {
  const household = Household(id: 1, name: 'Home');
  const dairy = Category(id: 4, name: 'Nabiał');
  const milk = ShoppinglistItem(id: 17, name: 'Mleko', category: dairy);

  late FakeServer server;
  late List<ShoppingList>? lists;
  late UrgentService service;

  setUp(() {
    server = FakeServer();
    lists = const [
      ShoppingList(id: 1, name: 'List', items: [milk]),
    ];
    service = UrgentService(
      client: MockClient(server.handle),
      storage: FakeStorage(),
      loadLists: (_) async => lists,
    );
  });

  test('marks and unmarks', () async {
    expect(await service.setUrgent(household, milk, true), isTrue);
    expect(service.isUrgent(milk), isTrue);
    expect(server.items[17], {
      'household_id': 1,
      'item_id': 17,
      'name': 'Mleko',
      'category_id': 4,
      'category_name': 'Nabiał',
    });

    expect(await service.setUrgent(household, milk, false), isTrue);
    expect(service.isUrgent(milk), isFalse);
    expect(server.items, isEmpty);
  });

  test('rolls back when the server fails', () async {
    server.down = true;
    expect(await service.setUrgent(household, milk, true), isFalse);
    expect(service.isUrgent(milk), isFalse);
  });

  test('refresh shows what another phone marked', () async {
    await service.setUrgent(household, milk, true);
    final other = UrgentService(
      client: MockClient(server.handle),
      storage: FakeStorage(),
      loadLists: (_) async => lists,
    );
    await other.refresh(household);
    expect(other.isUrgent(milk), isTrue);
    expect(server.items, hasLength(1));
  });

  test('clears products that left every list', () async {
    await service.setUrgent(household, milk, true);
    lists = const [ShoppingList(id: 1, name: 'List')];
    await service.refresh(household);
    expect(service.isUrgent(milk), isFalse);
    expect(server.items, isEmpty);
  });

  test('keeps products when the lists cannot be loaded', () async {
    await service.setUrgent(household, milk, true);
    lists = null;
    await service.refresh(household);
    expect(service.isUrgent(milk), isTrue);
    expect(server.items, hasLength(1));
  });

  test('keeps the last state when the server is down', () async {
    await service.setUrgent(household, milk, true);
    server.down = true;
    await service.refresh(household);
    expect(service.isUrgent(milk), isTrue);
  });

  test('updates the category after it changed', () async {
    await service.setUrgent(household, milk, true);
    lists = const [
      ShoppingList(id: 1, name: 'List', items: [
        ShoppinglistItem(
          id: 17,
          name: 'Mleko',
          category: Category(id: 5, name: 'Vegan'),
        ),
      ]),
    ];
    await service.refresh(household);
    expect(server.items[17]!['category_name'], 'Vegan');
  });

  test('sends nothing without a token', () async {
    await service.writeToken('');
    await service.refresh(household);
    expect(server.requests, isEmpty);
  });

  test('only items on a list count as urgent', () async {
    await service.setUrgent(household, milk, true);
    expect(service.isUrgent(const Item(id: 17, name: 'Mleko')), isFalse);
  });
}
