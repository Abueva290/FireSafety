import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/basket_service.dart';
import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/data/quotation_repository.dart';
import 'package:firesafe/core/models/app_user.dart';
import 'package:firesafe/core/models/quotation.dart';

void main() {
  const customer = AppUser(
    id: 'u1',
    name: 'Test Customer',
    email: 'c@test.com',
    phone: '09170000001',
    role: UserRole.customer,
  );

  test('pending -> owner prices it -> quoted -> customer accepts', () {
    final products = ProductRepository();
    final quotes = QuotationRepository();
    final basket = BasketService()
      ..add(products.findById('p1')!, 2) // 2 extinguishers
      ..add(products.findById('p3')!, 4); // 4 smoke detectors

    final quote = quotes.submit(customer: customer, items: basket.items);
    expect(quote.total, isNull);

    // Owner sends prices: 1,400 and 600
    quotes.sendPrices(quote.id, {'p1': 1400, 'p3': 600}, message: 'Free delivery');
    final priced = quotes.findById(quote.id)!;
    expect(priced.status, QuoteStatus.quoted);
    expect(priced.total, 2 * 1400 + 4 * 600); // 5,200
    expect(priced.ownerMessage, 'Free delivery');
    expect(priced.respondedAt, isNotNull);
    expect(quotes.pending, isEmpty);

    // Customer accepts
    quotes.accept(quote.id);
    expect(quotes.findById(quote.id)!.status, QuoteStatus.accepted);
  });

  test('owner can decline with a reason', () {
    final products = ProductRepository();
    final quotes = QuotationRepository();
    final basket = BasketService()..add(products.findById('p5')!, 1);
    final quote = quotes.submit(customer: customer, items: basket.items);

    quotes.decline(quote.id, message: 'Out of stock this month');
    final declined = quotes.findById(quote.id)!;
    expect(declined.status, QuoteStatus.declined);
    expect(declined.ownerMessage, 'Out of stock this month');
  });
}