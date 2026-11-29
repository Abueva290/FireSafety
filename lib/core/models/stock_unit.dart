/// Where one physical unit is.
enum UnitStatus {
  inStock('In stock'),
  sold('Sold'), // used later when orders are delivered
  defective('Defective');

  const UnitStatus(this.label);

  final String label;
}

/// One physical item with its own serial number,
/// e.g. extinguisher EXT-P1-0007.
class StockUnit {
  StockUnit({
    required this.serial,
    required this.productId,
    required this.receivedAt,
    this.status = UnitStatus.inStock,
  });

  final String serial;
  final String productId;
  final DateTime receivedAt;

  UnitStatus status;

  // Filled in when the unit is delivered to a customer
  String? ownerId; // customer id
  String? ownerName;
  String? orderId; // the quotation it was sold on, e.g. QT-1001
  DateTime? soldAt;
  DateTime? warrantyUntil;
  DateTime? nextServiceDue; // next refill (extinguisher) / test (alarm)
  DateTime? lastServiceAt;

  // Last factory defect check
  String? defectNote; // what is wrong (only when defective)
  String? checkedBy; // staff/owner name
  DateTime? checkedAt;
}
