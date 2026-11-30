import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../models/quotation.dart';
import '../models/service_job.dart';

/// Every status a quotation, order or service job can show.
enum AppStatus {
  pending('Pending', AppColors.pendingBg, AppColors.pendingFg),
  quoted('Quoted', AppColors.doneBg, AppColors.doneFg),
  accepted('Accepted', AppColors.doneBg, AppColors.doneFg),
  delivered('Delivered', AppColors.scheduledBg, AppColors.scheduledFg),
  declined('Declined', AppColors.pendingBg, AppColors.pendingFg),
  scheduled('Scheduled', AppColors.scheduledBg, AppColors.scheduledFg),
  inProgress('In progress', AppColors.progressBg, AppColors.progressFg),
  completed('Completed', AppColors.pendingBg, AppColors.pendingFg),
  cancelled('Cancelled', AppColors.pendingBg, AppColors.muted),
  overdue('Overdue', AppColors.overdueBg, AppColors.overdueFg);

  const AppStatus(this.label, this.background, this.foreground);

  final String label;
  final Color background;
  final Color foreground;

  /// Badge for a quotation.
  static AppStatus ofQuote(Quotation quote) {
    switch (quote.status) {
      case QuoteStatus.pending:
        return AppStatus.pending;
      case QuoteStatus.quoted:
        return AppStatus.quoted;
      case QuoteStatus.accepted:
        return AppStatus.accepted;
      case QuoteStatus.delivered:
        return AppStatus.delivered;
      case QuoteStatus.declined:
        return AppStatus.declined;
    }
  }

  /// Badge for a service job. Overdue wins over the normal status.
  static AppStatus ofJob(ServiceJob job) {
    if (job.isOverdue) return AppStatus.overdue;
    switch (job.status) {
      case JobStatus.pending:
        return AppStatus.pending;
      case JobStatus.scheduled:
        return AppStatus.scheduled;
      case JobStatus.inProgress:
        return AppStatus.inProgress;
      case JobStatus.completed:
        return AppStatus.completed;
      case JobStatus.cancelled:
        return AppStatus.cancelled;
    }
  }
}

/// The small rounded status pill used on every list and detail page.
/// Usage: StatusBadge(status: AppStatus.inProgress)
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final AppStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: status.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: status.foreground,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: TextStyle(
              color: status.foreground,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
