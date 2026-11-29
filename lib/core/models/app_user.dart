/// The three kinds of users in FireSafe.
enum UserRole {
  customer('Customer'),
  owner('Owner'),
  staff('Staff');

  const UserRole(this.label);

  final String label;

  /// Owner and staff use the business side of the app.
  bool get isBusiness => this != UserRole.customer;
}

/// One signed-in person.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final UserRole role;

  /// "Juan Dela Cruz" -> "JD" (for the round avatar).
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    final first = parts.first[0];
    final last = parts.length > 1 ? parts.last[0] : '';
    return (first + last).toUpperCase();
  }
}
