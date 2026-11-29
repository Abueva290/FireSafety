import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/product.dart';
import '../models/quotation.dart';
import '../utils/date_format.dart';
import '../models/stock_unit.dart';
import 'firestore_codec.dart';
import 'product_repository.dart';

/// Every physical unit, each with a serial number.
/// Keeps the product's stock number in step with the units in stock.
///
/// Without [db] it uses sample units in memory (tests). With [db] the
/// units live in the Firestore  units  collection (one document per serial).
class InventoryRepository extends ChangeNotifier {
  InventoryRepository(this._products, {FirebaseFirestore? db}) : _db = db {
    if (db != null) return; // Firestore mode: loaded in connect()
    // Sample data: one serial for every unit the products start with.
    for (final p in _products.all) {
      for (var i = 0; i < p.stock; i++) {
        _units.add(_newUnit(p));
      }
    }
  }

  final ProductRepository _products;
  final FirebaseFirestore? _db;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  final List<StockUnit> _units = [];
  final Map<String, int> _counters = {}; // last serial number per product

  // ---------- Firestore ----------

  /// Owner and staff see every unit; a customer sees only the units
  /// they own (that is all the security rules allow them to read).
  Future<void> connect(AppUser? user) async {
    final db = _db;
    if (db == null) return;
    await _subscription?.cancel();
    _subscription = null;
    _units.clear();
    _counters.clear();
    notifyListeners();
    if (user == null) return;

    if (user.role == UserRole.owner) await _seedIfEmpty(db);

    Query<Map<String, dynamic>> query = db.collection('units');
    if (!user.role.isBusiness) {
      query = query.where('ownerId', isEqualTo: user.id);
    }
    _subscription = query.snapshots().listen(
      (snapshot) {
        _units
          ..clear()
          ..addAll(snapshot.docs.map((d) => unitFromMap(d.data())));
        _units.sort((a, b) => a.serial.compareTo(b.serial));
        _rebuildCounters();
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Units: $e'),
    );
  }

  /// First run only: saves the sample products and their serial numbers,
  /// so the database is not empty. Delete them in the console any time.
  Future<void> _seedIfEmpty(FirebaseFirestore db) async {
    try {
      final existing = await db.collection('products').limit(1).get();
      if (existing.docs.isNotEmpty) return;
      final batch = db.batch();
      for (final p in ProductRepository.sampleProducts) {
        batch.set(db.collection('products').doc(p.id), productToMap(p));
        for (var i = 0; i < p.stock; i++) {
          final unit = _newUnit(p);
          batch.set(db.collection('units').doc(unit.serial), unitToMap(unit));
        }
      }
      await batch.commit();
      _counters.clear();
    } catch (e) {
      debugPrint('Seeding sample data failed: $e');
    }
  }

  /// Remembers the highest serial number per product (EXT-P1-0007 -> 7),
  /// so new units continue from there.
  void _rebuildCounters() {
    for (final u in _units) {
      final n = int.tryParse(u.serial.split('-').last) ?? 0;
      if (n > (_counters[u.productId] ?? 0)) _counters[u.productId] = n;
    }
  }

  void _save(StockUnit unit) {
    _db
        ?.collection('units')
        .doc(unit.serial)
        .set(unitToMap(unit))
        .catchError((Object e) => debugPrint('Save unit: $e'));
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  // ---------- Reading ----------

  List<StockUnit> unitsOf(String productId) =>
      _units.where((u) => u.productId == productId).toList();

  int countOf(String productId, UnitStatus status) =>
      _units.where((u) => u.productId == productId && u.status == status).length;

  List<StockUnit> get defects =>
      _units.where((u) => u.status == UnitStatus.defective).toList();

  int get defectCount => defects.length;

  StockUnit? findBySerial(String serial) {
    for (final u in _units) {
      if (u.serial == serial) return u;
    }
    return null;
  }

  /// Units a customer owns (My units), next service first.
  List<StockUnit> ownedBy(String customerId) {
    final list = _units.where((u) => u.ownerId == customerId).toList();
    list.sort((a, b) {
      final da = a.nextServiceDue ?? DateTime(9999);
      final db = b.nextServiceDue ?? DateTime(9999);
      return da.compareTo(db);
    });
    return list;
  }

  // ---------- Owner actions ----------

  /// Delivers an accepted quotation: takes real units out of stock,
  /// gives them to the customer, and starts their warranty and
  /// service reminders. Returns an error message, or null when done.
  String? deliver(Quotation quote) {
    // 1. Check there is enough stock for every line first.
    for (final item in quote.items) {
      final available = countOf(item.product.id, UnitStatus.inStock);
      if (available < item.quantity) {
        return 'Not enough ${item.product.name}: '
            'need ${item.quantity}, only $available in stock.';
      }
    }

    // 2. Hand over the units (oldest serials first).
    final now = DateTime.now();
    for (final item in quote.items) {
      final product = _products.findById(item.product.id) ?? item.product;
      final units = _units
          .where((u) =>
              u.productId == product.id && u.status == UnitStatus.inStock)
          .take(item.quantity)
          .toList();
      final every = product.category.serviceEveryMonths;

      for (final unit in units) {
        unit
          ..status = UnitStatus.sold
          ..ownerId = quote.customerId
          ..ownerName = quote.customerName
          ..orderId = quote.id
          ..soldAt = now
          ..warrantyUntil = addMonths(now, product.warrantyMonths)
          ..nextServiceDue = every == null ? null : addMonths(now, every);
        _save(unit);
      }
      _changeStock(product.id, -units.length);
    }
    notifyListeners();
    return null;
  }

  /// A refill/test was done: next reminder moves forward.
  /// [nextDue]: the next refill/test date. Null = the usual interval
  /// for the product's category (e.g. 12 months for extinguishers).
  void recordService(String serial, {DateTime? nextDue}) {
    final unit = findBySerial(serial);
    if (unit == null) return;
    final product = _products.findById(unit.productId);
    final every = product?.category.serviceEveryMonths;
    final now = DateTime.now();
    unit
      ..lastServiceAt = now
      ..nextServiceDue =
          nextDue ?? (every == null ? null : addMonths(now, every));
    _save(unit);
    notifyListeners();
  }

  /// New product from the Add product form. Its starting stock
  /// gets serial numbers like any delivery.
  void addProduct(Product product, {required int startingStock}) {
    _products.add(product.copyWith(stock: 0));
    if (startingStock > 0) {
      receive(product, startingStock); // also sets the stock number
    } else {
      notifyListeners();
    }
  }

  /// New delivery from the supplier: adds [quantity] units with new serials.
  void receive(Product product, int quantity) {
    for (var i = 0; i < quantity; i++) {
      final unit = _newUnit(product);
      _units.add(unit);
      _save(unit);
    }
    _changeStock(product.id, quantity);
    notifyListeners();
  }

  // ---------- Factory defect check (owner or staff) ----------

  /// Defect found: the unit can't be sold, so stock goes down by 1.
  void markDefective(
    String serial, {
    required String note,
    required String checkedBy,
  }) {
    final unit = findBySerial(serial);
    if (unit == null) return;
    if (unit.status == UnitStatus.inStock) _changeStock(unit.productId, -1);
    unit
      ..status = UnitStatus.defective
      ..defectNote = note
      ..checkedBy = checkedBy
      ..checkedAt = DateTime.now();
    _save(unit);
    notifyListeners();
  }

  /// No defect: records who checked it. A unit marked defective by
  /// mistake goes back into stock.
  void markOk(String serial, {required String checkedBy}) {
    final unit = findBySerial(serial);
    if (unit == null) return;
    if (unit.status == UnitStatus.defective) {
      unit.status = UnitStatus.inStock;
      _changeStock(unit.productId, 1);
    }
    unit
      ..defectNote = null
      ..checkedBy = checkedBy
      ..checkedAt = DateTime.now();
    _save(unit);
    notifyListeners();
  }

  // ---------- Helpers ----------

  StockUnit _newUnit(Product p) {
    final number = (_counters[p.id] ?? 0) + 1;
    _counters[p.id] = number;
    return StockUnit(
      // e.g. EXT-P1-0007
      serial: '${_code(p.category)}-${p.id.toUpperCase()}-'
          '${number.toString().padLeft(4, '0')}',
      productId: p.id,
      receivedAt: DateTime.now(),
    );
  }

  void _changeStock(String productId, int change) {
    final p = _products.findById(productId);
    if (p == null) return;
    _products.update(p.copyWith(stock: p.stock + change));
  }

  static String _code(ProductCategory c) {
    switch (c) {
      case ProductCategory.extinguishers:
        return 'EXT';
      case ProductCategory.alarms:
        return 'ALM';
      case ProductCategory.hoses:
        return 'HOS';
      case ProductCategory.safetyGear:
        return 'GEAR';
    }
  }
}
