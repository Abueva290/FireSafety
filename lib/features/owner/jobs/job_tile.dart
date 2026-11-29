import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../core/models/service_job.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/status_badge.dart';

/// One job in a list (Dashboard and Jobs tab). Tap -> job details.
class JobTile extends StatelessWidget {
  const JobTile({super.key, required this.job});

  final ServiceJob job;

  @override
  Widget build(BuildContext context) {
    final assigned = job.assignedTo != null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: job.isOverdue ? const Color(0xFFE8A59F) : AppColors.line,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/owner/jobs/${job.id}'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // Assignee circle (dashed + when not assigned)
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: assigned ? const Color(0xFFECEAE5) : Colors.white,
                    shape: BoxShape.circle,
                    border: assigned
                        ? null
                        : Border.all(color: const Color(0xFF9AA0A8), width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: assigned
                      ? Text(
                          initialsOf(job.assignedTo!),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        )
                      : const Icon(Icons.add, size: 18, color: AppColors.muted),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${job.id} · ${job.type.label}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${job.contactName} · '
                        '${assigned ? job.assignedTo : 'Not assigned yet'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                      Text(
                        job.targetCompletion != null
                            ? 'Due ${formatDateTime(job.targetCompletion!)}'
                            : '${formatDate(job.preferredDate)} · ${job.timeSlot.label}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              job.isOverdue ? FontWeight.w700 : FontWeight.w400,
                          color: job.isOverdue
                              ? AppColors.overdueFg
                              : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(status: AppStatus.ofJob(job)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Sample Technician" -> "ST"
String initialsOf(String name) => name
    .split(' ')
    .where((p) => p.isNotEmpty)
    .take(2)
    .map((p) => p[0].toUpperCase())
    .join();