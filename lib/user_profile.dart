import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UsernameTakenException implements Exception {
  const UsernameTakenException();
}

class InvalidUsernameException implements Exception {
  const InvalidUsernameException();
}

class ProfileNotFoundException implements Exception {
  const ProfileNotFoundException();
}

class UsernameCooldownException implements Exception {
  final DateTime nextAllowedAt;

  const UsernameCooldownException(this.nextAllowedAt);
}

/// Profile stored at users/{uid}.
/// Passwords are never stored here.
class UserProfile {
  final String uid;
  final String fullName;
  final String username;
  final String gender;
  final String email;
  final DateTime? birthday;
  final String role;

  const UserProfile({
    required this.uid,
    required this.fullName,
    required this.username,
    required this.gender,
    required this.email,
    required this.birthday,
    required this.role,
  });

  factory UserProfile.fromMap(
      String uid,
      Map<String, dynamic> data,
      ) {
    final birthday = data['birthday'];

    return UserProfile(
      uid: uid,
      fullName: (data['fullName'] ?? '').toString(),
      username: (data['username'] ?? '').toString(),
      gender: (data['gender'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      birthday: birthday is Timestamp
          ? birthday.toDate().toUtc()
          : null,
      role: (data['role'] ?? 'user').toString(),
    );
  }

  bool get isStaff => role == 'staff' || role == 'admin';

  String get firstName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.first;
  }
}

class UserService {
  static final FirebaseFirestore _db =
      FirebaseFirestore.instance;

  static DocumentReference<Map<String, dynamic>> _userDoc(
      String uid,
      ) {
    return _db.collection('users').doc(uid);
  }

  /// Live profile updates.
  static Stream<UserProfile?> watch(String uid) {
    return _userDoc(uid).snapshots().map((snap) {
      final data = snap.data();

      if (!snap.exists || data == null) {
        return null;
      }

      return UserProfile.fromMap(uid, data);
    });
  }

  static Future<bool> isStaff(String uid) async {
    try {
      final snap = await _userDoc(uid).get();
      final data = snap.data();

      if (data == null) return false;

      return UserProfile.fromMap(uid, data).isStaff;
    } catch (_) {
      return false;
    }
  }

  /// Creates the profile and reserves the username.
  static Future<void> createProfile({
    required User user,
    required String fullName,
    required String username,
    required DateTime birthday,
    required String gender,
  }) async {
    final cleanName = fullName.trim();
    final cleanUsername = username.trim();
    final normalizedUsername = cleanUsername.toLowerCase();

    if (cleanName.isEmpty ||
        !RegExp(r'^[a-zA-Z0-9._]{3,20}$')
            .hasMatch(cleanUsername)) {
      throw const InvalidUsernameException();
    }

    final usernameRef =
    _db.collection('usernames').doc(normalizedUsername);

    final userRef = _userDoc(user.uid);

    await _db.runTransaction((tx) async {
      final existing = await tx.get(usernameRef);

      if (existing.exists) {
        throw const UsernameTakenException();
      }

      tx.set(usernameRef, {
        'uid': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.set(userRef, {
        'uid': user.uid,
        'fullName': cleanName,
        'username': cleanUsername,
        'birthday': Timestamp.fromDate(
          DateTime.utc(
            birthday.year,
            birthday.month,
            birthday.day,
          ),
        ),
        'gender': gender,
        'email': user.email,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Updates full name and/or username.
  ///
  /// Username changes are limited to once every 14 days.
  /// Successful changes are recorded in profile_history.
  static Future<void> updateProfile({
    required String uid,
    required String fullName,
    required String username,
  }) async {
    final cleanName = fullName.trim();
    final cleanUsername = username.trim();
    final normalizedUsername = cleanUsername.toLowerCase();

    if (cleanName.isEmpty) {
      throw ArgumentError('Full name cannot be empty.');
    }

    if (!RegExp(r'^[a-zA-Z0-9._]{3,20}$')
        .hasMatch(cleanUsername)) {
      throw const InvalidUsernameException();
    }

    final userRef = _userDoc(uid);

    await _db.runTransaction((tx) async {
      // Read the existing profile first.
      final profileSnap = await tx.get(userRef);

      if (!profileSnap.exists || profileSnap.data() == null) {
        throw const ProfileNotFoundException();
      }

      final data = profileSnap.data()!;

      final oldName = (data['fullName'] ?? '').toString();
      final oldUsername = (data['username'] ?? '').toString();
      final oldNormalizedUsername = oldUsername.toLowerCase();

      final nameChanged = cleanName != oldName;
      final usernameChanged =
          normalizedUsername != oldNormalizedUsername;
      final usernameDisplayChanged =
          cleanUsername != oldUsername;

      if (!nameChanged && !usernameDisplayChanged) {
        return;
      }

      final oldUsernameRef =
      _db.collection('usernames').doc(oldNormalizedUsername);

      final newUsernameRef =
      _db.collection('usernames').doc(normalizedUsername);

      // Read username documents before making any writes.
      DocumentSnapshot<Map<String, dynamic>>? newUsernameSnap;
      DocumentSnapshot<Map<String, dynamic>>? oldUsernameSnap;

      if (usernameChanged) {
        newUsernameSnap = await tx.get(newUsernameRef);
        oldUsernameSnap = await tx.get(oldUsernameRef);
      }

      // Enforce the 14-day cooldown for actual username changes.
      if (usernameChanged) {
        final lastChanged = data['usernameChangedAt'];

        if (lastChanged is Timestamp) {
          final nextAllowedAt = lastChanged
              .toDate()
              .add(const Duration(days: 14));

          if (DateTime.now().isBefore(nextAllowedAt)) {
            throw UsernameCooldownException(nextAllowedAt);
          }
        }

        if (newUsernameSnap!.exists) {
          final reservedUid =
          newUsernameSnap.data()?['uid']?.toString();

          if (reservedUid != uid) {
            throw const UsernameTakenException();
          }
        }
      }

      // All reads are complete. Begin writes.
      if (usernameChanged) {
        // Release the previous username only if it belongs
        // to this account.
        if (oldUsernameSnap!.exists &&
            oldUsernameSnap.data()?['uid']?.toString() == uid) {
          tx.delete(oldUsernameRef);
        }

        tx.set(newUsernameRef, {
          'uid': uid,
          'createdAt': FieldValue.serverTimestamp(),
        });

        tx.update(userRef, {
          'username': cleanUsername,
          'usernameChangedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final historyRef =
        userRef.collection('profile_history').doc();

        tx.set(historyRef, {
          'field': 'Username',
          'oldValue': oldUsername,
          'newValue': cleanUsername,
          'changedAt': FieldValue.serverTimestamp(),
        });
      } else if (usernameDisplayChanged) {
        // Only the letter casing changed, not the actual
        // case-insensitive username.
        tx.update(userRef, {
          'username': cleanUsername,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final historyRef =
        userRef.collection('profile_history').doc();

        tx.set(historyRef, {
          'field': 'Username',
          'oldValue': oldUsername,
          'newValue': cleanUsername,
          'changedAt': FieldValue.serverTimestamp(),
        });
      }

      if (nameChanged) {
        tx.update(userRef, {
          'fullName': cleanName,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        final historyRef =
        userRef.collection('profile_history').doc();

        tx.set(historyRef, {
          'field': 'Full Name',
          'oldValue': oldName,
          'newValue': cleanName,
          'changedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }
}
