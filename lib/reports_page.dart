
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'report_details_page.dart';
import 'edit_report_page.dart';
import 'ui_kit.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  ReportsPageState createState() => ReportsPageState();
}

class ReportsPageState extends State<ReportsPage> {
  final User? _user = FirebaseAuth.instance.currentUser;

  Stream<QuerySnapshot<Map<String, dynamic>>>? _stream;

  final List<String> _statuses = const [
    'All',
    'Pending',
    'In Progress',
    'Needs Info',
    'Resolved',
  ];

  String _selectedStatus = 'All';
  String _searchQuery = '';
  bool _newestFirst = true;

  static const Color forest = Color(0xFF193D30);
  static const Color middleGreen = Color(0xFF285541);
  static const Color lightGreen = Color(0xFF3C7058);

  @override
  void initState() {
    super.initState();

    final user = _user;

    if (user != null) {
      _stream = FirebaseFirestore.instance
          .collection('defect_reports')
          .where('reportedBy', isEqualTo: user.uid)
          .snapshots();
    }
  }

  void selectStatus(String status) {
    final requestedStatus = _normalizeStatus(status);

    final matchedStatus = _statuses.firstWhere(
          (item) => _normalizeStatus(item) == requestedStatus,
      orElse: () => 'All',
    );

    if (!mounted) return;

    setState(() {
      _selectedStatus = matchedStatus;
      _searchQuery = '';
    });
  }

  String _normalizeStatus(String? status) {
    final value = (status ?? 'Pending')
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .replaceAll(RegExp(r'\s+'), ' ');

    switch (value) {
      case 'in progress':
      case 'inprogress':
        return 'in progress';

      case 'needs info':
      case 'need info':
      case 'needs information':
      case 'need more information':
        return 'needs info';

      case 'resolved':
      case 'complete':
      case 'completed':
        return 'resolved';

      case 'pending':
        return 'pending';

      default:
        return value;
    }
  }

  Color _statusColor(String status) {
    switch (_normalizeStatus(status)) {
      case 'pending':
        return Colors.orange.shade800;
      case 'in progress':
        return Colors.blue.shade700;
      case 'needs info':
        return Colors.purple.shade700;
      case 'resolved':
        return Colors.green.shade700;
      default:
        return AppColors.darkGreen;
    }
  }

  IconData _iconForCategory(String category) {
    switch (category.toLowerCase()) {
      case 'furniture':
        return Icons.chair_outlined;
      case 'equipment':
        return Icons.build_outlined;
      case 'computer':
        return Icons.desktop_windows_outlined;
      case 'electrical':
        return Icons.electrical_services_outlined;
      case 'plumbing':
        return Icons.plumbing_outlined;
      case 'structural':
        return Icons.foundation_outlined;
      case 'facility':
        return Icons.apartment_rounded;
      default:
        return Icons.report_problem_outlined;
    }
  }

