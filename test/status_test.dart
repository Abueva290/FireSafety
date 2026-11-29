import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/service_job_repository.dart';
import 'package:firesafe/core/models/app_user.dart';
import 'package:firesafe/core/models/service_job.dart';
import 'package:firesafe/core/widgets/status_badge.dart';

void main() {
  const customer = AppUser(
    id: 'u1',
    name: 'Test Customer',
    email: 'c@test.com',
    phone: '09170000001',
    role: UserRole.customer,
  );

  ServiceJob newJob() => ServiceJobRepository().submit(
        customer: customer,
        type: ServiceType.inspection,
        units: 1,
        contactName: 'Test',
        contactNumber: '09170000001',
        address: 'Davao City',
        details: '',
        preferredDate: DateTime(2026, 12, 1),
        timeSlot: TimeSlot.afternoon1,
      );

  test('a new job shows the Pending badge', () {
    expect(AppStatus.ofJob(newJob()), AppStatus.pending);
  });

  test('an in-progress job past its target shows Overdue', () {
    final job = newJob().copyWith(
      status: JobStatus.inProgress,
      targetCompletion: DateTime.now().subtract(const Duration(minutes: 5)),
    );
    expect(AppStatus.ofJob(job), AppStatus.overdue);
  });

  test('an in-progress job before its target shows In progress', () {
    final job = newJob().copyWith(
      status: JobStatus.inProgress,
      targetCompletion: DateTime.now().add(const Duration(hours: 2)),
    );
    expect(AppStatus.ofJob(job), AppStatus.inProgress);
  });
}