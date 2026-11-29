import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/inventory_repository.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/models/product.dart';
import '../../../core/models/stock_unit.dart';
import '../../../core/utils/date_format.dart';
import '../../auth/auth_service.dart';
import '../catalog/product_card.dart';
import '../catalog/product_image.dart';

/// A unit counts as "due soon" this many days before its service date.
const dueSoonDays = 30;

enum _UnitsFilter { all, dueSoon, underWarranty }

/// Customer: every unit they own, by serial number,
/// with warranty and refill / test reminders.
class MyUnitsScreen extends StatefulWidget {
  const MyUnitsScreen({super.key});

  @override
  State<MyUnitsScreen> createState() => _MyUnitsScreenState();
}

class _MyUnitsScreenState extends State<MyUnitsScreen> {
  _UnitsFilter _filter = _UnitsFilter.all;

  static bool isDueSoon(StockUnit u) =>
      u.nextServiceDue != null && daysUntil(u.nextServiceDue!) <= dueSoonDays;

  static bool underWarranty(StockUnit u) =>
      u.warrantyUntil != null && daysUntil(u.warrantyUntil!) >= 0;

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthService>().currentUser?.id ?? '';
    final products = context.watch<ProductRepository>();
    final units = context.watch<InventoryRepository>().ownedBy(userId);

    final dueSoon = units.where(isDueSoon).toList();
    final shown = units.where((u) {
      switch (_filter) {
        case _UnitsFilter.all:
          return true;
        case _UnitsFilter.dueSoon:
          return isDueSoon(u);
        case _UnitsFilter.underWarranty:
          return underWarranty(u);
      }
    }).toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text('My units', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 4),
            const Text(
              'Every unit you bought, by serial number',
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 14),

            // ---------- Red reminder banner ----------
            if (dueSoon.isNotEmpty) _reminderBanner(dueSoon, products),

            if (units.isNotEmpty)
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(top: 12),
                  children: [
                    _chip('All · ${units.length}', _UnitsFilter.all),
                    _chip('Due soon · ${dueSoon.length}', _UnitsFilter.dueSoon),
                    _chip('Under warranty', _UnitsFilter.underWarranty),
                  ],
                ),
              ),
            const SizedBox(height: 8),

            if (units.isEmpty)
              _emptyState()
            else if (shown.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text('No units here.',
                      style: TextStyle(color: AppColors.muted)),
                ),
              )
            else
              for (final u in shown)
                _UnitCard(unit: u, product: products.findById(u.productId)),
          ],
        ),
      ),
    );
  }

  Widget _reminderBanner(List<StockUnit> due, ProductRepository products) {
    final soonest = due.first.nextServiceDue!; // list is sorted, soonest first
    final days = daysUntil(soonest);
    final when = days < 0
        ? 'overdue since ${formatDate(soonest)}'
        : days == 0
            ? 'due today'
            : 'due in $days day${days == 1 ? '' : 's'}';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.red,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.overdueFg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.alarm, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${due.length} unit${due.length == 1 ? '' : 's'} need service',
                      style: GoogleFonts.archivo(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Next one is $when',
                      style: const TextStyle(fontSize: 13, color: Color(0xFFFCE3E0)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.overdueFg,
              minimumSize: const Size.fromHeight(46),
            ),
            onPressed: () => context.go('/services'),
            child: const Text('Book a refill or test'),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, _UnitsFilter value) {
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

  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const Icon(Icons.fire_extinguisher, size: 48, color: AppColors.muted),
          const SizedBox(height: 12),
          const Text(
            'No units yet.',
            style: TextStyle(fontSize: 15, color: AppColors.muted),
          ),
          const SizedBox(height: 4),
          const Text(
            'Units appear here when an order is delivered.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: () => context.go('/catalog'),
            child: const Text('Browse the catalog'),
          ),
        ],
      ),
    );
  }
}

/// One owned unit: name, serial, service countdown, warranty.
class _UnitCard extends StatelessWidget {
  const _UnitCard({required this.unit, required this.product});

  final StockUnit unit;
  final Product? product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final colors = p == null
        ? (background: AppColors.ground, foreground: AppColors.muted)
        : categoryColors(p.category);
    final serviceName = p?.category.serviceName ?? 'Service';

    // Service countdown
    final due = unit.nextServiceDue;
    final days = due == null ? null : daysUntil(due);
    final dueSoon = days != null && days <= dueSoonDays;

    // How much of the time until the next service has passed (bar).
    double? progress;
    if (due != null) {
      final start = unit.lastServiceAt ?? unit.soldAt ?? DateTime.now();
      final total = due.difference(start).inMinutes;
      final passed = DateTime.now().difference(start).inMinutes;
      progress = total <= 0 ? 1 : (passed / total).clamp(0.0, 1.0);
    }

    final warrantyActive =
        unit.warrantyUntil != null && daysUntil(unit.warrantyUntil!) >= 0;

    final String pillText;
    final Color pillBg;
    final Color pillFg;
    if (days == null) {
      pillText = warrantyActive ? 'Warranty active' : 'Warranty ended';
      pillBg = warrantyActive ? AppColors.doneBg : AppColors.pendingBg;
      pillFg = warrantyActive ? AppColors.doneFg : AppColors.pendingFg;
    } else if (days < 0) {
      pillText = '$serviceName overdue';
      pillBg = AppColors.overdueBg;
      pillFg = AppColors.overdueFg;
    } else if (dueSoon) {
      pillText = '$serviceName in $days day${days == 1 ? '' : 's'}';
      pillBg = AppColors.overdueBg;
      pillFg = AppColors.overdueFg;
    } else {
      pillText = 'OK · $serviceName in ${(days / 30).floor()} mo';
      pillBg = AppColors.doneBg;
      pillFg = AppColors.doneFg;
    }

    // Tap the card to see the unit's full history (Step 21).
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => context.push('/my-units/unit/${unit.serial}'),
      child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: dueSoon ? const Color(0xFFE8A59F) : AppColors.line,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: p == null
                    ? Icon(Icons.inventory_2_outlined, color: colors.foreground)
                    : ProductImage(product: p),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p?.name ?? 'Product',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      unit.serial,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: pillBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  pillText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: pillFg,
                  ),
                ),
              ),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: const Color(0xFFEEECE7),
                color: dueSoon ? AppColors.red : AppColors.doneFg,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              if (due != null)
                _info('Next ${serviceName.toLowerCase()}', formatDate(due)),
              if (unit.warrantyUntil != null)
                _info('Warranty until', formatDate(unit.warrantyUntil!)),
              if (unit.orderId != null) _info('Order', unit.orderId!),
            ],
          ),
        ],
      ),
      ),
    );
  }

  Widget _info(String label, String value) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$label: ', style: const TextStyle(color: AppColors.muted)),
          TextSpan(text: value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
      style: const TextStyle(fontSize: 12),
    );
  }
}
