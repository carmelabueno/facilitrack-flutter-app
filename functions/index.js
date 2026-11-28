// Trusted backend for FaciliTrack notifications.
//
// When facility staff change a report's status, this function writes an
// in-app notification for the report's owner using the Admin SDK (which
// bypasses Firestore rules). Clients cannot create these notifications, so
// users cannot forge them.
//
// Deploy:  firebase deploy --only functions   (requires the Blaze plan)

const { onDocumentUpdated } = require('firebase-functions/v2/firestore');
const admin = require('firebase-admin');

admin.initializeApp();

const STATUS_NOTICES = {
  'Pending': {
    type: 'status_pending',
    title: 'Report Back to Pending',
    message: (t) => `Your report "${t}" is pending review again.`,
  },
  'In Progress': {
    type: 'status_in_progress',
    title: 'Report In Progress',
    message: (t) => `Good news! Your report "${t}" is now being worked on.`,
  },
  'Needs Info': {
    type: 'info_requested',
    title: 'More Information Needed',
    message: (t) =>
      `Facility staff need more details about your report "${t}".`,
  },
  'Resolved': {
    type: 'status_resolved',
    title: 'Report Resolved',
    message: (t) => `Your report "${t}" has been resolved. Thank you!`,
  },
};

exports.onReportStatusChange = onDocumentUpdated(
  'defect_reports/{reportId}',
  async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();

    if (!before || !after) return;
    if (before.status === after.status) return; // not a status transition
    if (!after.reportedBy) return;

    const notice = STATUS_NOTICES[after.status];
    if (!notice) return;

    const title = after.title || 'your report';

    // event.id is unique per change and identical on retries, so a retried
    // delivery overwrites the same document instead of duplicating it.
    await admin
      .firestore()
      .collection('notifications')
      .doc(event.id)
      .set({
        userId: after.reportedBy,
        reportId: event.params.reportId,
        title: notice.title,
        message: notice.message(title),
        type: notice.type,
        isRead: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
  }
);
