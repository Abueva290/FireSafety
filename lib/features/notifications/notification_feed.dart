import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/models/app_user.dart';
import '../../core/models/product.dart';
import '../../core/models/quotation.dart';
import '../../core/models/service_job.dart';
import '../../core/models/stock_unit.dart';
import '../../core/utils/date_format.dart';
import '../../core/utils/plural.dart';
import '../../core/data/quotation_repository.dart';

/// What a notification is about (sets its icon and color).
enum NoticeKind {
  quote(Icons.request_quote_outlined, AppColors.scheduledFg, AppColors.scheduledBg),
  order(Icons.local_shipping_outlined, AppColors.doneFg, AppColors.doneBg),
  service(Icons.build_outlined, AppColors.progressFg, AppColors.progressBg),
  reminder(Icons.fire_extinguisher, AppColors.red, AppColors.redTint),
  alert(Icons.warning_amber_rounded, AppColors.overdueFg, AppColors.overdueBg);

  const NoticeKind(this.icon, this.foreground, this.background);

  final IconData icon;
  final Color foreground;
  final Color background;
}

/// One notification.
class Notice {
  const Notice({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.time,
    required this.route,
  });

  final String id; // unique, e.g. "quoted-QT-1001"
  final NoticeKind kind;
  final String title;
  final String body;
  final DateTime time; // when it happened (newest first)
  final String route; // where tapping it goes

  bool isUnread(DateTime? seenAt) => seenAt == null || time.isAfter(seenAt);
}

