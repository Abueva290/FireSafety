import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/inventory_repository.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/models/app_user.dart';
import '../../../core/models/product.dart';
import '../../../core/models/stock_unit.dart';
import '../../auth/auth_service.dart';
import '../../customer/catalog/product_card.dart';
import '../../customer/catalog/product_image.dart';
import '../../units/unit_history_screen.dart';

/// Which products the Inventory list shows.
enum InventoryFilter { all, lowStock, defects }

/// Inventory tab: every product with its stock level.
class OwnerInventoryScreen extends StatefulWidget {
  const OwnerInventoryScreen({super.key, this.initialFilter = InventoryFilter.all});

  /// From the dashboard: ?filter=low-stock or ?filter=defects
  final InventoryFilter initialFilter;

  @override
  State<OwnerInventoryScreen> createState() => _OwnerInventoryScreenState();
}

class _OwnerInventoryScreenState extends State<OwnerInventoryScreen> {
  late InventoryFilter _filter = widget.initialFilter;
  String _query = '';

  @override
  void didUpdateWidget(OwnerInventoryScreen old) {
    super.didUpdateWidget(old);
    if (old.initialFilter != widget.initialFilter) {
      setState(() => _filter = widget.initialFilter);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = context.watch<ProductRepository>().search(query: _query);
    final inventory = context.watch<InventoryRepository>();
    final isOwner =
        context.watch<AuthService>().currentUser?.role == UserRole.owner;

    bool isLow(Product p) => p.stock <= p.lowStockLevel;
    int defectsOf(Product p) => inventory.countOf(p.id, UnitStatus.defective);

    final shown = products.where((p) {
      switch (_filter) {
        case InventoryFilter.all:
          return true;
        case InventoryFilter.lowStock:
          return isLow(p);
        case InventoryFilter.defects:
          return defectsOf(p) > 0;
      }
    }).toList();

    return Scaffold(
      // Only the owner can add products.
      floatingActionButton: isOwner
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/owner/inventory/new'),
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Add product'),
            )
          : null,
      body: SafeArea(
        bottom: false,
        child: ListView(
          // extra bottom space so the button doesn't cover the last product
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Inventory',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                // Step 21: open one unit by its serial number
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => UnitHistoryScreen.findBySerial(context),
                  icon: const Icon(Icons.qr_code_scanner, size: 18),
                  label: const Text('Find unit'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Search products',
                prefixIcon: const Icon(Icons.search, color: AppColors.muted),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(26),
                  borderSide: const BorderSide(color: AppColors.line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(26),
                  borderSide: const BorderSide(color: AppColors.ink, width: 1.5),
                ),
              ),
            ),
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 12),
                children: [
                  _chip('All', InventoryFilter.all),
                  _chip(
                    'Low stock · ${products.where(isLow).length}',
                    InventoryFilter.lowStock,
                  ),
                  _chip(
                    'Defects · ${inventory.defectCount}',
                    InventoryFilter.defects,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (shown.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: Text(
                    'No products here.',
                    style: TextStyle(fontSize: 15, color: AppColors.muted),
                  ),
                ),
              )
            else
              for (final p in shown) _StockTile(product: p, defects: defectsOf(p)),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, InventoryFilter value) {
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = value),
        selectedColor: AppColors.ink,
        backgroundColor: Colors.white,
        shape: const StadiumBorder(),
        side: BorderSide(
          color: selected ? AppColors.ink : const Color(0xFFCFCCC5),
        ),
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppColors.ink,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
  }
}

/// One product row: icon, name, price, stock count, stock bar, badges.
class _StockTile extends StatelessWidget {
  const _StockTile({required this.product, required this.defects});

  final Product product;
  final int defects;

  @override
  Widget build(BuildContext context) {
    final colors = categoryColors(product.category);
    final low = product.stock <= product.lowStockLevel;
    // Bar is "full" at 5x the low-stock level.
    final fill = min(product.stock / (product.lowStockLevel * 5), 1.0);
    final barColor = product.stock == 0
        ? AppColors.overdueFg
        : low
            ? AppColors.progressFg
            : AppColors.doneFg;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.push('/owner/inventory/${product.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: colors.background,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ProductImage(product: product),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${product.priceLabel} · ${product.stock} in stock',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: fill,
                          minHeight: 6,
                          backgroundColor: const Color(0xFFEEECE7),
                          color: barColor,
                        ),
                      ),
                    ),
                    if (low) ...[
                      const SizedBox(width: 10),
                      _pill(
                        product.stock == 0 ? 'Out of stock' : 'Low stock',
                        product.stock == 0
                            ? AppColors.overdueBg
                            : AppColors.progressBg,
                        product.stock == 0
                            ? AppColors.overdueFg
                            : AppColors.progressFg,
                      ),
                    ],
                    if (defects > 0) ...[
                      const SizedBox(width: 6),
                      _pill('$defects defect${defects == 1 ? '' : 's'}',
                          AppColors.overdueBg, AppColors.overdueFg),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
