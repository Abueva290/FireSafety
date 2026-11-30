import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/data/inventory_repository.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/data/quotation_repository.dart';
import '../../../core/data/service_job_repository.dart';
import '../../../core/models/service_job.dart';

/// One line in "Recent activity".
class ActivityItem {
  const ActivityItem({
    required this.time,
    required this.text,
    required this.color,
  });

  final DateTime time;
  final String text;
  final Color color; // dot color
}

/// All the numbers and lists the owner dashboard shows,
/// worked out from the repositories (no extra data is stored).
class DashboardStats {
  const DashboardStats({
    required this.pendingQuotes,
    required this.lowStock,
    required this.defects,
    required this.overdueJobs,
    required this.openJobs,
    required this.activity,
  });

  final int pendingQuotes;
  final int lowStock; // low OR out of stock
  final int defects;
  final int overdueJobs;
  final List<ServiceJob> openJobs; // not completed, overdue first
  final List<ActivityItem> activity; // newest first

  factory DashboardStats.from({
    required ProductRepository products,
    required QuotationRepository quotes,
    required ServiceJobRepository jobs,
    InventoryRepository? inventory,
    int activityLimit = 6,
  }) {
    // Open jobs: overdue on top, then by the customer's preferred date.
    final open = jobs.all
        .where((j) =>
            j.status != JobStatus.completed && j.status != JobStatus.cancelled)
        .toList()
      ..sort((a, b) {
        if (a.isOverdue != b.isOverdue) return a.isOverdue ? -1 : 1;
        return a.preferredDate.compareTo(b.preferredDate);
      });

    // Activity: every quotation sent + every job status change.
    final activity = <ActivityItem>[
      for (final q in quotes.all)
        ActivityItem(
          time: q.createdAt,
          text: '${q.customerName} sent quotation ${q.id}',
          color: AppColors.scheduledFg,
        ),
      for (final j in jobs.all)
        for (final entry in j.history.entries)
          ActivityItem(
            time: entry.value,
            text: switch (entry.key) {
              JobStatus.pending =>
                '${j.contactName} requested ${j.type.label.toLowerCase()} (${j.id})',
              JobStatus.cancelled => '${j.contactName} cancelled ${j.id}',
              _ => '${j.id} moved to ${entry.key.label}',
            },
            color: _statusColor(entry.key),
          ),
    ]..sort((a, b) => b.time.compareTo(a.time)); // newest first

    return DashboardStats(
      pendingQuotes: quotes.pending.length,
      lowStock: products.all.where((p) => p.stock <= p.lowStockLevel).length,
      defects: inventory?.defectCount ?? 0, // units marked defective
      overdueJobs: jobs.overdue.length,
      openJobs: open,
      activity: activity.take(activityLimit).toList(),
    );
  }

  static Color _statusColor(JobStatus s) {
    switch (s) {
      case JobStatus.pending:
        return AppColors.pendingFg;
      case JobStatus.scheduled:
        return AppColors.scheduledFg;
      case JobStatus.inProgress:
        return AppColors.progressFg;
      case JobStatus.completed:
        return AppColors.doneFg;
      case JobStatus.cancelled:
        return AppColors.muted;
    }
  }
}
