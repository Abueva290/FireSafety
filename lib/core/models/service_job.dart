import 'package:flutter/material.dart';
import 'job_completion.dart';

/// The 4 services from Chapter 1.
enum ServiceType {
  refilling('Refilling', Icons.fire_extinguisher),
  inspection('Inspection', Icons.search),
  installation('Installation', Icons.build_outlined),
  maintenance('Maintenance', Icons.handyman_outlined);

  const ServiceType(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Preferred visit times the customer can pick.
enum TimeSlot {
  morning1('8:00 – 10:00 AM', 10),
  morning2('10:00 AM – 12 NN', 12),
  afternoon1('1:00 – 3:00 PM', 15),
  afternoon2('3:00 – 5:00 PM', 17);

  const TimeSlot(this.label, this.endHour);

  final String label;
  final int endHour; // 24-hour clock; used as the default target time
}

/// Job progress from Chapter 1. "Overdue" is not stored —
/// it is worked out from the target time (see isOverdue).
enum JobStatus {
  pending('Pending'),
  scheduled('Scheduled'),
  inProgress('In progress'),
  completed('Completed'),
  cancelled('Cancelled'); // customer cancelled while still pending

  /// The normal path of a job (Cancelled is not part of it).
  static const flow = [pending, scheduled, inProgress, completed];

  const JobStatus(this.label);

  final String label;
}

/// One service request / job.
class ServiceJob {
  ServiceJob({
    required this.id,
    required this.customerId,
    required this.contactName,
    required this.contactNumber,
    required this.address,
    required this.type,
    required this.units,
    required this.details,
    required this.preferredDate,
    required this.timeSlot,
    required this.createdAt,
    this.status = JobStatus.pending,
    this.assignedTo,
    this.assignedBy,
    this.assignedAt,
    this.targetCompletion,
    this.completion,
    this.rating,
    this.feedback,
    this.ratedAt,
    Map<JobStatus, DateTime>? history,
  }) : history = history ?? {JobStatus.pending: createdAt};

  final String id; // e.g. SR-2001
  final String customerId;
  final String contactName;
  final String contactNumber;
  final String address;
  final ServiceType type;
  final int units;
  final String details;
  final DateTime preferredDate;
  final TimeSlot timeSlot;
  final DateTime createdAt;
  final JobStatus status;

  // Filled in by the owner when assigning (later step).
  final String? assignedTo; // staff name
  final String? assignedBy; // owner name
  final DateTime? assignedAt;
  final DateTime? targetCompletion;

  /// Completion report, filled in when the job is completed.
  final JobCompletion? completion;

  /// Customer's rating after the job: 1 to 5 stars + comment.
  final int? rating;
  final String? feedback;
  final DateTime? ratedAt;

  /// When each status was reached (for the timeline and timestamps).
  final Map<JobStatus, DateTime> history;

  /// Overdue = has a target time, not finished, and the time has passed.
  bool get isOverdue =>
      targetCompletion != null &&
      status != JobStatus.completed &&
      status != JobStatus.cancelled &&
      DateTime.now().isAfter(targetCompletion!);

  /// Makes a changed copy. Used when the owner/staff update the job.
  ServiceJob copyWith({
    JobStatus? status,
    String? assignedTo,
    String? assignedBy,
    DateTime? assignedAt,
    DateTime? targetCompletion,
    JobCompletion? completion,
    int? rating,
    String? feedback,
    DateTime? ratedAt,
  }) {
    final newHistory = Map<JobStatus, DateTime>.from(history);
    if (status != null && !newHistory.containsKey(status)) {
      newHistory[status] = DateTime.now();
    }
    return ServiceJob(
      id: id,
      customerId: customerId,
      contactName: contactName,
      contactNumber: contactNumber,
      address: address,
      type: type,
      units: units,
      details: details,
      preferredDate: preferredDate,
      timeSlot: timeSlot,
      createdAt: createdAt,
      status: status ?? this.status,
      assignedTo: assignedTo ?? this.assignedTo,
      assignedBy: assignedBy ?? this.assignedBy,
      assignedAt: assignedAt ?? this.assignedAt,
      targetCompletion: targetCompletion ?? this.targetCompletion,
      completion: completion ?? this.completion,
      rating: rating ?? this.rating,
      feedback: feedback ?? this.feedback,
      ratedAt: ratedAt ?? this.ratedAt,
      history: newHistory,
    );
  }
}
