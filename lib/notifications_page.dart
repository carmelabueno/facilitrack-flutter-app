import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'legacy_notifications_page.dart';
import 'notification_service.dart';
import 'edit_report_page.dart';
import 'ui_kit.dart';

class NotificationBell extends StatefulWidget {
  final String role;

  const NotificationBell({
    super.key,
    this.role = 'user',
  });

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  Stream<int>? _unreadStream;

  @override
  void initState() {
    super.initState();

    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid != null) {
      final role = widget.role.toLowerCase().trim();
      final isAdmin = role == 'technical_admin' ||
          role == 'facilities_admin';

      _unreadStream = NotificationService.unreadCount(
        uid,
        isAdmin: isAdmin,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = _unreadStream;

    if (stream == null) {
      return const IconButton(
        onPressed: null,
        icon: Icon(
          Icons.notifications_none,
          color: AppColors.darkGreen,
        ),
      );
    }

    return StreamBuilder<int>(
      stream: stream,
      builder: (context, snapshot) {
        final unreadCount = snapshot.data ?? 0;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              tooltip: 'Notifications',
              icon: const Icon(
                Icons.notifications_outlined,
                color: AppColors.darkGreen,
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => NotificationsPage(
                      role: widget.role,
                    ),
                  ),
                );
              },
            ),
            if (unreadCount > 0)
              Positioned(
                right: 5,
                top: 4,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.gold,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.darkGreen,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class NotificationsPage extends StatefulWidget {
  final String role;

  const NotificationsPage({
    super.key,
    this.role = 'user',
  });

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  static const Color darkGreen = AppColors.darkGreen;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  bool get _isAdmin {
    final role = widget.role.toLowerCase().trim();

    return role == 'technical_admin' ||
        role == 'facilities_admin';
  }

  List<String> get _notificationTabs => _isAdmin
      ? ['All', 'New Reports', 'Transfers']
      : ['All', 'Pending', 'In Progress', 'Needs Info', 'Resolved'];

  Stream<QuerySnapshot<Map<String, dynamic>>>? _notificationsStream;

  final Set<String> _cleanupAttempted = <String>{};

  bool _isCleaningUp = false;
  int _selectedTab = 0;

  bool _matchesTab(Map<String, dynamic> data, int index) {
    final type = (data['type'] ?? '').toString().trim();

    if (index == 0) return true;

    if (_isAdmin) {
      if (index == 1) return type == 'report_submitted';
      if (index == 2) return type == 'report_transferred';
      return false;
    }

    if (index == 1) {
      return type == 'status_pending' ||
          type == 'report_submitted';
    }

    if (index == 2) return type == 'status_in_progress';
    if (index == 3) return type == 'info_requested';
    if (index == 4) return type == 'status_resolved';

    return false;
  }

  String get _emptyTitle {
    if (_selectedTab == 0) return 'No notifications yet';

    if (_isAdmin) {
      switch (_selectedTab) {
        case 1:
          return 'No new reports';
        case 2:
          return 'No transferred reports';
      }
    } else {
      switch (_selectedTab) {
        case 1:
          return 'No pending updates';
        case 2:
          return 'No in-progress updates';
        case 3:
          return 'No information requests';
        case 4:
          return 'No resolved updates';
      }
    }

    return 'No notifications yet';
  }

  String get _emptyDescription {
    if (_selectedTab == 0) {
      return _isAdmin
          ? 'New reports and transfers will appear here.'
          : 'Updates about your submitted reports will appear here.';
    }

    if (_isAdmin) {
      switch (_selectedTab) {
        case 1:
          return 'Newly submitted reports will appear here.';
        case 2:
          return 'Reports transferred to your department will appear here.';
      }
    } else {
      switch (_selectedTab) {
        case 1:
          return 'Notifications about pending reports will appear here.';
        case 2:
          return 'Updates about reports being worked on will appear here.';
        case 3:
          return 'Requests for additional information will appear here.';
        case 4:
          return 'Notifications about resolved reports will appear here.';
      }
    }

    return 'Your notifications will appear here.';
  }

  String get _listDescription {
    if (_selectedTab == 0) {
      return _isAdmin
          ? 'Stay updated on new reports and department transfers.'
          : 'Stay updated on your facility reports.';
    }

    if (_isAdmin) {
      switch (_selectedTab) {
        case 1:
          return 'Recently submitted defect reports.';
        case 2:
          return 'Reports transferred to your department.';
      }
    } else {
      switch (_selectedTab) {
        case 1:
          return 'Notifications about pending reports.';
        case 2:
          return 'Reports currently in progress.';
        case 3:
          return 'Reports that need additional information.';
        case 4:
          return 'Reports marked as resolved.';
      }
    }

    return 'Stay updated on your reports.';
  }

  IconData get _emptyIcon {
    if (_isAdmin) {
      if (_selectedTab == 1) return Icons.assignment_outlined;
      if (_selectedTab == 2) return Icons.swap_horiz_rounded;
    } else {
      switch (_selectedTab) {
        case 1:
          return Icons.pending_actions_outlined;
        case 2:
          return Icons.engineering_outlined;
        case 3:
          return Icons.info_outline;
        case 4:
          return Icons.check_circle_outline;
      }
    }

    return Icons.notifications_none_rounded;
  }

  @override
  void initState() {
    super.initState();

    final uid = _uid;

    if (uid != null) {
      _notificationsStream = NotificationService.watchMine(
        uid,
        isAdmin: _isAdmin,
      );
    }
  }

  DateTime _createdAt(Map<String, dynamic> data) {
    final value = data['createdAt'];

    if (value is Timestamp) return value.toDate();

    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  int _compareNewestFirst(
      QueryDocumentSnapshot<Map<String, dynamic>> a,
      QueryDocumentSnapshot<Map<String, dynamic>> b,
      ) {
    return _createdAt(b.data()).compareTo(_createdAt(a.data()));
  }

  IconData _iconFor(String type) {
    switch (type) {
      case 'report_submitted':
        return Icons.assignment_turned_in_outlined;
      case 'report_transferred':
        return Icons.swap_horiz_rounded;
      case 'status_pending':
        return Icons.pending_actions_outlined;
      case 'status_in_progress':
        return Icons.engineering_outlined;
      case 'info_requested':
        return Icons.info_outline;
      case 'status_resolved':
        return Icons.check_circle_outline;
      default:
        return Icons.notifications_outlined;
    }
  }

  Color _colorFor(String type) {
    switch (type) {
      case 'status_resolved':
        return AppColors.brand;
      case 'info_requested':
        return AppColors.amber;
      case 'status_in_progress':
        return AppColors.forest;
      case 'status_pending':
        return AppColors.amber;
      case 'report_transferred':
        return AppColors.forest;
      case 'report_submitted':
        return AppColors.brand;
      default:
        return darkGreen;
    }
  }

  String _timeLabel(Map<String, dynamic> data) {
    final value = data['createdAt'];

    if (value is! Timestamp) return 'Just now';

    final difference = DateTime.now().difference(value.toDate());

    if (difference.inSeconds < 60) return 'Just now';
    if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    }
    if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    }
    if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    }

    final date = value.toDate();
    return '${date.month}/${date.day}/${date.year}';
  }

  Future<void> _markRead(String notificationId) async {
    try {
      await NotificationService.markRead(
        notificationId,
        isAdmin: _isAdmin,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Notification marked as read.'),
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      debugPrint('MARK NOTIFICATION READ ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not mark notification as read. Please try again.',
          ),
        ),
      );
    }
  }