/// Notifications are not stored separately: they are worked out from the
/// quotations, service jobs and units that are already in Firestore.
/// So they always match what really happened.
List<Notice> buildNotices({
  required AppUser user,
  required List<Quotation> quotes,
  required List<ServiceJob> jobs,
  required List<StockUnit> myUnits,
  required Product? Function(String id) findProduct,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final list = switch (user.role) {
    UserRole.customer =>
      _customer(user, quotes, jobs, myUnits, findProduct, today),
    UserRole.owner => _owner(quotes, jobs, today),
    UserRole.staff => _staff(user, jobs, today),
  };
  // Nothing from the future, newest first.
  return list.where((n) => !n.time.isAfter(today)).toList()
    ..sort((a, b) => b.time.compareTo(a.time));
}

// ---------------------------------------------------------------- customer

List<Notice> _customer(
  AppUser user,
  List<Quotation> quotes,
  List<ServiceJob> jobs,
  List<StockUnit> myUnits,
  Product? Function(String id) findProduct,
  DateTime now,
) {
  final list = <Notice>[];

  for (final q in quotes.where((q) => q.customerId == user.id)) {
    final total = q.total;
    if (q.respondedAt != null && q.status != QuoteStatus.declined) {
      list.add(q.isOrder
          ? Notice(
              id: 'confirmed-${q.id}',
              kind: NoticeKind.order,
              title: 'Order confirmed',
              body: '${q.id} is confirmed and being prepared'
                  '${total == null ? '' : ' (${formatPeso(total)})'}.',
              time: q.respondedAt!,
              route: '/requests/order/${q.id}',
            )
          : Notice(
              id: 'quoted-${q.id}',
              kind: NoticeKind.quote,
              title: 'Your quotation is ready',
              body: '${q.id}: the shop sent a price'
                  '${total == null ? '' : ' of ${formatPeso(total)}'}. '
                  'Tap to review and accept it.',
              time: q.respondedAt!,
              route: '/requests?tab=quotations',
            ));
    }
    // (A request the customer cancelled themselves needs no notice.)
    if (q.status == QuoteStatus.declined &&
        q.respondedAt != null &&
        q.ownerMessage != QuotationRepository.cancelledNote) {
      list.add(Notice(
        id: 'declined-${q.id}',
        kind: NoticeKind.alert,
        title: '${q.kind.label} declined',
        body: '${q.id} was declined.'
            '${q.ownerMessage == null ? '' : ' Note: ${q.ownerMessage}'}',
        time: q.respondedAt!,
        route: '/requests?tab=quotations',
      ));
    }
    if (q.deliveredAt != null) {
      list.add(Notice(
        id: 'delivered-${q.id}',
        kind: NoticeKind.order,
        title: 'Order delivered',
        body: '${q.id}: ${countLabel(q.totalUnits, 'unit')} added to My units, '
            'with warranty and refill reminders.',
        time: q.deliveredAt!,
        route: '/requests/order/${q.id}',
      ));
    }
  }

  for (final j in jobs.where((j) => j.customerId == user.id)) {
    final scheduled = j.history[JobStatus.scheduled];
    if (scheduled != null) {
      final who = j.assignedTo == null ? '' : ' Technician: ${j.assignedTo}.';
      final when = j.targetCompletion == null
          ? ''
          : ' Target: ${formatDateTime(j.targetCompletion!)}.';
      list.add(Notice(
        id: 'scheduled-${j.id}',
        kind: NoticeKind.service,
        title: '${j.type.label} scheduled',
        body: '${j.id} is scheduled.$who$when',
        time: scheduled,
        route: '/requests',
      ));
    }
    final started = j.history[JobStatus.inProgress];
    if (started != null) {
      list.add(Notice(
        id: 'started-${j.id}',
        kind: NoticeKind.service,
        title: 'Technician is working on it',
        body: '${j.id} (${j.type.label}) is now in progress.',
        time: started,
        route: '/requests',
      ));
    }
    final done = j.history[JobStatus.completed];
    if (done != null) {
      list.add(Notice(
        id: 'completed-${j.id}',
        kind: NoticeKind.order,
        title: '${j.type.label} completed',
        body: '${j.id} is done. Thank you for choosing '
            'Marcus Fire Protection Trading.',
        time: done,
        route: '/requests',
      ));
    }
  }

  // Refill / test reminders: from 30 days before the due date.
  for (final u in myUnits) {
    final due = u.nextServiceDue;
    if (due == null) continue;
    final days = daysUntil(due, now: now);
    if (days > 30) continue;
    final product = findProduct(u.productId);
    final service = product?.category.serviceName ?? 'Service';
    final when = days < 0
        ? '${-days} days overdue'
        : days == 0
            ? 'due today'
            : 'due in $days days';
    final remindFrom = due.subtract(const Duration(days: 30));
    list.add(Notice(
      id: 'due-${u.serial}',
      kind: days < 0 ? NoticeKind.alert : NoticeKind.reminder,
      title: days < 0 ? '$service overdue' : '$service due soon',
      body: '${product?.name ?? 'Unit'} (${u.serial}) is $when '
          '(${formatDate(due)}). Tap to book it.',
      time: remindFrom.isAfter(now) ? now : remindFrom,
      route: '/my-units',
    ));
  }
  return list;
}

// ---------------------------------------------------------------- owner

List<Notice> _owner(
  List<Quotation> quotes,
  List<ServiceJob> jobs,
  DateTime now,
) {
  final list = <Notice>[];

  for (final q in quotes) {
    if (q.status == QuoteStatus.pending) {
      list.add(Notice(
        id: 'new-${q.id}',
        kind: q.isOrder ? NoticeKind.order : NoticeKind.quote,
        title: q.isOrder ? 'New order' : 'New quotation request',
        body: q.isOrder
            ? '${q.customerName} ordered '
                '${countLabel(q.totalUnits, 'unit')}'
                '${q.total == null ? '' : ' (${formatPeso(q.total!)})'}. '
                'Confirm it.'
            : '${q.customerName} asked for prices: '
                '${countLabel(q.items.length, 'product')}, '
                '${countLabel(q.totalUnits, 'unit')}.',
        time: q.createdAt,
        route: '/owner/quotes/${q.id}',
      ));
    }
    // (An order is "accepted" by the owner, so it needs no notice.)
    if (q.acceptedAt != null && !q.isOrder) {
      list.add(Notice(
        id: 'accepted-${q.id}',
        kind: NoticeKind.order,
        title: 'Quotation accepted',
        body: '${q.customerName} accepted ${q.id}. '
            'Prepare the order and mark it as delivered.',
        time: q.acceptedAt!,
        route: '/owner/quotes/${q.id}',
      ));
    }
  }

  for (final j in jobs) {
    list.add(Notice(
      id: 'request-${j.id}',
      kind: NoticeKind.service,
      title: 'New service request',
      body: '${j.contactName}: ${j.type.label} for '
          '${countLabel(j.units, 'unit')} on ${formatDate(j.preferredDate)}.',
      time: j.createdAt,
      route: '/owner/jobs/${j.id}',
    ));
    if (j.ratedAt != null) list.add(_rated(j));
    final cancelled = j.history[JobStatus.cancelled];
    if (cancelled != null) {
      list.add(Notice(
        id: 'cancelled-${j.id}',
        kind: NoticeKind.alert,
        title: 'Service request cancelled',
        body: '${j.contactName} cancelled ${j.id} (${j.type.label}).',
        time: cancelled,
        route: '/owner/jobs/${j.id}',
      ));
    }
    if (j.isOverdue) list.add(_overdue(j));
  }
  return list;
}

// ---------------------------------------------------------------- staff

List<Notice> _staff(AppUser user, List<ServiceJob> jobs, DateTime now) {
  final list = <Notice>[];
  for (final j in jobs.where((j) => j.assignedTo == user.name)) {
    if (j.ratedAt != null) list.add(_rated(j));
    if (j.assignedAt != null) {
      final when = j.targetCompletion == null
          ? ''
          : ' Finish by ${formatDateTime(j.targetCompletion!)}.';
      list.add(Notice(
        id: 'assigned-${j.id}',
        kind: NoticeKind.service,
        title: 'New job assigned to you',
        body: '${j.id}: ${j.type.label} at ${j.address}.$when',
        time: j.assignedAt!,
        route: '/owner/jobs/${j.id}',
      ));
    }
    if (j.isOverdue) list.add(_overdue(j));
  }
  return list;
}

/// A customer rated a finished job.
Notice _rated(ServiceJob j) => Notice(
      id: 'rated-${j.id}',
      kind: (j.rating ?? 0) <= 2 ? NoticeKind.alert : NoticeKind.order,
      title: 'New rating: ${'★' * (j.rating ?? 0)}${'☆' * (5 - (j.rating ?? 0))}',
      body: '${j.contactName} rated ${j.id} (${j.type.label})'
          '${j.feedback == null ? '.' : ': "${j.feedback}"'}',
      time: j.ratedAt!,
      route: '/owner/jobs/${j.id}',
    );

Notice _overdue(ServiceJob j) => Notice(
      id: 'overdue-${j.id}',
      kind: NoticeKind.alert,
      title: 'Job overdue',
      body: '${j.id} (${j.type.label}) passed its target time'
          '${j.assignedTo == null ? '' : ', assigned to ${j.assignedTo}'}.',
      time: j.targetCompletion!,
      route: '/owner/jobs/${j.id}',
    );
