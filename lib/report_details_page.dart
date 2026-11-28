
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'ui_kit.dart';

class ReportDetailsPage extends StatelessWidget {
  final String reportId;
  final Map<String, dynamic> report;

  const ReportDetailsPage({
    super.key,
    required this.reportId,
    required this.report,
  });

  // Helper function for displaying report information.
  Widget _detailRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value?.toString() ?? 'Not specified',
              style: const TextStyle(
                color: AppColors.darkGreen,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // AI Assistance Card
  Widget _buildAiAssistance() {
    final label =
        report['aiAssistanceLabel'] ?? 'Prototype Suggestions';

    final suggestions =
        (report['aiSuggestions'] as List<dynamic>?) ?? [];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF3F6EF),
            Color(0xFFFFF9EC),
            Color(0xFFF8F5EB),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFDCC99B),
        ),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: Color(0xFFC49A45),
                size: 23,
              ),
              const SizedBox(width: 9),
              const Expanded(
                child: Text(
                  'FaciliTrack AI Assist',
                  style: TextStyle(
                    color: AppColors.darkGreen,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 5),

          Text(
            label.toString(),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 15),

          if (suggestions.isEmpty)
            const Text(
              'No suggestions available for this report.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            )
          else
            ...suggestions.map(
                  (suggestion) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      color: Color(0xFF789B83),
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        suggestion.toString(),
                        style: const TextStyle(
                          color: AppColors.darkGreen,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          const Divider(
            color: Color(0xFFDCC99B),
          ),

          const Text(
            'These are sample suggestions for guidance only. '
                'Please wait for the assigned admin to assess your report.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final createdAt = report['createdAt'];

    final dateSubmitted = createdAt is Timestamp
        ? createdAt.toDate().toString().split('.').first
        : 'Not available';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Report Details'),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.darkGreen,
        elevation: 0,
      ),
      body: Stack(
        children: [
          const LogoWatermark(
            centered: true,
            opacity: 0.035,
          ),
          const LogoWatermark(),

          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Report Information
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.sageBorder,
                    ),
                    boxShadow: AppShadows.soft,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report['title'] ?? 'Untitled Report',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkGreen,
                        ),
                      ),

                      const SizedBox(height: 12),

                      StatusChip(
                        (report['status'] ?? 'Pending').toString(),
                      ),

                      const Divider(height: 28),

                      _detailRow('Report ID', reportId),
                      _detailRow('Category', report['category']),
                      _detailRow('Urgency', report['urgency']),
                      _detailRow('Location', report['location']),
                      _detailRow('Date Submitted', dateSubmitted),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Description
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.sageBorder,
                    ),
                    boxShadow: AppShadows.soft,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Description',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkGreen,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        report['description'] ??
                            'No description provided.',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // AI Assistance
                _buildAiAssistance(),

                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }
}