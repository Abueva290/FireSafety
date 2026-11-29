import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/basket_service.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/models/product.dart';
import '../basket/basket_button.dart';
import 'product_card.dart';
import 'product_image.dart';

/// Full page for one product: picture, price, warranty, description,
/// specs, quantity picker and "Add to quotation".
class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key, required this.productId});

  final String productId;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  int _quantity = 1;

  void _addToQuotation(Product product) {
    final added = context.read<BasketService>().add(product, _quantity);
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();

    if (added == 0) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'All ${product.stock} available units are already in your basket.',
          ),
        ),
      );
      return;
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text('Added $added × ${product.name}.'),
        action: SnackBarAction(
          label: 'View basket',
          onPressed: () => context.push('/catalog/basket'),
        ),
      ),
    );
    setState(() => _quantity = 1); // reset the stepper
  }

  @override
  Widget build(BuildContext context) {
    final product =
        context.watch<ProductRepository>().findById(widget.productId);

    // Wrong id in the address (should not happen, but be safe).
    if (product == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Product not found.')),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _pictureArea(product),
            // White sheet that slides up over the picture.
            Transform.translate(
              offset: const Offset(0, -24),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                child: _info(product),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _bottomBar(product),
    );
  }

  // ---------- Big picture with Back and Basket buttons ----------
  Widget _pictureArea(Product product) {
    final topInset = MediaQuery.paddingOf(context).top;

    Widget roundButton(IconData icon, String tooltip, VoidCallback onPressed) {
      return IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon),
        color: AppColors.ink,
        style: IconButton.styleFrom(
          backgroundColor: Colors.white,
          fixedSize: const Size(48, 48),
        ),
      );
    }

    return SizedBox(
      height: 300 + topInset,
      child: Stack(
        children: [
          Positioned.fill(
            child: ProductImage(
              product: product,
              iconSize: 130,
              padding: EdgeInsets.fromLTRB(24, topInset + 64, 24, 16),
            ),
          ),
          Positioned(
            top: topInset + 12,
            left: 16,
            child: roundButton(Icons.arrow_back, 'Back', () => context.pop()),
          ),
          Positioned(
            top: topInset + 12,
            right: 16,
            child: const BasketButton(),
          ),
        ],
      ),
    );
  }

  // ---------- Name, price, warranty, description, specs ----------
  Widget _info(Product product) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              product.category.label.toUpperCase(),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(width: 10),
            StockBadge(product: product),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          product.name,
          style: GoogleFonts.archivo(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            height: 1.15,
            color: AppColors.ink,
          ),
        ),
        if (product.capacity != null) ...[
          const SizedBox(height: 4),
          Text(
            product.capacity!,
            style: const TextStyle(fontSize: 14, color: AppColors.muted),
          ),
        ],
        const SizedBox(height: 14),

        // Price
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          children: [
            Text(
              product.priceLabel,
              style: GoogleFonts.archivo(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 5),
              child: Text(
                'per unit · final price in your quotation',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Warranty card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF2FAF4),
            border: Border.all(color: const Color(0xFFCDE6D5)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.doneBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.verified_user_outlined,
                    color: AppColors.doneFg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${product.warrantyMonths}-month warranty',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.doneFg,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Covers: ${product.warrantyCoverage} '
                      'Each unit is registered under its own serial number when delivered.',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: AppColors.pendingFg,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Description
        const Text(
          'About this product',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          product.description,
          style: const TextStyle(
            fontSize: 14,
            height: 1.55,
            color: AppColors.pendingFg,
          ),
        ),
        const SizedBox(height: 16),

        _specs(product),
      ],
    );
  }

  // ---------- Small grey spec tiles, 2 per row ----------
  Widget _specs(Product product) {
    final specs = <(String, String)>[
      if (product.fireClass != null) ('Fire class', product.fireClass!),
      if (product.capacity != null) ('Capacity', product.capacity!),
      ('Warranty', '${product.warrantyMonths} months'),
      ('Available', '${product.stock} units'),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = (constraints.maxWidth - 8) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, value) in specs)
              Container(
                width: tileWidth,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.ground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  // ---------- Bottom bar: quantity + Add to quotation ----------
  Widget _bottomBar(Product product) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: Row(
          children: [
            if (product.inStock) ...[
              QuantityStepper(
                value: _quantity,
                max: product.stock,
                onChanged: (v) => setState(() => _quantity = v),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: FilledButton(
                onPressed: product.inStock ? () => _addToQuotation(product) : null,
                child: Text(product.inStock ? 'Add to quotation' : 'Out of stock'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// −  2  +   box. Reused later in the quotation basket.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 999,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFCFCCC5)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Decrease quantity',
            onPressed: value > min ? () => onChanged(value - 1) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(
            tooltip: 'Increase quantity',
            onPressed: value < max ? () => onChanged(value + 1) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}
