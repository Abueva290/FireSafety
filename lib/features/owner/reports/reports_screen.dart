import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/quotation_repository.dart';
import '../../../core/data/service_job_repository.dart';
import '../../../core/models/product.dart';
import '../../../core/models/service_job.dart';
import 'reports_data.dart';
import '../../../core/widgets/star_rating.dart';

/// Sales & reports for the owner.
class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = ReportsData.from(
      quotes: context.watch<QuotationRepository>().all,
      jobs: context.watch<ServiceJobRepository>().all,
    );

    return Scaffold(
      backgroundColor: AppColors.ground,
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Sales & reports',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _SalesSummary(data: data),
          const SizedBox(height: 12),
          _Box(
            title: 'Sales, last 6 months',
            subtitle: 'Delivered orders, by delivery date',
            child: _BarChart(months: data.months),
          ),
          const SizedBox(height: 12),
          _Box(
            title: 'Top products',
            subtitle: 'All delivered orders',
            child: data.topProducts.isEmpty
                ? const _Empty('No delivered orders yet.')
                : _TopProducts(products: data.topProducts),
          ),
          const SizedBox(height: 12),
          _Box(
            title: 'Quotations',
            child: Row(
              children: [
                _Stat('${data.quotesPriced}', 'Priced'),
                _Stat('${data.quotesWon}', 'Accepted'),
                _Stat('${data.quotesDeclined}', 'Declined'),
                _Stat(
                  data.winRate == null
                      ? '—'
                      : '${(data.winRate! * 100).round()}%',
                  'Win rate',
                  highlight: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // What customers think of the service
          _Box(
            title: 'Customer ratings',
            subtitle: '${data.ratingCount} rating(s) on completed jobs',
            child: data.averageRating == null
                ? const _Empty('No ratings yet.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            data.averageRating!.toStringAsFixed(1),
                            style: GoogleFonts.archivo(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 10),
                          StarRating(value: data.averageRating!.round()),
                        ],
                      ),
                      if (data.ratingByStaff.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const _Label('BY TECHNICIAN'),
                        for (final e in data.ratingByStaff.entries)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Expanded(child: Text(e.key)),
                                StarRating(value: e.value.round(), size: 16),
                                const SizedBox(width: 6),
                                Text(e.value.toStringAsFixed(1),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          _Box(
            title: 'Service jobs',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _Stat('${data.jobsCompleted}', 'Completed'),
                    _Stat('${data.jobsOpen}', 'Open'),
                    _Stat('${data.jobsCancelled}', 'Cancelled'),
                    _Stat(
                      data.averageJobHours == null
                          ? '—'
                          : _duration(data.averageJobHours!),
                      'Avg. time',
                      highlight: true,
                    ),
                  ],
                ),
                if (data.jobsByType.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const _Label('COMPLETED BY SERVICE'),
                  for (final type in ServiceType.values)
                    if (data.jobsByType[type] != null)
                      _CountBar(
                        label: type.label,
                        count: data.jobsByType[type]!,
                        max: data.jobsCompleted,
                      ),
                ],
                if (data.jobsByStaff.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const _Label('COMPLETED BY TECHNICIAN'),
                  for (final e in (data.jobsByStaff.entries.toList()
                    ..sort((a, b) => b.value.compareTo(a.value))))
                    _CountBar(
                      label: e.key,
                      count: e.value,
                      max: data.jobsCompleted,
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 5.5 -> "5.5 hrs", 50 -> "2.1 days"
  static String _duration(double hours) => hours < 24
      ? '${hours.toStringAsFixed(1)} hrs'
      : '${(hours / 24).toStringAsFixed(1)} days';
}

// ---------------------------------------------------------------- parts

class _Box extends StatelessWidget {
  const _Box({required this.title, required this.child, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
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
            style: GoogleFonts.archivo(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          if (subtitle != null)
            Text(subtitle!,
                style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: AppColors.muted,
          ),
        ),
      );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(color: AppColors.muted));
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.highlight = false});

  final String value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: GoogleFonts.archivo(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: highlight ? AppColors.red : AppColors.ink,
            ),
          ),
          Text(label,
              style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- summary

class _SalesSummary extends StatelessWidget {
  const _SalesSummary({required this.data});

  final ReportsData data;

  @override
  Widget build(BuildContext context) {
    final change = data.salesChange;
    final up = (change ?? 0) >= 0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sales this month',
            style: TextStyle(color: Color(0xFFB9BEC6), fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            formatPeso(data.thisMonthSales),
            style: GoogleFonts.archivo(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (change != null) ...[
                Icon(
                  up ? Icons.trending_up : Icons.trending_down,
                  size: 18,
                  color: up ? const Color(0xFF7BD88F) : const Color(0xFFFF8A80),
                ),
                const SizedBox(width: 4),
                Text(
                  '${up ? '+' : ''}${(change * 100).round()}% vs last month',
                  style: TextStyle(
                    color: up ? const Color(0xFF7BD88F) : const Color(0xFFFF8A80),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ] else
                Text(
                  'Last month: ${formatPeso(data.lastMonthSales)}',
                  style: const TextStyle(color: Color(0xFFB9BEC6), fontSize: 13),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _darkStat('${data.thisMonthOrders}', 'Orders delivered'),
              _darkStat('${data.unitsSoldThisMonth}', 'Units sold'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _darkStat(String value, String label) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: GoogleFonts.archivo(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
            Text(label,
                style: const TextStyle(color: Color(0xFFB9BEC6), fontSize: 12)),
          ],
        ),
      );
}

// ---------------------------------------------------------------- chart

/// Simple bar chart (no package needed): one bar per month.
class _BarChart extends StatelessWidget {
  const _BarChart({required this.months});

  final List<MonthSales> months;

  static const _names = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _short(double v) => v >= 1000
      ? '₱${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1)}k'
      : '₱${v.round()}';

  @override
  Widget build(BuildContext context) {
    final highest = months.fold(0.0, (m, s) => s.amount > m ? s.amount : m);
    const barArea = 140.0;

    return SizedBox(
      height: barArea + 44,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < months.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      months[i].amount == 0 ? '' : _short(months[i].amount),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Tooltip(
                      message: '${formatPeso(months[i].amount)} · '
                          '${months[i].orders} order(s)',
                      child: Container(
                        height: highest == 0
                            ? 4
                            : 4 + (barArea - 4) * months[i].amount / highest,
                        decoration: BoxDecoration(
                          color: i == months.length - 1
                              ? AppColors.red
                              : const Color(0xFFE8A59F),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _names[months[i].month.month - 1],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: i == months.length - 1
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- lists

class _TopProducts extends StatelessWidget {
  const _TopProducts({required this.products});

  final List<ProductSales> products;

  @override
  Widget build(BuildContext context) {
    final best = products.first.amount == 0 ? 1.0 : products.first.amount;
    return Column(
      children: [
        for (var i = 0; i < products.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text('${i + 1}. ',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Expanded(
                      child: Text(products[i].name,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    Text(formatPeso(products[i].amount),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: products[i].amount / best,
                          minHeight: 6,
                          color: AppColors.red,
                          backgroundColor: AppColors.redTint,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('${products[i].units} sold',
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CountBar extends StatelessWidget {
  const _CountBar({required this.label, required this.count, required this.max});

  final String label;
  final int count;
  final int max;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: max == 0 ? 0 : count / max,
                minHeight: 8,
                color: AppColors.progressFg,
                backgroundColor: AppColors.progressBg,
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 24,
            child: Text('$count',
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
