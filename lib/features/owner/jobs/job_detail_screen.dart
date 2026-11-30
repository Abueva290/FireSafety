import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/service_job_repository.dart';
import '../../../core/models/app_user.dart';
import '../../../core/models/service_job.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/app_input.dart';
import '../../../core/widgets/status_badge.dart';
import '../../auth/auth_service.dart';
import 'job_tile.dart';
import 'package:go_router/go_router.dart';
import 'completion_report_card.dart';
import '../../../core/pdf/pdf_documents.dart';
import '../../../core/widgets/star_rating.dart';

/// One service job: customer, service, assignment, timeline, activity log,
/// and the next action (Assign / Start job / Mark as completed).
class JobDetailScreen extends StatefulWidget {
  const JobDetailScreen({super.key, required this.jobId});

  final String jobId;

  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  // ======================= Actions =======================

  /// Bottom sheet: pick a technician + target date/time.
  Future<void> _openAssignSheet(ServiceJob job) async {
    final auth = context.read<AuthService>();
    final repo = context.read<ServiceJobRepository>();
    final staff = auth.staffMembers;

    String? chosen = job.assignedTo ?? (staff.isEmpty ? null : staff.first.name);
    // Default target = end of the customer's preferred time slot.
    DateTime target = job.targetCompletion ??
        DateTime(
          job.preferredDate.year,
          job.preferredDate.month,
          job.preferredDate.day,
          job.timeSlot.endHour,
        );

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) {
          Future<void> pickDate() async {
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final picked = await showDatePicker(
              context: sheetContext,
              initialDate: target.isBefore(today) ? today : target,
              firstDate: today,
              lastDate: today.add(const Duration(days: 120)),
              helpText: 'Target completion date',
            );
            if (picked != null) {
              setSheet(() => target = DateTime(
                    picked.year,
                    picked.month,
                    picked.day,
                    target.hour,
                    target.minute,
                  ));
            }
          }

          Future<void> pickTime() async {
            final picked = await showTimePicker(
              context: sheetContext,
              initialTime: TimeOfDay.fromDateTime(target),
              helpText: 'Target completion time',
            );
            if (picked != null) {
              setSheet(() => target = DateTime(
                    target.year,
                    target.month,
                    target.day,
                    picked.hour,
                    picked.minute,
                  ));
            }
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  job.assignedTo == null
                      ? 'Assign technician'
                      : 'Reassign technician',
                  style: GoogleFonts.archivo(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${job.id} · ${job.type.label} · ${job.units} units',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 18),
                const FieldLabel('Technician'),
                DropdownButtonFormField<String>(
                  initialValue: chosen,
                  decoration: appInputDecoration(
                    hint: 'Choose a staff member',
                    icon: Icons.engineering_outlined,
                  ),
                  items: [
                    for (final s in staff)
                      DropdownMenuItem(value: s.name, child: Text(s.name)),
                  ],
                  onChanged: (v) => setSheet(() => chosen = v),
                ),
                const SizedBox(height: 16),
                const FieldLabel('Target completion (service timeframe)'),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: pickDate,
                        icon: const Icon(Icons.calendar_month_outlined, size: 20),
                        label: Text(formatDate(target)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 130,
                      child: OutlinedButton.icon(
                        onPressed: pickTime,
                        icon: const Icon(Icons.schedule, size: 20),
                        label: Text(formatTime(target)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'The job turns Overdue if it is not completed by this time.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: chosen == null
                      ? null
                      : () => Navigator.pop(sheetContext, true),
                  child: const Text('Save assignment'),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (saved != true || chosen == null || !mounted) return;
    repo.assign(
      job.id,
      staffName: chosen!,
      assignedBy: auth.currentUser!.name,
      target: target,
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${job.id} assigned to $chosen.')),
    );
  }

  Future<void> _changeStatus(ServiceJob job, JobStatus next) async {
    final repo = context.read<ServiceJobRepository>();
    final starting = next == JobStatus.inProgress;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(starting ? 'Start ${job.id}?' : 'Mark ${job.id} as completed?'),
        content: Text(
          starting
              ? 'The customer will see that the technician is working on it.'
              : 'Only do this when the work is finished. '
                  'The completion time will be recorded.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(starting ? 'Start job' : 'Mark completed'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    if (starting) {
      repo.start(job.id);
    } else {
      repo.complete(job.id);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(starting ? '${job.id} started.' : '${job.id} completed.'),
      ),
    );
  }

  // ======================= Page =======================

  @override
  Widget build(BuildContext context) {
    final job = context.watch<ServiceJobRepository>().findById(widget.jobId);
    final user = context.watch<AuthService>().currentUser;
    if (job == null || user == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Job not found.')),
      );
    }

    final isOwner = user.role == UserRole.owner;
    // Owner can work on any job; staff only on their own.
    final canWork = isOwner || job.assignedTo == user.name;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        scrolledUnderElevation: 0,
        title: Text(job.id, style: Theme.of(context).textTheme.titleLarge),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(child: StatusBadge(status: AppStatus.ofJob(job))),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          _serviceCard(job),
          const SizedBox(height: 12),
          _customerCard(job),
          const SizedBox(height: 12),
          _assignmentCard(job, isOwner),
          const SizedBox(height: 12),
          _timelineCard(job),
          // The customer's rating
          if (job.rating != null) ...[
            const SizedBox(height: 12),
            _box(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _title('Customer rating'),
                  Row(
                    children: [
                      StarRating(value: job.rating!),
                      const SizedBox(width: 8),
                      Text('${job.rating}/5',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  if (job.feedback != null) ...[
                    const SizedBox(height: 6),
                    Text('"${job.feedback}"',
                        style: const TextStyle(fontStyle: FontStyle.italic)),
                  ],
                  if (job.ratedAt != null) ...[
                    const SizedBox(height: 4),
                    Text('${job.contactName} · ${formatDateTime(job.ratedAt!)}',
                        style: const TextStyle(
                            fontSize: 12.5, color: AppColors.muted)),
                  ],
                ],
              ),
            ),
          ],
          if (job.completion != null) ...[
            const SizedBox(height: 12),
            CompletionReportCard(
              report: job.completion!,
              onPdf: () => openPdf(
                fileName: '${job.id}-service-report.pdf',
                build: () => buildServiceReportPdf(job),
              ),
            ),
          ],
          const SizedBox(height: 16),
          _activityLog(job),
        ],
      ),
      bottomNavigationBar: _bottomBar(job, isOwner: isOwner, canWork: canWork),
    );
  }

  Widget _serviceCard(ServiceJob job) {
    return _box(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFFBE9E7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(job.type.icon, color: AppColors.red),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${job.type.label} · ${job.units} unit${job.units == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                if (job.details.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    '"${job.details}"',
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: AppColors.pendingFg,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _customerCard(ServiceJob job) {
    return _box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Customer'),
          Text(job.contactName,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          _iconLine(Icons.place_outlined, job.address),
          _iconLine(Icons.phone_outlined, job.contactNumber),
          _iconLine(
            Icons.event_outlined,
            'Prefers ${formatDate(job.preferredDate)}, ${job.timeSlot.label}',
          ),
        ],
      ),
    );
  }

  Widget _assignmentCard(ServiceJob job, bool isOwner) {
    final assigned = job.assignedTo != null;
    final canReassign = isOwner &&
        job.status != JobStatus.completed &&
        job.status != JobStatus.cancelled;

    return _box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title('Assignment'),
          if (!assigned)
            const Text(
              'Not assigned yet.',
              style: TextStyle(color: AppColors.muted),
            )
          else ...[
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.ink,
                  child: Text(
                    initialsOf(job.assignedTo!),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Assigned to',
                          style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      Text(job.assignedTo!,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                if (canReassign)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: () => _openAssignSheet(job),
                    child: const Text('Reassign'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            // 2 x 2 grey tiles
            Row(
              children: [
                Expanded(child: _tile('Assigned by', job.assignedBy ?? '—')),
                const SizedBox(width: 8),
                Expanded(
                  child: _tile(
                    'Assigned on',
                    job.assignedAt == null ? '—' : formatDateTime(job.assignedAt!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _tile(
              job.isOverdue ? 'Target completion · OVERDUE' : 'Target completion',
              job.targetCompletion == null
                  ? '—'
                  : formatDateTime(job.targetCompletion!),
              warn: job.isOverdue,
            ),
          ],
        ],
      ),
    );
  }

  /// Pending → Scheduled → In progress → Completed with the time of each.
  Widget _timelineCard(ServiceJob job) {
    return _box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _title('Progress'),
          if (job.status == JobStatus.cancelled)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Cancelled by ${job.contactName} on '
                '${formatDateTime(job.history[JobStatus.cancelled]!)}.',
                style: const TextStyle(
                  color: AppColors.overdueFg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          for (var i = 0; i < JobStatus.flow.length; i++)
            _timelineRow(job, JobStatus.flow[i], last: i == JobStatus.flow.length - 1),
        ],
      ),
    );
  }

  Widget _timelineRow(ServiceJob job, JobStatus step, {required bool last}) {
    final reachedAt = job.history[step];
    final done = reachedAt != null && step != job.status;
    final current = step == job.status && job.status != JobStatus.completed;
    final finished = step == JobStatus.completed && job.status == JobStatus.completed;

    final Color dotColor = done || finished
        ? AppColors.doneFg
        : current
            ? (job.isOverdue ? AppColors.overdueFg : AppColors.progressFg)
            : const Color(0xFFCFCCC5);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: done || finished ? dotColor : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: dotColor, width: current ? 6 : 2),
              ),
              child: done || finished
                  ? const Icon(Icons.check, size: 13, color: Colors.white)
                  : null,
            ),
            if (!last)
              Container(
                width: 2,
                height: 26,
                color: done ? AppColors.doneFg : AppColors.line,
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  step.label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                    color: reachedAt == null ? AppColors.muted : AppColors.ink,
                  ),
                ),
                if (reachedAt != null)
                  Text(
                    formatDateTime(reachedAt),
                    style: const TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Every recorded action, newest first.
  Widget _activityLog(ServiceJob job) {
    final lines = <(DateTime, String)>[
      for (final entry in job.history.entries)
        (
          entry.value,
          switch (entry.key) {
            JobStatus.pending => 'Request received from ${job.contactName}',
            JobStatus.scheduled =>
              'Scheduled: assigned to ${job.assignedTo} by ${job.assignedBy}',
            JobStatus.inProgress => '${job.assignedTo ?? 'Staff'} started the job',
            JobStatus.completed => '${job.assignedTo ?? 'Staff'} completed the job',
            JobStatus.cancelled => '${job.contactName} cancelled the request',
          },
        ),
      if (job.assignedAt != null &&
          job.history[JobStatus.scheduled] != null &&
          job.assignedAt!.isAfter(
              job.history[JobStatus.scheduled]!.add(const Duration(seconds: 2))))
        (job.assignedAt!, 'Reassigned to ${job.assignedTo} by ${job.assignedBy}'),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Activity log'),
        for (final (time, text) in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: text),
                  TextSpan(
                    text: '  ·  ${formatDateTime(time)}',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ],
              ),
              style: const TextStyle(fontSize: 13, height: 1.4),
            ),
          ),
      ],
    );
  }

