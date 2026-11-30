import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/data/inventory_repository.dart';
import '../../../core/data/product_repository.dart';
import '../../../core/data/quotation_repository.dart';
import '../../../core/data/service_job_repository.dart';
import '../../../core/utils/date_format.dart';
import '../../auth/auth_service.dart';
import '../jobs/job_tile.dart';
import 'dashboard_stats.dart';
import '../../notifications/notifications_screen.dart';
import '../../../core/models/app_user.dart';

/// Owner / staff home: KPI cards, open jobs, recent activity.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final stats = DashboardStats.from(
      products: context.watch<ProductRepository>(),
      quotes: context.watch<QuotationRepository>(),
      jobs: context.watch<ServiceJobRepository>(),
      inventory: context.watch<InventoryRepository>(),
    );

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _header(context, user?.role.label ?? '', user?.name ?? ''),

          // ---------- KPI cards (InkWell = clickable) ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                mainAxisExtent: 140,
              ),
              children: [
                KpiCard(
                  label: 'Pending quotations',
                  value: stats.pendingQuotes,
                  icon: Icons.request_quote_outlined,
                  tint: AppColors.scheduledBg,
                  iconColor: AppColors.scheduledFg,
                  onTap: () => context.go('/owner/quotes'),
                ),
                KpiCard(
                  label: 'Low stock items',
                  value: stats.lowStock,
                  icon: Icons.inventory_2_outlined,
                  tint: AppColors.progressBg,
                  iconColor: AppColors.progressFg,
                  onTap: () => context.go('/owner/inventory?filter=low-stock'),
                ),
                KpiCard(
                  label: 'Factory defects',
                  value: stats.defects,
                  icon: Icons.report_problem_outlined,
                  tint: AppColors.overdueBg,
                  iconColor: AppColors.overdueFg,
                  onTap: () => context.go('/owner/inventory?filter=defects'),
                ),
                KpiCard(
                  label: 'Overdue jobs',
                  value: stats.overdueJobs,
                  icon: Icons.schedule,
                  tint: AppColors.pendingBg,
                  iconColor: AppColors.pendingFg,
                  alert: stats.overdueJobs > 0, // turns red
                  onTap: () => context.go('/owner/jobs?filter=overdue'),
                ),
              ],
            ),
          ),

          // ---------- Sales & reports (Step 26, owner only) ----------
          if (user?.role == UserRole.owner)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Material(
                color: AppColors.ink,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => context.push('/owner/reports'),
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.insights, color: Colors.white),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Sales & reports',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Icon(Icons.chevron_right, color: Colors.white),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // ---------- Open service jobs ----------
          _sectionTitle(
            'Open service jobs',
            trailing: TextButton(
              onPressed: () => context.go('/owner/jobs'),
              child: const Text(
                'See all',
                style: TextStyle(
                  color: AppColors.redDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: stats.openJobs.isEmpty
                ? const _EmptyBox('No open service jobs right now.')
                : Column(
                    children: [
                      for (final job in stats.openJobs.take(5)) JobTile(job: job),
                    ],
                  ),
          ),

          // ---------- Recent activity ----------
          _sectionTitle('Recent activity'),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: stats.activity.isEmpty
                ? const _EmptyBox('Nothing has happened yet today.')
                : Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border.all(color: AppColors.line),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < stats.activity.length; i++)
                          _ActivityRow(
                            item: stats.activity[i],
                            showDivider: i < stats.activity.length - 1,
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ---------- Dark header ----------
  Widget _header(BuildContext context, String role, String name) {
    final topInset = MediaQuery.paddingOf(context).top;
    final firstName = name.split(' ').first;

    return Container(
      color: AppColors.ink,
      padding: EdgeInsets.fromLTRB(20, topInset + 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF2C3138),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  role.toUpperCase(),
                  style: const TextStyle(
                    color: Color(0xFFE8EAED),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const Spacer(),
              const NotificationBell(dark: true), // Step 17
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Dashboard',
            style: GoogleFonts.archivo(
              fontSize: 30,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Hi $firstName · ${formatDate(DateTime.now())}',
            style: const TextStyle(fontSize: 14, color: Color(0xFFC9CDD3)),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 12, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: GoogleFonts.archivo(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Clickable number card. [alert] = red card (used for overdue jobs).
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.onTap,
    this.alert = false,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final VoidCallback onTap;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final textColor = alert ? Colors.white : AppColors.ink;

    return Semantics(
      button: true,
      label: '$value $label. Open list',
      excludeSemantics: true,
      child: Material(
        color: alert ? AppColors.red : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: alert ? BorderSide.none : const BorderSide(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: alert ? AppColors.overdueFg : tint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        icon,
                        size: 20,
                        color: alert ? Colors.white : iconColor,
                      ),
                    ),
                    Icon(
                      Icons.chevron_right,
                      color: alert ? Colors.white : AppColors.muted,
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  '$value',
                  style: GoogleFonts.archivo(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: alert ? Colors.white : AppColors.pendingFg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.item, required this.showDivider});

  final ActivityItem item;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: Color(0xFFEEECE7)))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8,
            height: 8,
            margin: const EdgeInsets.only(top: 6, right: 10),
            decoration: BoxDecoration(color: item.color, shape: BoxShape.circle),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.text, style: const TextStyle(fontSize: 13, height: 1.4)),
                Text(
                  timeAgo(item.time),
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyBox extends StatelessWidget {
  const _EmptyBox(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.muted),
      ),
    );
  }
}
