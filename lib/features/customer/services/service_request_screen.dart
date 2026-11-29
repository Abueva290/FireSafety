import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/service_job_repository.dart';
import '../../../core/models/service_job.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_input.dart';
import '../../auth/auth_service.dart';

/// Customer form to request refilling, inspection, installation or maintenance.
class ServiceRequestScreen extends StatefulWidget {
  const ServiceRequestScreen({super.key});

  @override
  State<ServiceRequestScreen> createState() => _ServiceRequestScreenState();
}

class _ServiceRequestScreenState extends State<ServiceRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _details = TextEditingController();

  ServiceType _type = ServiceType.refilling;
  int _units = 1;
  DateTime? _date;
  TimeSlot? _slot;

  // Shown under the date / time slot when they are missing.
  bool _showScheduleErrors = false;

  @override
  void initState() {
    super.initState();
    // Fill in the name and number from the signed-in account.
    final user = context.read<AuthService>().currentUser;
    _name.text = user?.name ?? '';
    _phone.text = user?.phone ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? tomorrow,
      firstDate: tomorrow, // no same-day bookings
      lastDate: tomorrow.add(const Duration(days: 90)),
      helpText: 'Preferred service date',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final formOk = _formKey.currentState!.validate();
    setState(() => _showScheduleErrors = true);
    if (!formOk || _date == null || _slot == null) return;

    final jobs = context.read<ServiceJobRepository>();
    final user = context.read<AuthService>().currentUser!;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(_type.icon, color: AppColors.red),
        title: const Text('Send this service request?'),
        content: Text(
          '${_type.label} · $_units unit${_units == 1 ? '' : 's'}\n'
          '${formatDate(_date!)}, ${_slot!.label}\n\n'
          'The shop will confirm the schedule and assign a technician.',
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

    final job = jobs.submit(
      customer: user,
      type: _type,
      units: _units,
      contactName: _name.text,
      contactNumber: _phone.text,
      address: _address.text,
      details: _details.text,
      preferredDate: _date!,
      timeSlot: _slot!,
    );

    // Clear the job-specific fields for the next request.
    setState(() {
      _address.clear();
      _details.clear();
      _units = 1;
      _date = null;
      _slot = null;
      _showScheduleErrors = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("${job.id} sent. We'll confirm your schedule.")),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        scrolledUnderElevation: 0,
        title: Text(
          'Request a service',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            // ---------- Service type ----------
            const FieldLabel('Service type'),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.6,
              children: [
                for (final t in ServiceType.values)
                  SelectTile(
                    label: t.label,
                    icon: t.icon,
                    selected: _type == t,
                    onTap: () => setState(() => _type = t),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // DropdownButtonFormField (named in Chapter 1)
            const FieldLabel('Number of units'),
            DropdownButtonFormField<int>(
              key: ValueKey(_units), // so it shows 1 again after the form is reset
              initialValue: _units,
              decoration: appInputDecoration(
                hint: 'How many units',
                icon: Icons.numbers,
              ),
              items: [
                for (var n = 1; n <= 20; n++)
                  DropdownMenuItem(value: n, child: Text('$n')),
              ],
              onChanged: (v) => setState(() => _units = v ?? 1),
            ),
            const SizedBox(height: 20),

            // ---------- Contact details ----------
            _sectionCard(
              title: 'Contact details',
              children: [
                const FieldLabel('Full name'),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  decoration: appInputDecoration(
                    hint: 'Juan Dela Cruz',
                    icon: Icons.person_outline,
                  ),
                  validator: (v) => Validators.notEmpty(v, 'Full name'),
                ),
                const SizedBox(height: 14),
                const FieldLabel('Contact number'),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: appInputDecoration(
                    hint: '09XX XXX XXXX',
                    icon: Icons.phone_outlined,
                  ),
                  validator: Validators.phone,
                ),
                const SizedBox(height: 14),
                const FieldLabel('Service address'),
                TextFormField(
                  controller: _address,
                  textCapitalization: TextCapitalization.words,
                  decoration: appInputDecoration(
                    hint: 'Street, barangay, city',
                    icon: Icons.place_outlined,
                  ),
                  validator: (v) => Validators.notEmpty(v, 'Service address'),
                ),
                const SizedBox(height: 14),
                const FieldLabel('Work details (optional)'),
                TextFormField(
                  controller: _details,
                  maxLines: 3,
                  decoration: appInputDecoration(
                    hint: 'e.g. 5 units to refill, 10 lbs ABC type, 2nd floor',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // ---------- Preferred schedule ----------
            _sectionCard(
              title: 'Preferred schedule',
              children: [
                const FieldLabel('Date'),
                _dateField(),
                if (_showScheduleErrors && _date == null)
                  const _ErrorText('Please pick a date'),
                const SizedBox(height: 14),
                const FieldLabel('Time slot'),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 3.4,
                  children: [
                    for (final s in TimeSlot.values)
                      SelectTile(
                        label: s.label,
                        selected: _slot == s,
                        onTap: () => setState(() => _slot = s),
                      ),
                  ],
                ),
                if (_showScheduleErrors && _slot == null)
                  const _ErrorText('Please pick a time slot'),
                const SizedBox(height: 10),
                const Text(
                  'The shop confirms the schedule and sets a target completion time for your job.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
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
            onPressed: _submit,
            child: const Text('Submit service request'),
          ),
        ),
      ),
    );
  }

  // Tappable box that opens the calendar.
  Widget _dateField() {
    final hasError = _showScheduleErrors && _date == null;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: hasError ? AppColors.overdueFg : const Color(0xFFCFCCC5),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _pickDate,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          child: Row(
            children: [
              const Icon(Icons.calendar_month_outlined, color: AppColors.muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _date == null ? 'Select a date' : formatDate(_date!),
                  style: TextStyle(
                    fontSize: 15,
                    color: _date == null ? const Color(0xFF8A9099) : AppColors.ink,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }

  // White rounded box with a title.
  Widget _sectionCard({required String title, required List<Widget> children}) {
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

/// A box you tap to choose (service type, time slot).
/// Selected = red border + light red background.
class SelectTile extends StatelessWidget {
  const SelectTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? const Color(0xFFFBE9E7) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? AppColors.red : const Color(0xFFCFCCC5),
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment:
                  icon == null ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                if (icon != null) ...[
                  Icon(icon,
                      color: selected ? AppColors.red : AppColors.pendingFg),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4),
      child: Text(
        message,
        style: const TextStyle(color: AppColors.overdueFg, fontSize: 12),
      ),
    );
  }
}