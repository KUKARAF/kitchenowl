import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:kitchenowl/models/household.dart';
import 'package:kitchenowl/models/item.dart';
import 'package:kitchenowl/models/shoppinglist.dart';
import 'package:kitchenowl/services/api/api_service.dart';
import 'package:kitchenowl/services/storage/storage.dart';

/// Which products are urgent. The state lives on the priority-notify server, not in KitchenOwl,
/// so this works with an unmodified KitchenOwl server.
///
/// A product stays urgent until it is unmarked or no longer on any shopping list.
class UrgentService extends ChangeNotifier {
  static const serverUrl = String.fromEnvironment(
    'URGENT_SERVER_URL',
    defaultValue: 'https://notifications.osmosis.page',
  );
  static const _path = '/api/produce/urgent';
  static const _tokenKey = 'URGENT_TOKEN';
  static const _timeout = Duration(seconds: 10);

  static UrgentService _instance = UrgentService();
  static UrgentService getInstance() => _instance;
  @visibleForTesting
  static void setInstance(UrgentService service) => _instance = service;

  final http.Client _client;
  final Storage _storage;

  /// Loads the household's lists from the server, or null when that fails.
  final Future<List<ShoppingList>?> Function(Household) _loadLists;

  /// Urgent products as the server returned them, by KitchenOwl item id.
  Map<int, Map<String, dynamic>> _urgent = {};

  /// Bumped by every local change, so an older response can't overwrite it.
  int _revision = 0;

  /// Local changes the server has not answered yet.
  int _pending = 0;

  bool _refreshing = false;
  bool _refreshAgain = false;

  UrgentService({
    http.Client? client,
    Storage? storage,
    Future<List<ShoppingList>?> Function(Household)? loadLists,
  })  : _client = client ?? http.Client(),
        _storage = storage ?? SecureStorage.getInstance(),
        _loadLists = loadLists ??
            ((household) =>
                ApiService.getInstance().getShoppingLists(household));

  /// Only products on a shopping list are shown as urgent, not recent items or search results.
  bool isUrgent(Item item) =>
      item is ShoppinglistItem && _urgent.containsKey(item.id);

  Future<String?> readToken() async {
    final token = (await _storage.read(key: _tokenKey))?.trim();
    return (token?.isEmpty ?? true) ? null : token;
  }

  Future<void> writeToken(String token) async {
    if (token.trim().isEmpty) {
      await _storage.delete(key: _tokenKey);
    } else {
      await _storage.write(key: _tokenKey, value: token.trim());
    }
    _revision++;
    _urgent = {};
    notifyListeners();
  }

  /// Marks or unmarks a product. Returns false if the server did not accept it.
  Future<bool> setUrgent(Household household, Item item, bool urgent) async {
    if (item.id == null) return false;
    final previous = _urgent[item.id];
    _pending++;
    _update(item.id!, urgent ? _toJson(household, item) : null);
    final ok = urgent
        ? await _mark(household, item)
        : await _clear(household.id, item.id!);
    _pending--;
    _revision++;
    if (!ok) _update(item.id!, previous);

    return ok;
  }

  /// Fetches the urgent products of a household, then clears those that were bought or removed
  /// (by any client, including the official app) and updates renamed or recategorized ones.
  Future<void> refresh(Household household) async {
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _refreshAgain = false;
        await _refresh(household);
      } while (_refreshAgain);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _refresh(Household household) async {
    if (_pending > 0) return;
    final revision = _revision;
    final res = await _send('GET', '?household_id=${household.id}');
    if (res == null || res.statusCode != 200 || revision != _revision) return;

    final items = List<Map<String, dynamic>>.from(
      jsonDecode(utf8.decode(res.bodyBytes))['items'],
    );
    final urgent = {for (final e in items) e['item_id'] as int: e};
    if (!_sameKeys(urgent, _urgent)) {
      _urgent = urgent;
      notifyListeners();
    } else {
      _urgent = urgent;
    }
    if (urgent.isEmpty) return;

    // Must be loaded after the urgent products, and from the server: with an older or cached
    // list, a product someone just added and marked would look removed.
    final lists = await _loadLists(household);
    if (lists == null) return;
    final onList = {
      for (final list in lists)
        for (final item in list.items) item.id: item,
    };
    for (final entry in urgent.entries) {
      if (!_urgent.containsKey(entry.key)) continue; // unmarked meanwhile
      final item = onList[entry.key];
      if (item == null) {
        if (await _clear(household.id, entry.key)) _update(entry.key, null);
      } else if (item.name != entry.value['name'] ||
          item.category?.id != entry.value['category_id'] ||
          item.category?.name != entry.value['category_name']) {
        await _mark(household, item);
      }
    }
  }

  void _update(int itemId, Map<String, dynamic>? value) {
    _revision++;
    _urgent = Map.of(_urgent);
    if (value == null) {
      _urgent.remove(itemId);
    } else {
      _urgent[itemId] = value;
    }
    notifyListeners();
  }

  Map<String, dynamic> _toJson(Household household, Item item) => {
        'household_id': household.id,
        'item_id': item.id,
        'name': item.name,
        'category_id': item.category?.id,
        'category_name': item.category?.name,
      };

  Future<bool> _mark(Household household, Item item) async =>
      (await _send('POST', '', _toJson(household, item)))?.statusCode == 200;

  Future<bool> _clear(int householdId, int itemId) async =>
      (await _send('DELETE', '/$householdId/$itemId'))?.statusCode == 204;

  Future<http.Response?> _send(
    String method,
    String suffix, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      final token = await readToken();
      if (token == null) return null;
      final request = http.Request(method, Uri.parse('$serverUrl$_path$suffix'))
        ..headers['Authorization'] = 'Bearer $token';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }

      return await http.Response.fromStream(
        await _client.send(request).timeout(_timeout),
      ).timeout(_timeout);
    } catch (e) {
      debugPrint('Urgent products: $method failed: $e');

      return null;
    }
  }

  static bool _sameKeys(Map<int, Object> a, Map<int, Object> b) =>
      a.length == b.length && a.keys.every(b.containsKey);
}
