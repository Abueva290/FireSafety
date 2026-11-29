import 'product.dart';

/// Where a quotation is in its life.
enum QuoteStatus {
  pending('Pending'), // sent by the customer, waiting for prices
  quoted('Quoted'), // owner set the prices and sent it back
  accepted('Accepted'), // customer said yes -> becomes an order
  delivered('Delivered'), // owner delivered the units
  declined('Declined'); // owner or customer said no

  const QuoteStatus(this.label);

  final String label;
}

/// One line of a quotation: a product and how many.
class QuoteItem {
  const QuoteItem({
    required this.product,
    required this.quantity,
    this.unitPrice,
  });

  final Product product;
  final int quantity;
  final double? unitPrice; // filled in by the owner when pricing (later step)

  double? get lineTotal => unitPrice == null ? null : unitPrice! * quantity;
}

/// A request for prices, sent from the quotation basket.
class Quotation {
  const Quotation({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.items,
    required this.createdAt,
    this.notes = '',
    this.status = QuoteStatus.pending,
    this.ownerMessage,
    this.respondedAt,
    this.acceptedAt,
    this.deliveredAt,
  });

  final String id; // e.g. QT-1001
  final String customerId;
  final String customerName;
  final List<QuoteItem> items;
  final DateTime createdAt;
  final String notes; // customer's notes for the shop
  final QuoteStatus status;
  final String? ownerMessage; // owner's note when sending the price
  final DateTime? respondedAt; // when the owner priced or declined it
  final DateTime? acceptedAt; // when the customer accepted the price
  final DateTime? deliveredAt; // when the order was delivered

  int get totalUnits => items.fold(0, (sum, item) => sum + item.quantity);

  /// Null until every item has a price.
  double? get total {
    if (items.any((item) => item.unitPrice == null)) return null;
    return items.fold<double>(0, (sum, item) => sum + item.lineTotal!);
  }

  /// Makes a changed copy (pricing, accepting, declining).
  Quotation copyWith({
    QuoteStatus? status,
    List<QuoteItem>? items,
    String? ownerMessage,
    DateTime? respondedAt,
    DateTime? acceptedAt,
    DateTime? deliveredAt,
  }) {
    return Quotation(
      id: id,
      customerId: customerId,
      customerName: customerName,
      items: items ?? this.items,
      createdAt: createdAt,
      notes: notes,
      status: status ?? this.status,
      ownerMessage: ownerMessage ?? this.ownerMessage,
      respondedAt: respondedAt ?? this.respondedAt,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
    );
  }
}
