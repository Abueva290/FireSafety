import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/basket_service.dart';
import 'package:firesafe/core/data/product_repository.dart';
import 'package:firesafe/core/data/quotation_repository.dart';
import 'package:firesafe/core/data/service_job_repository.dart';
import 'package:firesafe/core/models/app_user.dart';
import 'package:firesafe/core/models/service_job.dart';
import 'package:firesafe/core/utils/date_format.dart';
import 'package:firesafe/features/owner/dashboard/dashboard_stats.dart';

void main() {
  const customer = AppUser(
    id: 'u1',
    name: 'Test Customer',
    email: 'c@test.com',
    phone: '09170000001',
    role: UserRole.customer,
  );

  test('dashboard numbers come from the real data', () {
    final products = ProductRepository();
    final quotes = QuotationRepository();
    final jobs = ServiceJobRepository();

    // 1 pending quotation
    final basket = BasketService()..add(products.findById('p1')!, 2);
    quotes.submit(customer: customer, items: basket.items);

    // 1 overdue job + 1 normal job
    final job = jobs.submit(
      customer: customer,
      type: ServiceType.refilling,
      units: 3,
      contactName: 'Test Customer',
      contactNumber: '09170000001',
      address: 'Davao City',
      details: '',
      preferredDate: DateTime(2026, 12, 1),
      timeSlot: TimeSlot.morning1,
    );
    jobs.update(job.copyWith(
      status: JobStatus.scheduled,
      targetCompletion: DateTime.now().subtract(const Duration(hours: 1)),
    ));
    jobs.submit(
      customer: customer,
      type: ServiceType.inspection,
      units: 1,
      contactName: 'Test Customer',
      contactNumber: '09170000001',
      address: 'Davao City',
      details: '',
      preferredDate: DateTime(2026, 11, 30),
      timeSlot: TimeSlot.afternoon1,
    );

    final stats = DashboardStats.from(
      products: products,
      quotes: quotes,
      jobs: jobs,
    );

    expect(stats.pendingQuotes, 1);
    expect(stats.lowStock, 2); // CO2 (4 left) + Heat detector (0 left)
    expect(stats.overdueJobs, 1);
    expect(stats.openJobs.length, 2);
    expect(stats.openJobs.first.isOverdue, isTrue); // overdue shown first
    expect(stats.activity, isNotEmpty);
  });

  test('time ago text', () {
    final now = DateTime(2026, 11, 21, 12, 0);
    expect(timeAgo(now, now: now), 'just now');
    expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now), '5 min ago');
    expect(timeAgo(now.subtract(const Duration(hours: 3)), now: now), '3 h ago');
  });
}