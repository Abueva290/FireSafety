import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/inventory_repository.dart';
import '../../../core/data/quotation_repository.dart';
import '../../../core/models/product.dart';
import '../../../core/models/quotation.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/app_input.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/pdf/pdf_documents.dart';
import '../../../core/data/product_repository.dart';

/// Owner page for one quotation: set a price per item, then send or decline.
/// After it is answered, the same page shows the prices read-only.
class QuoteReviewScreen extends StatefulWidget {
  const QuoteReviewScreen({super.key, required this.quoteId});

  final String quoteId;

  @override
  State<QuoteReviewScreen> createState() => _QuoteReviewScreenState();
}

class _QuoteReviewScreenState extends State<QuoteReviewScreen> {
  final _formKey = GlobalKey<FormState>();
  final _message = TextEditingController();

  /// One price box per product (product id -> controller).
  final Map<String, TextEditingController> _prices = {};

  @override
  void initState() {
    super.initState();
    final quote = context.read<QuotationRepository>().findById(widget.quoteId);
    if (quote == null) return;
    for (final item in quote.items) {
      // Start from the list price, or the price already sent.
      final start = item.unitPrice ?? item.product.price;
      final controller = TextEditingController(text: start.toStringAsFixed(2));
      controller.addListener(() => setState(() {})); // live total
      _prices[item.product.id] = controller;
    }
  }

