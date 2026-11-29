import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/models/product.dart';
import '../../auth/auth_service.dart';
import '../basket/basket_button.dart';
import 'product_card.dart';
import '../../notifications/notifications_screen.dart';

/// Customer home: search, category chips, service banner, product grid.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _search = TextEditingController();
  String _query = '';
  ProductCategory? _category; // null = "All"

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // watch = rebuild this screen when products or the user change
    final repo = context.watch<ProductRepository>();
    final user = context.watch<AuthService>().currentUser;
    final firstName = (user?.name ?? '').split(' ').first;
    final products = repo.search(query: _query, category: _category);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _header(firstName)),
            SliverToBoxAdapter(child: _searchBox()),
            SliverToBoxAdapter(child: _categoryChips()),
            SliverToBoxAdapter(child: _serviceBanner()),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _category?.label ?? 'All products',
                      style: GoogleFonts.archivo(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      '${products.length} items',
                      style: const TextStyle(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
            if (products.isEmpty)
              SliverToBoxAdapter(child: _emptyState())
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 236, // fixed card height
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => ProductCard(
                      product: products[index],
                      onTap: () => context.push(
                        '/catalog/product/${products[index].id}',
                      ),
                    ),
                    childCount: products.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ---------- "Good day, Juan" + title + basket button ----------
  Widget _header(String firstName) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  firstName.isEmpty ? 'Good day' : 'Good day, $firstName',
                  style: const TextStyle(fontSize: 14, color: AppColors.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  'Catalog',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ],
            ),
          ),
          const NotificationBell(), // unread count (Step 17)
          const SizedBox(width: 8),
          const BasketButton(), // goes to the basket, shows the count
        ],
      ),
    );
  }

  // ---------- Search field ----------
  Widget _searchBox() {
    OutlineInputBorder pill(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(26),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: TextField(
        controller: _search,
        onChanged: (value) => setState(() => _query = value),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search extinguishers, alarms, hoses…',
          prefixIcon: const Icon(Icons.search, color: AppColors.muted),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _search.clear();
                    setState(() => _query = '');
                  },
                ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          enabledBorder: pill(AppColors.line),
          focusedBorder: pill(AppColors.ink, 1.5),
        ),
      ),
    );
  }

  // ---------- All / Extinguishers / Alarms / Hoses / Safety gear ----------
  Widget _categoryChips() {
    Widget chip(String label, ProductCategory? value) {
      final selected = _category == value;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) => setState(() => _category = value),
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

    return SizedBox(
      height: 60,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
        children: [
          chip('All', null),
          for (final c in ProductCategory.values) chip(c.label, c),
        ],
      ),
    );
  }

  // ---------- Dark "Need a refill?" banner ----------
  Widget _serviceBanner() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Need a refill or inspection?',
                    style: GoogleFonts.archivo(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    "Pick a date and time — we'll schedule a technician.",
                    style: TextStyle(fontSize: 13, color: Color(0xFFC9CDD3)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: () => context.go('/services'),
              // the theme makes buttons full-width; inside a Row it must be small
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              child: const Text('Book'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Shown when the search finds nothing ----------
  Widget _emptyState() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 40, 32, 40),
      child: Column(
        children: [
          const Icon(Icons.search_off, size: 48, color: AppColors.muted),
          const SizedBox(height: 12),
          const Text(
            'No products match your search.',
            style: TextStyle(fontSize: 15, color: AppColors.muted),
          ),
          TextButton(
            onPressed: () {
              _search.clear();
              setState(() {
                _query = '';
                _category = null;
              });
            },
            child: const Text('Clear filters'),
          ),
        ],
      ),
    );
  }
}
