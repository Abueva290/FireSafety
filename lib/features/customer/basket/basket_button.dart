import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/basket_service.dart';

/// Round basket button with a red count badge.
/// Used on the Catalog and on Product details.
class BasketButton extends StatelessWidget {
  const BasketButton({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.watch<BasketService>().productCount;

    return IconButton(
      tooltip: count == 0
          ? 'Quotation basket'
          : 'Quotation basket, $count products',
      onPressed: () => context.push('/catalog/basket'),
      color: AppColors.ink,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.line),
        fixedSize: const Size(48, 48),
      ),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        backgroundColor: AppColors.red,
        child: const Icon(Icons.assignment_outlined),
      ),
    );
  }
}