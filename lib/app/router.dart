import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../core/models/app_user.dart';
import '../core/widgets/status_badge.dart';
import '../features/auth/auth_service.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/customer/basket/basket_screen.dart';
import '../features/customer/catalog/catalog_screen.dart';
import '../features/customer/catalog/product_details_screen.dart';
import '../features/customer/customer_shell.dart';
import '../features/customer/requests/requests_screen.dart';
import '../features/customer/services/service_request_screen.dart';
import '../features/customer/units/my_units_screen.dart';
import '../features/owner/dashboard/dashboard_screen.dart';
import '../features/owner/inventory/inventory_product_screen.dart';
import '../features/owner/inventory/owner_inventory_screen.dart';
import '../features/owner/inventory/product_form_screen.dart';
import '../features/owner/jobs/job_detail_screen.dart';
import '../features/owner/jobs/owner_jobs_screen.dart';
import '../features/owner/owner_shell.dart';
import '../features/owner/quotes/owner_quotes_screen.dart';
import '../features/owner/quotes/quote_review_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/customer/requests/order_tracking_screen.dart';
import '../features/units/scan_unit_screen.dart';
import '../features/units/unit_history_screen.dart';
import '../features/owner/jobs/complete_job_screen.dart';
import '../features/owner/reports/reports_screen.dart';

/// Every page of the app and its address.
/// The router listens to [auth]: when someone signs in or out,
/// it re-checks [redirect] and moves them to the right place.
GoRouter createRouter(AuthService auth) {
  // The top-level navigator. Pages opened on it cover the bottom bar
  // (used for Product details).
  final rootKey = GlobalKey<NavigatorState>();

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/login',
    refreshListenable: auth,
    redirect: (context, state) {
      final user = auth.currentUser;
      final location = state.matchedLocation;
      final onAuthPage = location == '/login' || location == '/register';

      // Not signed in: only Login and Register are allowed.
      if (user == null) return onAuthPage ? null : '/login';

      final home =
          user.role == UserRole.customer ? '/catalog' : '/owner/dashboard';

      // Signed in but still on Login/Register: go home.
      if (onAuthPage) return home;

      // Keep each role on its own side of the app.
      final onOwnerPage = location.startsWith('/owner');
      if (user.role == UserRole.customer && onOwnerPage) return home;
      if (user.role.isBusiness && !onOwnerPage) return home;

      return null; // stay where you are
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      // Notifications (Step 17): full screen, over the bottom bar.
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/owner/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      // Sales & reports (Step 26)
      GoRoute(
        path: '/owner/reports',
        builder: (context, state) => const ReportsScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      // ---------- Customer app ----------
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => CustomerShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/catalog',
                builder: (context, state) => const CatalogScreen(),
                routes: [
                  // /catalog/basket  -> the quotation basket
                  GoRoute(
                    path: 'basket',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => const BasketScreen(),
                  ),
                  // /catalog/product/p1  -> details of product p1
                  GoRoute(
                    path: 'product/:id',
                    parentNavigatorKey: rootKey, // full screen, no bottom bar
                    builder: (context, state) => ProductDetailsScreen(
                      productId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/my-units',
                builder: (context, state) => const MyUnitsScreen(),
                routes: [
                  // Unit history (Step 21), full screen
                  GoRoute(
                    path: 'unit/:serial',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => UnitHistoryScreen(
                      serial: state.pathParameters['serial']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          _page('/services', const ServiceRequestScreen()),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/requests',
                // /requests?tab=quotations opens the Quotations tab
                builder: (context, state) => RequestsScreen(
                  initialTab: state.uri.queryParameters['tab'] == 'quotations'
                      ? RequestsTab.quotations
                      : RequestsTab.services,
                ),
                routes: [
                  // Order tracking (Step 20), full screen
                  GoRoute(
                    path: 'order/:id',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => OrderTrackingScreen(
                      quoteId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          _page('/profile', const ProfileScreen()),
        ],
      ),

      // ---------- Owner & staff app ----------
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => OwnerShell(shell: shell),
        branches: [
          _page('/owner/dashboard', const DashboardScreen()),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/jobs',
                // /owner/jobs?filter=overdue opens with the Overdue chip on
                builder: (context, state) => OwnerJobsScreen(
                  initialFilter: state.uri.queryParameters['filter'] == 'overdue'
                      ? AppStatus.overdue
                      : null,
                ),
                routes: [
                  // /owner/jobs/SR-2001 -> that job's details
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => JobDetailScreen(
                      jobId: state.pathParameters['id']!,
                    ),
                    routes: [
                      // /owner/jobs/SR-2001/complete (Step 22)
                      GoRoute(
                        path: 'complete',
                        parentNavigatorKey: rootKey,
                        builder: (context, state) => CompleteJobScreen(
                          jobId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/inventory',
                // ?filter=low-stock or ?filter=defects (from the dashboard)
                builder: (context, state) {
                  final f = state.uri.queryParameters['filter'];
                  return OwnerInventoryScreen(
                    initialFilter: f == 'low-stock'
                        ? InventoryFilter.lowStock
                        : f == 'defects'
                            ? InventoryFilter.defects
                            : InventoryFilter.all,
                  );
                },
                routes: [
                  // /owner/inventory/scan -> QR scanner (Step 24)
                  GoRoute(
                    path: 'scan',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => const ScanUnitScreen(),
                  ),
                  // /owner/inventory/unit/EXT-P1-0001 -> Unit history (Step 21)
                  GoRoute(
                    path: 'unit/:serial',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => UnitHistoryScreen(
                      serial: state.pathParameters['serial']!,
                    ),
                  ),
                  // /owner/inventory/new -> Add product form
                  // (listed before ':id' so "new" is not read as an id)
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => const ProductFormScreen(),
                  ),
                  // /owner/inventory/p1 -> that product's stock + serials
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => InventoryProductScreen(
                      productId: state.pathParameters['id']!,
                    ),
                    routes: [
                      // /owner/inventory/p1/edit -> Edit product form
                      GoRoute(
                        path: 'edit',
                        parentNavigatorKey: rootKey,
                        builder: (context, state) => ProductFormScreen(
                          productId: state.pathParameters['id']!,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/owner/quotes',
                builder: (context, state) => const OwnerQuotesScreen(),
                routes: [
                  // /owner/quotes/QT-1001 -> price that quotation
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) => QuoteReviewScreen(
                      quoteId: state.pathParameters['id']!,
                    ),
                  ),
                ],
              ),
            ],
          ),
          _page('/owner/more', const ProfileScreen()),
        ],
      ),
    ],
  );
}

/// A tab that shows [screen].
StatefulShellBranch _page(String path, Widget screen) {
  return StatefulShellBranch(
    routes: [
      GoRoute(path: path, builder: (context, state) => screen),
    ],
  );
}