  void _openReport(String id, Map<String, dynamic> report) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportDetailsPage(
          reportId: id,
          report: report,
        ),
      ),
    );
  }

  Future<void> _deleteReport(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Report?'),
        content: const Text(
          'Are you sure you want to delete this report? '
              'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final db = FirebaseFirestore.instance;
      final reportRef = db.collection('defect_reports').doc(id);

      final reportSnapshot = await reportRef.get();

      if (!reportSnapshot.exists) {
        throw Exception('This report no longer exists.');
      }

      final reportData = reportSnapshot.data();

      if (reportData == null || reportData['reportedBy'] != user.uid) {
        throw Exception('You cannot delete this report.');
      }

      final notificationsSnapshot = await db
          .collection('notifications')
          .where('userId', isEqualTo: user.uid)
          .get();

      final batch = db.batch();
      batch.delete(reportRef);

      for (final notification in notificationsSnapshot.docs) {
        if (notification.data()['reportId'] == id) {
          batch.delete(notification.reference);
        }
      }

      await batch.commit();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Report deleted successfully!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete report: $e'),
        ),
      );
    }
  }

  int _countForStatus(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> reports,
      String status,
      ) {
    if (status == 'All') return reports.length;

    return reports.where((doc) {
      return _normalizeStatus(doc.data()['status']?.toString()) ==
          _normalizeStatus(status);
    }).length;
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filterReports(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> reports,
      ) {
    final query = _searchQuery.trim().toLowerCase();

    final filtered = reports.where((doc) {
      final report = doc.data();

      final statusMatches = _selectedStatus == 'All' ||
          _normalizeStatus(report['status']?.toString()) ==
              _normalizeStatus(_selectedStatus);

      final searchableText = [
        report['title'],
        report['category'],
        report['location'],
        report['description'],
        report['status'],
        report['urgency'],
      ].map((value) => (value ?? '').toString().toLowerCase()).join(' ');

      final searchMatches =
          query.isEmpty || searchableText.contains(query);

      return statusMatches && searchMatches;
    }).toList();

    filtered.sort((a, b) {
      final comparison = compareNewestFirst(a.data(), b.data());
      return _newestFirst ? comparison : -comparison;
    });

    return filtered;
  }

  Widget _buildWelcomeHeader(int total, int pending) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [forest, middleGreen, lightGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: forest.withValues(alpha: 0.20),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.18),
                  ),
                ),
                child: const Icon(
                  Icons.assignment_turned_in_outlined,
                  color: AppColors.gold,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR REPORTS',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Track your submissions',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          Text(
            'Stay updated on the status of the defects you have reported.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 19),
          Row(
            children: [
              Expanded(
                child: _headerStat(
                  icon: Icons.description_outlined,
                  label: 'Total Reports',
                  value: '$total',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _headerStat(
                  icon: Icons.pending_actions_rounded,
                  label: 'Pending',
                  value: '$pending',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _headerStat({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: AppColors.gold,
            size: 21,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusFilter(String status, int count) {
    final selected = _selectedStatus == status;
    final color =
    status == 'All' ? AppColors.darkGreen : _statusColor(status);

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: selected,
        showCheckmark: false,
        backgroundColor: Colors.white.withValues(alpha: 0.75),
        selectedColor: color,
        side: BorderSide(
          color: selected ? color : AppColors.sageBorder,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(status),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 7,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.20)
                    : color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: selected ? Colors.white : color,
                ),
              ),
            ),
          ],
        ),
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppColors.darkGreen,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        onSelected: (_) {
          setState(() {
            _selectedStatus = status;
          });
        },
      ),
    );
  }

  Widget _buildEmptyState({required bool hasReports}) {
    final title = !hasReports
        ? 'You have no reports yet.'
        : 'No matching reports found.';

    final message = !hasReports
        ? 'Tap "Report a Defect" on Home to submit one.'
        : 'Try another status filter or search keyword.';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(
        horizontal: 4,
        vertical: 20,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 25,
        vertical: 32,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.sageBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 75,
            height: 75,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.mintSoft,
                  AppColors.sage.withValues(alpha: 0.18),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(23),
            ),
            child: Icon(
              hasReports
                  ? Icons.search_off_rounded
                  : Icons.assignment_outlined,
              size: 37,
              color: AppColors.darkGreen,
            ),
          ),
          const SizedBox(height: 17),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.darkGreen,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportCard(
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      ) {
    final report = doc.data();

    final title = (report['title'] ?? 'Untitled Report').toString();
    final category = (report['category'] ?? 'Other').toString();
    final location = (report['location'] ?? 'Not specified').toString();
    final urgency = (report['urgency'] ?? 'Medium').toString();
    final status = (report['status'] ?? 'Pending').toString();
    final createdAt = readTimestamp(report['createdAt']);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _openReport(doc.id, report),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.84),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.sageBorder,
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkGreen.withValues(alpha: 0.055),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                height: 5,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.darkGreen,
                      AppColors.forest,
                      AppColors.gold,
                    ],
                  ),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 15, 10, 10),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 49,
                          height: 49,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppColors.mintSoft,
                                AppColors.sage.withValues(alpha: 0.20),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(
                            _iconForCategory(category),
                            color: AppColors.darkGreen,
                            size: 25,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.darkGreen,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    height: 1.3,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.category_outlined,
                                      size: 13,
                                      color: AppColors.textSecondary,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        category,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.textSecondary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        StatusChip(status),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.background.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: AppColors.sage,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              location,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 11),
                      child: Divider(
                        height: 1,
                        color: AppColors.sageBorder,
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_today_outlined,
                                    size: 13,
                                    color: AppColors.placeholder,
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      createdAt != null
                                          ? formatDate(createdAt)
                                          : 'Just now',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 7),
                              Row(
                                children: [
                                  Icon(
                                    Icons.flag_outlined,
                                    size: 14,
                                    color: _statusColor(urgency),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    '$urgency urgency',
                                    style: TextStyle(
                                      color: _statusColor(urgency),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        _actionButton(
                          icon: Icons.edit_outlined,
                          color: AppColors.darkGreen,
                          tooltip: 'Edit Report',
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => EditReportPage(
                                  reportId: doc.id,
                                  report: report,
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 5),
                        _actionButton(
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.danger,
                          tooltip: 'Delete Report',
                          onPressed: () => _deleteReport(doc.id),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onPressed,
          child: SizedBox(
            width: 37,
            height: 37,
            child: Icon(
              icon,
              color: color,
              size: 19,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'My Reports',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Stack(
        children: [
          const LogoWatermark(
            centered: true,
            opacity: 0.035,
          ),
          if (_user == null)
            const Center(
              child: Text('Please log in to view your reports.'),
            )
          else
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Unable to load your reports. Please try again.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                      color: AppColors.darkGreen,
                    ),
                  );
                }

                final allReports = [
                  ...?snapshot.data?.docs,
                ];

                final visibleReports = _filterReports(allReports);
                final pendingCount = _countForStatus(
                  allReports,
                  'Pending',
                );

                return Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 5, 18, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildWelcomeHeader(
                                allReports.length,
                                pendingCount,
                              ),
                              const SizedBox(height: 20),

                              Row(
                                children: [
                                  Container(
                                    width: 4,
                                    height: 21,
                                    decoration: BoxDecoration(
                                      color: AppColors.gold,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                  ),
                                  const SizedBox(width: 9),
                                  const Text(
                                    'Find Your Reports',
                                    style: TextStyle(
                                      color: AppColors.darkGreen,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 11),

                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.58),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: AppColors.sageBorder,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColors.darkGreen.withValues(
                                        alpha: 0.035,
                                      ),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: TextField(
                                  onChanged: (value) {
                                    setState(() {
                                      _searchQuery = value;
                                    });
                                  },
                                  decoration: InputDecoration(
                                    hintText: 'Search your reports...',
                                    hintStyle: const TextStyle(
                                      color: AppColors.placeholder,
                                      fontSize: 13,
                                    ),
                                    prefixIcon: const Icon(
                                      Icons.search_rounded,
                                      color: AppColors.sage,
                                    ),
                                    filled: true,
                                    fillColor: Colors.white.withValues(
                                      alpha: 0.78,
                                    ),
                                    contentPadding:
                                    const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: BorderSide.none,
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: const BorderSide(
                                        color: AppColors.sageBorder,
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: const BorderSide(
                                        color: AppColors.darkGreen,
                                        width: 1.3,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 15),

                              const Text(
                                'Filter by Status',
                                style: TextStyle(
                                  color: AppColors.darkGreen,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 9),

                              SizedBox(
                                height: 43,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: _statuses.map((status) {
                                    return _buildStatusFilter(
                                      status,
                                      _countForStatus(allReports, status),
                                    );
                                  }).toList(),
                                ),
                              ),
                              const SizedBox(height: 17),

                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Your Submissions',
                                      style: TextStyle(
                                        color: AppColors.darkGreen,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        _newestFirst = !_newestFirst;
                                      });
                                    },
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.darkGreen,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 5,
                                      ),
                                    ),
                                    icon: Icon(
                                      _newestFirst
                                          ? Icons.arrow_downward_rounded
                                          : Icons.arrow_upward_rounded,
                                      size: 16,
                                    ),
                                    label: Text(
                                      _newestFirst ? 'Newest' : 'Oldest',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${visibleReports.length} '
                                    '${visibleReports.length == 1 ? 'report' : 'reports'} found',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 13),

                              if (visibleReports.isEmpty)
                                _buildEmptyState(
                                  hasReports: allReports.isNotEmpty,
                                )
                              else
                                ...visibleReports.map(
                                      (doc) => Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: 14,
                                    ),
                                    child: _buildReportCard(doc),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}