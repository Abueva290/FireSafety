import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/quotation_repository.dart';
import '../../../core/data/service_job_repository.dart';
import '../../../core/models/product.dart';
import '../../../core/models/quotation.dart';
import '../../../core/models/service_job.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/status_badge.dart';
import '../../auth/auth_service.dart';
import '../../../core/utils/plural.dart';
import '../../../core/pdf/pdf_documents.dart';
import '../../../core/widgets/star_rating.dart';
import '../basket/delivery_details_sheet.dart';

/// Which list is showing.
enum RequestsTab { services, quotations }

/// Customer page that lists their service requests and quotations.
class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key, this.initialTab = RequestsTab.services});

  /// Opening /requests?tab=quotations starts on the Quotations tab.
  final RequestsTab initialTab;

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  late RequestsTab _tab = widget.initialTab;
  AppStatus? _filter; // null = "All"

  @override
  void didUpdateWidget(RequestsScreen old) {
    super.didUpdateWidget(old);
    // Coming back here from the basket switches to Quotations.
    if (old.initialTab != widget.initialTab) {
      setState(() {
        _tab = widget.initialTab;
        _filter = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthService>().currentUser?.id ?? '';
    final jobs = context.watch<ServiceJobRepository>().forCustomer(userId);
    final quotes = context.watch<QuotationRepository>().forCustomer(userId);

    final onServices = _tab == RequestsTab.services;
    final filters = onServices
        ? const [
            AppStatus.pending,
            AppStatus.scheduled,
            AppStatus.inProgress,
            AppStatus.completed,
            AppStatus.overdue,
            AppStatus.cancelled,
          ]
        : const [
            AppStatus.pending,
            AppStatus.quoted,
            AppStatus.accepted,
            AppStatus.delivered,
            AppStatus.declined,
          ];

    final shownJobs = jobs
        .where((j) => _filter == null || AppStatus.ofJob(j) == _filter)
        .toList();
    final shownQuotes = quotes
        .where((q) => _filter == null || AppStatus.ofQuote(q) == _filter)
        .toList();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text('My requests', style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 14),

            // ---------- Services | Quotations ----------
            SegmentedButton<RequestsTab>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: RequestsTab.services,
                  label: Text('Services (${jobs.length})'),
                ),
                ButtonSegment(
                  value: RequestsTab.quotations,
                  label: Text('Orders (${quotes.length})'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (selection) => setState(() {
                _tab = selection.first;
                _filter = null; // filters differ per tab
              }),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: AppColors.ink,
                selectedForegroundColor: Colors.white,
                minimumSize: const Size(0, 48),
              ),
            ),

            // ---------- Status filter chips ----------
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 12),
                children: [
                  _chip('All', null),
                  for (final s in filters) _chip(s.label, s),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // ---------- The list ----------
            if (onServices) ...[
              if (shownJobs.isEmpty)
                _emptyState(
                  icon: Icons.build_outlined,
                  text: jobs.isEmpty
                      ? 'No service requests yet.'
                      : 'No requests with this status.',
                  buttonLabel: 'Request a service',
                  onPressed: () => context.go('/services'),
                )
              else
                for (final job in shownJobs) _ServiceCard(job: job),
            ] else ...[
              if (shownQuotes.isEmpty)
                _emptyState(
                  icon: Icons.assignment_outlined,
                  text: quotes.isEmpty
                      ? 'No quotation requests yet.'
                      : 'No quotations with this status.',
                  buttonLabel: 'Browse the catalog',
                  onPressed: () => context.go('/catalog'),
                )
              else
                for (final quote in shownQuotes) _QuoteCard(quote: quote),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, AppStatus? value) {
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = value),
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

  Widget _emptyState({
    required IconData icon,
    required String text,
    required String buttonLabel,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(icon, size: 48, color: AppColors.muted),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(fontSize: 15, color: AppColors.muted)),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: onPressed,
            child: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}

// ======================= Cards =======================

/// White rounded card used by both lists.
class _CardBox extends StatelessWidget {
  const _CardBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }
}

/// ID line + title on the left, status badge on the right.
class _CardHeader extends StatelessWidget {
  const _CardHeader({
    required this.smallText,
    required this.title,
    required this.status,
  });

  final String smallText;
  final String title;
  final AppStatus status;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                smallText,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.muted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        StatusBadge(status: status),
      ],
    );
  }
}

