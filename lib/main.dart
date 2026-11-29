import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/data/basket_service.dart';
import 'core/data/inventory_repository.dart';
import 'core/data/product_repository.dart';
import 'core/data/quotation_repository.dart';
import 'core/data/service_job_repository.dart';
import 'core/models/app_user.dart';
import 'features/auth/auth_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  // Firebase must start before the app (login, database).
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform, // from flutterfire configure
  );
  runApp(const FireSafeApp());
}

class FireSafeApp extends StatefulWidget {
  const FireSafeApp({super.key});

  @override
  State<FireSafeApp> createState() => _FireSafeAppState();
}

class _FireSafeAppState extends State<FireSafeApp> {
  // Created once and shared with the whole app.
  final AuthService _auth = AuthService();
  late final GoRouter _router = createRouter(_auth);

  // All data is saved in Cloud Firestore (Step 15C).
  // Inventory needs the product list (to keep stock numbers in step).
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  late final ProductRepository _products = ProductRepository(db: _db);
  late final InventoryRepository _inventory =
      InventoryRepository(_products, db: _db);
  late final QuotationRepository _quotes = QuotationRepository(db: _db);
  late final ServiceJobRepository _jobs = ServiceJobRepository(db: _db);

  String? _connectedUserId; // whose data is loaded right now

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onUserChanged);
    _onUserChanged();
  }

  /// On sign-in: load that user's data. On sign-out: clear it.
  void _onUserChanged() {
    final AppUser? user = _auth.currentUser;
    if (user?.id == _connectedUserId) return;
    _connectedUserId = user?.id;
    _products.connect(user);
    _inventory.connect(user);
    _quotes.connect(user);
    _jobs.connect(user);
  }

  @override
  void dispose() {
    _auth.removeListener(_onUserChanged);
    _router.dispose();
    _auth.dispose();
    _inventory.dispose();
    _products.dispose();
    _quotes.dispose();
    _jobs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Provider makes these available to every screen:
    // context.read<AuthService>() / context.watch<ProductRepository>()
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthService>.value(value: _auth),
        ChangeNotifierProvider<ProductRepository>.value(value: _products),
        ChangeNotifierProvider<InventoryRepository>.value(value: _inventory),
        ChangeNotifierProvider(create: (_) => BasketService()),
        ChangeNotifierProvider<QuotationRepository>.value(value: _quotes),
        ChangeNotifierProvider<ServiceJobRepository>.value(value: _jobs),
      ],
      child: MaterialApp.router(
        title: 'FireSafe',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        routerConfig: _router,
      ),
    );
  }
}
