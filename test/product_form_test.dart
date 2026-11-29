import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/inventory_repository.dart';
import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/models/product.dart';

void main() {
  test('adding a product gives it the next id, stock and serials', () {
    final products = ProductRepository();
    final inventory = InventoryRepository(products);
    expect(products.nextId(), 'p7');

    inventory.addProduct(
      const Product(
        id: 'p7',
        name: 'Fire Blanket',
        category: ProductCategory.safetyGear,
        description: 'For small kitchen fires.',
        price: 950,
        warrantyMonths: 6,
        warrantyCoverage: 'Factory defects in the fabric.',
        stock: 0,
      ),
      startingStock: 10,
    );

    final added = products.findById('p7')!;
    expect(added.stock, 10);
    expect(inventory.unitsOf('p7').length, 10);
    expect(inventory.unitsOf('p7').first.serial, 'GEAR-P7-0001');
    expect(products.search(query: 'blanket').length, 1); // visible in Catalog
    expect(products.nextId(), 'p8');
  });

  test('editing keeps the id and stock', () {
    final products = ProductRepository();
    final old = products.findById('p3')!;
    products.update(Product(
      id: old.id,
      name: 'Smoke Detector Alarm (10-year battery)',
      category: old.category,
      description: old.description,
      price: 700,
      warrantyMonths: 12,
      warrantyCoverage: old.warrantyCoverage,
      stock: old.stock,
    ));
    final p = products.findById('p3')!;
    expect(p.name, 'Smoke Detector Alarm (10-year battery)');
    expect(p.price, 700);
    expect(p.stock, old.stock);
  });
}
