import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/inventory_repository.dart';
import '../../../core/data/quotation_repository.dart';
import '../../../core/models/product.dart';
import '../../../core/models/quotation.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/plural.dart';
import '../../../core/widgets/status_badge.dart';
import '../catalog/product_image.dart';
import '../../../core/pdf/pdf_documents.dart';

/// Order tracking: follows one quotation from the request
/// until the units are delivered. Opened from My requests -> Quotations.
class OrderTrackingScreen extends StatelessWidget {
  const OrderTrackingScreen({super.key, required this.quoteId});

  final String quoteId;

  @override
  Widget build(BuildContext context) {
    final quote = context.watch<QuotationRepository>().findById(quoteId);

    return Scaffold(
      backgroundColor: AppColors.ground,
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Track order',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          // Printable quotation / delivery receipt
          if (quote != null && quote.total != null)
            IconButton(
            tooltip: 'Download PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => openPdf(
              fileName: '${quote.id}.pdf',
              build: () => buildQuotationPdf(
                quote,
                serials: [
                  for (final u in context
                      .read<InventoryRepository>()
                      .ownedBy(quote.customerId))
                    if (u.orderId == quote.id) u.serial,
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: quote == null
          ? const Center(child: Text('This order could not be found.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                _Summary(quote: quote),
                const SizedBox(height: 12),
                _Progress(quote: quote),
                if (quote.deliveryAddress != null) ...[
                  const SizedBox(height: 12),
                  _Box(
                    title: 'Delivery and payment',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(quote.deliveryAddress!),
                        if (quote.contactNumber != null)
                          Text(quote.contactNumber!,
                              style: const TextStyle(color: AppColors.muted)),
                        if (quote.paymentMethod != null) ...[
                          const SizedBox(height: 6),
                          Text(quote.paymentMethod!,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600)),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _Items(quote: quote),
                if (quote.deliveredAt != null) ...[
                  const SizedBox(height: 12),
                  _DeliveredUnits(quote: quote),
                ],
              ],
            ),
    );
  }
}

/// White rounded box used by every section.
class _Box extends StatelessWidget {
  const _Box({required this.child, this.title});

  final String? title;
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: GoogleFonts.archivo(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- summary

class _Summary extends StatelessWidget {
  const _Summary({required this.quote});

  final Quotation quote;

  @override
  Widget build(BuildContext context) {
    final total = quote.total;
    return _Box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  quote.id,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
              ),
              StatusBadge(status: AppStatus.ofQuote(quote)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            total == null ? 'Waiting for the price' : formatPeso(total),
            style: GoogleFonts.archivo(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${countLabel(quote.items.length, 'product')} · '
            '${countLabel(quote.totalUnits, 'unit')} · '
            '${quote.isOrder ? 'ordered' : 'requested'} '
            '${formatDate(quote.createdAt)}',
            style: const TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- progress

/// One step of the order: its name, when it happened (null = not yet).
class _Step {
  _Step(this.title, this.detail, this.time, {bool? done})
      : done = done ?? time != null;

  final String title;
  final String detail;
  final DateTime? time;
  final bool done;
}

class _Progress extends StatelessWidget {
  const _Progress({required this.quote});

  final Quotation quote;

  @override
  Widget build(BuildContext context) {
    final declined = quote.status == QuoteStatus.declined;
    final steps = quote.isOrder ? _orderSteps(declined) : _quoteSteps(declined);
    // The first step not done yet is "current".
    final current = steps.indexWhere((s) => !s.done);

    return _Box(
      title: 'Order progress',
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++)
            _StepRow(
              step: steps[i],
              done: steps[i].done,
              isCurrent: i == current,
              isLast: i == steps.length - 1,
              failed: declined && i == 1,
            ),
        ],
      ),
    );
  }

  /// Direct order: placed -> confirmed (being prepared) -> delivered.
  List<_Step> _orderSteps(bool declined) => [
        _Step('Order placed',
            'Paying by ${quote.paymentMethod ?? 'cash on delivery'}.',
            quote.createdAt),
        _Step(
          declined ? 'Declined' : 'Confirmed',
          declined
              ? (quote.ownerMessage ?? 'This order was declined.')
              : 'The shop confirmed your order and is preparing it.',
          quote.respondedAt,
        ),
        if (!declined)
          _Step('Delivered',
              'The units were delivered and added to My units.',
              quote.deliveredAt),
      ];

  /// Quotation: request -> price -> accepted -> delivered.
  List<_Step> _quoteSteps(bool declined) => [
      _Step('Request sent', 'You asked Marcus Fire Protection for a price.',
          quote.createdAt),
      _Step(
        declined ? 'Declined' : 'Price received',
        declined
            ? (quote.ownerMessage ?? 'This request was declined.')
            : 'The shop sent the price for each item.',
        quote.respondedAt,
      ),
      if (!declined) ...[
        _Step(
          'Accepted',
          'You accepted the price. The shop is preparing your order.',
          quote.acceptedAt,
          // Older quotations have no saved time, but their status says it.
          done: quote.status == QuoteStatus.accepted ||
              quote.status == QuoteStatus.delivered,
        ),
        _Step('Delivered', 'The units were delivered and added to My units.',
            quote.deliveredAt),
      ],
    ];
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.done,
    required this.isCurrent,
    required this.isLast,
    required this.failed,
  });

  final _Step step;
  final bool done;
  final bool isCurrent;
  final bool isLast;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final Color dotColor = failed
        ? AppColors.overdueFg
        : done
            ? AppColors.doneFg
            : isCurrent
                ? AppColors.red
                : AppColors.line;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Dot + line
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: done || failed ? dotColor : Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: dotColor, width: 2),
                  ),
                  child: done || failed
                      ? Icon(
                          failed ? Icons.close : Icons.check,
                          size: 14,
                          color: Colors.white,
                        )
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: done ? AppColors.doneFg : AppColors.line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: done || isCurrent || failed
                          ? AppColors.ink
                          : AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    step.time != null
                        ? formatDateTime(step.time!)
                        : done
                            ? 'Done'
                            : isCurrent
                            ? 'In progress'
                            : 'Not yet',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isCurrent ? AppColors.red : AppColors.muted,
                      fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  if (done || isCurrent || failed) ...[
                    const SizedBox(height: 4),
                    Text(
                      step.detail,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- items

class _Items extends StatelessWidget {
  const _Items({required this.quote});

  final Quotation quote;

  @override
  Widget build(BuildContext context) {
    final total = quote.total;
    return _Box(
      title: 'Items',
      child: Column(
        children: [
          for (final item in quote.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: ProductImage(product: item.product),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.product.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          item.unitPrice == null
                              ? 'Qty ${item.quantity}'
                              : 'Qty ${item.quantity} × '
                                  '${formatPeso(item.unitPrice!)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (item.lineTotal != null)
                    Text(
                      formatPeso(item.lineTotal!),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                ],
              ),
            ),
          const Divider(height: 1, color: AppColors.line),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                total == null ? '—' : formatPeso(total),
                style: GoogleFonts.archivo(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          if (quote.ownerMessage != null &&
              quote.status != QuoteStatus.declined) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.ground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'From the shop: "${quote.ownerMessage}"',
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- units

/// The serial numbers that were delivered on this order.
class _DeliveredUnits extends StatelessWidget {
  const _DeliveredUnits({required this.quote});

  final Quotation quote;

  @override
  Widget build(BuildContext context) {
    final units = context
        .watch<InventoryRepository>()
        .ownedBy(quote.customerId)
        .where((u) => u.orderId == quote.id)
        .toList();
    Product? productOf(String id) {
      for (final item in quote.items) {
        if (item.product.id == id) return item.product;
      }
      return null;
    }

    return _Box(
      title: 'Delivered units',
      child: units.isEmpty
          ? const Text(
              'Loading the serial numbers…',
              style: TextStyle(color: AppColors.muted),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final u in units)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.qr_code_2,
                            size: 20, color: AppColors.muted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${u.serial}  ·  ${productOf(u.productId)?.name ?? ''}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (units.first.warrantyUntil != null)
                  Text(
                    'Warranty until ${formatDate(units.first.warrantyUntil!)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.muted,
                    ),
                  ),
              ],
            ),
    );
  }
}
