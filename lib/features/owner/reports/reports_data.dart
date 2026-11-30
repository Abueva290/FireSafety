import '../../../core/models/quotation.dart';
import '../../../core/models/service_job.dart';

/// One month's sales (for the bar chart).
class MonthSales {
  const MonthSales(this.month, this.amount, this.orders);

  final DateTime month; // first day of the month
  final double amount;
  final int orders;
}

/// One product's sales (units and amount).
class ProductSales {
  const ProductSales(this.name, this.units, this.amount);

  final String name;
  final int units;
  final double amount;
}

/// Everything the Reports page shows.
/// Sales count only DELIVERED orders, by their delivery date.
class ReportsData {
  const ReportsData({
    required this.months,
    required this.thisMonthSales,
    required this.lastMonthSales,
    required this.thisMonthOrders,
    required this.unitsSoldThisMonth,
    required this.topProducts,
    required this.quotesPriced,
    required this.quotesWon,
    required this.quotesDeclined,
    required this.jobsCompleted,
    required this.jobsCancelled,
    required this.jobsOpen,
    required this.jobsByType,
    required this.jobsByStaff,
    required this.averageJobHours,
    required this.averageRating,
    required this.ratingCount,
    required this.ratingByStaff,
  });

  final List<MonthSales> months; // oldest first, last 6 months
  final double thisMonthSales;
  final double lastMonthSales;
  final int thisMonthOrders;
  final int unitsSoldThisMonth;
  final List<ProductSales> topProducts; // best first, up to 5
  final int quotesPriced; // the shop sent a price
  final int quotesWon; // accepted or delivered
  final int quotesDeclined;
  final int jobsCompleted;
  final int jobsCancelled;
  final int jobsOpen;
  final Map<ServiceType, int> jobsByType; // completed jobs
  final Map<String, int> jobsByStaff; // completed jobs per technician
  final double? averageJobHours; // request -> completed
  final double? averageRating; // 1..5, null = no ratings yet
  final int ratingCount;
  final Map<String, double> ratingByStaff; // average stars per technician

  /// Change from last month, e.g. 0.25 = +25%. Null when last month was 0.
  double? get salesChange => lastMonthSales == 0
      ? null
      : (thisMonthSales - lastMonthSales) / lastMonthSales;

  /// Accepted out of all priced quotations, 0..1.
  double? get winRate => quotesPriced == 0 ? null : quotesWon / quotesPriced;

  static DateTime _monthOf(DateTime d) => DateTime(d.year, d.month);

  static ReportsData from({
    required List<Quotation> quotes,
    required List<ServiceJob> jobs,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final thisMonth = _monthOf(today);
    final lastMonth = DateTime(today.year, today.month - 1);

    // ---------- sales (delivered orders) ----------
    final delivered = quotes
        .where((q) => q.deliveredAt != null && q.total != null)
        .toList();

    final months = <MonthSales>[];
    for (var i = 5; i >= 0; i--) {
      final m = DateTime(today.year, today.month - i);
      final inMonth = delivered.where((q) => _monthOf(q.deliveredAt!) == m);
      months.add(MonthSales(
        m,
        inMonth.fold(0.0, (sum, q) => sum + q.total!),
        inMonth.length,
      ));
    }

    double salesIn(DateTime m) => delivered
        .where((q) => _monthOf(q.deliveredAt!) == m)
        .fold(0.0, (sum, q) => sum + q.total!);

    final thisMonthQuotes =
        delivered.where((q) => _monthOf(q.deliveredAt!) == thisMonth).toList();

    // ---------- top products (all delivered orders) ----------
    final byProduct = <String, ProductSales>{};
    for (final q in delivered) {
      for (final item in q.items) {
        final old = byProduct[item.product.id];
        byProduct[item.product.id] = ProductSales(
          item.product.name,
          (old?.units ?? 0) + item.quantity,
          (old?.amount ?? 0) + (item.lineTotal ?? 0),
        );
      }
    }
    final top = byProduct.values.toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    // ---------- quotations ----------
    final priced = quotes.where((q) => q.respondedAt != null).toList();
    final won = priced
        .where((q) =>
            q.status == QuoteStatus.accepted ||
            q.status == QuoteStatus.delivered)
        .length;
    final declined =
        priced.where((q) => q.status == QuoteStatus.declined).length;

    // ---------- service jobs ----------
    final completed =
        jobs.where((j) => j.status == JobStatus.completed).toList();
    final byType = <ServiceType, int>{};
    final byStaff = <String, int>{};
    var totalHours = 0.0;
    var timed = 0;
    for (final j in completed) {
      byType[j.type] = (byType[j.type] ?? 0) + 1;
      final who = j.completion?.completedBy ?? j.assignedTo ?? 'Unknown';
      byStaff[who] = (byStaff[who] ?? 0) + 1;
      final done = j.history[JobStatus.completed];
      if (done != null) {
        totalHours += done.difference(j.createdAt).inMinutes / 60;
        timed++;
      }
    }

    // ---------- ratings ----------
    final rated = completed.where((j) => j.rating != null).toList();
    final starsByStaff = <String, List<int>>{};
    for (final j in rated) {
      final who = j.completion?.completedBy ?? j.assignedTo ?? 'Unknown';
      starsByStaff.putIfAbsent(who, () => []).add(j.rating!);
    }

    return ReportsData(
      months: months,
      thisMonthSales: salesIn(thisMonth),
      lastMonthSales: salesIn(lastMonth),
      thisMonthOrders: thisMonthQuotes.length,
      unitsSoldThisMonth:
          thisMonthQuotes.fold(0, (sum, q) => sum + q.totalUnits),
      topProducts: top.take(5).toList(),
      quotesPriced: priced.length,
      quotesWon: won,
      quotesDeclined: declined,
      jobsCompleted: completed.length,
      jobsCancelled:
          jobs.where((j) => j.status == JobStatus.cancelled).length,
      jobsOpen: jobs
          .where((j) =>
              j.status != JobStatus.completed &&
              j.status != JobStatus.cancelled)
          .length,
      jobsByType: byType,
      jobsByStaff: byStaff,
      averageJobHours: timed == 0 ? null : totalHours / timed,
      averageRating: rated.isEmpty
          ? null
          : rated.fold(0, (sum, j) => sum + j.rating!) / rated.length,
      ratingCount: rated.length,
      ratingByStaff: {
        for (final e in starsByStaff.entries)
          e.key: e.value.reduce((a, b) => a + b) / e.value.length,
      },
    );
  }
}
