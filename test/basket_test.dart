import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/basket_service.dart';
import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/data/quotation_repository.dart';
import 'package:firesafe/core/models/app_user.dart';
import 'package:firesafe/core/models/quotation.dart';

void main() {
  final products = ProductRepository();
  const customer = AppUser(
    id: 'u1',
    name: 'Test Customer',
    email: 'c@test.com',
    phone: '09170000001',
    role: UserRole.customer,
  );

  test('adding the same product twice adds up the quantity', () {
    final basket = BasketService();
    final p = products.findById('p1')!;
    basket.add(p, 2);
    basket.add(p, 3);
    expect(basket.productCount, 1);
    expect(basket.quantityOf('p1'), 5);
  });

  test('cannot add more than the stock', () {
    final basket = BasketService();
    final co2 = products.findById('p2')!; // stock 4
    final added = basket.add(co2, 10);
    expect(added, 4);
    expect(basket.add(co2, 1), 0);
  });

  test('submitting creates QT-1001 as Pending', () {
    final basket = BasketService();
    final quotes = QuotationRepository();
    basket.add(products.findById('p1')!, 2);
    basket.add(products.findById('p3')!, 4);

    final quote = quotes.submit(customer: customer, items: basket.items);

    expect(quote.id, 'QT-1001');
    expect(quote.status, QuoteStatus.pending);
    expect(quote.totalUnits, 6);
    expect(quote.total, isNull); // no prices yet
    expect(quotes.forCustomer('u1').length, 1);
  });
}