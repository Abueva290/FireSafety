import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/theme.dart';
import '../../core/data/inventory_repository.dart';
import '../../core/data/product_repository.dart';
import '../../core/models/product.dart';
import '../../core/models/stock_unit.dart';
import '../../core/utils/date_format.dart';
import '../auth/auth_service.dart';
import '../customer/catalog/product_image.dart';
import 'scan_unit_screen.dart';

/// Unit history (Step 21): everything about one serial number.
/// Customers open it from My units; owner and staff from Inventory
/// or "Find by serial".
class UnitHistoryScreen extends StatelessWidget {
  const UnitHistoryScreen({super.key, required this.serial});

  final String serial;

  /// Owner/staff: type a serial number and open its history.
  static Future<void> findBySerial(BuildContext context) async {
    final controller = TextEditingController();
    final serial = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Find a unit'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(hintText: 'e.g. EXT-P1-0001'),
          onSubmitted: (v) => Navigator.pop(dialogContext, v),
        ),
        actions: [
          // Step 24: use the camera instead of typing
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, _scan),
            icon: const Icon(Icons.qr_code_scanner, size: 18),
            label: const Text('Scan QR'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Open'),
          ),
        ],
      ),
    );
    // (The controller is not disposed here on purpose: the dialog is
    // still animating closed and its text field still uses it.)
    if (!context.mounted) return;
    if (serial == _scan) {
      // Open the camera; it comes back with the scanned serial.
      final scanned = await context.push<String>('/owner/inventory/scan');
      if (scanned == null || !context.mounted) return;
      if (scanned == ScanUnitScreen.typeInstead) {
        await findBySerial(context); // ask again, by typing
        return;
      }
      context.push('/owner/inventory/unit/$scanned');
      return;
    }
    final cleaned = serial?.trim().toUpperCase() ?? '';
    if (cleaned.isEmpty) return;
    context.push('/owner/inventory/unit/$cleaned');
  }

  /// Answer from the dialog meaning "open the camera scanner".
  static const _scan = '__scan__';

  @override
  Widget build(BuildContext context) {
    final unit = context.watch<InventoryRepository>().findBySerial(serial);
    final product = unit == null
        ? null
        : context.watch<ProductRepository>().findById(unit.productId);
    final isBusiness =
        context.watch<AuthService>().currentUser?.role.isBusiness ?? false;

    return Scaffold(
      backgroundColor: AppColors.ground,
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Unit history',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: unit == null
          ? _NotFound(serial: serial)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                _Header(unit: unit, product: product, isBusiness: isBusiness),
                const SizedBox(height: 12),
                _Timeline(unit: unit, product: product),
                if (isBusiness) ...[
                  const SizedBox(height: 12),
                  _QrTag(serial: unit.serial),
                ],
              ],
            ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }
}

// ---------------------------------------------------------------- header

class _Header extends StatelessWidget {
  const _Header({
    required this.unit,
    required this.product,
    required this.isBusiness,
  });

  final StockUnit unit;
  final Product? product;
  final bool isBusiness;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final (statusBg, statusFg) = switch (unit.status) {
      UnitStatus.inStock => (AppColors.doneBg, AppColors.doneFg),
      UnitStatus.sold => (AppColors.scheduledBg, AppColors.scheduledFg),
      UnitStatus.defective => (AppColors.overdueBg, AppColors.overdueFg),
    };
    final service = p?.category.serviceName;

