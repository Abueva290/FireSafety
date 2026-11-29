import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/basket_service.dart';
import 'package:firesafe/core/data/inventory_repository.dart';
import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/data/quotation_repository.dart';
import 'package:firesafe/core/models/app_user.dart';
import 'package:firesafe/core/models/quotation.dart';
import 'package:firesafe/core/models/stock_unit.dart';
import 'package:firesafe/core/utils/date_format.dart';

void main() {
  const customer = AppUser(
    id: 'u1',
    name: 'Test Customer',
    email: 'c@test.com',
    phone: '09170000001',
    role: UserRole.customer,
  );

  test('delivering an accepted order hands units to the customer', () {
    final products = ProductRepository();
    final inventory = InventoryRepository(products);
    final quotes = QuotationRepository();

    final basket = BasketService()
      ..add(products.findById('p1')!, 2) // extinguishers: 12-mo warranty, refill 12 mo
      ..add(products.findById('p5')!, 1); // hose reel: no service reminder
    final quote = quotes.submit(customer: customer, items: basket.items);
    quotes.sendPrices(quote.id, {'p1': 1500, 'p5': 7500});
    quotes.accept(quote.id);

    final error = inventory.deliver(quotes.findById(quote.id)!);
    expect(error, isNull);
    quotes.markDelivered(quote.id);

    expect(quotes.findById(quote.id)!.status, QuoteStatus.delivered);
    expect(products.findById('p1')!.stock, 22); // 24 - 2
    expect(products.findById('p5')!.stock, 7); // 8 - 1

    final mine = inventory.ownedBy('u1');
    expect(mine.length, 3);
    final ext = mine.firstWhere((u) => u.productId == 'p1');
    expect(ext.status, UnitStatus.sold);
    expect(ext.orderId, quote.id);
    expect(daysUntil(ext.warrantyUntil!), greaterThan(360)); // ~12 months
    expect(ext.nextServiceDue, isNotNull);

    final hose = mine.firstWhere((u) => u.productId == 'p5');
    expect(hose.nextServiceDue, isNull); // hoses have no reminder
  });

  test('cannot deliver more than is in stock', () {
    final products = ProductRepository();
    final inventory = InventoryRepository(products);
    final quotes = QuotationRepository();
    final basket = BasketService()..add(products.findById('p2')!, 4); // CO2: 4 in stock
    final quote = quotes.submit(customer: customer, items: basket.items);

    // a defect leaves only 3 good units
    inventory.markDefective(inventory.unitsOf('p2').first.serial,
        note: 'Dented', checkedBy: 'Sample Staff');

    final error = inventory.deliver(quote);
    expect(error, contains('only 3 in stock'));
    expect(inventory.ownedBy('u1'), isEmpty); // nothing handed over
  });

  test('recording a refill moves the next due date forward', () {
    final products = ProductRepository();
    final inventory = InventoryRepository(products);
    final quotes = QuotationRepository();
    final basket = BasketService()..add(products.findById('p1')!, 1);
    final quote = quotes.submit(customer: customer, items: basket.items);
    inventory.deliver(quote);

    final unit = inventory.ownedBy('u1').single;
    unit.nextServiceDue = DateTime.now().subtract(const Duration(days: 3)); // overdue
    inventory.recordService(unit.serial);
    expect(daysUntil(unit.nextServiceDue!), greaterThan(360));
    expect(unit.lastServiceAt, isNotNull);
  });

  test('date helpers', () {
    expect(addMonths(DateTime(2026, 11, 22), 12), DateTime(2027, 11, 22));
    final now = DateTime(2026, 11, 22, 15);
    expect(daysUntil(DateTime(2026, 11, 25), now: now), 3);
    expect(daysUntil(DateTime(2026, 11, 20), now: now), -2);
  });
}
