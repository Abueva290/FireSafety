import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/inventory_repository.dart';
import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/data/quotation_repository.dart';
import 'package:firesafe/core/data/service_job_repository.dart';
import 'package:firesafe/core/models/stock_unit.dart';
import 'package:firesafe/features/owner/dashboard/dashboard_stats.dart';

void main() {
  test('every starting unit gets a serial number', () {
    final products = ProductRepository();
    final inventory = InventoryRepository(products);
    final p1 = products.findById('p1')!; // 24 in stock
    expect(inventory.unitsOf('p1').length, p1.stock);
    expect(inventory.unitsOf('p1').first.serial, 'EXT-P1-0001');
  });

  test('receiving stock adds units with new serials', () {
    final products = ProductRepository();
    final inventory = InventoryRepository(products);
    final co2 = products.findById('p2')!; // 4 in stock
    inventory.receive(co2, 3);
    expect(products.findById('p2')!.stock, 7);
    expect(inventory.unitsOf('p2').last.serial, 'EXT-P2-0007');
  });

  test('a defect takes the unit out of stock and counts on the dashboard', () {
    final products = ProductRepository();
    final inventory = InventoryRepository(products);
    final serial = inventory.unitsOf('p1').first.serial;

    inventory.markDefective(serial, note: 'Leaking valve', checkedBy: 'Sample Staff');
    final unit = inventory.findBySerial(serial)!;
    expect(unit.status, UnitStatus.defective);
    expect(unit.checkedBy, 'Sample Staff');
    expect(products.findById('p1')!.stock, 23);
    expect(inventory.defectCount, 1);

    final stats = DashboardStats.from(
      products: products,
      quotes: QuotationRepository(),
      jobs: ServiceJobRepository(),
      inventory: inventory,
    );
    expect(stats.defects, 1);

    // Marked by mistake -> recheck as OK puts it back
    inventory.markOk(serial, checkedBy: 'Sample Owner');
    expect(products.findById('p1')!.stock, 24);
    expect(inventory.defectCount, 0);
  });
}