  @override
  void dispose() {
    _message.dispose();
    for (final c in _prices.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// "1,500.00" -> 1500.0, or null if it isn't a number.
  double? _read(String productId) {
    final text = _prices[productId]?.text.replaceAll(',', '').trim() ?? '';
    return double.tryParse(text);
  }

  double _liveTotal(Quotation quote) {
    var sum = 0.0;
    for (final item in quote.items) {
      sum += (_read(item.product.id) ?? 0) * item.quantity;
    }
    return sum;
  }

  Future<void> _send(Quotation quote) async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final repo = context.read<QuotationRepository>();
    final total = _liveTotal(quote);

    final ok = await _confirm(
      title: 'Send ${quote.id} to ${quote.customerName}?',
      body: 'Total ${formatPeso(total)}. '
          'The customer will see the prices and can accept or decline.',
      action: 'Send quotation',
    );
    if (!ok || !mounted) return;

    repo.sendPrices(
      quote.id,
      {for (final item in quote.items) item.product.id: _read(item.product.id)!},
      message: _message.text.trim().isEmpty ? null : _message.text.trim(),
    );
    _done('${quote.id} sent to ${quote.customerName}.');
  }

  /// Direct order: check today's stock, then confirm it.
  Future<void> _confirmOrder(Quotation quote) async {
    final repo = context.read<QuotationRepository>();
    final products = context.read<ProductRepository>();
    for (final item in quote.items) {
      final stock = products.findById(item.product.id)?.stock ?? 0;
      if (item.quantity > stock) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Only $stock ${item.product.name} in stock. '
              'Receive more units first, or decline the order.'),
        ));
        return;
      }
    }
    final ok = await _confirm(
      title: 'Confirm ${quote.id}?',
      body: 'Total ${formatPeso(quote.total!)} '
          '(${quote.paymentMethod ?? 'Cash on delivery'}). '
          'The customer will be told the order is being prepared.',
      action: 'Confirm order',
    );
    if (!ok || !mounted) return;
    repo.confirmOrder(
      quote.id,
      message: _message.text.trim().isEmpty ? null : _message.text.trim(),
    );
    _done('${quote.id} confirmed.');
  }

  Future<void> _decline(Quotation quote) async {
    final repo = context.read<QuotationRepository>();
    final ok = await _confirm(
      title: 'Decline ${quote.id}?',
      body: 'The customer will see that this ${quote.isOrder ? 'order' : 'request'} was declined. '
          'Add a reason in the message box first if you want.',
      action: 'Decline',
    );
    if (!ok || !mounted) return;

    repo.decline(
      quote.id,
      message: _message.text.trim().isEmpty ? null : _message.text.trim(),
    );
    _done('${quote.id} declined.');
  }

  /// Accepted order -> hand the units to the customer.
  Future<void> _deliver(Quotation quote) async {
    final quotes = context.read<QuotationRepository>();
    final inventory = context.read<InventoryRepository>();
    final messenger = ScaffoldMessenger.of(context);

    final ok = await _confirm(
      title: 'Mark ${quote.id} as delivered?',
      body: '${quote.totalUnits} units will be taken out of stock and given '
          'to ${quote.customerName}. Their warranty and refill reminders '
          'start today.',
      action: 'Mark delivered',
    );
    if (!ok || !mounted) return;

    final error = inventory.deliver(quote);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }
    quotes.markDelivered(quote.id);
    messenger.showSnackBar(
      SnackBar(content: Text('${quote.id} delivered to ${quote.customerName}.')),
    );
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _done(String message) {
    final messenger = ScaffoldMessenger.of(context);
    context.pop(); // back to the list
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final quote = context.watch<QuotationRepository>().findById(widget.quoteId);
    if (quote == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Quotation not found.')),
      );
    }
    // Quotation: the owner types the prices. Order: prices are fixed.
    final answering = quote.status == QuoteStatus.pending;
    final editable = answering && !quote.isOrder;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        scrolledUnderElevation: 0,
        title: Text('${quote.kind.label} ${quote.id}',
            style: Theme.of(context).textTheme.titleLarge),
        actions: [
          // Printable quotation / delivery receipt
          if (quote.total != null)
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
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: StatusBadge(status: AppStatus.ofQuote(quote))),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            // ---------- Customer ----------
            _box(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: const Color(0xFFECEAE5),
                    child: Text(
                      _initials(quote.customerName),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          quote.customerName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${quote.isOrder ? 'Ordered' : 'Requested'} '
                          '${formatDateTime(quote.createdAt)}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ---------- Items with price boxes ----------
            _box(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < quote.items.length; i++)
                    _itemRow(
                      quote.items[i],
                      editable: editable,
                      last: i == quote.items.length - 1,
                    ),
                ],
              ),
            ),

            // ---------- Delivery and payment ----------
            if (quote.deliveryAddress != null) ...[
              const SizedBox(height: 12),
              _box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Delivery and payment',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.pendingFg,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _detail(Icons.place_outlined, quote.deliveryAddress!),
                    if (quote.contactNumber != null)
                      _detail(Icons.call_outlined, quote.contactNumber!),
                    if (quote.paymentMethod != null)
                      _detail(Icons.payments_outlined, quote.paymentMethod!),
                  ],
                ),
              ),
            ],

            // ---------- Customer note ----------
            if (quote.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              _box(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Customer note',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.pendingFg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('"${quote.notes}"',
                        style: const TextStyle(fontSize: 14, height: 1.45)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            // ---------- Message to the customer ----------
            if (answering) ...[
              const FieldLabel('Message to customer (optional)'),
              TextField(
                controller: _message,
                maxLines: 2,
                decoration: appInputDecoration(
                  hint: quote.isOrder
                      ? 'Delivery schedule, reason if declined…'
                      : 'Delivery fee, how long this price is valid…',
                ),
              ),
            ] else if (quote.ownerMessage != null)
              _box(
                child: Text(
                  'Your message: "${quote.ownerMessage}"',
                  style: const TextStyle(fontSize: 14, height: 1.45),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: _bottomBar(quote, editable, answering),
    );
  }

  // One product: name, qty, stock warning, price box (or fixed price).
  Widget _itemRow(QuoteItem item, {required bool editable, required bool last}) {
    final product = item.product;
    final unit = editable ? (_read(product.id) ?? 0) : (item.unitPrice ?? 0);
    final notEnoughStock = item.quantity > product.stock;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: Color(0xFFEEECE7))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  'Qty ${item.quantity} · list ${product.priceLabel}',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                if (notEnoughStock)
                  Text(
                    'Only ${product.stock} in stock',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.overdueFg,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Line total ${formatPeso(unit * item.quantity)}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 120,
            child: editable
                ? TextFormField(
                    controller: _prices[product.id],
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textAlign: TextAlign.right,
                    decoration: appInputDecoration(hint: '0.00').copyWith(
                      labelText: 'Unit price ₱',
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                    validator: (v) {
                      final price = double.tryParse(
                        (v ?? '').replaceAll(',', '').trim(),
                      );
                      if (price == null) return 'Enter a price';
                      if (price <= 0) return 'Must be above 0';
                      return null;
                    },
                  )
                : Text(
                    formatPeso(unit),
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _detail(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.muted),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
          ],
        ),
      );

  Widget? _bottomBar(Quotation quote, bool editable, bool answering) {
    final total = editable ? _liveTotal(quote) : quote.total;
    if (total == null) return null; // declined before pricing

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(quote.isOrder ? 'Order total' : 'Quotation total',
                    style: const TextStyle(color: AppColors.muted)),
                Text(
                  formatPeso(total),
                  style: GoogleFonts.archivo(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
            if (answering) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  OutlinedButton(
                    // inside a Row, buttons must not be full-width
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 54),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                    ),
                    onPressed: () => _decline(quote),
                    child: const Text('Decline'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => quote.isOrder
                          ? _confirmOrder(quote)
                          : _send(quote),
                      child: Text(
                          quote.isOrder ? 'Confirm order' : 'Send quotation'),
                    ),
                  ),
                ],
              ),
            ],
            // Customer accepted -> owner delivers.
            if (quote.status == QuoteStatus.accepted) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () => _deliver(quote),
                icon: const Icon(Icons.local_shipping_outlined),
                label: const Text('Mark as delivered'),
              ),
            ],
            if (quote.deliveredAt != null) ...[
              const SizedBox(height: 6),
              Text(
                'Delivered ${formatDateTime(quote.deliveredAt!)}',
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _box({required Widget child, EdgeInsets? padding}) {
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }

  String _initials(String name) => name
      .split(' ')
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => p[0].toUpperCase())
      .join();
}
