import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/models/quotation.dart';
import 'package:firesafe/core/models/service_job.dart';
import 'package:firesafe/features/owner/reports/reports_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 10);
  final abc = ProductRepository.sampleProducts[0];
  final co2 = ProductRepository.sampleProducts[1];

  Quotation delivered(String id, DateTime on, List<QuoteItem> items) =>
      Quotation(
        id: id,
        customerId: 'c1',
        customerName: 'Juan',
        items: items,
        createdAt: on.subtract(const Duration(days: 2)),
        status: QuoteStatus.delivered,
        respondedAt: on.subtract(const Duration(days: 1)),
        deliveredAt: on,
      );

  test('sales count delivered orders by month', () {
    final data = ReportsData.from(now: now, jobs: const [], quotes: [
      delivered('QT-1', DateTime(2026, 12, 2),
          [QuoteItem(product: abc, quantity: 2, unitPrice: 1500)]), // 3000
      delivered('QT-2', DateTime(2026, 11, 20),
          [QuoteItem(product: co2, quantity: 1, unitPrice: 3800)]), // 3800
    ]);
    expect(data.months.length, 6);
    expect(data.months.last.amount, 3000); // December
    expect(data.thisMonthSales, 3000);
    expect(data.lastMonthSales, 3800);
    expect(data.unitsSoldThisMonth, 2);
    expect(data.topProducts.first.name, co2.name); // highest amount first
    expect(data.winRate, 1.0);
  });

  test('jobs are counted by status and service type', () {
    final created = DateTime(2026, 12, 1, 8);
    ServiceJob job(String id, JobStatus status) => ServiceJob(
          id: id,
          customerId: 'c1',
          contactName: 'Juan',
          contactNumber: '09171234567',
          address: 'Davao City',
          type: ServiceType.refilling,
          units: 1,
          details: '',
          preferredDate: created,
          timeSlot: TimeSlot.morning1,
          createdAt: created,
          status: status,
          assignedTo: 'Staff One',
          history: {
            JobStatus.pending: created,
            if (status == JobStatus.completed)
              JobStatus.completed: created.add(const Duration(hours: 6)),
          },
        );

    final data = ReportsData.from(now: now, quotes: const [], jobs: [
      job('SR-1', JobStatus.completed),
      job('SR-2', JobStatus.cancelled),
      job('SR-3', JobStatus.scheduled),
    ]);
    expect(data.jobsCompleted, 1);
    expect(data.jobsCancelled, 1);
    expect(data.jobsOpen, 1);
    expect(data.jobsByType[ServiceType.refilling], 1);
    expect(data.jobsByStaff['Staff One'], 1);
    expect(data.averageJobHours, 6);
  });

  test('ratings are averaged per technician', () {
    final day = DateTime(2026, 12, 1);
    ServiceJob rated(String id, String staff, int stars) => ServiceJob(
          id: id,
          customerId: 'c1',
          contactName: 'Juan',
          contactNumber: '09171234567',
          address: 'Davao City',
          type: ServiceType.inspection,
          units: 1,
          details: '',
          preferredDate: day,
          timeSlot: TimeSlot.morning1,
          createdAt: day,
          status: JobStatus.completed,
          assignedTo: staff,
          rating: stars,
          ratedAt: day,
        );
    final data = ReportsData.from(now: now, quotes: const [], jobs: [
      rated('SR-1', 'Ana', 5),
      rated('SR-2', 'Ana', 4),
      rated('SR-3', 'Ben', 3),
    ]);
    expect(data.ratingCount, 3);
    expect(data.averageRating, 4.0);
    expect(data.ratingByStaff['Ana'], 4.5);
  });
}