    return _Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line),
                ),
                child: p == null
                    ? const Icon(Icons.inventory_2_outlined)
                    : ProductImage(product: p, iconSize: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p?.name ?? 'Unknown product',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      unit.serial,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  unit.status.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: statusFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.line),
          const SizedBox(height: 6),
          if (isBusiness && unit.ownerName != null)
            _InfoRow(Icons.person_outline, 'Owner', unit.ownerName!),
          if (unit.orderId != null)
            _InfoRow(Icons.receipt_long_outlined, 'Order', unit.orderId!),
          if (unit.warrantyUntil != null)
            _InfoRow(
              Icons.verified_user_outlined,
              'Warranty until',
              formatDate(unit.warrantyUntil!),
            ),
          if (unit.nextServiceDue != null && service != null)
            _InfoRow(
              Icons.event_outlined,
              'Next ${service.toLowerCase()}',
              _dueText(unit.nextServiceDue!),
              warn: daysUntil(unit.nextServiceDue!) <= 30,
            ),
          if (unit.status == UnitStatus.defective && unit.defectNote != null)
            _InfoRow(Icons.report_problem_outlined, 'Defect', unit.defectNote!,
                warn: true),
          if (unit.status == UnitStatus.inStock && unit.ownerId == null)
            const _InfoRow(Icons.store_outlined, 'Location',
                'In the shop, ready to sell'),
        ],
      ),
    );
  }

  static String _dueText(DateTime due) {
    final days = daysUntil(due);
    final when = days < 0
        ? '${-days} days overdue'
        : days == 0
            ? 'today'
            : 'in $days days';
    return '${formatDate(due)} ($when)';
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.icon, this.label, this.value, {this.warn = false});

  final IconData icon;
  final String label;
  final String value;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final color = warn ? AppColors.overdueFg : AppColors.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: warn ? color : AppColors.muted),
          const SizedBox(width: 10),
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(color: AppColors.muted)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- timeline

class _Event {
  const _Event(this.time, this.icon, this.title, this.detail, this.color);

  final DateTime time;
  final IconData icon;
  final String title;
  final String detail;
  final Color color;
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.unit, required this.product});

  final StockUnit unit;
  final Product? product;

  @override
  Widget build(BuildContext context) {
    final service = product?.category.serviceName ?? 'Service';
    final events = <_Event>[
      _Event(unit.receivedAt, Icons.inventory_2_outlined, 'Received into stock',
          'Serial number ${unit.serial} was given to this unit.',
          AppColors.pendingFg),
      if (unit.checkedAt != null)
        _Event(
          unit.checkedAt!,
          unit.status == UnitStatus.defective
              ? Icons.report_problem_outlined
              : Icons.fact_check_outlined,
          unit.status == UnitStatus.defective
              ? 'Factory defect found'
              : 'Factory defect check: OK',
          'Checked by ${unit.checkedBy ?? 'staff'}.'
              '${unit.defectNote == null ? '' : ' ${unit.defectNote}'}',
          unit.status == UnitStatus.defective
              ? AppColors.overdueFg
              : AppColors.doneFg,
        ),
      if (unit.soldAt != null)
        _Event(
          unit.soldAt!,
          Icons.local_shipping_outlined,
          'Sold and delivered',
          'Delivered on ${unit.orderId ?? 'an order'}'
              '${unit.warrantyUntil == null ? '' : ', warranty until ${formatDate(unit.warrantyUntil!)}'}.',
          AppColors.scheduledFg,
        ),
      if (unit.lastServiceAt != null)
        _Event(unit.lastServiceAt!, Icons.build_outlined, '$service done',
            'Latest ${service.toLowerCase()} of this unit.', AppColors.progressFg),
    ]..sort((a, b) => b.time.compareTo(a.time)); // newest first

    return _Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'History',
            style: GoogleFonts.archivo(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < events.length; i++)
            _EventRow(event: events[i], isLast: i == events.length - 1),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.isLast});

  final _Event event;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: event.color.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(event.icon, size: 17, color: event.color),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: AppColors.line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 4, bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatDateTime(event.time),
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    event.detail,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound({required this.serial});

  final String serial;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off, size: 56, color: AppColors.muted),
            const SizedBox(height: 12),
            Text(
              'No unit with serial $serial',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Check the serial number on the unit\'s label and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Step 24: the unit's QR tag (holds only the serial number).
/// Owner/staff can print it and stick it on the cylinder.
class _QrTag extends StatelessWidget {
  const _QrTag({required this.serial});

  final String serial;

  @override
  Widget build(BuildContext context) {
    return _Box(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            color: Colors.white,
            child: QrImageView(data: serial, size: 112),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'QR tag',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  serial,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Print this and stick it on the unit. Scanning it in '
                  'Inventory opens this page.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
