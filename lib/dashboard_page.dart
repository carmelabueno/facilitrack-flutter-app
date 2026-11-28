
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'notifications_page.dart';
import 'report_defect_page.dart';
import 'ui_kit.dart';
import 'user_profile.dart';

class DashboardPage extends StatefulWidget {
  final VoidCallback? onViewAllReports;

  const DashboardPage({super.key, this.onViewAllReports});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  static const darkGreen = AppColors.darkGreen;
  static const gold = AppColors.gold;
  static const background = AppColors.background;

  static const forest = Color(0xFF193D30);
  static const middleGreen = Color(0xFF285541);
  static const lightGreen = Color(0xFF3C7058);

  final User? currentUser = FirebaseAuth.instance.currentUser;

  Stream<UserProfile?>? _profileStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _reportsStream;

  @override
  void initState() {
    super.initState();

    final uid = currentUser?.uid;

    if (uid != null) {
      _profileStream = UserService.watch(uid);

      _reportsStream = FirebaseFirestore.instance
          .collection('defect_reports')
          .where('reportedBy', isEqualTo: uid)
          .snapshots();
    }
  }

  IconData _iconForCategory(String category) {
    switch (category.trim().toLowerCase()) {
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
      case 'other':
      default:
        return Icons.report_problem_outlined;
    }
  }

  Widget _welcomeBanner() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              forest,
              middleGreen,
              lightGreen,
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: darkGreen.withValues(alpha: 0.18),
              blurRadius: 22,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: Stack(
          children: [
            // Subtle contained decorative circles
            Padding(
              padding: const EdgeInsets.all(23),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.13),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.school_outlined,
                          color: AppColors.paleSage,
                          size: 13,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'COLEGIO DE LA CIUDAD DE TAYABAS',
                          style: TextStyle(
                            color: AppColors.paleSage,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 23),

                  StreamBuilder<UserProfile?>(
                    stream: _profileStream,
                    builder: (context, snapshot) {
                      final profile = snapshot.data;

                      final name = profile != null &&
                          profile.fullName.isNotEmpty
                          ? profile.firstName
                          : 'Student';

                      return Text(
                        'Hello, $name!',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 9),

                  Text(
                    'Welcome to your campus facility dashboard. '
                        'Help keep our campus safe and comfortable by '
                        'reporting facility issues.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 13,
                      height: 1.55,
                    ),
                  ),

                  const SizedBox(height: 22),

                  SizedBox(
                    width: double.infinity,
                    height: 51,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                            const ReportDefectPage(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: darkGreen,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppRadius.button,
                          ),
                        ),
                      ),
                      icon: const Icon(
                        Icons.add_circle_outline_rounded,
                        size: 20,
                      ),
                      label: const Text(
                        'Report a Defect',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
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
    );
  }

  Widget _overviewCard({
    required String title,
    required int count,
    required IconData icon,
    required Color accent,
    required Color tint,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              tint.withValues(alpha: 0.16),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: accent.withValues(alpha: 0.16),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.07),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
            BoxShadow(
              color: darkGreen.withValues(alpha: 0.025),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 43,
              height: 43,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: accent.withValues(alpha: 0.10),
                ),
              ),
              child: Icon(
                icon,
                color: accent,
                size: 22,
              ),
            ),

            const SizedBox(height: 15),

            Text(
              count.toString().padLeft(2, '0'),
              style: TextStyle(
                color: accent,
                fontSize: 25,
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              title,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _recentReportCard(Map<String, dynamic>? latestReport) {
    final hasReport = latestReport != null;

    final title = hasReport
        ? (latestReport['title'] ??
        latestReport['issueType'] ??
        'Facility Issue')
        .toString()
        : 'No Reports Yet';

    final category = hasReport
        ? (latestReport['category'] ?? 'Other').toString()
        : 'Other';

    final location = hasReport
        ? (latestReport['location'] ?? 'Campus Facility').toString()
        : 'Submit your first report above';

    final status = hasReport
        ? (latestReport['status'] ?? 'Pending').toString()
        : 'Active';

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: widget.onViewAllReports,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.sageBorder.withValues(alpha: 0.8),
            ),
            boxShadow: [
              BoxShadow(
                color: darkGreen.withValues(alpha: 0.065),
                blurRadius: 17,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              // Gradient top accent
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
                padding: const EdgeInsets.all(17),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.history_rounded,
                          color: darkGreen,
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Most Recent Report',
                          style: TextStyle(
                            color: darkGreen,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        StatusChip(status),
                      ],
                    ),

                    const SizedBox(height: 17),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                AppColors.paleSage,
                                AppColors.sage.withValues(alpha: 0.22),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: darkGreen.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Icon(
                            _iconForCategory(category),
                            color: darkGreen,
                            size: 27,
                          ),
                        ),

                        const SizedBox(width: 14),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: darkGreen,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  height: 1.3,
                                ),
                              ),