/// Small grey label + bold value.
class _InfoPair extends StatelessWidget {
  const _InfoPair(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

/// One service request.
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.job});

  final ServiceJob job;

  /// Cancel a request the shop has not scheduled yet.
  Future<void> _cancel(BuildContext context) async {
    final repo = context.read<ServiceJobRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Cancel ${job.id}?'),
        content: Text(
          'Your ${job.type.label.toLowerCase()} request for '
          '${formatDate(job.preferredDate)} will be cancelled.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final done = repo.cancel(job.id);
    messenger.showSnackBar(SnackBar(
      content: Text(done
          ? '${job.id} cancelled.'
          : '${job.id} is already scheduled. Please call the shop to cancel.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final status = AppStatus.ofJob(job);
    final unitsText = '${job.units} unit${job.units == 1 ? '' : 's'}';

    return _CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            smallText: '${job.id} · sent ${formatDate(job.createdAt)}',
            title: '${job.type.label} · $unitsText',
            status: status,
          ),
          const SizedBox(height: 12),
          _ProgressBar(job: job),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _InfoPair(
                  'Technician',
                  job.assignedTo ?? 'Not assigned yet',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: job.targetCompletion != null
                    ? _InfoPair(
                        'Target completion',
                        formatDateTime(job.targetCompletion!),
                      )
                    : _InfoPair(
                        'Preferred schedule',
                        '${formatDate(job.preferredDate)}\n${job.timeSlot.label}',
                      ),
              ),
            ],
          ),
          // Rate the finished job, or show the rating given.
          if (job.status == JobStatus.completed) ...[
            const SizedBox(height: 12),
            if (job.rating == null)
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => _RateSheet(job: job),
                ),
                icon: const Icon(Icons.star_rounded, size: 18),
                label: const Text('Rate this service'),
              )
            else
              Row(
                children: [
                  StarRating(value: job.rating!, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      job.feedback ?? 'Thank you for your rating!',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.muted),
                    ),
                  ),
                ],
              ),
          ],

          // The finished job's report as a PDF.
          if (job.completion != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => openPdf(
                fileName: '${job.id}-service-report.pdf',
                build: () => buildServiceReportPdf(job),
              ),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Service report (PDF)'),
            ),
          ],
          // Only while nobody has been scheduled yet.
          if (job.status == JobStatus.pending) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => _cancel(context),
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Cancel request'),
            ),
          ],
        ],
      ),
    );
  }
}

