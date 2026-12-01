import 'package:firesafe/core/data/basket_service.dart';
import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/data/quotation_repository.dart';
import 'package:firesafe/core/models/app_user.dart';
import 'package:firesafe/core/models/quotation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const customer = AppUser(
    id: 'c1',
    name: 'Juan Dela Cruz',
    email: 'juan@test.com',
    phone: '09171234567',
    role: UserRole.customer,
  );

  test('a direct order uses the listed prices and waits for the owner', () {
    final products = ProductRepository();
    final quotes = QuotationRepository();
    final abc = products.all.first;
    final basket = BasketService()..add(abc, 2);

    final order = quotes.placeOrder(
      customer: customer,
      items: basket.items,
      priceOf: (id) => products.findById(id)!.price,
      deliveryAddress: 'Bajada, Davao City',
      contactNumber: '09171234567',
      paymentMethod: paymentMethods.first,
    );

    expect(order.isOrder, isTrue);
    expect(order.id, startsWith('PO-'));
    expect(order.status, QuoteStatus.pending);
    expect(order.total, abc.price * 2);
    expect(order.deliveryAddress, 'Bajada, Davao City');

    quotes.confirmOrder(order.id);
    final confirmed = quotes.findById(order.id)!;
    expect(confirmed.status, QuoteStatus.accepted);
    expect(confirmed.respondedAt, isNotNull);
  });

  test('accepting a quotation saves where to deliver', () {
    final products = ProductRepository();
    final quotes = QuotationRepository();
    final basket = BasketService()..add(products.all.first, 1);
    final quote = quotes.submit(customer: customer, items: basket.items);
    quotes.sendPrices(quote.id, {products.all.first.id: 1400});

    quotes.accept(
      quote.id,
      deliveryAddress: 'Matina, Davao City',
      contactNumber: '09181234567',
      paymentMethod: 'Pay at pick-up',
    );
    final accepted = quotes.findById(quote.id)!;
    expect(accepted.isOrder, isFalse);
    expect(accepted.status, QuoteStatus.accepted);
    expect(accepted.paymentMethod, 'Pay at pick-up');
  });
}
