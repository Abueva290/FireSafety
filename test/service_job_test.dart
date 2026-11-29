import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/service_job_repository.dart';
import 'package:firesafe/core/models/app_user.dart';
import 'package:firesafe/core/models/service_job.dart';
import 'package:firesafe/core/utils/date_format.dart';

void main() {
  const customer = AppUser(
    id: 'u1',
    name: 'Test Customer',
    email: 'c@test.com',
    phone: '09170000001',
    role: UserRole.customer,
  );

  ServiceJob makeJob(ServiceJobRepository repo) => repo.submit(
        customer: customer,
        type: ServiceType.refilling,
        units: 5,
        contactName: 'Test Customer',
        contactNumber: '09170000001',
        address: 'Davao City',
        details: '',
        preferredDate: DateTime(2026, 12, 1),
        timeSlot: TimeSlot.morning2,
      );

  test('a new request is SR-2001 and Pending', () {
    final repo = ServiceJobRepository();
    final job = makeJob(repo);
    expect(job.id, 'SR-2001');
    expect(job.status, JobStatus.pending);
    expect(job.history.containsKey(JobStatus.pending), isTrue);
    expect(repo.forCustomer('u1').length, 1);
  });

  test('a job past its target time is overdue', () {
    final repo = ServiceJobRepository();
    final job = makeJob(repo).copyWith(
      status: JobStatus.scheduled,
      targetCompletion: DateTime.now().subtract(const Duration(hours: 1)),
    );
    expect(job.isOverdue, isTrue);
    expect(job.history.containsKey(JobStatus.scheduled), isTrue);
  });

  test('a completed job is never overdue', () {
    final repo = ServiceJobRepository();
    final job = makeJob(repo).copyWith(
      status: JobStatus.completed,
      targetCompletion: DateTime.now().subtract(const Duration(hours: 1)),
    );
    expect(job.isOverdue, isFalse);
  });

  test('date format', () {
    expect(formatDate(DateTime(2026, 11, 24)), 'Tue, Nov 24, 2026');
    expect(formatTime(DateTime(2026, 11, 24, 14, 5)), '2:05 PM');
    expect(formatTime(DateTime(2026, 11, 24, 0, 30)), '12:30 AM');
  });
}