import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/models/app_user.dart';
import 'package:firesafe/core/models/quotation.dart';
import 'package:firesafe/core/models/service_job.dart';
import 'package:firesafe/core/models/stock_unit.dart';
import 'package:firesafe/features/notifications/notification_feed.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 1, 10);
  const customer = AppUser(
    id: 'c1',
    name: 'Juan Dela Cruz',
    email: 'juan@test.com',
    phone: '',
    role: UserRole.customer,
  );
  const owner = AppUser(
    id: 'o1',
    name: 'Owner',
    email: 'owner@firesafe.test',
    phone: '',
    role: UserRole.owner,
  );
  final product = ProductRepository.sampleProducts.first; // p1, extinguisher

  Quotation quote({QuoteStatus status = QuoteStatus.pending}) => Quotation(
        id: 'QT-1001',
        customerId: 'c1',
        customerName: 'Juan Dela Cruz',
        items: [QuoteItem(product: product, quantity: 2, unitPrice: 1500)],
        createdAt: DateTime(2026, 11, 28),
        status: status,
        respondedAt: status == QuoteStatus.pending ? null : DateTime(2026, 11, 29),
        acceptedAt:
            status == QuoteStatus.accepted ? DateTime(2026, 11, 30) : null,
      );

  List<Notice> build(AppUser user, {
    List<Quotation> quotes = const [],
    List<ServiceJob> jobs = const [],
    List<StockUnit> units = const [],
  }) =>
      buildNotices(
        user: user,
        quotes: quotes,
        jobs: jobs,
        myUnits: units,
        findProduct: (id) => product,
        now: now,
      );

  test('customer is told when the price is ready', () {
    final notices = build(customer, quotes: [quote(status: QuoteStatus.quoted)]);
    expect(notices.single.title, 'Your quotation is ready');
    expect(notices.single.body, contains('₱3,000.00'));
  });

  test('owner sees new requests and accepted quotations, newest first', () {
    final notices = build(owner, quotes: [
      quote(), // pending
      quote(status: QuoteStatus.accepted).copyWith(),
    ]);
    expect(notices.map((n) => n.title),
        ['Quotation accepted', 'New quotation request']);
  });

  test('refill reminder starts 30 days before the due date', () {
    StockUnit unit(DateTime due) => StockUnit(
          serial: 'EXT-P1-0001',
          productId: 'p1',
          receivedAt: DateTime(2025, 12, 1),
          status: UnitStatus.sold,
        )
          ..ownerId = 'c1'
          ..nextServiceDue = due;

    expect(build(customer, units: [unit(DateTime(2027, 3, 1))]), isEmpty);
    final soon = build(customer, units: [unit(DateTime(2026, 12, 10))]);
    expect(soon.single.title, 'Refill due soon');
    final late = build(customer, units: [unit(DateTime(2026, 11, 20))]);
    expect(late.single.title, 'Refill overdue');
  });

  test('unread means newer than "Mark all read"', () {
    final n = build(customer, quotes: [quote(status: QuoteStatus.quoted)]).single;
    expect(n.isUnread(null), isTrue);
    expect(n.isUnread(DateTime(2026, 11, 28)), isTrue);
    expect(n.isUnread(DateTime(2026, 11, 30)), isFalse);
  });
}
