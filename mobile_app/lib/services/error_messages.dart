import 'package:firebase_core/firebase_core.dart';

/// Message shown when the account role could not be read.
String roleErrorMessage(Object? error) {
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return 'We could not verify your account role. '
            'Contact an administrator.';
      case 'unavailable':
        return 'Network error. Check your connection and try again.';
    }
  }

  return 'Could not verify your account. Please try again.';
}

/// Message shown when changing a bed status fails.
String bedErrorMessage(Object? error) {
  if (error is FirebaseException) {
    switch (error.code) {
      case 'permission-denied':
        return 'Your role does not allow this action. '
            'Contact an administrator if this is a mistake.';
      case 'unauthenticated':
        return 'Your session has expired. Please sign in again.';
      case 'unavailable':
        return 'Network error. Please try again.';
    }
  }

  return 'Could not update the bed. Please try again.';
}