                              const SizedBox(height: 9),

                              Row(
                                children: [
                                  const Icon(
                                    Icons.category_outlined,
                                    size: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 5),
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

                              const SizedBox(height: 6),

                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    size: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      location,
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
                      ],
                    ),

                    const SizedBox(height: 17),

                    Container(
                      height: 1,
                      color: AppColors.sageBorder.withValues(alpha: 0.7),
                    ),

                    const SizedBox(height: 14),

                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.paleSage.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.receipt_long_outlined,
                                color: darkGreen,
                                size: 14,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'View your reports',
                                style: TextStyle(
                                  color: darkGreen,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const Spacer(),

                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: darkGreen,
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 17,
                          ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Image.asset(
          'assets/icon/facilitrack_horizontal_transparent.png',
          height: 45,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return const Text(
              'FaciliTrack',
              style: TextStyle(
                color: darkGreen,
                fontWeight: FontWeight.bold,
              ),
            );
          },
        ),
        actions: const [
          NotificationBell(),
          SizedBox(width: 8),
        ],
      ),

      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Opacity(
                  opacity: 0.035,
                  child: Image.asset(
                    'assets/icon/facilitrack_main.png',
                    width: 280,
                    height: 280,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _welcomeBanner(),

                  const SizedBox(height: 28),

                  // Your Reports heading
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 4,
                        height: 23,
                        decoration: BoxDecoration(
                          color: gold,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Your Reports',
                          style: TextStyle(
                            color: darkGreen,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.insert_chart_outlined_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ],
                  ),

                  const SizedBox(height: 7),

                  const Padding(
                    padding: EdgeInsets.only(left: 14),
                    child: Text(
                      'Keep track of your submitted facility concerns.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),

                  const SizedBox(height: 17),

                  StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                    stream: _reportsStream,
                    builder: (context, snapshot) {
                      int totalCount = 0;
                      int pendingCount = 0;
                      Map<String, dynamic>? latestReport;

                      if (snapshot.hasData &&
                          snapshot.data!.docs.isNotEmpty) {
                        final docs = [...snapshot.data!.docs]
                          ..sort(
                                (a, b) => compareNewestFirst(
                              a.data(),
                              b.data(),
                            ),
                          );

                        totalCount = docs.length;

                        pendingCount = docs.where((doc) {
                          final data = doc.data();

                          return (data['status'] ?? 'Pending')
                              .toString()
                              .toLowerCase() ==
                              'pending';
                        }).length;

                        latestReport = docs.first.data();
                      }

                      return Column(
                        children: [
                          Row(
                            children: [
                              _overviewCard(
                                title: 'Total Reports',
                                count: totalCount,
                                icon: Icons.assignment_outlined,
                                accent: darkGreen,
                                tint: AppColors.sage,
                              ),
                              const SizedBox(width: 13),
                              _overviewCard(
                                title: 'Pending',
                                count: pendingCount,
                                icon: Icons.access_time_rounded,
                                accent: AppColors.amber,
                                tint: AppColors.amber,
                              ),
                            ],
                          ),

                          const SizedBox(height: 17),

                          // Recent Report heading
                          Row(
                            children: [
                              const Text(
                                'Latest Activity',
                                style: TextStyle(
                                  color: darkGreen,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'YOUR UPDATES',
                                style: TextStyle(
                                  color: AppColors.textSecondary
                                      .withValues(alpha: 0.8),
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 11),

                          _recentReportCard(latestReport),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 28),

                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: gold,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'FaciliTrack • Colegio De La Ciudad De Tayabas',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.placeholder,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
