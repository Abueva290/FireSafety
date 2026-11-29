import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/models/product.dart';

void main() {
  final repo = ProductRepository();

  test('there are sample products', () {
    expect(repo.all, isNotEmpty);
  });

  test('filter by category returns only that category', () {
    final alarms = repo.search(category: ProductCategory.alarms);
    expect(alarms, isNotEmpty);
    expect(alarms.every((p) => p.category == ProductCategory.alarms), isTrue);
  });

  test('search by name ignores upper/lower case', () {
    final results = repo.search(query: 'smoke');
    expect(results.length, 1);
    expect(results.first.name, 'Smoke Detector Alarm');
  });

  test('low stock list finds the CO2 extinguisher', () {
    expect(repo.lowStock.map((p) => p.id), contains('p2'));
  });

  test('peso format', () {
    expect(formatPeso(1500), '₱1,500.00');
    expect(formatPeso(650), '₱650.00');
    expect(formatPeso(1234567.5), '₱1,234,567.50');
  });

  test('update changes the stock', () {
    final p = repo.findById('p1')!;
    repo.update(p.copyWith(stock: 2));
    expect(repo.findById('p1')!.stock, 2);
    expect(repo.findById('p1')!.isLowStock, isTrue);
  });
}