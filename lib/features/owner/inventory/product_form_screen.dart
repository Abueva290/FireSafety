import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/inventory_repository.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/models/product.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_input.dart';

/// One form for both "Add product" (productId == null)
/// and "Edit product" (productId given).
class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.productId});

  final String? productId;

  bool get isEditing => productId != null;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _name = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _warrantyMonths = TextEditingController(text: '12');
  final _coverage = TextEditingController();
  final _capacity = TextEditingController();
  final _fireClass = TextEditingController();
  final _lowStockLevel = TextEditingController(text: '5');
  final _startingStock = TextEditingController(text: '0');

  ProductCategory _category = ProductCategory.extinguishers;
  Product? _original; // the product being edited

  @override
  void initState() {
    super.initState();
    if (!widget.isEditing) return;

    // Fill the form with the product's current values.
    final p = context.read<ProductRepository>().findById(widget.productId!);
    if (p == null) return;
    _original = p;
    _name.text = p.name;
    _description.text = p.description;
    _price.text = p.price.toStringAsFixed(2);
    _warrantyMonths.text = '${p.warrantyMonths}';
    _coverage.text = p.warrantyCoverage;
    _capacity.text = p.capacity ?? '';
    _fireClass.text = p.fireClass ?? '';
    _lowStockLevel.text = '${p.lowStockLevel}';
    _category = p.category;
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _description,
      _price,
      _warrantyMonths,
      _coverage,
      _capacity,
      _fireClass,
      _lowStockLevel,
      _startingStock,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------- Number checks ----------

  String? _checkPrice(String? v) {
    final price = double.tryParse((v ?? '').replaceAll(',', '').trim());
    if (price == null) return 'Enter a price';
    if (price <= 0) return 'Must be above 0';
    return null;
  }

  String? _checkWholeNumber(String? v, String field) {
    final n = int.tryParse((v ?? '').trim());
    if (n == null) return '$field must be a whole number';
    if (n < 0) return '$field cannot be negative';
    return null;
  }

  /// Empty optional text -> null (so "Capacity" can be left blank).
  String? _optional(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  // ---------- Save ----------

  void _save() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final products = context.read<ProductRepository>();
    final inventory = context.read<InventoryRepository>();

    final product = Product(
      id: _original?.id ?? products.nextId(),
      name: _name.text.trim(),
      category: _category,
      description: _description.text.trim(),
      price: double.parse(_price.text.replaceAll(',', '').trim()),
      warrantyMonths: int.parse(_warrantyMonths.text.trim()),
      warrantyCoverage: _coverage.text.trim(),
      stock: _original?.stock ?? 0, // stock only changes through Inventory
      lowStockLevel: int.parse(_lowStockLevel.text.trim()),
      capacity: _optional(_capacity),
      fireClass: _category == ProductCategory.extinguishers
          ? _optional(_fireClass)
          : null,
    );

    if (widget.isEditing) {
      products.update(product);
    } else {
      inventory.addProduct(
        product,
        startingStock: int.parse(_startingStock.text.trim()),
      );
    }

    final messenger = ScaffoldMessenger.of(context);
    context.pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          widget.isEditing
              ? '${product.name} updated.'
              : '${product.name} added to the catalog.',
        ),
      ),
    );
  }

  // ---------- Page ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        scrolledUnderElevation: 0,
        title: Text(
          widget.isEditing ? 'Edit product' : 'Add product',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            _section('Product', [
              const FieldLabel('Product name'),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: appInputDecoration(
                  hint: 'e.g. ABC Dry Chemical Fire Extinguisher',
                ),
                validator: (v) => Validators.notEmpty(v, 'Product name'),
              ),
              const SizedBox(height: 14),
              const FieldLabel('Category'),
              DropdownButtonFormField<ProductCategory>(
                initialValue: _category,
                decoration: appInputDecoration(
                  hint: 'Choose a category',
                  icon: _category.icon,
                ),
                items: [
                  for (final c in ProductCategory.values)
                    DropdownMenuItem(value: c, child: Text(c.label)),
                ],
                onChanged: (c) => setState(() => _category = c ?? _category),
              ),
              const SizedBox(height: 14),
              const FieldLabel('Description'),
              TextFormField(
                controller: _description,
                maxLines: 3,
                decoration: appInputDecoration(
                  hint: 'What it is for, where it is used',
                ),
                validator: (v) => Validators.notEmpty(v, 'Description'),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const FieldLabel('Capacity (optional)'),
                        TextFormField(
                          controller: _capacity,
                          decoration: appInputDecoration(hint: 'e.g. 10 lbs'),
                        ),
                      ],
                    ),
                  ),
                  // Fire class only makes sense for extinguishers.
                  if (_category == ProductCategory.extinguishers) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const FieldLabel('Fire class (optional)'),
                          TextFormField(
                            controller: _fireClass,
                            textCapitalization: TextCapitalization.characters,
                            decoration: appInputDecoration(hint: 'e.g. A, B, C'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ]),
            const SizedBox(height: 14),

            _section('Price & warranty', [
              const FieldLabel('Price per unit (₱)'),
              TextFormField(
                controller: _price,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: appInputDecoration(
                  hint: '0.00',
                  icon: Icons.payments_outlined,
                ),
                validator: _checkPrice,
              ),
              const SizedBox(height: 14),
              const FieldLabel('Warranty (months)'),
              TextFormField(
                controller: _warrantyMonths,
                keyboardType: TextInputType.number,
                decoration: appInputDecoration(
                  hint: '12',
                  icon: Icons.verified_user_outlined,
                ),
                validator: (v) => _checkWholeNumber(v, 'Warranty'),
              ),
              const SizedBox(height: 14),
              const FieldLabel('Warranty covers'),
              TextFormField(
                controller: _coverage,
                maxLines: 2,
                decoration: appInputDecoration(
                  hint: 'e.g. Factory defects in the cylinder, valve and gauge.',
                ),
                validator: (v) => Validators.notEmpty(v, 'Warranty coverage'),
              ),
            ]),
            const SizedBox(height: 14),

            _section('Stock', [
              const FieldLabel('Low stock warning at'),
              TextFormField(
                controller: _lowStockLevel,
                keyboardType: TextInputType.number,
                decoration: appInputDecoration(
                  hint: '5',
                  icon: Icons.warning_amber_outlined,
                ),
                validator: (v) => _checkWholeNumber(v, 'Low stock level'),
              ),
              const SizedBox(height: 14),
              if (!widget.isEditing) ...[
                const FieldLabel('Starting stock (units on hand now)'),
                TextFormField(
                  controller: _startingStock,
                  keyboardType: TextInputType.number,
                  decoration: appInputDecoration(
                    hint: '0',
                    icon: Icons.inventory_2_outlined,
                  ),
                  validator: (v) => _checkWholeNumber(v, 'Starting stock'),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Each unit gets its own serial number.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ] else
                Text(
                  'Current stock: ${_original?.stock ?? 0} units. '
                  'Use "Receive stock" or the defect check to change it.',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
            ]),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: FilledButton(
            onPressed: _save,
            child: Text(widget.isEditing ? 'Save changes' : 'Add product'),
          ),
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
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
          Text(
            title,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
