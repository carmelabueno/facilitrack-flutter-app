import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'notifications_page.dart';
import 'edit_report_page.dart';
import 'facility_booking_page.dart';
import 'campus_map_page.dart';
import 'ui_kit.dart';

class AdminDashboardPage extends StatefulWidget {
  final String adminRole;
  const AdminDashboardPage({super.key, required this.adminRole});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  String selectedStatus = 'All';
  String sortBy = 'Newest';
  String searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _reportsStream;

  @override
  void initState() {
    super.initState();
    _reportsStream = FirebaseFirestore.instance
        .collection('defect_reports')
        .where('assignedAdmin', isEqualTo: widget.adminRole)
        .snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get isTechnicalAdmin => widget.adminRole == 'technical_admin';
  String get dashboardTitle => isTechnicalAdmin ? 'Technical Admin' : 'Facilities Admin';
  String get departmentDescription => isTechnicalAdmin
      ? 'Manage computer, network, printer, CCTV, and other technical reports.'
      : 'Manage furniture, rooms, plumbing, lighting, and other facility reports.';

  Future<void> _signOut(BuildContext context) async {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to sign out. Please try again.')),
      );
    }
  }

  void _openReport(BuildContext context, String reportId, Map<String, dynamic> report) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EditReportPage(reportId: reportId, report: report)),
    );
  }

  DateTime _reportDate(Map<String, dynamic> report) {
    final value = report['createdAt'];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  int _urgencyRank(Map<String, dynamic> report) {
    final urgency = (report['urgency'] ?? 'Medium').toString().trim().toLowerCase();
    if (['high', 'critical', 'urgent'].contains(urgency)) return 3;
    if (['medium', 'normal'].contains(urgency)) return 2;
    if (urgency == 'low') return 1;
    return 0;
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _sortReports(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> reports,
      ) {
    final result = [...reports];
    result.sort((a, b) {
      final first = a.data();
      final second = b.data();
      switch (sortBy) {
        case 'Oldest':
          return _reportDate(first).compareTo(_reportDate(second));
        case 'Highest Urgency':
          final comparison = _urgencyRank(second).compareTo(_urgencyRank(first));
          if (comparison != 0) return comparison;
          return _reportDate(second).compareTo(_reportDate(first));
        case 'Newest':
        default:
          return _reportDate(second).compareTo(_reportDate(first));
      }
    });
    return result;
  }

  String _normalizeLocation(String value) => value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  String _reporterLabel(Map<String, dynamic> report) {
    if (report['isAnonymous'] == true) {
      return 'Anonymous';
    }

    final possibleNames = [
      report['reporterName'],
      report['reportedByName'],
      report['userName'],
      report['fullName'],
    ];

    for (final value in possibleNames) {
      final name = value?.toString().trim() ?? '';
      if (name.isNotEmpty) return name;
    }

    return 'Student reporter';
  }

  String _normalizeSearchText(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  Set<String> _getMeaningfulWords(String title, String description) {
    const ignoredWords = {
      'the', 'and', 'for', 'with', 'from', 'this', 'that', 'there', 'here',
      'has', 'have', 'had', 'was', 'were', 'are', 'not', 'but', 'its', 'into',
      'near', 'when', 'where', 'while', 'because', 'please', 'problem', 'issue',
      'defect', 'does', 'will', 'after', 'even', 'though', 'then', 'need',
      'needs', 'broken', 'report', 'working', 'work', 'been', 'being', 'very', 'unable',
    };
    return ('$title $description')
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((word) => word.length >= 3 && !ignoredWords.contains(word))
        .toSet();
  }

  bool _isActiveReport(Map<String, dynamic> report) {
    final status = (report['status'] ?? 'Pending').toString().trim().toLowerCase();
    return status == 'pending' || status == 'in progress';
  }

  bool _isPotentiallySimilar(Map<String, dynamic> first, Map<String, dynamic> second) {
    final firstCategory = (first['category'] ?? '').toString().trim().toLowerCase();
    final secondCategory = (second['category'] ?? '').toString().trim().toLowerCase();
    if (firstCategory.isEmpty || firstCategory != secondCategory) return false;

    final firstLocation = _normalizeLocation((first['location'] ?? '').toString());
    final secondLocation = _normalizeLocation((second['location'] ?? '').toString());
    if (firstLocation.isEmpty || firstLocation != secondLocation) return false;

    final firstTitle = (first['title'] ?? '').toString().trim();
    final secondTitle = (second['title'] ?? '').toString().trim();
    if (firstTitle.isNotEmpty && firstTitle.toLowerCase() == secondTitle.toLowerCase()) return true;

    final firstWords = _getMeaningfulWords(firstTitle, (first['description'] ?? '').toString());
    final secondWords = _getMeaningfulWords(secondTitle, (second['description'] ?? '').toString());
    return firstWords.intersection(secondWords).length >= 2;
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _possibleDuplicatesFor(
      QueryDocumentSnapshot<Map<String, dynamic>> current,
      List<QueryDocumentSnapshot<Map<String, dynamic>>> allReports,
      ) {
    if (!_isActiveReport(current.data())) return [];
    return allReports.where((other) {
      if (other.id == current.id || !_isActiveReport(other.data())) return false;
      return _isPotentiallySimilar(current.data(), other.data());
    }).toList();
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filterReports(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> reports,
      ) {
    final query = _normalizeSearchText(searchQuery);
    final terms = query.isEmpty ? <String>[] : query.split(' ').where((term) => term.isNotEmpty).toList();

    final filtered = reports.where((doc) {
      final report = doc.data();
      final status = (report['status'] ?? 'Pending').toString().trim().toLowerCase();
      final matchesStatus = selectedStatus == 'All'
          ? true
          : selectedStatus == 'Possible Duplicates'
          ? _possibleDuplicatesFor(doc, reports).isNotEmpty
          : status == selectedStatus.toLowerCase();

      final shortId = doc.id.length > 8 ? doc.id.substring(0, 8) : doc.id;
      // Include likely field names without requiring every field to exist.
      final searchableValues = <String>[
        doc.id, shortId,
        report['title']?.toString() ?? '',
        report['description']?.toString() ?? '',
        report['category']?.toString() ?? '',
        report['location']?.toString() ?? '',
        report['status']?.toString() ?? '',
        report['urgency']?.toString() ?? '',

        report['assignedAdmin']?.toString() ?? '',
        report['equipmentName']?.toString() ?? '',
        report['assetName']?.toString() ?? '',
        report['building']?.toString() ?? '',
        report['room']?.toString() ?? '',
      ];
      final searchableText = _normalizeSearchText(searchableValues.join(' '));
      // Every term must match somewhere in the combined searchable fields.
      final matchesSearch = terms.isEmpty || terms.every(searchableText.contains);
      return matchesStatus && matchesSearch;
    }).toList();
    return _sortReports(filtered);
  }

  Future<void> _showPossibleDuplicates(
      BuildContext context,
      QueryDocumentSnapshot<Map<String, dynamic>> current,
      List<QueryDocumentSnapshot<Map<String, dynamic>>> duplicates,
      ) async {
    if (duplicates.isEmpty) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        final currentData = current.data();

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: Container(
              constraints: BoxConstraints(
                maxWidth: 520,
                maxHeight: MediaQuery.of(dialogContext).size.height * 0.86,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAF6),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.9),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.darkGreen.withValues(alpha: 0.18),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // HEADER
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24.5),
                      topRight: Radius.circular(24.5),
                    ),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(20, 20, 14, 20),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF193D30),
                            Color(0xFF35664D),
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(alpha: 0.17),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: Colors.orange.withValues(alpha: 0.3),
                              ),
                            ),
                            child: const Icon(
                              Icons.copy_all_rounded,
                              color: Color(0xFFFFC078),
                              size: 25,
                            ),
                          ),
                          const SizedBox(width: 13),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Possible Duplicate Reports',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Review similar defect submissions',
                                  style: TextStyle(
                                    color: Color(0xFFD9E8DC),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // CONTENT
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 17, 18, 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF4E6),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: const Color(0xFFF2D6B4),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.info_outline_rounded,
                                  color: Color(0xFFB96822),
                                  size: 21,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'These reports have similar categories, locations, or descriptions. They may refer to the same defect, but this does not automatically mean they are duplicates.',
                                    style: TextStyle(
                                      color: Colors.brown.shade800,
                                      fontSize: 11,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 17),
                          Row(
                            children: [
                              const Icon(
                                Icons.compare_arrows_rounded,
                                color: AppColors.darkGreen,
                                size: 19,
                              ),
                              const SizedBox(width: 7),
                              const Expanded(
                                child: Text(
                                  'Report Comparison',
                                  style: TextStyle(
                                    color: AppColors.darkGreen,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFE8D2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '${duplicates.length} possible match${duplicates.length == 1 ? '' : 'es'}',
                                  style: const TextStyle(
                                    color: Color(0xFFB96822),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _comparisonCard(
                            title: 'SELECTED REPORT',
                            report: currentData,
                            isSelected: true,
                          ),
                          const SizedBox(height: 12),
                          ...duplicates.map(
                                (doc) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _comparisonCard(
                                title: 'POSSIBLE MATCH',
                                report: doc.data(),
                                isSelected: false,
                                onTap: () {
                                  Navigator.of(dialogContext).pop();
                                  _openReport(
                                    context,
                                    doc.id,
                                    doc.data(),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // FOOTER
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.darkGreen,
                              side: const BorderSide(
                                color: AppColors.sageBorder,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                            child: const Text(
                              'Close',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                              _openReport(context, current.id, currentData);
                            },
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 17,
                            ),
                            label: const Text('Open Selected Report'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.darkGreen,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _comparisonCard({
    required String title,
    required Map<String, dynamic> report,
    required bool isSelected,
    VoidCallback? onTap,
  }) {
    final reportTitle = (report['title'] ?? 'Untitled Report').toString();
    final category = (report['category'] ?? 'Other').toString();
    final location = (report['location'] ?? 'Not specified').toString();
    final status = (report['status'] ?? 'Pending').toString();
    final description = (report['description'] ?? 'No description provided').toString();

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isSelected
                  ? [
                AppColors.paleSage.withValues(alpha: 0.85),
                Colors.white.withValues(alpha: 0.95),
              ]
                  : [
                Colors.white.withValues(alpha: 0.94),
                AppColors.paleSage.withValues(alpha: 0.30),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? AppColors.darkGreen.withValues(alpha: 0.35)
                  : AppColors.sageBorder,
              width: isSelected ? 1.4 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkGreen.withValues(alpha: 0.045),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                reportTitle,
                style: const TextStyle(
                  color: AppColors.darkGreen,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 10),
              Text('Category: $category', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              Text('Location: $location', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              Text('Status: $status', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 8),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(height: 10),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Open report',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 15,
                      color: AppColors.darkGreen,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Color _urgencyColor(Map<String, dynamic> report) {
    final rank = _urgencyRank(report);
    if (rank >= 3) return Colors.red.shade700;
    if (rank == 2) return Colors.orange.shade800;
    return Colors.green.shade700;
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending': return Colors.orange.shade800;
      case 'in progress': return Colors.blue.shade700;
      case 'needs info': return Colors.purple.shade700;
      case 'resolved': return Colors.green.shade700;
      default: return AppColors.darkGreen;
    }
  }

  void _selectStatus(String status) {
    setState(() => selectedStatus = selectedStatus == status ? 'All' : status);
  }

  Widget _overviewCard({
    required String label,
    required int count,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.94),
                color.withValues(alpha: 0.055),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: color.withValues(alpha: 0.16),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.07),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: color.withValues(alpha: 0.10),
                  ),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$count',
                      style: TextStyle(
                        color: color,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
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

  Widget _ticketCard(
      BuildContext context,
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
      List<QueryDocumentSnapshot<Map<String, dynamic>>> allReports,
      ) {
    final report = doc.data();
    final title = (report['title'] ?? 'Untitled Report').toString();
    final category = (report['category'] ?? 'Other').toString();
    final location = (report['location'] ?? 'Not specified').toString();
    final status = (report['status'] ?? 'Pending').toString();
    final date = _reportDate(report);
    final duplicates = _possibleDuplicatesFor(doc, allReports);

    final ticketReference = doc.id.length > 8
        ? doc.id.substring(0, 8).toUpperCase()
        : doc.id.toUpperCase();

    final isTechnical = isTechnicalAdmin;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _openReport(context, doc.id, report),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.darkGreen.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.sageBorder,
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.darkGreen.withValues(alpha: 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // REPORT TITLE AND TICKET NUMBER
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: isTechnical
                            ? Colors.blue.shade50
                            : Colors.green.shade50,
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(
                        isTechnical
                            ? Icons.computer_rounded
                            : Icons.business_rounded,
                        color: isTechnical
                            ? Colors.blue.shade700
                            : Colors.green.shade700,
                        size: 23,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.darkGreen,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'TICKET #$ticketReference',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),

                const SizedBox(height: 15),

                // STATUS AND URGENCY
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _TicketBadge(
                      label: status,
                      color: _statusColor(status),
                    ),
                    _TicketBadge(
                      label: (report['urgency'] ?? 'Medium').toString(),
                      color: _urgencyColor(report),
                    ),
                    if (duplicates.isNotEmpty)
                      _TicketBadge(
                        label: 'Possible Duplicate',
                        color: Colors.deepOrange.shade700,
                      ),
                  ],
                ),

                // POSSIBLE DUPLICATE ACTION
                if (duplicates.isNotEmpty) ...[
                  const SizedBox(height: 13),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.orange.shade100,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.compare_arrows_rounded,
                          color: Colors.deepOrange.shade700,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${duplicates.length} possible match${duplicates.length == 1 ? '' : 'es'} found',
                            style: TextStyle(
                              color: Colors.deepOrange.shade800,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _showPossibleDuplicates(
                            context,
                            doc,
                            duplicates,
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.deepOrange.shade800,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                            ),
                            minimumSize: const Size(0, 32),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: const Text(
                            'Compare',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 15),

                // REPORT INFORMATION
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Column(
                    children: [
                      _ticketInfoRow(
                        Icons.category_outlined,
                        category,
                      ),
                      const SizedBox(height: 10),
                      _ticketInfoRow(
                        Icons.location_on_outlined,
                        location,
                      ),
                      const SizedBox(height: 10),
                      _ticketInfoRow(
                        Icons.person_outline_rounded,
                        'Reported by: ${_reporterLabel(report)}',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 13),
                const Divider(
                  height: 1,
                  color: AppColors.sageBorder,
                ),
                const SizedBox(height: 12),

                // DATE AND VIEW REPORT
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        date.millisecondsSinceEpoch == 0
                            ? 'Date unavailable'
                            : '${date.month}/${date.day}/${date.year}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const Text(
                      'View Report',
                      style: TextStyle(
                        color: AppColors.darkGreen,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 15,
                      color: AppColors.darkGreen,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _ticketInfoRow(IconData icon, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyState() => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(
      horizontal: 24,
      vertical: 30,
    ),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.88),
          AppColors.paleSage.withValues(alpha: 0.45),
        ],
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.95),
        width: 1.2,
      ),
      boxShadow: [
        BoxShadow(
          color: AppColors.darkGreen.withValues(alpha: 0.055),
          blurRadius: 16,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Column(
      children: [
        Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            color: AppColors.sage.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(
            Icons.inbox_outlined,
            size: 31,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'No reports found',
          style: TextStyle(
            color: AppColors.darkGreen,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Try changing your search or status filter.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Image.asset('assets/icon/facilitrack_horizontal_transparent.png', height: 42, fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => const Text('FaciliTrack', style: TextStyle(color: AppColors.darkGreen, fontWeight: FontWeight.bold))),
        actions: [
          NotificationBell(role: widget.adminRole),
          IconButton(tooltip: 'Sign out', onPressed: () => _signOut(context), icon: const Icon(Icons.logout_rounded, color: AppColors.darkGreen)),
          const SizedBox(width: 6),
        ],
      ),
      body: Stack(children: [
        const LogoWatermark(
          centered: true,
          opacity: 0.035,
        ),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _reportsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Padding(padding: EdgeInsets.all(24), child: Text(
                  'Could not load assigned reports. Check your connection and Firestore Security Rules.', textAlign: TextAlign.center)));
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppColors.darkGreen));
            }
            final allReports = snapshot.data?.docs ?? [];
            int countStatus(String status) => allReports.where((doc) =>
            (doc.data()['status'] ?? 'Pending').toString().trim().toLowerCase() == status.toLowerCase()).length;
            final pendingCount = countStatus('Pending');
            final progressCount = countStatus('In Progress');
            final needsInfoCount = countStatus('Needs Info');
            final resolvedCount = countStatus('Resolved');
            final possibleDuplicateCount = allReports.where((doc) => _possibleDuplicatesFor(doc, allReports).isNotEmpty).length;
            final filteredReports = _filterReports(allReports);

            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
              children: [

                Container(
                  clipBehavior: Clip.antiAlias,
                  padding: const EdgeInsets.all(21),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0xFF193D30),
                        Color(0xFF285541),
                        Color(0xFF3C7058),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.darkGreen.withValues(alpha: 0.18),
                        blurRadius: 22,
                        offset: const Offset(0, 9),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isTechnicalAdmin
                                      ? Icons.computer_rounded
                                      : Icons.apartment_rounded,
                                  color: AppColors.paleSage,
                                  size: 14,
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  isTechnicalAdmin
                                      ? 'TECHNICAL DEPARTMENT'
                                      : 'FACILITIES DEPARTMENT',
                                  style: const TextStyle(
                                    color: AppColors.paleSage,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.9,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 19),
                          Text(
                            'Welcome, $dashboardTitle!',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            departmentDescription,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 12,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 19),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.confirmation_number_outlined,
                                  color: AppColors.paleSage,
                                  size: 18,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${allReports.length} assigned tickets',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),


// FACILITY BOOKING SHORTCUT
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FacilityBookingPage(
                            adminRole: widget.adminRole,
                          ),
                        ),
                      );
                    },
                    child: Ink(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFFFF4D6),
                            Color(0xFFF8F0D9),
                            Color(0xFFEDF3E8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFFE5CD8A),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFD6B65D).withValues(alpha: 0.16),
                            blurRadius: 18,
                            offset: const Offset(0, 7),
                          ),
                          BoxShadow(
                            color: AppColors.darkGreen.withValues(alpha: 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(17),
                        child: Row(
                          children: [
                            // BOOKING ICON
                            Container(
                              height: 55,
                              width: 55,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFFE8D18F),
                                    Color(0xFFDCE9D5),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(17),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.darkGreen.withValues(alpha: 0.07),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.event_available_rounded,
                                color: AppColors.darkGreen,
                                size: 27,
                              ),
                            ),

                            const SizedBox(width: 14),

                            // BOOKING DETAILS
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE5ECD9),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Text(
                                      'ADMIN TOOL',
                                      style: TextStyle(
                                        color: AppColors.darkGreen,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 7),

                                  const Text(
                                    'Facility & Equipment Booking',
                                    style: TextStyle(
                                      color: AppColors.darkGreen,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),

                                  const SizedBox(height: 5),

                                  Text(
                                    'Reserve rooms, facilities, and equipment.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11,
                                      height: 1.4,
                                    ),
                                  ),

                                  const SizedBox(height: 8),

                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.meeting_room_outlined,
                                        size: 13,
                                        color: AppColors.darkGreen,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'ROOMS',
                                        style: TextStyle(
                                          color: AppColors.darkGreen,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Icon(
                                        Icons.devices_outlined,
                                        size: 13,
                                        color: AppColors.darkGreen,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'EQUIPMENT',
                                        style: TextStyle(
                                          color: AppColors.darkGreen,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 8),

                            // ARROW
                            Container(
                              height: 34,
                              width: 34,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8D69F),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.arrow_forward_rounded,
                                color: AppColors.darkGreen,
                                size: 19,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // CAMPUS MAP SHORTCUT
                const SizedBox(height: 12),

                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CampusMapPage(
                            adminRole: widget.adminRole,
                          ),
                        ),
                      );
                    },
                    child: Ink(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFFFF4D6),
                            Color(0xFFF8F0D9),
                            Color(0xFFEDF3E8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFFE5CD8A),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFD6B65D)
                                .withValues(alpha: 0.16),
                            blurRadius: 18,
                            offset: const Offset(0, 7),
                          ),
                          BoxShadow(
                            color: AppColors.darkGreen
                                .withValues(alpha: 0.04),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(17),
                        child: Row(
                          children: [
                            // MAP ICON
                            Container(
                              height: 55,
                              width: 55,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFFE8D18F),
                                    Color(0xFFDCE9D5),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(17),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.darkGreen
                                        .withValues(alpha: 0.07),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.map_rounded,
                                color: AppColors.darkGreen,
                                size: 27,
                              ),
                            ),

                            const SizedBox(width: 14),

                            // MAP DETAILS
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE5ECD9),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Text(
                                      'ADMIN TOOL',
                                      style: TextStyle(
                                        color: AppColors.darkGreen,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),

                                  const SizedBox(height: 7),

                                  const Text(
                                    'Campus Map',
                                    style: TextStyle(
                                      color: AppColors.darkGreen,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),

                                  const SizedBox(height: 5),

                                  const Text(
                                    'Explore campus floors, buildings, and departments.',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11,
                                      height: 1.4,
                                    ),
                                  ),

                                  const SizedBox(height: 8),

                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.layers_outlined,
                                        size: 13,
                                        color: AppColors.darkGreen,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'FLOOR MAPS',
                                        style: TextStyle(
                                          color: AppColors.darkGreen,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Icon(
                                        Icons.zoom_in_rounded,
                                        size: 13,
                                        color: AppColors.darkGreen,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'ZOOM & EXPLORE',
                                        style: TextStyle(
                                          color: AppColors.darkGreen,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 8),

                            // ARROW
                            Container(
                              height: 34,
                              width: 34,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8D69F),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.arrow_forward_rounded,
                                color: AppColors.darkGreen,
                                size: 19,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 26),

                const Text(
                  'Report Overview',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Overview of reports by status and possible duplicates.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 13),

                Row(
                  children: [
                    Expanded(
                      child: _overviewCard(
                        label: 'Pending',
                        count: pendingCount,
                        icon: Icons.access_time_rounded,
                        color: Colors.orange.shade800,
                        onTap: () => _selectStatus('Pending'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _overviewCard(
                        label: 'In Progress',
                        count: progressCount,
                        icon: Icons.sync_rounded,
                        color: Colors.blue.shade700,
                        onTap: () => _selectStatus('In Progress'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: _overviewCard(
                        label: 'Needs Info',
                        count: needsInfoCount,
                        icon: Icons.chat_bubble_outline_rounded,
                        color: Colors.purple.shade700,
                        onTap: () => _selectStatus('Needs Info'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _overviewCard(
                        label: 'Resolved',
                        count: resolvedCount,
                        icon: Icons.check_circle_outline_rounded,
                        color: Colors.green.shade700,
                        onTap: () => _selectStatus('Resolved'),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: _overviewCard(
                        label: 'Possible Duplicates',
                        count: possibleDuplicateCount,
                        icon: Icons.copy_all_rounded,
                        color: Colors.deepOrange.shade700,
                        onTap: () => setState(
                              () => selectedStatus = 'Possible Duplicates',
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 26),
                const Text('Defect Reports', style: TextStyle(color: AppColors.darkGreen, fontSize: 19, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                const Text('Search, filter, and manage assigned tickets.', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.sageBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onChanged: (value) => setState(() => searchQuery = value),
                        decoration: InputDecoration(
                          hintText: 'Search reports...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.darkGreen,
                          ),
                          suffixIcon: searchQuery.isEmpty
                              ? null
                              : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => searchQuery = '');
                            },
                          ),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.65),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: AppColors.sageBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: AppColors.sageBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.darkGreen,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 10),

                      DropdownButtonFormField<String>(
                        initialValue: sortBy,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Sort reports',
                          prefixIcon: const Icon(
                            Icons.sort_rounded,
                            color: AppColors.darkGreen,
                          ),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.65),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: AppColors.sageBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(color: AppColors.sageBorder),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: AppColors.darkGreen,
                              width: 1.5,
                            ),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Newest',
                            child: Text('Newest first'),
                          ),
                          DropdownMenuItem(
                            value: 'Oldest',
                            child: Text('Oldest first'),
                          ),
                          DropdownMenuItem(
                            value: 'Highest Urgency',
                            child: Text('Highest urgency first'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => sortBy = value);
                          }
                        },
                      ),

                      const SizedBox(height: 14),

                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChip(
                              label: 'All',
                              selected: selectedStatus == 'All',
                              onTap: () => setState(() => selectedStatus = 'All'),
                            ),
                            _FilterChip(
                              label: 'Possible Duplicates',
                              selected: selectedStatus == 'Possible Duplicates',
                              onTap: () => _selectStatus('Possible Duplicates'),
                            ),
                            _FilterChip(
                              label: 'Pending',
                              selected: selectedStatus == 'Pending',
                              onTap: () => _selectStatus('Pending'),
                            ),
                            _FilterChip(
                              label: 'In Progress',
                              selected: selectedStatus == 'In Progress',
                              onTap: () => _selectStatus('In Progress'),
                            ),
                            _FilterChip(
                              label: 'Needs Info',
                              selected: selectedStatus == 'Needs Info',
                              onTap: () => _selectStatus('Needs Info'),
                            ),
                            _FilterChip(
                              label: 'Resolved',
                              selected: selectedStatus == 'Resolved',
                              onTap: () => _selectStatus('Resolved'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        selectedStatus == 'All'
                            ? 'All Assigned Tickets'
                            : selectedStatus == 'Possible Duplicates'
                            ? 'Possible Duplicate Reports'
                            : '$selectedStatus Tickets',
                        style: const TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.paleSage,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.sageBorder),
                      ),
                      child: Text(
                        '${filteredReports.length} found',
                        style: const TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),

                if (selectedStatus == 'Possible Duplicates') ...[
                  const SizedBox(height: 5),
                  Text(
                    '$possibleDuplicateCount reports have at least one possible match. Review each pair before deciding.',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (filteredReports.isEmpty) _emptyState()
                else ...filteredReports.map((doc) => _ticketCard(context, doc, allReports)),
              ],
            );
          },
        ),
      ]),
    );
  }
}

class _TicketBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _TicketBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(30)),
    child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
  );
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _FilterChip({required this.label, required this.selected, required this.onTap});

  Color get _statusColor {
    switch (label.toLowerCase()) {
      case 'pending': return Colors.orange.shade800;
      case 'in progress': return Colors.blue.shade700;
      case 'needs info': return Colors.purple.shade700;
      case 'resolved': return Colors.green.shade700;
      case 'possible duplicates': return Colors.deepOrange.shade700;
      case 'all':
      default: return AppColors.darkGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _statusColor;
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: color,
        backgroundColor: color.withValues(alpha: 0.09),
        labelStyle: TextStyle(color: selected ? Colors.white : color, fontSize: 12, fontWeight: FontWeight.w600),
        side: BorderSide(color: selected ? color : color.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        showCheckmark: false,
      ),
    );
  }
}