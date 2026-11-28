
import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static CollectionReference<Map<String, dynamic>> get _userCol =>
      _db.collection('user_notifications');

  static CollectionReference<Map<String, dynamic>> get _adminCol =>
      _db.collection('admin_notifications');

  static CollectionReference<Map<String, dynamic>> _collectionFor({
    bool isAdmin = false,
  }) {
    return isAdmin ? _adminCol : _userCol;
  }

  // Shared fields for all new notifications.
  static Map<String, dynamic> _baseNotification({
    required String userId,
    required String recipientRole,
    required String reportId,
    required String title,
    required String message,
    required String type,
  }) {
    return {
      'userId': userId,
      'recipientRole': recipientRole,
      'reportId': reportId,
      'title': title,
      'message': message,
      'type': type,
      'isRead': false,
      'notificationStatus': 'unread',
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  // DELETE NOTIFICATION
  static Future<void> deleteNotification(
      String notificationId, {
        bool isAdmin = false,
      }) {
    return _collectionFor(isAdmin: isAdmin)
        .doc(notificationId)
        .delete();
  }

  // COUNT UNREAD NOTIFICATIONS
  static Stream<int> unreadCount(
      String uid, {
        bool isAdmin = false,
      }) {
    return _collectionFor(isAdmin: isAdmin)
        .where('userId', isEqualTo: uid)
        .where('recipientRole', isEqualTo: isAdmin ? 'admin' : 'user')
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.size);
  }

  // WATCH CURRENT USER'S OR ADMIN'S NOTIFICATIONS
  static Stream<QuerySnapshot<Map<String, dynamic>>> watchMine(
      String uid, {
        bool isAdmin = false,
      }) {
    return _collectionFor(isAdmin: isAdmin)
        .where('userId', isEqualTo: uid)
        .where('recipientRole', isEqualTo: isAdmin ? 'admin' : 'user')
        .snapshots();
  }

  // MARK ONE NOTIFICATION AS READ
  static Future<void> markRead(
      String notificationId, {
        bool isAdmin = false,
      }) {
    return _collectionFor(isAdmin: isAdmin)
        .doc(notificationId)
        .update({
      'isRead': true,
      'notificationStatus': 'read',
    });
  }

  // MARK ALL NOTIFICATIONS AS READ
  static Future<void> markAllRead(
      Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      ) async {
    final unread = docs
        .where((doc) => doc.data()['isRead'] != true)
        .toList();

    if (unread.isEmpty) return;

    // Firestore batches support up to 500 writes.
    for (var start = 0; start < unread.length; start += 500) {
      final batch = _db.batch();
      final end = (start + 500 < unread.length)
          ? start + 500
          : unread.length;

      for (final doc in unread.sublist(start, end)) {
        batch.update(doc.reference, {
          'isRead': true,
          'notificationStatus': 'read',
        });
      }

      await batch.commit();
    }
  }

  // FIXED ID FOR REPORT SUBMISSION NOTIFICATION
  static String submittedId(String reportId) => '${reportId}_submitted';

  // NOTIFY THE USER WHO SUBMITTED THE REPORT
  static void addSubmittedToBatch(
      WriteBatch batch, {
        required String userId,
        required String reportId,
        required String reportTitle,
      }) {
    batch.set(
      _userCol.doc(submittedId(reportId)),
      _baseNotification(
        userId: userId,
        recipientRole: 'user',
        reportId: reportId,
        title: 'Report Submitted',
        message:
        'Your report "$reportTitle" was submitted and is now pending review.',
        type: 'report_submitted',
      ),
    );
  }

  // NOTIFY THE RECEIVING ADMIN AFTER A REPORT TRANSFER
  static Future<void> createTransferNotification({
    required String receivingAdminUid,
    required String reportId,
    required String reportTitle,
    required String fromDepartment,
    required String toDepartment,
    required String previousCategory,
    required String newCategory,
    required String reason,
  }) async {
    final notificationId =
        '${reportId}_transfer_${DateTime.now().microsecondsSinceEpoch}';

    await _adminCol.doc(notificationId).set({
      ..._baseNotification(
        userId: receivingAdminUid,
        recipientRole: 'admin',
        reportId: reportId,
        title: 'Report Transferred to Your Department',
        message:
        'The report "$reportTitle" has been transferred to $toDepartment.\n\n'
            'Previous department: $fromDepartment\n'
            'Previous category: $previousCategory\n'
            'New category: $newCategory\n'
            'Reason: $reason',
        type: 'report_transferred',
      ),
      'fromDepartment': fromDepartment,
      'toDepartment': toDepartment,
      'previousCategory': previousCategory,
      'newCategory': newCategory,
      'reason': reason,
    });
  }

  // NOTIFY THE REPORT OWNER WHEN THE STATUS CHANGES
  static Future<void> createStatusChangeNotification({
    required String userId,
    required String reportId,
    required String reportTitle,
    required String newStatus,
    String additionalInfoRequested = '',
    String disposition = 'Not Assessed',
    String dispositionReason = '',
  }) async {
    final normalizedStatus = newStatus.trim().toLowerCase();

    late final String type;
    late final String title;
    late String message;

    switch (normalizedStatus) {
      case 'pending':
        type = 'status_pending';
        title = 'Report Status Updated';
        message = 'Your report "$reportTitle" is pending review.';
        break;

      case 'in progress':
        type = 'status_in_progress';
        title = 'Report Status Updated';
        message = 'Your report "$reportTitle" is now in progress.';
        break;

      case 'needs info':
        final request = additionalInfoRequested.trim();

        if (request.isEmpty) {
          throw ArgumentError(
            'Please provide the information requested from the student.',
          );
        }

        type = 'info_requested';
        title = 'Additional Information Requested';
        message =
        'The admin needs more information about "$reportTitle": $request';
        break;

      case 'resolved':
        type = 'status_resolved';
        title = 'Report Status Updated';
        message = 'Your report "$reportTitle" has been resolved.';
        break;

      default:
        throw ArgumentError('Unsupported report status: $newStatus');
    }

    final normalizedDisposition = disposition.trim();
    final normalizedReason = dispositionReason.trim();

    if (normalizedStatus != 'needs info' &&
        normalizedDisposition.isNotEmpty &&
        normalizedDisposition.toLowerCase() != 'not assessed') {
      message += '\n\nAssessment: $normalizedDisposition';

      if (normalizedReason.isNotEmpty) {
        message += '\nReason: $normalizedReason';
      }
    }

    await _userCol.add(
      _baseNotification(
        userId: userId,
        recipientRole: 'user',
        reportId: reportId,
        title: title,
        message: message,
        type: type,
      ),
    );
  }
}