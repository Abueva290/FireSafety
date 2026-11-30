import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/service_job.dart';
import 'firestore_codec.dart';
import '../models/job_completion.dart';

/// Every service request / job.
/// Customers see their own; the owner and staff see all of them.
/// Without [db]: kept in memory (tests). With [db]: saved in the
/// Firestore  service_jobs  collection.
class ServiceJobRepository extends ChangeNotifier {
  ServiceJobRepository({this._db});

  final FirebaseFirestore? _db;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  final List<ServiceJob> _jobs = [];
  int _nextNumber = 2001;

  // ---------- Firestore ----------

  /// Owner and staff see every record; a customer sees only their own
  /// (that is all the security rules allow them to read).
  void connect(AppUser? user) {
    final db = _db;
    if (db == null) return;
    _subscription?.cancel();
    _subscription = null;
    _jobs.clear();
    notifyListeners();
    if (user == null) return;

    Query<Map<String, dynamic>> query = db.collection('service_jobs');
    if (!user.role.isBusiness) {
      query = query.where('customerId', isEqualTo: user.id);
    }
    _subscription = query.snapshots().listen(
      (snapshot) {
        _jobs
          ..clear()
          ..addAll(snapshot.docs.map((d) => jobFromMap(d.data())));
        // Oldest first, so "all" (newest first) works like before.
        _jobs.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        notifyListeners();
      },
      onError: (Object e) => debugPrint('service_jobs: $e'),
    );
  }

  void _save(ServiceJob record) {
    _db
        ?.collection('service_jobs')
        .doc(record.id)
        .set(jobToMap(record))
        .catchError((Object e) => debugPrint('Save service_jobs: $e'));
  }

  /// In memory: QT-1001, QT-1002...  In Firestore: QT-261128-4821,
  /// so two customers sending at the same time never get the same number.
  String _nextId() => _db == null ? 'SR-${_nextNumber++}' : newRecordId('SR');

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  /// Newest first.
  List<ServiceJob> get all => List.unmodifiable(_jobs.reversed);

  List<ServiceJob> forCustomer(String customerId) =>
      all.where((j) => j.customerId == customerId).toList();

  List<ServiceJob> get overdue => all.where((j) => j.isOverdue).toList();

  ServiceJob? findById(String id) {
    for (final j in _jobs) {
      if (j.id == id) return j;
    }
    return null;
  }

  /// Saves a new "Pending" service request and returns it.
  ServiceJob submit({
    required AppUser customer,
    required ServiceType type,
    required int units,
    required String contactName,
    required String contactNumber,
    required String address,
    required String details,
    required DateTime preferredDate,
    required TimeSlot timeSlot,
  }) {
    final job = ServiceJob(
      id: _nextId(),
      customerId: customer.id,
      contactName: contactName.trim(),
      contactNumber: contactNumber.trim(),
      address: address.trim(),
      type: type,
      units: units,
      details: details.trim(),
      preferredDate: preferredDate,
      timeSlot: timeSlot,
      createdAt: DateTime.now(),
    );
    _jobs.add(job);
    notifyListeners();
    _save(job);
    return job;
  }

  /// Replaces a job with its updated copy.
  void update(ServiceJob updated) {
    final index = _jobs.indexWhere((j) => j.id == updated.id);
    if (index == -1) return;
    _jobs[index] = updated;
    notifyListeners();
    _save(updated);
  }

  /// The customer rates a completed job (once).
  /// Returns false if it cannot be rated.
  bool rate(String id, int stars, String comment) {
    final index = _jobs.indexWhere((j) => j.id == id);
    if (index == -1) return false;
    final job = _jobs[index];
    if (job.status != JobStatus.completed || job.rating != null) return false;
    final rated = job.copyWith(
      rating: stars.clamp(1, 5),
      feedback: comment.trim().isEmpty ? null : comment.trim(),
      ratedAt: DateTime.now(),
    );
    _jobs[index] = rated;
    notifyListeners();
    // update(), not set(): the rules let a customer change only these fields.
    _db
        ?.collection('service_jobs')
        .doc(id)
        .update(ratingToMap(rated))
        .catchError((Object e) => debugPrint('Save rating: $e'));
    return true;
  }

  /// Jobs given to one staff member (their "My jobs" list).
  List<ServiceJob> assignedTo(String staffName) =>
      all.where((j) => j.assignedTo == staffName).toList();

  // ---------- Owner action ----------

  /// Owner picks a technician and a target time.
  /// A Pending job becomes Scheduled; a reassigned job keeps its status.
  void assign(
    String id, {
    required String staffName,
    required String assignedBy,
    required DateTime target,
  }) {
    final job = findById(id);
    if (job == null) return;
    update(job.copyWith(
      status: job.status == JobStatus.pending ? JobStatus.scheduled : null,
      assignedTo: staffName,
      assignedBy: assignedBy,
      assignedAt: DateTime.now(),
      targetCompletion: target,
    ));
  }

  // ---------- Staff (or owner) actions ----------

  void start(String id) => _setStatus(id, JobStatus.inProgress);

  void complete(String id) => _setStatus(id, JobStatus.completed);

  /// Customer cancels a request before it is scheduled.
  /// Returns false if it can no longer be cancelled.
  bool cancel(String id) {
    final job = findById(id);
    if (job == null || job.status != JobStatus.pending) return false;
    _setStatus(id, JobStatus.cancelled);
    return true;
  }

  /// Completes the job and saves the completion report.
  void completeWithReport(String id, JobCompletion report) {
    final job = findById(id);
    if (job == null) return;
    update(job.copyWith(status: JobStatus.completed, completion: report));
  }

  void _setStatus(String id, JobStatus status) {
    final job = findById(id);
    if (job == null) return;
    update(job.copyWith(status: status)); // copyWith records the time
  }
}
