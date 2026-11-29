import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/inventory_repository.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/models/app_user.dart';
import '../../../core/models/product.dart';
import '../../../core/models/stock_unit.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/app_input.dart';
import '../../auth/auth_service.dart';
import '../../customer/catalog/product_card.dart';
import '../../customer/catalog/product_details_screen.dart';
import '../../customer/services/service_request_screen.dart';
import '../../customer/catalog/product_image.dart';

/// Which serial numbers the list shows.
enum _UnitFilter { inStock, defective, all }

/// One product's stock: numbers, serial list, receive stock, edit price,
/// and the factory defect check for each unit.
class InventoryProductScreen extends StatefulWidget {
  const InventoryProductScreen({super.key, required this.productId});

  final String productId;

  @override
  State<InventoryProductScreen> createState() => _InventoryProductScreenState();
}

class _InventoryProductScreenState extends State<InventoryProductScreen> {
  _UnitFilter _show = _UnitFilter.inStock;

  // ======================= Actions =======================

  /// Owner: a delivery arrived. New units get new serial numbers.
  Future<void> _receiveStock(Product product) async {
    final inventory = context.read<InventoryRepository>();
    var quantity = 1;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: const Text('Receive stock'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'How many ${product.name} units arrived?',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              QuantityStepper(
                value: quantity,
                max: 100,
                onChanged: (v) => setDialog(() => quantity = v),
              ),
              const SizedBox(height: 10),
              const Text(
                'Each unit gets its own serial number.',
                style: TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Add to stock'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;

    inventory.receive(product, quantity);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$quantity unit${quantity == 1 ? '' : 's'} added.')),
    );
  }

  /// Owner or staff: factory defect check for one unit.
  Future<void> _check(StockUnit unit) async {
    final inventory = context.read<InventoryRepository>();
    final userName = context.read<AuthService>().currentUser?.name ?? 'Staff';

    var defect = unit.status == UnitStatus.defective;
    var note = unit.defectNote ?? '';
    var showNoteError = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Factory defect check',
                style: GoogleFonts.archivo(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                unit.serial,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: SelectTile(
                        label: 'No defect',
                        icon: Icons.check_circle_outline,
                        selected: !defect,
                        onTap: () => setSheet(() => defect = false),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: SelectTile(
                        label: 'Defect found',
                        icon: Icons.report_problem_outlined,
                        selected: defect,
                        onTap: () => setSheet(() => defect = true),
                      ),
                    ),
                  ),
                ],
              ),
              if (defect) ...[
                const SizedBox(height: 16),
                const FieldLabel('What is wrong?'),
                TextFormField(
                  initialValue: note,
                  maxLines: 2,
                  onChanged: (v) => note = v,
                  decoration: appInputDecoration(
                    hint: 'e.g. leaking valve, gauge not working, dented cylinder',
                  ).copyWith(
                    errorText: showNoteError ? 'Please describe the defect' : null,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A defective unit is removed from stock and listed under Defects.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  if (defect && note.trim().isEmpty) {
                    setSheet(() => showNoteError = true);
                    return;
                  }
                  Navigator.pop(sheetContext, true);
                },
                child: const Text('Save check'),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved != true || !mounted) return;

    if (defect) {
      inventory.markDefective(unit.serial, note: note.trim(), checkedBy: userName);
    } else {
      inventory.markOk(unit.serial, checkedBy: userName);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          defect
              ? '${unit.serial} marked defective.'
              : '${unit.serial} checked: no defect.',
        ),
      ),
    );
  }

  // ======================= Page =======================

  @override
  Widget build(BuildContext context) {
    final product = context.watch<ProductRepository>().findById(widget.productId);
    final inventory = context.watch<InventoryRepository>();
    final isOwner = context.watch<AuthService>().currentUser?.role == UserRole.owner;

    if (product == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Product not found.')),
      );
    }

    final units = inventory.unitsOf(product.id).where((u) {
      switch (_show) {
        case _UnitFilter.inStock:
          return u.status == UnitStatus.inStock;
        case _UnitFilter.defective:
          return u.status == UnitStatus.defective;
        case _UnitFilter.all:
          return true;
      }
    }).toList();
    final colors = categoryColors(product.category);
    final defective = inventory.countOf(product.id, UnitStatus.defective);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        scrolledUnderElevation: 0,
        title: Text('Stock', style: Theme.of(context).textTheme.titleLarge),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          // ---------- Product ----------
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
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
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${product.category.label} · ${product.priceLabel} · '
                        '${product.warrantyMonths}-mo warranty',
                        style: const TextStyle(fontSize: 13, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                if (isOwner)
                  IconButton(
                    tooltip: 'Edit product',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () =>
                        context.push('/owner/inventory/${product.id}/edit'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ---------- Numbers ----------
          Row(
            children: [
              Expanded(child: _stat('In stock', '${product.stock}')),
              const SizedBox(width: 8),
              Expanded(
                child: _stat('Defective', '$defective', warn: defective > 0),
              ),
              const SizedBox(width: 8),
              Expanded(child: _stat('Low at', '≤ ${product.lowStockLevel}')),
            ],
          ),
          if (isOwner) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _receiveStock(product),
              icon: const Icon(Icons.add_box_outlined),
              label: const Text('Receive stock'),
            ),
          ],
          const SizedBox(height: 20),

          // ---------- Serial numbers ----------
          Text(
            'Serial numbers',
            style: GoogleFonts.archivo(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 10),
          SegmentedButton<_UnitFilter>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _UnitFilter.inStock, label: Text('In stock')),
              ButtonSegment(value: _UnitFilter.defective, label: Text('Defective')),
              ButtonSegment(value: _UnitFilter.all, label: Text('All')),
            ],
            selected: {_show},
            onSelectionChanged: (s) => setState(() => _show = s.first),
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: AppColors.ink,
              selectedForegroundColor: Colors.white,
              minimumSize: const Size(0, 44),
            ),
          ),
          const SizedBox(height: 10),
          if (units.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No units here.', style: TextStyle(color: AppColors.muted)),
              ),
            )
          else
            for (final unit in units) _unitRow(unit),
        ],
      ),
    );
  }

  Widget _unitRow(StockUnit unit) {
    final defective = unit.status == UnitStatus.defective;

    final String subtitle;
    if (defective) {
      subtitle = 'Defect: ${unit.defectNote}\n'
          'by ${unit.checkedBy}, ${formatDateTime(unit.checkedAt!)}';
    } else if (unit.checkedAt != null) {
      subtitle = 'Checked OK by ${unit.checkedBy}, ${formatDateTime(unit.checkedAt!)}';
    } else {
      subtitle = 'Received ${formatDate(unit.receivedAt)} · not checked yet';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(
          color: defective ? const Color(0xFFE8A59F) : AppColors.line,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            // Tap the serial to see its full history (Step 21)
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => context.push('/owner/inventory/unit/${unit.serial}'),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  unit.serial,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: defective ? AppColors.overdueFg : AppColors.muted,
                  ),
                ),
              ],
            ),
            ),
          ),
          TextButton(
            onPressed: () => _check(unit),
            child: Text(
              defective ? 'Recheck' : 'Check',
              style: const TextStyle(
                color: AppColors.redDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, {bool warn = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: warn ? AppColors.overdueBg : Colors.white,
        border: Border.all(color: warn ? const Color(0xFFE8A59F) : AppColors.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: warn ? AppColors.overdueFg : AppColors.muted,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.archivo(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: warn ? AppColors.overdueFg : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
