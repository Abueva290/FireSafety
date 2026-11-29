import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/product.dart';

/// One product in the basket and how many the customer wants.
class BasketItem {
  BasketItem(this.product, this.quantity);

  final Product product;
  int quantity;
}

/// The customer's quotation basket (like a shopping cart, but for prices).
class BasketService extends ChangeNotifier {
  // Keyed by product id, so adding the same product twice adds to its quantity.
  final Map<String, BasketItem> _items = {};

  /// Notes for the shop, typed on the basket page.
  String notes = '';

  List<BasketItem> get items => _items.values.toList();
  bool get isEmpty => _items.isEmpty;
  int get productCount => _items.length;
  int get totalUnits => _items.values.fold(0, (sum, i) => sum + i.quantity);

  int quantityOf(String productId) => _items[productId]?.quantity ?? 0;

  /// Adds [quantity] more of [product], but never more than the stock.
  /// Returns how many were really added (0 = already at the stock limit).
  int add(Product product, int quantity) {
    final current = quantityOf(product.id);
    final newQuantity = min(current + quantity, product.stock);
    final added = newQuantity - current;
    if (added <= 0) return 0;

    _items[product.id] = BasketItem(product, newQuantity);
    notifyListeners();
    return added;
  }

  /// Changes the quantity from the basket page. 0 or less removes it.
  void setQuantity(String productId, int quantity) {
    final item = _items[productId];
    if (item == null) return;
    if (quantity <= 0) {
      _items.remove(productId);
    } else {
      item.quantity = quantity;
    }
    notifyListeners();
  }

  void remove(String productId) {
    _items.remove(productId);
    notifyListeners();
  }

  /// Empties the basket after the request is sent.
  void clear() {
    _items.clear();
    notes = '';
    notifyListeners();
  }
}