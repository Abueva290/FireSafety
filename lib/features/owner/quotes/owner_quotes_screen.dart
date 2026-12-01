import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/quotation_repository.dart';
import '../../../core/models/product.dart';
import '../../../core/models/quotation.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../core/utils/plural.dart';

/// Owner list of every quotation request. Starts on "Pending".
class OwnerQuotesScreen extends StatefulWidget {
  const OwnerQuotesScreen({super.key});

  @override
  State<OwnerQuotesScreen> createState() => _OwnerQuotesScreenState();
}

class _OwnerQuotesScreenState extends State<OwnerQuotesScreen> {
  QuoteStatus? _filter = QuoteStatus.pending; // null = All

  @override
  Widget build(BuildContext context) {
    final all = context.watch<QuotationRepository>().all;
    final shown =
        all.where((q) => _filter == null || q.status == _filter).toList();

    int count(QuoteStatus s) => all.where((q) => q.status == s).length;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text('Orders & quotes',
                style: Theme.of(context).textTheme.headlineMedium),
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 12),
                children: [
                  _chip('All · ${all.length}', null),
                  for (final s in QuoteStatus.values)
                    _chip('${s.label} · ${count(s)}', s),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (shown.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  children: [
                    Icon(Icons.request_quote_outlined,
                        size: 48, color: AppColors.muted),
                    SizedBox(height: 12),
                    Text(
                      'No quotations here.',
                      style: TextStyle(fontSize: 15, color: AppColors.muted),
                    ),
                  ],
                ),
              )
            else
              for (final q in shown) _OwnerQuoteCard(quote: q),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, QuoteStatus? value) {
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
}

/// One quotation in the owner's list. Tap -> review page.
class _OwnerQuoteCard extends StatelessWidget {
  const _OwnerQuoteCard({required this.quote});

  final Quotation quote;

  @override
  Widget build(BuildContext context) {
    final total = quote.total;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.push('/owner/quotes/${quote.id}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${quote.kind.label} ${quote.id} · '
                            '${formatDate(quote.createdAt)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            quote.customerName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${countLabel(quote.items.length, 'product')} · ${countLabel(quote.totalUnits, 'unit')}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusBadge(status: AppStatus.ofQuote(quote)),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(height: 1, color: AppColors.line),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: total == null
                          ? const Text(
                              'Needs pricing',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.redDark,
                              ),
                            )
                          : Text(
                              formatPeso(total),
                              style: GoogleFonts.archivo(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                    ),
                    // A placed order only needs the owner to confirm it.
                    if (quote.isOrder && quote.status == QuoteStatus.pending)
                      const Text(
                        'Needs confirming',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.redDark,
                        ),
                      ),
                    const Icon(Icons.chevron_right, color: AppColors.muted),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
