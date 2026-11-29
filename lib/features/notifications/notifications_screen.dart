import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app/theme.dart';
import '../../core/data/inventory_repository.dart';
import '../../core/data/product_repository.dart';
import '../../core/data/quotation_repository.dart';
import '../../core/data/service_job_repository.dart';
import '../../core/utils/date_format.dart';
import '../auth/auth_service.dart';
import 'notification_feed.dart';

/// Builds this user's notifications and keeps them up to date
/// (watch = rebuilds when quotations, jobs or units change).
List<Notice> watchNotices(BuildContext context) {
  final user = context.watch<AuthService>().currentUser;
  if (user == null) return const [];
  final products = context.watch<ProductRepository>();
  return buildNotices(
    user: user,
    quotes: context.watch<QuotationRepository>().all,
    jobs: context.watch<ServiceJobRepository>().all,
    myUnits: context.watch<InventoryRepository>().ownedBy(user.id),
    findProduct: products.findById,
  );
}

/// The Notifications page (customer, owner and staff).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final seenAt = auth.notificationsSeenAt;
    final notices = watchNotices(context);
    final unread = notices.where((n) => n.isUnread(seenAt)).toList();
    final earlier = notices.where((n) => !n.isUnread(seenAt)).toList();

    return Scaffold(
      backgroundColor: AppColors.ground,
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          if (unread.isNotEmpty)
            TextButton(
              onPressed: auth.markNotificationsSeen,
              child: const Text(
                'Mark all read',
                style: TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: notices.isEmpty
          ? const _EmptyState()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                if (unread.isNotEmpty) ...[
                  _SectionLabel('New (${unread.length})'),
                  for (final n in unread) _NoticeTile(notice: n, unread: true),
                ],
                if (earlier.isNotEmpty) ...[
                  const _SectionLabel('Earlier'),
                  for (final n in earlier) _NoticeTile(notice: n, unread: false),
                ],
              ],
            ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: AppColors.muted,
        ),
      ),
    );
  }
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile({required this.notice, required this.unread});

  final Notice notice;
  final bool unread;

  @override
  Widget build(BuildContext context) {
    final kind = notice.kind;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: unread ? Colors.white : const Color(0xFFFAF9F7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go(notice.route),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: kind.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(kind.icon, color: kind.foreground, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notice.title,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight:
                                    unread ? FontWeight.w700 : FontWeight.w600,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                          if (unread)
                            Container(
                              width: 9,
                              height: 9,
                              decoration: const BoxDecoration(
                                color: AppColors.red,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        notice.body,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: AppColors.muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        timeAgo(notice.time),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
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

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.notifications_none, size: 56, color: AppColors.muted),
            SizedBox(height: 12),
            Text(
              'No notifications yet',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 6),
            Text(
              'Updates about your quotations, services and refill '
              'reminders will show here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bell button with a red count of unread notifications.
/// [dark] = for the owner's dark dashboard header.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, this.dark = false});

  final bool dark;

  @override
  Widget build(BuildContext context) {
    final seenAt = context.watch<AuthService>().notificationsSeenAt;
    final user = context.watch<AuthService>().currentUser;
    final count = watchNotices(context).where((n) => n.isUnread(seenAt)).length;
    final path = (user?.role.isBusiness ?? false)
        ? '/owner/notifications'
        : '/notifications';

    return IconButton(
      tooltip: count == 0 ? 'Notifications' : 'Notifications, $count new',
      onPressed: () => context.push(path),
      color: dark ? Colors.white : AppColors.ink,
      style: IconButton.styleFrom(
        backgroundColor: dark ? const Color(0xFF2C3138) : Colors.white,
        side: BorderSide(color: dark ? const Color(0xFF3A4048) : AppColors.line),
        fixedSize: const Size(48, 48),
      ),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text(count > 9 ? '9+' : '$count'),
        backgroundColor: AppColors.red,
        child: const Icon(Icons.notifications_none),
      ),
    );
  }
}
