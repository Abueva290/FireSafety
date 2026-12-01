import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/basket_service.dart';
import '../../../core/data/quotation_repository.dart';
import '../../../core/widgets/app_input.dart';
import '../../auth/auth_service.dart';
import '../catalog/product_card.dart';
import '../catalog/product_details_screen.dart';
import '../../../core/utils/plural.dart';
import '../catalog/product_image.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/models/product.dart';
import 'delivery_details_sheet.dart';

/// The basket: change quantities, add notes, then either place an order
/// at the listed prices or ask the shop for a quotation.
class BasketScreen extends StatefulWidget {
  const BasketScreen({super.key});

  @override
  State<BasketScreen> createState() => _BasketScreenState();
}

class _BasketScreenState extends State<BasketScreen> {
  late final TextEditingController _notes;

  @override
  void initState() {
    super.initState();
    // Keep notes the customer typed before leaving the page.
    _notes = TextEditingController(text: context.read<BasketService>().notes);
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final basket = context.read<BasketService>();
    final quotes = context.read<QuotationRepository>();
    final user = context.read<AuthService>().currentUser!;

    // 1. Ask first (AlertDialog from the proposal).
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.assignment_turned_in_outlined,
            color: AppColors.red),
        title: const Text('Send this quotation request?'),
        content: Text(
          '${countLabel(basket.productCount, 'product')}, ${countLabel(basket.totalUnits, 'unit')}. '
          'The shop will review it and send back a price. '
          "You can't edit it after sending.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    // 2. Save it as a new quotation, then empty the basket.
    final quote = quotes.submit(
      customer: user,
      items: basket.items,
      notes: basket.notes,
    );
    basket.clear();

    // 3. Go to My requests (Quotations tab) with a confirmation message.
    final messenger = ScaffoldMessenger.of(context);
    context.go('/requests?tab=quotations');
    messenger.showSnackBar(
      SnackBar(
        content: Text("${quote.id} sent. You'll be notified when it's priced."),
      ),
    );
  }

  /// Direct order at the catalog prices.
  Future<void> _placeOrder() async {
    final basket = context.read<BasketService>();
    final products = context.read<ProductRepository>();
    final quotes = context.read<QuotationRepository>();
    final user = context.read<AuthService>().currentUser!;
    final messenger = ScaffoldMessenger.of(context);

    // Use today's price and stock, not the ones saved in the basket.
    for (final item in basket.items) {
      final current = products.findById(item.product.id);
      if (current == null || current.stock < item.quantity) {
        messenger.showSnackBar(SnackBar(
          content: Text(
            'Only ${current?.stock ?? 0} ${item.product.name} left. '
            'Please lower the quantity.',
          ),
        ));
        return;
      }
    }
    double priceOf(String id) => products.findById(id)!.price;
    final total = basket.items
        .fold<double>(0, (sum, i) => sum + priceOf(i.product.id) * i.quantity);

    final details = await askDeliveryDetails(
      context,
      title: 'Place order',
      totalText: '${countLabel(basket.totalUnits, 'unit')} · '
          'Total ${formatPeso(total)}',
      confirmLabel: 'Place order · ${formatPeso(total)}',
      initialContact: user.phone,
    );
    if (details == null || !mounted) return;

    final order = quotes.placeOrder(
      customer: user,
      items: basket.items,
      priceOf: priceOf,
      deliveryAddress: details.address,
      contactNumber: details.contactNumber,
      paymentMethod: details.paymentMethod,
      notes: basket.notes,
    );
    basket.clear();
    context.go('/requests?tab=quotations');
    messenger.showSnackBar(SnackBar(
      content: Text("${order.id} placed. We'll tell you when it's confirmed."),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final basket = context.watch<BasketService>();

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        scrolledUnderElevation: 0,
        title: Text(
          'Basket',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      body: basket.isEmpty
          ? _emptyState()
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              children: [
                for (final item in basket.items) _itemTile(basket, item),
                const SizedBox(height: 8),
                const FieldLabel('Notes for the shop'),
                TextField(
                  controller: _notes,
                  maxLines: 3,
                  onChanged: (value) => basket.notes = value,
                  decoration: appInputDecoration(
                    hint: 'Delivery address, site details, when you need it…',
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.scheduledBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline,
                          color: AppColors.scheduledFg, size: 20),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Place order: buy at the listed prices. '
                          'Request quotation: for bulk orders or special '
                          'prices, the shop sends you a price first.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: Color(0xFF1E3A7A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: basket.isEmpty ? null : _bottomBar(basket),
    );
  }

  // ---------- One product in the basket ----------
  Widget _itemTile(BasketService basket, BasketItem item) {
    final product = item.product;
    final colors = categoryColors(product.category);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${product.priceLabel} / unit · '
                      '${product.warrantyMonths}-mo warranty',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove ${product.name}',
                icon: const Icon(Icons.delete_outline, color: AppColors.muted),
                onPressed: () => basket.remove(product.id),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Max ${product.stock} available',
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                QuantityStepper(
                  value: item.quantity,
                  max: product.stock,
                  onChanged: (v) => basket.setQuantity(product.id, v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Summary + Submit button ----------
  Widget _bottomBar(BasketService basket) {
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
                Text(
                  '${countLabel(basket.productCount, 'product')} · ${countLabel(basket.totalUnits, 'unit')}',
                  style: const TextStyle(color: AppColors.muted),
                ),
                Text(
                  formatPeso(_listedTotal(basket)),
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _placeOrder,
              icon: const Icon(Icons.shopping_bag_outlined),
              label: const Text('Place order'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _submit,
              child: const Text('Request quotation instead'),
            ),
          ],
        ),
      ),
    );
  }

  /// Total at today's catalog prices.
  double _listedTotal(BasketService basket) {
    final products = context.read<ProductRepository>();
    return basket.items.fold(0.0, (sum, i) {
      final price = products.findById(i.product.id)?.price ?? i.product.price;
      return sum + price * i.quantity;
    });
  }

  // ---------- Nothing in the basket yet ----------
  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.assignment_outlined,
                size: 56, color: AppColors.muted),
            const SizedBox(height: 12),
            const Text(
              'Your basket is empty',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add products from the catalog to order them or ask for a price.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => context.go('/catalog'),
              child: const Text('Browse the catalog'),
            ),
          ],
        ),
      ),
    );
  }
}
