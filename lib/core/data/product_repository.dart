import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/product.dart';
import 'firestore_codec.dart';

/// Holds all products and answers questions like
/// "which extinguishers match 'CO2'?" or "what is low on stock?".
///
/// Two modes:
/// - ProductRepository()            -> sample data in memory (used by tests)
/// - ProductRepository(db: Firestore) -> loads and saves the  products
///   collection. Call connect(user) after sign-in (main.dart does this).
class ProductRepository extends ChangeNotifier {
  ProductRepository({FirebaseFirestore? db}) : _db = db {
    if (db == null) _products.addAll(sampleProducts);
  }

  final FirebaseFirestore? _db;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  final List<Product> _products = [];

  /// SAMPLE DATA. Replace the prices, warranty months and stock with
  /// Marcus Fire Protection Trading's real values. With Firestore, these
  /// are saved once, the first time the owner signs in (see
  /// InventoryRepository.connect).
  static const List<Product> sampleProducts = [
    Product(
      id: 'p1',
      name: 'ABC Dry Chemical Fire Extinguisher',
      category: ProductCategory.extinguishers,
      description:
          'Multi-purpose dry chemical extinguisher for Class A, B and C fires. '
          'Suitable for homes, offices and shops.',
      price: 1500,
      warrantyMonths: 12,
      warrantyCoverage: 'Factory defects in the cylinder, valve and gauge.',
      stock: 24,
      capacity: '10 lbs',
      fireClass: 'A, B, C',
    ),
    Product(
      id: 'p2',
      name: 'CO₂ Fire Extinguisher',
      category: ProductCategory.extinguishers,
      description:
          'Carbon dioxide extinguisher for electrical and flammable liquid fires. '
          'Leaves no residue on equipment.',
      price: 3800,
      warrantyMonths: 12,
      warrantyCoverage: 'Factory defects in the cylinder, valve and horn.',
      stock: 4, // low stock on purpose, to test the "Low stock" badge
      capacity: '10 lbs',
      fireClass: 'B, C',
    ),
    Product(
      id: 'p3',
      name: 'Smoke Detector Alarm',
      category: ProductCategory.alarms,
      description:
          'Battery-powered smoke detector with a loud alarm and a test button.',
      price: 650,
      warrantyMonths: 6,
      warrantyCoverage: 'Factory defects in the sensor and alarm.',
      stock: 40,
    ),
    Product(
      id: 'p4',
      name: 'Heat Detector Alarm',
      category: ProductCategory.alarms,
      description:
          'Detects a fast rise in temperature. Good for kitchens and garages '
          'where smoke detectors give false alarms.',
      price: 900,
      warrantyMonths: 6,
      warrantyCoverage: 'Factory defects in the sensor and alarm.',
      stock: 0, // out of stock on purpose, to test that case
    ),
    Product(
      id: 'p5',
      name: 'Fire Hose Reel',
      category: ProductCategory.hoses,
      description: 'Wall-mounted hose reel with nozzle, for buildings and warehouses.',
      price: 7500,
      warrantyMonths: 12,
      warrantyCoverage: 'Factory defects in the reel, hose and nozzle.',
      stock: 8,
      capacity: '30 m',
    ),
    Product(
      id: 'p6',
      name: 'Fire Safety Helmet',
      category: ProductCategory.safetyGear,
      description: 'Heat-resistant helmet with face shield for fire response teams.',
      price: 2200,
      warrantyMonths: 6,
      warrantyCoverage: 'Factory defects in the shell and strap.',
      stock: 15,
    ),
  ];

  // ---------- Firestore ----------

  /// Starts (or stops, when [user] is null) the live link to Firestore.
  /// Every change in the database refreshes the screens.
  void connect(AppUser? user) {
    final db = _db;
    if (db == null) return;
    _subscription?.cancel();
    _subscription = null;
    _products.clear();
    notifyListeners();
    if (user == null) return;

    _subscription = db.collection('products').snapshots().listen(
      (snapshot) {
        _products
          ..clear()
          ..addAll(snapshot.docs.map((d) => productFromMap(d.data())));
        _products.sort((a, b) => _number(a.id).compareTo(_number(b.id)));
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Products: $e'),
    );
  }

  void _save(Product p) {
    _db
        ?.collection('products')
        .doc(p.id)
        .set(productToMap(p))
        .catchError((Object e) => debugPrint('Save product: $e'));
  }

  static int _number(String id) => int.tryParse(id.substring(1)) ?? 0;

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  // ---------- Reading ----------

  /// Every product (read-only copy, so screens can't change the list by accident).
  List<Product> get all => List.unmodifiable(_products);

  /// Products that are running out — used by the owner dashboard later.
  List<Product> get lowStock => _products.where((p) => p.isLowStock).toList();

  /// Catalog search: matches the name, optionally inside one category.
  /// category == null means "All".
  List<Product> search({String query = '', ProductCategory? category}) {
    final q = query.trim().toLowerCase();
    return _products.where((p) {
      final matchesCategory = category == null || p.category == category;
      final matchesText = q.isEmpty || p.name.toLowerCase().contains(q);
      return matchesCategory && matchesText;
    }).toList();
  }

  Product? findById(String id) {
    for (final p in _products) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Next free id: p1..p6 exist, so the first new product is p7.
  String nextId() {
    var highest = 0;
    for (final p in _products) {
      final n = _number(p.id);
      if (n > highest) highest = n;
    }
    return 'p${highest + 1}';
  }

  /// Owner adds a new product (Add product form).
  void add(Product product) {
    _products.add(product);
    notifyListeners(); // shows up in the customer Catalog at once
    _save(product);
  }

  /// Owner edits a product, or stock changes (Inventory).
  void update(Product updated) {
    final index = _products.indexWhere((p) => p.id == updated.id);
    if (index == -1) return;
    _products[index] = updated;
    notifyListeners(); // every screen showing this product refreshes
    _save(updated);
  }
}
