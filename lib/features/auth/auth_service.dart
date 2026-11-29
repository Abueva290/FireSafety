import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../core/models/app_user.dart';

/// Keeps track of who is signed in — now with real Firebase accounts.
///
/// - Firebase Authentication checks the email + password.
/// - Firestore keeps each person's profile in  users/{uid}
///   (name, email, phone, role).
///
/// The screens use it exactly like before: signIn, register, signOut,
/// currentUser, staffMembers.
class AuthService extends ChangeNotifier {
  AuthService() {
    // Fires on app start (restores a saved login), on sign-in and sign-out.
    _subscription = _auth.authStateChanges().listen(_onAuthChanged);
  }

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final CollectionReference<Map<String, dynamic>> _users =
      FirebaseFirestore.instance.collection('users');
  StreamSubscription<User?>? _subscription;

  AppUser? _currentUser;
  bool _ready = false;
  List<AppUser> _staff = [];
  _PendingProfile? _pending; // name + phone typed on the Register screen

  DateTime? _notificationsSeenAt;

  AppUser? get currentUser => _currentUser;

  /// When this user last tapped "Mark all read" (saved in users/{uid}).
  /// Notifications newer than this are shown as unread.
  DateTime? get notificationsSeenAt => _notificationsSeenAt;

  /// Edit profile: saves a new name and contact number in users/{uid}.
  /// Returns null when saved, or an error message.
  Future<String?> updateProfile({
    required String name,
    required String phone,
  }) async {
    final user = _currentUser;
    if (user == null) return 'Please sign in again.';
    try {
      await _users.doc(user.id).update({
        'name': name.trim(),
        'phone': phone.trim(),
      });
      await _auth.currentUser?.updateDisplayName(name.trim());
      _currentUser = AppUser(
        id: user.id,
        name: name.trim(),
        email: user.email,
        phone: phone.trim(),
        role: user.role,
      );
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('Could not update profile: $e');
      return 'Could not save. Please check your internet and try again.';
    }
  }

  /// "Mark all read" on the Notifications page.
  Future<void> markNotificationsSeen() async {
    final user = _currentUser;
    if (user == null) return;
    _notificationsSeenAt = DateTime.now();
    notifyListeners();
    try {
      await _users.doc(user.id).update({
        'notificationsSeenAt': Timestamp.fromDate(_notificationsSeenAt!),
      });
    } catch (e) {
      debugPrint('Could not save notificationsSeenAt: $e');
    }
  }
  bool get isSignedIn => _currentUser != null;

  /// False only for a moment at app start, while Firebase restores the login.
  bool get ready => _ready;

  /// Everyone the owner can assign a job to (loaded when the owner signs in).
  List<AppUser> get staffMembers => List.unmodifiable(_staff);

  /// Accounts that get a business role the first time they sign in.
  /// Create these 3 in Firebase Console → Authentication → Add user.
  /// Everyone else who registers in the app is a customer.
  static const Map<String, UserRole> businessAccounts = {
    'owner@firesafe.test': UserRole.owner,
    'staff@firesafe.test': UserRole.staff,
    'staff2@firesafe.test': UserRole.staff,
  };

  // ======================= Actions =======================

  /// Returns null when sign-in works, or an error message to show.
  Future<String?> signIn(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await _onAuthChanged(result.user); // load the profile before returning
      return null;
    } on FirebaseAuthException catch (e) {
      return _friendlyError(e);
    } catch (_) {
      return 'Something went wrong. Please try again.';
    }
  }

  /// New sign-ups are always customers.
  Future<String?> register({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    _pending = _PendingProfile(name.trim(), phone.trim());
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await result.user?.updateDisplayName(name.trim());
      await _onAuthChanged(result.user);
      return null;
    } on FirebaseAuthException catch (e) {
      return _friendlyError(e);
    } catch (_) {
      return 'Something went wrong. Please try again.';
    } finally {
      _pending = null;
    }
  }

  /// Sends a "reset your password" email.
  Future<String?> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      return _friendlyError(e);
    }
  }

  Future<void> signOut() => _auth.signOut(); // the listener clears the user

  // ======================= Profile loading =======================

  Future<void> _onAuthChanged(User? user) async {
    if (user == null) {
      _currentUser = null;
      _notificationsSeenAt = null;
      _staff = [];
    } else if (_currentUser?.id != user.uid) {
      try {
        _currentUser = await _loadOrCreateProfile(user);
        _staff = _currentUser!.role == UserRole.owner ? await _loadStaff() : [];
      } catch (e) {
        debugPrint('Could not load profile: $e');
        _currentUser = null;
      }
    }
    _ready = true;
    notifyListeners(); // the router moves to the right home screen
  }

  /// Reads users/{uid}. The first time, it creates the profile.
  Future<AppUser> _loadOrCreateProfile(User user) async {
    final doc = _users.doc(user.uid);
    final snapshot = await doc.get();
    if (snapshot.exists) {
      final data = snapshot.data()!;
      final seen = data['notificationsSeenAt'];
      _notificationsSeenAt = seen is Timestamp ? seen.toDate() : null;
      return _fromData(user.uid, data);
    }
    _notificationsSeenAt = null;

    final email = (user.email ?? '').toLowerCase();
    final data = <String, dynamic>{
      'name': _pending?.name ?? user.displayName ?? email.split('@').first,
      'email': email,
      'phone': _pending?.phone ?? '',
      'role': (businessAccounts[email] ?? UserRole.customer).name,
      'createdAt': FieldValue.serverTimestamp(),
    };
    await doc.set(data);
    return _fromData(user.uid, data);
  }

  Future<List<AppUser>> _loadStaff() async {
    final result = await _users.where('role', isEqualTo: UserRole.staff.name).get();
    return [for (final d in result.docs) _fromData(d.id, d.data())];
  }

  AppUser _fromData(String uid, Map<String, dynamic> data) {
    UserRole role;
    try {
      role = UserRole.values.byName(data['role'] as String? ?? 'customer');
    } catch (_) {
      role = UserRole.customer;
    }
    return AppUser(
      id: uid,
      name: data['name'] as String? ?? '',
      email: data['email'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      role: role,
    );
  }

  /// Firebase error codes -> plain messages for the user.
  String _friendlyError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'That email address is not valid.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password.';
      case 'email-already-in-use':
        return 'An account with this email already exists.';
      case 'weak-password':
        return 'That password is too weak. Use at least 8 characters.';
      case 'too-many-requests':
        return 'Too many tries. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'No internet connection. Please check and try again.';
      default:
        return e.message ?? 'Sign-in failed. Please try again.';
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

class _PendingProfile {
  const _PendingProfile(this.name, this.phone);

  final String name;
  final String phone;
}
