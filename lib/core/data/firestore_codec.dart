import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/product.dart';
import '../models/quotation.dart';
import '../models/service_job.dart';
import '../models/stock_unit.dart';
import '../models/job_completion.dart';

/// Turns the app's objects into Firestore maps and back.
/// Dates are saved as Firestore Timestamps, enums by their name.

// ---------------------------------------------------------------- helpers

Timestamp? _ts(DateTime? d) => d == null ? null : Timestamp.fromDate(d);

DateTime? _date(dynamic v) => v is Timestamp ? v.toDate() : null;

T _enum<T extends Enum>(List<T> values, dynamic name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

/// Readable unique id for new records, e.g. QT-261128-4821
/// (year-month-day + 4 random digits).
String newRecordId(String prefix) {
  final n = DateTime.now();
  String two(int x) => x.toString().padLeft(2, '0');
  final random = Random().nextInt(9000) + 1000;
  return '$prefix-${two(n.year % 100)}${two(n.month)}${two(n.day)}-$random';
}

// ---------------------------------------------------------------- Product

Map<String, dynamic> productToMap(Product p) => {
      'id': p.id,
      'name': p.name,
      'category': p.category.name,
      'description': p.description,
      'price': p.price,
      'warrantyMonths': p.warrantyMonths,
      'warrantyCoverage': p.warrantyCoverage,
      'stock': p.stock,
      'lowStockLevel': p.lowStockLevel,
      'capacity': p.capacity,
      'fireClass': p.fireClass,
      'imageUrl': p.imageUrl,
    };

Product productFromMap(Map<String, dynamic> m) => Product(
      id: m['id'] as String,
      name: m['name'] as String? ?? '',
      category: _enum(
          ProductCategory.values, m['category'], ProductCategory.extinguishers),
      description: m['description'] as String? ?? '',
      price: (m['price'] as num? ?? 0).toDouble(),
      warrantyMonths: (m['warrantyMonths'] as num? ?? 0).toInt(),
      warrantyCoverage: m['warrantyCoverage'] as String? ?? '',
      stock: (m['stock'] as num? ?? 0).toInt(),
      lowStockLevel: (m['lowStockLevel'] as num? ?? 5).toInt(),
      capacity: m['capacity'] as String?,
      fireClass: m['fireClass'] as String?,
      imageUrl: m['imageUrl'] as String?,
    );

// ---------------------------------------------------------------- Quotation

Map<String, dynamic> quotationToMap(Quotation q) => {
      'id': q.id,
      'customerId': q.customerId,
      'customerName': q.customerName,
      'items': [
        for (final i in q.items)
          {
            'product': productToMap(i.product),
            'quantity': i.quantity,
            'unitPrice': i.unitPrice,
          }
      ],
      'createdAt': _ts(q.createdAt),
      'notes': q.notes,
      'status': q.status.name,
      'ownerMessage': q.ownerMessage,
      'respondedAt': _ts(q.respondedAt),
      'acceptedAt': _ts(q.acceptedAt),
      'deliveredAt': _ts(q.deliveredAt),
      'kind': q.kind.name,
      'deliveryAddress': q.deliveryAddress,
      'contactNumber': q.contactNumber,
      'paymentMethod': q.paymentMethod,
    };

Quotation quotationFromMap(Map<String, dynamic> m) => Quotation(
      id: m['id'] as String,
      customerId: m['customerId'] as String? ?? '',
      customerName: m['customerName'] as String? ?? '',
      items: [
        for (final i in (m['items'] as List? ?? []))
          QuoteItem(
            product: productFromMap(
                Map<String, dynamic>.from(i['product'] as Map)),
            quantity: (i['quantity'] as num? ?? 0).toInt(),
            unitPrice: (i['unitPrice'] as num?)?.toDouble(),
          )
      ],
      createdAt: _date(m['createdAt']) ?? DateTime.now(),
      notes: m['notes'] as String? ?? '',
      status: _enum(QuoteStatus.values, m['status'], QuoteStatus.pending),
      ownerMessage: m['ownerMessage'] as String?,
      respondedAt: _date(m['respondedAt']),
      acceptedAt: _date(m['acceptedAt']),
      deliveredAt: _date(m['deliveredAt']),
      kind: _enum(QuoteKind.values, m['kind'], QuoteKind.quotation),
      deliveryAddress: m['deliveryAddress'] as String?,
      contactNumber: m['contactNumber'] as String?,
      paymentMethod: m['paymentMethod'] as String?,
    );

// ---------------------------------------------------------------- ServiceJob

Map<String, dynamic> jobToMap(ServiceJob j) => {
      'id': j.id,
      'customerId': j.customerId,
      'contactName': j.contactName,
      'contactNumber': j.contactNumber,
      'address': j.address,
      'type': j.type.name,
      'units': j.units,
      'details': j.details,
      'preferredDate': _ts(j.preferredDate),
      'timeSlot': j.timeSlot.name,
      'createdAt': _ts(j.createdAt),
      'status': j.status.name,
      'assignedTo': j.assignedTo,
      'assignedBy': j.assignedBy,
      'assignedAt': _ts(j.assignedAt),
      'targetCompletion': _ts(j.targetCompletion),
      'history': {
        for (final e in j.history.entries) e.key.name: _ts(e.value),
      },
      'completion': j.completion == null ? null : completionToMap(j.completion!),
      'rating': j.rating,
      'feedback': j.feedback,
      'ratedAt': _ts(j.ratedAt),
    };

/// Only the rating fields, so a customer's update touches nothing else.
Map<String, dynamic> ratingToMap(ServiceJob j) => {
      'rating': j.rating,
      'feedback': j.feedback,
      'ratedAt': _ts(j.ratedAt),
    };

Map<String, dynamic> completionToMap(JobCompletion c) => {
      'completedBy': c.completedBy,
      'completedAt': _ts(c.completedAt),
      'checklist': c.checklist,
      'servicedSerials': c.servicedSerials,
      'nextServiceDue': _ts(c.nextServiceDue),
      'notes': c.notes,
      'beforePhotoUrl': c.beforePhotoUrl,
      'afterPhotoUrl': c.afterPhotoUrl,
      'signedBy': c.signedBy,
      'signature': JobCompletion.encodeStrokes(c.signature),
    };

JobCompletion? completionFromMap(dynamic raw) {
  if (raw is! Map) return null;
  final m = Map<String, dynamic>.from(raw);
  return JobCompletion(
    completedBy: m['completedBy'] as String? ?? '',
    completedAt: _date(m['completedAt']) ?? DateTime.now(),
    checklist: List<String>.from(m['checklist'] as List? ?? const []),
    servicedSerials:
        List<String>.from(m['servicedSerials'] as List? ?? const []),
    nextServiceDue: _date(m['nextServiceDue']),
    notes: m['notes'] as String? ?? '',
    beforePhotoUrl: m['beforePhotoUrl'] as String?,
    afterPhotoUrl: m['afterPhotoUrl'] as String?,
    signedBy: m['signedBy'] as String? ?? '',
    signature: JobCompletion.decodeStrokes(m['signature']),
  );
}

ServiceJob jobFromMap(Map<String, dynamic> m) {
  final created = _date(m['createdAt']) ?? DateTime.now();
  final history = <JobStatus, DateTime>{};
  final raw = m['history'];
  if (raw is Map) {
    raw.forEach((key, value) {
      final when = _date(value);
      if (when != null) {
        history[_enum(JobStatus.values, key, JobStatus.pending)] = when;
      }
    });
  }
  return ServiceJob(
    id: m['id'] as String,
    customerId: m['customerId'] as String? ?? '',
    contactName: m['contactName'] as String? ?? '',
    contactNumber: m['contactNumber'] as String? ?? '',
    address: m['address'] as String? ?? '',
    type: _enum(ServiceType.values, m['type'], ServiceType.refilling),
    units: (m['units'] as num? ?? 1).toInt(),
    details: m['details'] as String? ?? '',
    preferredDate: _date(m['preferredDate']) ?? created,
    timeSlot: _enum(TimeSlot.values, m['timeSlot'], TimeSlot.morning1),
    createdAt: created,
    status: _enum(JobStatus.values, m['status'], JobStatus.pending),
    assignedTo: m['assignedTo'] as String?,
    assignedBy: m['assignedBy'] as String?,
    assignedAt: _date(m['assignedAt']),
    targetCompletion: _date(m['targetCompletion']),
    completion: completionFromMap(m['completion']),
    rating: (m['rating'] as num?)?.toInt(),
    feedback: m['feedback'] as String?,
    ratedAt: _date(m['ratedAt']),
    history: history.isEmpty ? null : history,
  );
}

// ---------------------------------------------------------------- StockUnit

Map<String, dynamic> unitToMap(StockUnit u) => {
      'serial': u.serial,
      'productId': u.productId,
      'receivedAt': _ts(u.receivedAt),
      'status': u.status.name,
      'ownerId': u.ownerId,
      'ownerName': u.ownerName,
      'orderId': u.orderId,
      'soldAt': _ts(u.soldAt),
      'warrantyUntil': _ts(u.warrantyUntil),
      'nextServiceDue': _ts(u.nextServiceDue),
      'lastServiceAt': _ts(u.lastServiceAt),
      'defectNote': u.defectNote,
      'checkedBy': u.checkedBy,
      'checkedAt': _ts(u.checkedAt),
    };

StockUnit unitFromMap(Map<String, dynamic> m) => StockUnit(
      serial: m['serial'] as String,
      productId: m['productId'] as String? ?? '',
      receivedAt: _date(m['receivedAt']) ?? DateTime.now(),
      status: _enum(UnitStatus.values, m['status'], UnitStatus.inStock),
    )
      ..ownerId = m['ownerId'] as String?
      ..ownerName = m['ownerName'] as String?
      ..orderId = m['orderId'] as String?
      ..soldAt = _date(m['soldAt'])
      ..warrantyUntil = _date(m['warrantyUntil'])
      ..nextServiceDue = _date(m['nextServiceDue'])
      ..lastServiceAt = _date(m['lastServiceAt'])
      ..defectNote = m['defectNote'] as String?
      ..checkedBy = m['checkedBy'] as String?
      ..checkedAt = _date(m['checkedAt']);
