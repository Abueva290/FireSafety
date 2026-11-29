import 'package:flutter/material.dart';

import '../../../core/models/product.dart';
import 'product_card.dart';

/// Shows the product's photo. If it has none (or it fails to load),
/// shows the category icon on the category color instead.
/// Used in the Catalog, Product details, Basket, Inventory and My units.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.product,
    this.iconSize = 24,
    this.padding = const EdgeInsets.all(4),
  });

  final Product product;
  final double iconSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = categoryColors(product.category);
    final fallback = Container(
      color: colors.background,
      alignment: Alignment.center,
      child: Icon(
        product.category.icon,
        size: iconSize,
        color: colors.foreground,
      ),
    );

    final photo = product.photo;
    if (photo == null) return fallback;

    final Widget image = photo.startsWith('http')
        ? Image.network(
            photo,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => fallback,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
          )
        : Image.asset(
            photo,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => fallback,
          );

    return Container(
      color: Colors.white,
      padding: padding,
      alignment: Alignment.center,
      child: image,
    );
  }
}
