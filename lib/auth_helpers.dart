
import 'package:firebase_auth/firebase_auth.dart';

/// Tracks which portal the user is trying to access.
class AuthPortalSession {
  static const String student = 'student';
  static const String admin = 'admin';

  static String? requestedPortal;
}

/// Friendly message for a FirebaseAuthException.
String authErrorMessage(FirebaseAuthException e) {
  switch (e.code) {
    case 'invalid-credential':
    case 'wrong-password':
    case 'user-not-found':
      return 'Incorrect email or password.';
    case 'invalid-email':
      return 'Please enter a valid email.';
    case 'email-already-in-use':
      return 'This email is already registered.';
    case 'weak-password':
      return 'Password is too weak. Use at least 8 characters.';
    case 'user-disabled':
      return 'This account has been disabled. Please contact the school.';
    case 'too-many-requests':
      return 'Too many attempts. Please wait a moment and try again.';
    case 'network-request-failed':
      return 'Please check your internet connection.';
    case 'operation-not-allowed':
      return 'Email/password sign-in is not enabled for this app.';
    default:
      return 'Something went wrong. Please try again.';
  }
}