/// 4 segments: Pending → Scheduled → In progress → Completed.
/// Done = green, current = its status color, next = grey.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.job});

  final ServiceJob job;

  @override
  Widget build(BuildContext context) {
    final current = JobStatus.flow.indexOf(job.status); // -1 = cancelled
    final currentColor = job.isOverdue
        ? AppColors.overdueFg
        : AppStatus.ofJob(job).foreground;

    return Semantics(
      label: 'Progress: step ${current + 1} of 4, ${job.status.label}',
      child: Row(
        children: [
          for (var i = 0; i < JobStatus.flow.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: i < current || job.status == JobStatus.completed
                      ? AppColors.doneFg
                      : i == current
                          ? currentColor
                          : AppColors.line,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One quotation request. When it is "Quoted", the customer can
/// accept or decline it here.
class _QuoteCard extends StatelessWidget {
  const _QuoteCard({required this.quote});

  final Quotation quote;

  Future<void> _answer(BuildContext context, {required bool accept}) async {
    final repo = context.read<QuotationRepository>();
    final messenger = ScaffoldMessenger.of(context);

    // Accept: ask where to deliver and how they will pay.
    if (accept) {
      final details = await askDeliveryDetails(
        context,
        title: 'Accept ${quote.id}',
        totalText: 'Total ${formatPeso(quote.total!)}',
        confirmLabel: 'Accept quotation',
        initialContact: context.read<AuthService>().currentUser?.phone,
      );
      if (details == null) return;
      repo.accept(
        quote.id,
        deliveryAddress: details.address,
        contactNumber: details.contactNumber,
        paymentMethod: details.paymentMethod,
      );
      messenger.showSnackBar(
        SnackBar(content: Text('${quote.id} accepted. Thank you!')),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(accept ? 'Accept ${quote.id}?' : 'Decline ${quote.id}?'),
        content: Text(
          accept
              ? 'Total ${formatPeso(quote.total!)}. '
                  'Marcus Fire Protection will prepare your order.'
              : 'The shop will be told you declined this price.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(accept ? 'Accept' : 'Decline'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    repo.decline(quote.id);
    messenger.showSnackBar(SnackBar(content: Text('${quote.id} declined.')));
  }

  /// Customer cancels a request the shop has not priced yet.
  Future<void> _cancel(BuildContext context) async {
    final repo = context.read<QuotationRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Cancel ${quote.id}?'),
        content: Text(
          quote.isOrder
              ? 'The shop will not prepare this order.'
              : 'The shop will no longer prepare a price for this request.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(quote.isOrder ? 'Cancel order' : 'Cancel request'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    repo.cancel(quote.id);
    messenger.showSnackBar(SnackBar(content: Text('${quote.id} cancelled.')));
  }

  @override
  Widget build(BuildContext context) {
    final total = quote.total;
    final names = quote.items.map((i) {
      final price = i.unitPrice == null ? '' : '  ·  ${formatPeso(i.lineTotal!)}';
      return '${i.quantity} × ${i.product.name}$price';
    });

    return _CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CardHeader(
            smallText: '${quote.kind.label} ${quote.id} · '
                '${formatDate(quote.createdAt)}',
            title: '${countLabel(quote.items.length, 'product')} · ${countLabel(quote.totalUnits, 'unit')}',
            status: AppStatus.ofQuote(quote),
          ),
          const SizedBox(height: 10),
          Text(
            names.join('\n'),
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.pendingFg,
            ),
          ),
          if (quote.ownerMessage != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.ground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'From the shop: "${quote.ownerMessage}"',
                style: const TextStyle(fontSize: 13, height: 1.4),
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(height: 1, color: AppColors.line),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                total == null
                    ? 'Price'
                    : quote.isOrder
                        ? 'Order total'
                        : 'Quoted total',
                style: const TextStyle(color: AppColors.muted),
              ),
              total == null
                  ? Text(
                      quote.status == QuoteStatus.declined
                          ? 'Not available'
                          : 'Waiting for the shop',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    )
                  : Text(
                      formatPeso(total),
                      style: GoogleFonts.archivo(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
            ],
          ),

          // Delivered -> point to My units.
          if (quote.deliveredAt != null) ...[
            const SizedBox(height: 10),
            Material(
              color: AppColors.scheduledBg,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.go('/my-units'),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.local_shipping_outlined,
                          color: AppColors.scheduledFg),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Delivered ${formatDate(quote.deliveredAt!)}. '
                          'See your units, warranty and refill dates.',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF1E3A7A),
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: AppColors.scheduledFg),
                    ],
                  ),
                ),
              ),
            ),
          ],

          // Accepted or delivered: follow the order.
          if (quote.status == QuoteStatus.accepted ||
              quote.status == QuoteStatus.delivered) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => context.push('/requests/order/${quote.id}'),
              icon: const Icon(Icons.timeline, size: 18),
              label: const Text('Track order'),
            ),
          ],

          // Order placed, waiting for the shop to confirm it.
          if (quote.isOrder && quote.status == QuoteStatus.pending) ...[
            const SizedBox(height: 10),
            Text(
              'Waiting for the shop to confirm your order '
              '(${quote.paymentMethod ?? 'Cash on delivery'}).',
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],

          // Still waiting for the shop: the customer may cancel.
          if (quote.status == QuoteStatus.pending) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => _cancel(context),
              icon: const Icon(Icons.close, size: 18),
              label: Text(quote.isOrder ? 'Cancel order' : 'Cancel request'),
            ),
          ],

          // Accept / Decline only while the price is waiting for an answer.
          if (quote.status == QuoteStatus.quoted) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  onPressed: () => _answer(context, accept: false),
                  child: const Text('Decline'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => _answer(context, accept: true),
                    child: const Text('Accept quotation'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 1–5 stars and an optional comment for a finished job.
class _RateSheet extends StatefulWidget {
  const _RateSheet({required this.job});

  final ServiceJob job;

  @override
  State<_RateSheet> createState() => _RateSheetState();
}

class _RateSheetState extends State<_RateSheet> {
  int _stars = 0;
  final _comment = TextEditingController();

  static const _words = ['', 'Poor', 'Fair', 'Good', 'Very good', 'Excellent'];

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _submit() {
    final messenger = ScaffoldMessenger.of(context); // before closing
    final ok = context
        .read<ServiceJobRepository>()
        .rate(widget.job.id, _stars, _comment.text);
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text(ok ? 'Thank you for rating ${widget.job.id}!'
          : 'This job was already rated.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    return Padding(
      // Move up with the keyboard
      padding: EdgeInsets.fromLTRB(
          20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'How was your ${job.type.label.toLowerCase()}?',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '${job.id}${job.assignedTo == null ? '' : ' · by ${job.assignedTo}'}',
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          Center(
            child: StarRating(
              value: _stars,
              size: 38,
              onChanged: (v) => setState(() => _stars = v),
            ),
          ),
          Center(
            child: Text(
              _stars == 0 ? 'Tap a star' : _words[_stars],
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _comment,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Tell us about the service (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _stars == 0 ? null : _submit,
            child: const Text('Submit rating'),
          ),
        ],
      ),
    );
  }
}