  Future<void> _markAllRead(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      ) async {
    try {
      await NotificationService.markAllRead(docs);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All notifications marked as read.'),
        ),
      );
    } catch (e) {
      debugPrint('MARK ALL NOTIFICATIONS READ ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not mark all notifications as read.'),
        ),
      );
    }
  }

  Future<bool> _confirmDeleteNotification(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete notification?'),
          content: const Text(
            'This notification will be removed from your list.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return false;

    try {
      await NotificationService.deleteNotification(
        doc.id,
        isAdmin: _isAdmin,
      );
      return true;
    } catch (e) {
      debugPrint('DELETE NOTIFICATION ERROR: $e');

      if (!mounted) return false;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete notification. Please try again.'),
        ),
      );

      return false;
    }
  }

  Future<void> _openNotification(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) async {
    final data = doc.data();
    final reportId = data['reportId'];

    if (reportId is! String || reportId.isEmpty) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This notification has no linked report.'),
        ),
      );
      return;
    }

    if (_uid == null) return;

    try {
      final reportDoc = await FirebaseFirestore.instance
          .collection('defect_reports')
          .doc(reportId)
          .get();

      if (!mounted) return;

      final report = reportDoc.data();

      if (!reportDoc.exists || report == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('This report is no longer available.'),
          ),
        );
        return;
      }

      if (data['isRead'] != true) {
        try {
          await NotificationService.markRead(
            doc.id,
            isAdmin: _isAdmin,
          );
        } catch (e) {
          debugPrint('MARK NOTIFICATION READ ERROR: $e');
        }
      }

      if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EditReportPage(
            reportId: reportId,
            report: report,
          ),
        ),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      final denied = e.code == 'permission-denied';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            denied
                ? 'This report is no longer available to you. '
                'It may have been deleted or reassigned.'
                : 'Could not open the report. Please try again.',
          ),
        ),
      );
    } catch (e) {
      debugPrint('OPEN NOTIFICATION ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the report. Please try again.'),
        ),
      );
    }
  }

  Future<void> _cleanupStaleNotifications(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      ) async {
    if (_isCleaningUp) return;

    _isCleaningUp = true;

    try {
      for (final notification in docs) {
        final data = notification.data();
        final reportId = data['reportId'];

        if (reportId is! String || reportId.isEmpty) continue;
        if (_cleanupAttempted.contains(notification.id)) continue;

        try {
          final reportDoc = await FirebaseFirestore.instance
              .collection('defect_reports')
              .doc(reportId)
              .get();

          if (!reportDoc.exists) {
            await NotificationService.deleteNotification(
              notification.id,
              isAdmin: _isAdmin,
            );
          }

          _cleanupAttempted.add(notification.id);
        } catch (e) {
          debugPrint('CLEANUP STALE NOTIFICATION ERROR: $e');
        }
      }
    } finally {
      _isCleaningUp = false;
    }
  }

  Widget _buildItem(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final data = doc.data();
    final isRead = data['isRead'] == true;
    final type = (data['type'] ?? '').toString();
    final title = (data['title'] ?? 'Notification').toString();
    final message = (data['message'] ?? '').toString();
    final iconColor = _colorFor(type);

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 5,
      ),
      child: Dismissible(
        key: ValueKey(doc.id),
        direction: DismissDirection.horizontal,
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            if (!isRead) {
              await _markRead(doc.id);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('This notification is already read.'),
                  duration: Duration(seconds: 2),
                ),
              );
            }

            return false;
          }

          if (direction == DismissDirection.endToStart) {
            return await _confirmDeleteNotification(doc);
          }

          return false;
        },
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            color: AppColors.brand,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            children: [
              Icon(Icons.mark_email_read_outlined, color: Colors.white),
              SizedBox(width: 10),
              Text(
                'Mark as read',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        secondaryBackground: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            color: AppColors.danger,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Delete',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(width: 10),
              Icon(Icons.delete_outline, color: Colors.white),
            ],
          ),
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _openNotification(doc),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: isRead
                    ? Colors.white.withValues(alpha: 0.62)
                    : AppColors.paleSage.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isRead
                      ? AppColors.sageBorder
                      : darkGreen.withValues(alpha: 0.22),
                ),
                boxShadow: [
                  BoxShadow(
                    color: darkGreen.withValues(alpha: 0.045),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      _iconFor(type),
                      color: iconColor,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                title,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: isRead
                                      ? FontWeight.w500
                                      : FontWeight.bold,
                                  color: darkGreen,
                                ),
                              ),
                            ),
                            if (!isRead) ...[
                              const SizedBox(width: 6),
                              Container(
                                width: 8,
                                height: 8,
                                margin: const EdgeInsets.only(top: 5),
                                decoration: const BoxDecoration(
                                  color: AppColors.gold,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          message,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          _timeLabel(data),
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = _notificationsStream;

    if (_uid == null || stream == null) {
      return const Scaffold(
        body: Center(
          child: Text('Please sign in to view notifications.'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 20,
        title: const Text(
          'Notifications',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const LegacyNotificationsPage(),
                ),
              );
            },
            child: const Text(
              'Old',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snapshot) {
              final docs = snapshot.data?.docs ?? [];

              final hasUnread = docs.any(
                    (doc) => doc.data()['isRead'] != true,
              );

              if (!hasUnread) return const SizedBox.shrink();

              return TextButton(
                onPressed: () => _markAllRead(docs),
                child: const Text(
                  'Read all',
                  style: TextStyle(
                    color: AppColors.brand,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.background,
              AppColors.paleSage.withValues(alpha: 0.55),
            ],
          ),
        ),
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint(
                'LOAD NOTIFICATIONS ERROR: ${snapshot.error}',
              );

              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Could not load notifications. Please try again.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(
                  color: AppColors.darkGreen,
                ),
              );
            }

            final docs = snapshot.data?.docs.toList() ??
                <QueryDocumentSnapshot<Map<String, dynamic>>>[];

            _cleanupStaleNotifications(docs);
            docs.sort(_compareNewestFirst);

            final filteredDocs = docs
                .where(
                  (doc) => _matchesTab(doc.data(), _selectedTab),
            )
                .toList();

            final unreadCount = filteredDocs
                .where((doc) => doc.data()['isRead'] != true)
                .length;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // PAGE INTRODUCTION
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.darkGreen,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.darkGreen.withValues(
                            alpha: 0.13,
                          ),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isAdmin
                                    ? 'Stay informed.'
                                    : 'Keep track of updates.',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _isAdmin
                                    ? 'Updates about new reports and department transfers.'
                                    : 'Important updates about your submitted reports.',
                                style: TextStyle(
                                  color: Colors.white.withValues(
                                    alpha: 0.78,
                                  ),
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 13),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.notifications_active_outlined,
                                    color: AppColors.gold,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '$unreadCount unread ${unreadCount == 1 ? 'notification' : 'notifications'}',
                                    style: const TextStyle(
                                      color: AppColors.gold,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(
                              alpha: 0.12,
                            ),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(
                            Icons.notifications_active_outlined,
                            color: AppColors.gold,
                            size: 31,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // FILTER SECTION
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Your Updates',
                        style: TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _listDescription,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 13),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(
                            _notificationTabs.length,
                                (index) {
                              final selected = _selectedTab == index;

                              return Padding(
                                padding: const EdgeInsets.only(
                                  right: 8,
                                ),
                                child: ChoiceChip(
                                  label: Text(
                                    _notificationTabs[index],
                                  ),
                                  selected: selected,
                                  onSelected: (_) {
                                    setState(() {
                                      _selectedTab = index;
                                    });
                                  },
                                  selectedColor: AppColors.darkGreen,
                                  backgroundColor: Colors.white,
                                  labelStyle: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : AppColors.darkGreen,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 7,
                                  ),
                                  side: BorderSide(
                                    color: selected
                                        ? AppColors.darkGreen
                                        : AppColors.sageBorder,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      12,
                                    ),
                                  ),
                                  showCheckmark: false,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // NOTIFICATION LIST
                Expanded(
                  child: filteredDocs.isEmpty
                      ? Center(
                    child: Container(
                      margin: const EdgeInsets.all(20),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 25,
                        vertical: 35,
                      ),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(
                          alpha: 0.75,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AppColors.sageBorder,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: AppColors.paleSage,
                              borderRadius:
                              BorderRadius.circular(22),
                            ),
                            child: Icon(
                              _emptyIcon,
                              size: 38,
                              color: AppColors.darkGreen,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            _emptyTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            _emptyDescription,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                      : ListView(
                    padding: const EdgeInsets.only(
                      top: 4,
                      bottom: 28,
                    ),
                    children: [
                      ...filteredDocs.map(_buildItem),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}