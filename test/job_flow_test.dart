import 'package:flutter_test/flutter_test.dart';

import 'package:firesafe/core/data/service_job_repository.dart';
import 'package:firesafe/core/models/app_user.dart';
import 'package:firesafe/core/models/service_job.dart';

void main() {
  const customer = AppUser(
    id: 'u1',
    name: 'Test Customer',
    email: 'c@test.com',
    phone: '09170000001',
    role: UserRole.customer,
  );

  ServiceJob newJob(ServiceJobRepository repo) => repo.submit(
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

  test('pending -> assigned (scheduled) -> in progress -> completed', () {
    final repo = ServiceJobRepository();
    final job = newJob(repo);
    final target = DateTime.now().add(const Duration(days: 1));

    repo.assign(job.id,
        staffName: 'Sample Staff', assignedBy: 'Sample Owner', target: target);
    var j = repo.findById(job.id)!;
    expect(j.status, JobStatus.scheduled);
    expect(j.assignedTo, 'Sample Staff');
    expect(j.assignedBy, 'Sample Owner');
    expect(j.assignedAt, isNotNull);
    expect(j.targetCompletion, target);
    expect(repo.assignedTo('Sample Staff').length, 1);

    repo.start(job.id);
    expect(repo.findById(job.id)!.status, JobStatus.inProgress);

    repo.complete(job.id);
    j = repo.findById(job.id)!;
    expect(j.status, JobStatus.completed);
    // every step has a timestamp
    expect(j.history.keys, containsAll(JobStatus.values));
  });

  test('reassigning keeps the status', () {
    final repo = ServiceJobRepository();
    final job = newJob(repo);
    final target = DateTime.now().add(const Duration(days: 1));
    repo.assign(job.id,
        staffName: 'Sample Staff', assignedBy: 'Sample Owner', target: target);
    repo.start(job.id);

    repo.assign(job.id,
        staffName: 'Sample Technician', assignedBy: 'Sample Owner', target: target);
    final j = repo.findById(job.id)!;
    expect(j.status, JobStatus.inProgress);
    expect(j.assignedTo, 'Sample Technician');
  });

  test('default target time is the end of the chosen slot', () {
    expect(TimeSlot.morning2.endHour, 12);
    expect(TimeSlot.afternoon2.endHour, 17);
  });
}
