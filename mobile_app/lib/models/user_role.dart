/// Roles allowed to use the app.
///
/// [value] must match `users/{uid}.role` exactly (lowercase), because the
/// Firestore rules compare the stored string as-is.
enum UserRole {
  admin('admin', 'Administrator'),
  nurse('nurse', 'Nurse');

  const UserRole(this.value, this.label);

  final String value;
  final String label;

  /// Returns the matching role, or null for anything that is not exactly
  /// `admin` or `nurse` (missing, empty, wrong case, unknown role, wrong type).
  static UserRole? fromValue(Object? raw) {
    for (final role in UserRole.values) {
      if (raw == role.value) return role;
    }

    return null;
  }
}

/// Reads the role from the data of a `users/{uid}` document.
///
/// Returns null when the document is missing or its role is not valid.
UserRole? roleFromUserData(Map<String, dynamic>? data) {
  if (data == null) return null;

  return UserRole.fromValue(data['role']);
}