  /// The one main action for this job right now.
  Widget? _bottomBar(
    ServiceJob job, {
    required bool isOwner,
    required bool canWork,
  }) {
    Widget? button;
    if (job.status == JobStatus.pending && isOwner) {
      button = FilledButton(
        onPressed: () => _openAssignSheet(job),
        child: const Text('Assign technician'),
      );
    } else if (job.status == JobStatus.scheduled && canWork) {
      button = FilledButton(
        onPressed: () => _changeStatus(job, JobStatus.inProgress),
        child: const Text('Start job'),
      );
    } else if (job.status == JobStatus.inProgress && canWork) {
      button = FilledButton(
        // Fill in the completion report first
        onPressed: () => context.push('/owner/jobs/${job.id}/complete'),
        child: const Text('Complete job'),
      );
    }
    if (button == null) return null;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.line)),
        ),
        child: button,
      ),
    );
  }

  // ======================= Small helpers =======================

  Widget _box({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      );

  Widget _iconLine(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: AppColors.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: const TextStyle(fontSize: 13, color: AppColors.pendingFg)),
            ),
          ],
        ),
      );

  Widget _tile(String label, String value, {bool warn = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: warn ? AppColors.overdueBg : AppColors.ground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: warn ? AppColors.overdueFg : AppColors.muted,
              fontWeight: warn ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: warn ? const Color(0xFF7A1A14) : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
