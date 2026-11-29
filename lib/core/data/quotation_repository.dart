import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/quotation.dart';
import 'basket_service.dart';
import 'firestore_codec.dart';

/// Every quotation request in the system.
/// Customers see their own (My requests); the owner sees all of them.
/// Without [db]: kept in memory (tests). With [db]: saved in the
/// Firestore  quotations  collection.
class QuotationRepository extends ChangeNotifier {
  QuotationRepository({this._db});

  final FirebaseFirestore? _db;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  final List<Quotation> _quotes = [];
  int _nextNumber = 1001;

  // ---------- Firestore ----------

  /// Owner and staff see every record; a customer sees only their own
  /// (that is all the security rules allow them to read).
  void connect(AppUser? user) {
    final db = _db;
    if (db == null) return;
    _subscription?.cancel();
    _subscription = null;
    _quotes.clear();
    notifyListeners();
    if (user == null) return;

    Query<Map<String, dynamic>> query = db.collection('quotations');
    if (!user.role.isBusiness) {
      query = query.where('customerId', isEqualTo: user.id);
    }
    _subscription = query.snapshots().listen(
      (snapshot) {
        _quotes
          ..clear()
          ..addAll(snapshot.docs.map((d) => quotationFromMap(d.data())));
        // Oldest first, so "all" (newest first) works like before.
        _quotes.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        notifyListeners();
      },
      onError: (Object e) => debugPrint('quotations: $e'),
    );
  }

  void _save(Quotation record) {
    _db
        ?.collection('quotations')
        .doc(record.id)
        .set(quotationToMap(record))
        .catchError((Object e) => debugPrint('Save quotations: $e'));
  }

  /// In memory: QT-1001, QT-1002...  In Firestore: QT-261128-4821,
  /// so two customers sending at the same time never get the same number.
  String _nextId() => _db == null ? 'QT-${_nextNumber++}' : newRecordId('QT');

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  /// Newest first.
  List<Quotation> get all => List.unmodifiable(_quotes.reversed);

  List<Quotation> forCustomer(String customerId) =>
      all.where((q) => q.customerId == customerId).toList();

  List<Quotation> get pending =>
      all.where((q) => q.status == QuoteStatus.pending).toList();

  /// Turns the basket into a new "Pending" quotation and returns it.
  Quotation submit({
    required AppUser customer,
    required List<BasketItem> items,
    String notes = '',
  }) {
    final quote = Quotation(
      id: _nextId(),
      customerId: customer.id,
      customerName: customer.name,
      items: [
        for (final item in items)
          QuoteItem(product: item.product, quantity: item.quantity),
      ],
      notes: notes.trim(),
      createdAt: DateTime.now(),
    );
    _quotes.add(quote);
    notifyListeners();
    _save(quote);
    return quote;
  }

  Quotation? findById(String id) {
    for (final q in _quotes) {
      if (q.id == id) return q;
    }
    return null;
  }

  // ---------- Owner actions ----------

  /// Owner sets a price per product and sends it back -> "Quoted".
  /// [unitPrices] is product id -> price per unit.
  void sendPrices(
    String id,
    Map<String, double> unitPrices, {
    String? message,
  }) {
    _change(id, (q) {
      return q.copyWith(
        status: QuoteStatus.quoted,
        items: [
          for (final item in q.items)
            QuoteItem(
              product: item.product,
              quantity: item.quantity,
              unitPrice: unitPrices[item.product.id],
            ),
        ],
        ownerMessage: message,
        respondedAt: DateTime.now(),
      );
    });
  }

  /// Owner or customer says no -> "Declined".
  void decline(String id, {String? message}) {
    _change(id, (q) => q.copyWith(
          status: QuoteStatus.declined,
          ownerMessage: message,
          respondedAt: DateTime.now(),
        ));
  }

  // ---------- Customer action ----------

  /// Customer accepts the quoted price -> "Accepted".
  void accept(String id) {
    _change(id, (q) => q.copyWith(
          status: QuoteStatus.accepted,
          acceptedAt: DateTime.now(),
        ));
  }

  /// The note saved when a customer cancels their own pending request.
  static const cancelledNote = 'Cancelled by the customer.';

  /// Customer changes their mind before the shop sends a price.
  void cancel(String id) => decline(id, message: cancelledNote);

  /// Owner delivered the order -> "Delivered".
  /// (The units themselves are handed over by InventoryRepository.deliver.)
  void markDelivered(String id) {
    _change(id, (q) => q.copyWith(
          status: QuoteStatus.delivered,
          deliveredAt: DateTime.now(),
        ));
  }

  /// Finds the quotation, replaces it with the changed copy, tells the screens.
  void _change(String id, Quotation Function(Quotation) update) {
    final index = _quotes.indexWhere((q) => q.id == id);
    if (index == -1) return;
    _quotes[index] = update(_quotes[index]);
    notifyListeners();
    _save(_quotes[index]);
  }
}
