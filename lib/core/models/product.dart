import 'package:flutter/material.dart';

/// The 4 product groups shown as filter chips in the Catalog.
enum ProductCategory {
  // label, icon, regular service, how often (months)
  // SAMPLE intervals: change them to what Marcus Fire Protection uses.
  extinguishers('Extinguishers', Icons.fire_extinguisher, 'Refill', 12),
  alarms('Alarms', Icons.notifications_active_outlined, 'Test', 6),
  hoses('Hoses', Icons.radio_button_checked, null, null),
  safetyGear('Safety gear', Icons.health_and_safety_outlined, null, null);

  const ProductCategory(
    this.label,
    this.icon,
    this.serviceName,
    this.serviceEveryMonths,
  );

  final String label;
  final IconData icon;
  final String? serviceName; // null = no regular service reminder
  final int? serviceEveryMonths;
}

/// One item that Marcus Fire Protection Trading sells.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.price,
    required this.warrantyMonths,
    required this.warrantyCoverage,
    required this.stock,
    this.lowStockLevel = 5,
    this.capacity,
    this.fireClass,
    this.imageUrl,
  });

  final String id;
  final String name;
  final ProductCategory category;
  final String description;
  final double price; // list price per unit, in pesos
  final int warrantyMonths;
  final String warrantyCoverage; // what the warranty covers
  final int stock; // units available
  final int lowStockLevel; // at or below this = "Low stock"
  final String? capacity; // e.g. "10 lbs" (not every product has one)
  final String? fireClass; // e.g. "A, B, C" (extinguishers only)

  /// Photo: an online link (https://...) or an app asset (assets/...).
  /// Null = use the built-in photo for the sample products, if any.
  final String? imageUrl;

  /// Photos bundled with the app for the 6 sample products.
  static const Map<String, String> _samplePhotos = {
    'p1': 'assets/products/p1.jpg',
    'p2': 'assets/products/p2.jpg',
    'p3': 'assets/products/p3.jpg',
    'p4': 'assets/products/p4.jpg',
    'p5': 'assets/products/p5.jpg',
    'p6': 'assets/products/p6.jpg',
  };

  /// The photo to show, or null (then the category icon is shown).
  String? get photo => imageUrl ?? _samplePhotos[id];

  bool get inStock => stock > 0;
  bool get isLowStock => stock > 0 && stock <= lowStockLevel;

  /// 1250 -> "₱1,250.00"
  String get priceLabel => formatPeso(price);

  /// Makes a changed copy, e.g. product.copyWith(stock: 3).
  /// Used later by Inventory when the owner edits a product.
  Product copyWith({
    double? price,
    int? stock,
    String? description,
    String? imageUrl,
  }) {
    return Product(
      id: id,
      name: name,
      category: category,
      description: description ?? this.description,
      price: price ?? this.price,
      warrantyMonths: warrantyMonths,
      warrantyCoverage: warrantyCoverage,
      stock: stock ?? this.stock,
      lowStockLevel: lowStockLevel,
      capacity: capacity,
      fireClass: fireClass,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}

/// Peso format without extra packages: 12500.5 -> "₱12,500.50"
String formatPeso(double amount) {
  final parts = amount.toStringAsFixed(2).split('.');
  final whole = parts[0];
  final buffer = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
    buffer.write(whole[i]);
  }
  return '₱$buffer.${parts[1]}';
}
