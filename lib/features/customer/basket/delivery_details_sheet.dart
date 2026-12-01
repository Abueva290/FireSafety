import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/models/quotation.dart';
import '../../../core/utils/validators.dart';

/// Where to deliver and how the customer will pay.
class DeliveryDetails {
  const DeliveryDetails(this.address, this.contactNumber, this.paymentMethod);

  final String address;
  final String contactNumber;
  final String paymentMethod;
}

/// Asks for the delivery address, contact number and payment method.
/// Used for "Place order" and for accepting a quotation.
/// Returns null if the customer closes it.
Future<DeliveryDetails?> askDeliveryDetails(
  BuildContext context, {
  required String title,
  required String totalText,
  required String confirmLabel,
  String? initialAddress,
  String? initialContact,
}) {
  return showModalBottomSheet<DeliveryDetails>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _DeliverySheet(
      title: title,
      totalText: totalText,
      confirmLabel: confirmLabel,
      initialAddress: initialAddress,
      initialContact: initialContact,
    ),
  );
}

class _DeliverySheet extends StatefulWidget {
  const _DeliverySheet({
    required this.title,
    required this.totalText,
    required this.confirmLabel,
    this.initialAddress,
    this.initialContact,
  });

  final String title;
  final String totalText;
  final String confirmLabel;
  final String? initialAddress;
  final String? initialContact;

  @override
  State<_DeliverySheet> createState() => _DeliverySheetState();
}

class _DeliverySheetState extends State<_DeliverySheet> {
  final _formKey = GlobalKey<FormState>();
  late final _address = TextEditingController(text: widget.initialAddress);
  late final _contact = TextEditingController(text: widget.initialContact);
  String _payment = paymentMethods.first;

  @override
  void dispose() {
    _address.dispose();
    _contact.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      DeliveryDetails(_address.text.trim(), _contact.text.trim(), _payment),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(widget.totalText,
                  style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 16),
              TextFormField(
                controller: _address,
                maxLines: 2,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Delivery address',
                  hintText: 'House/Bldg, street, barangay, city',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => Validators.notEmpty(v, 'Delivery address'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _contact,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact number',
                  hintText: '09XX XXX XXXX',
                  border: OutlineInputBorder(),
                ),
                validator: Validators.phone,
              ),
              const SizedBox(height: 14),
              const Text('Payment',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final method in paymentMethods)
                    ChoiceChip(
                      label: Text(method),
                      selected: _payment == method,
                      showCheckmark: false,
                      selectedColor: AppColors.ink,
                      labelStyle: TextStyle(
                        color: _payment == method
                            ? Colors.white
                            : AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _payment = method),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'No online payment in the app. Pay the shop when you '
                'receive or pick up your order.',
                style: TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _confirm,
                child: Text(widget.confirmLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
