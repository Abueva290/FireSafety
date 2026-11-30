import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/service_job_repository.dart';
import '../../../core/models/app_user.dart';
import '../../../core/widgets/status_badge.dart';
import '../../auth/auth_service.dart';
import 'job_tile.dart';

/// Jobs tab. Owner: every job. Staff: only jobs assigned to them.
class OwnerJobsScreen extends StatefulWidget {
  const OwnerJobsScreen({super.key, this.initialFilter});

  /// From the dashboard: /owner/jobs?filter=overdue
  final AppStatus? initialFilter;

  @override
  State<OwnerJobsScreen> createState() => _OwnerJobsScreenState();
}

class _OwnerJobsScreenState extends State<OwnerJobsScreen> {
  late AppStatus? _filter = widget.initialFilter; // null = All

  @override
  void didUpdateWidget(OwnerJobsScreen old) {
    super.didUpdateWidget(old);
    if (old.initialFilter != widget.initialFilter) {
      setState(() => _filter = widget.initialFilter);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final repo = context.watch<ServiceJobRepository>();
    final isStaff = user?.role == UserRole.staff;

    final jobs = isStaff ? repo.assignedTo(user!.name) : repo.all;
    final shown =
        jobs.where((j) => _filter == null || AppStatus.ofJob(j) == _filter).toList();

    int count(AppStatus s) => jobs.where((j) => AppStatus.ofJob(j) == s).length;

    const filters = [
      AppStatus.pending,
      AppStatus.scheduled,
      AppStatus.inProgress,
      AppStatus.overdue,
      AppStatus.completed,
      AppStatus.cancelled,
    ];

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Text(
              isStaff ? 'My jobs' : 'Service jobs',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            if (isStaff)
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Jobs the owner assigned to you',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 12),
                children: [
                  _chip('All · ${jobs.length}', null),
                  for (final s in filters) _chip('${s.label} · ${count(s)}', s),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Column(
                  children: [
                    const Icon(Icons.work_outline, size: 48, color: AppColors.muted),
                    const SizedBox(height: 12),
                    Text(
                      jobs.isEmpty
                          ? (isStaff
                              ? 'No jobs assigned to you yet.'
                              : 'No service requests yet.')
                          : 'No jobs with this status.',
                      style: const TextStyle(fontSize: 15, color: AppColors.muted),
                    ),
                  ],
                ),
              )
            else
              for (final job in shown) JobTile(job: job),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, AppStatus? value) {
    final selected = _filter == value;
    final isOverdueChip = value == AppStatus.overdue;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = value),
        selectedColor: isOverdueChip ? AppColors.overdueFg : AppColors.ink,
        backgroundColor: Colors.white,
        shape: const StadiumBorder(),
        side: BorderSide(
          color: selected
              ? (isOverdueChip ? AppColors.overdueFg : AppColors.ink)
              : const Color(0xFFCFCCC5),
        ),
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppColors.ink,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
    );
  }
}
