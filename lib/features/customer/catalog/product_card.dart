import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../app/theme.dart';
import '../../../core/models/product.dart';
import 'product_image.dart';

/// One product tile in the Catalog grid.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, this.onTap});

  final Product product;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ---------- Photo (or category icon when there is none) ----------
            SizedBox(
              height: 120,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ProductImage(
                      product: product,
                      iconSize: 52,
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: StockBadge(product: product),
                  ),
                ],
              ),
            ),

            // ---------- Text area ----------
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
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
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${product.warrantyMonths}-month warranty',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                    const Spacer(), // pushes the price to the bottom
                    Text(
                      product.priceLabel,
                      style: GoogleFonts.archivo(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "In stock" / "Low stock" / "Out of stock" label.
/// Public (no _) so the Product details screen can use it too.
class StockBadge extends StatelessWidget {
  const StockBadge({super.key, required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final String text;
    final Color color;
    if (!product.inStock) {
      text = 'Out of stock';
      color = AppColors.overdueFg;
    } else if (product.isLowStock) {
      text = 'Low stock';
      color = AppColors.progressFg;
    } else {
      text = 'In stock';
      color = AppColors.doneFg;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

/// Each category gets its own soft background + icon color.
/// Public so the Product details screen can use it too.
({Color background, Color foreground}) categoryColors(ProductCategory c) {
  switch (c) {
    case ProductCategory.extinguishers:
      return (background: const Color(0xFFFBE9E7), foreground: AppColors.red);
    case ProductCategory.alarms:
      return (background: AppColors.progressBg, foreground: AppColors.progressFg);
    case ProductCategory.hoses:
      return (background: const Color(0xFFECEAE5), foreground: AppColors.pendingFg);
    case ProductCategory.safetyGear:
      return (background: AppColors.scheduledBg, foreground: AppColors.scheduledFg);
  }
}
