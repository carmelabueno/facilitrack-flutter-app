
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'notification_service.dart';
import 'ui_kit.dart';

class EditReportPage extends StatefulWidget {
  final String reportId;
  final Map<String, dynamic> report;

  const EditReportPage({
    super.key,
    required this.reportId,
    required this.report,
  });

  @override
  State<EditReportPage> createState() => _EditReportPageState();
}

class _EditReportPageState extends State<EditReportPage> {
  late final TextEditingController titleController;
  late final TextEditingController descriptionController;
  late final TextEditingController locationController;
  late final TextEditingController additionalInfoController;
  late final TextEditingController dispositionReasonController;

  late String selectedCategory;
  late String selectedUrgency;
  late String selectedStatus;
  late String selectedDisposition;

  bool isSaving = false;
  bool isDeleting = false;
  bool isStaff = false;
  bool isCheckingRole = true;
  bool isLoadingReporter = false;

  String adminRole = '';
  String reporterName = 'Student reporter';

  static const List<String> technicalCategories = [
    'Computer / Laptop',
    'Projector / Display',
    'Printer / Scanner',
    'CCTV / Security Equipment',
    'Internet / Network',
    'Audio / Visual Equipment',
    'Other Technical Equipment',
  ];

  static const List<String> facilitiesCategories = [
    'Chairs / Tables / Furniture',
    'Doors / Windows / Locks',
    'Ceiling / Roof / Walls / Floors',
    'Plumbing / Water Supply',
    'Lighting / Electrical Fixtures',
    'Restrooms',
    'Other Facility Defects',
  ];

  static const List<String> categories = [
    ...technicalCategories,
    ...facilitiesCategories,
  ];

  static const List<String> statuses = [
    'Pending',
    'In Progress',
    'Needs Info',
    'Resolved',
  ];

  static const List<String> urgencies = [
    'Low',
    'Medium',
    'High',
  ];

  static const List<String> dispositions = [
    'Not Assessed',
    'For Repair',
    'For Replacement',
    'For Disposal',
  ];

  @override
  void initState() {
    super.initState();

    titleController = TextEditingController(
      text: widget.report['title']?.toString() ?? '',
    );
    descriptionController = TextEditingController(
      text: widget.report['description']?.toString() ?? '',
    );
    locationController = TextEditingController(
      text: widget.report['location']?.toString() ?? '',
    );
    additionalInfoController = TextEditingController(
      text: widget.report['additionalInfoRequested']?.toString() ?? '',
    );
    dispositionReasonController = TextEditingController(
      text: widget.report['dispositionReason']?.toString() ?? '',
    );

    selectedCategory = normalizeCategory(
      widget.report['category']?.toString() ?? '',
    );

    selectedUrgency = widget.report['urgency']?.toString() ?? 'Medium';
    if (!urgencies.contains(selectedUrgency)) {
      selectedUrgency = 'Medium';
    }

    selectedStatus = widget.report['status']?.toString() ?? 'Pending';
    if (!statuses.contains(selectedStatus)) {
      selectedStatus = 'Pending';
    }

    selectedDisposition =
        widget.report['disposition']?.toString() ?? 'Not Assessed';
    if (!dispositions.contains(selectedDisposition)) {
      selectedDisposition = 'Not Assessed';
    }

    _checkAdminRole();
    _loadReporterName();
  }

  Future<void> _loadReporterName() async {
    // Never fetch the profile of an anonymous reporter.
    if (widget.report['isAnonymous'] == true) {
      if (mounted) {
        setState(() {
          reporterName = 'Anonymous';
          isLoadingReporter = false;
        });
      }
      return;
    }

    final reporterId = widget.report['reportedBy']?.toString() ?? '';

    if (reporterId.isEmpty) return;

    if (mounted) {
      setState(() => isLoadingReporter = true);
    }

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(reporterId)
          .get();

      final userData = userDoc.data();

      // Check common profile field names.
      final possibleNames = [
        userData?['fullName'],
        userData?['name'],
        userData?['displayName'],
      ];

      String foundName = 'Student reporter';

      for (final value in possibleNames) {
        final name = value?.toString().trim() ?? '';
        if (name.isNotEmpty) {
          foundName = name;
          break;
        }
      }

      if (!mounted) return;

      setState(() {
        reporterName = foundName;
        isLoadingReporter = false;
      });
    } catch (e) {
      debugPrint('FAILED TO LOAD REPORTER NAME: $e');

      if (mounted) {
        setState(() {
          reporterName = 'Student reporter';
          isLoadingReporter = false;
        });
      }
    }
  }

  String normalizeCategory(String category) {
    switch (category) {
      case 'Furniture':
        return 'Chairs / Tables / Furniture';
      case 'Equipment':
      case 'Computer':
        return 'Other Technical Equipment';
      case 'Electrical':
        return 'Lighting / Electrical Fixtures';
      case 'Plumbing':
        return 'Plumbing / Water Supply';
      case 'Structural':
        return 'Ceiling / Roof / Walls / Floors';
      case 'Facility':
      case 'Other':
        return 'Other Facility Defects';
      default:
        return categories.contains(category)
            ? category
            : 'Other Facility Defects';
    }
  }

  bool get isAnonymous => widget.report['isAnonymous'] == true;

  bool get canDeleteReport {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid != null &&
        widget.report['reportedBy'] == uid &&
        selectedStatus == 'Pending';
  }

  Future<void> _checkAdminRole() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    if (uid == null) {
      if (mounted) setState(() => isCheckingRole = false);
      return;
    }

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      final role = userDoc.data()?['role']?.toString() ?? '';

      if (!mounted) return;

      setState(() {
        adminRole = role;
        isStaff =
            role == 'technical_admin' || role == 'facilities_admin';
        isCheckingRole = false;

        if (role == 'technical_admin' &&
            !technicalCategories.contains(selectedCategory)) {
          selectedCategory = technicalCategories.first;
        } else if (role == 'facilities_admin' &&
            !facilitiesCategories.contains(selectedCategory)) {
          selectedCategory = facilitiesCategories.first;
        }
      });
    } catch (e) {
      debugPrint('Failed to check admin role: $e');
      if (mounted) setState(() => isCheckingRole = false);
    }
  }

  List<String> get allowedCategories {
    if (adminRole == 'technical_admin') return technicalCategories;
    if (adminRole == 'facilities_admin') return facilitiesCategories;
    return categories;
  }

  String get assignedAdmin {
    if (technicalCategories.contains(selectedCategory)) {
      return 'technical_admin';
    }
    return 'facilities_admin';
  }

  String get categoryExamples {
    switch (selectedCategory) {
      case 'Computer / Laptop':
        return 'Desktop computers, laptops, monitors, keyboards, and mouse';
      case 'Projector / Display':
        return 'Projectors, classroom displays, and presentation screens';
      case 'Printer / Scanner':
        return 'Printers, scanners, paper jams, and printing problems';
      case 'CCTV / Security Equipment':
        return 'CCTV cameras and security equipment';
      case 'Internet / Network':
        return 'Wi-Fi, internet connection, routers, and network ports';
      case 'Audio / Visual Equipment':
        return 'Speakers, microphones, and audio-visual equipment';
      case 'Other Technical Equipment':
        return 'Other technical devices and equipment';
      case 'Chairs / Tables / Furniture':
        return 'Broken chairs, tables, desks, cabinets, and shelves';
      case 'Doors / Windows / Locks':
        return 'Damaged doors, windows, hinges, and locks';
      case 'Ceiling / Roof / Walls / Floors':
        return 'Roof leaks, damaged ceilings, cracked walls, and floors';
      case 'Plumbing / Water Supply':
        return 'Leaking faucets, sinks, pipes, and water supply problems';
      case 'Lighting / Electrical Fixtures':
        return 'Broken lights, switches, and electrical fixtures';
      case 'Restrooms':
        return 'Restroom fixtures, damaged cubicles, and facility problems';
      default:
        return 'Facility defects that do not fit the other categories';
    }
  }

  // Transfer a report and notify the receiving department.
  Future<void> transferReport() async {
    if (!isStaff || isSaving || isDeleting || isCheckingRole) return;

    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in again.')),
      );
      return;
    }

    final targetAdmin = adminRole == 'technical_admin'
        ? 'facilities_admin'
        : 'technical_admin';

    final targetCategories = targetAdmin == 'technical_admin'
        ? technicalCategories
        : facilitiesCategories;

    try {
      final result = await showDialog<Map<String, String>>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => _TransferReportDialog(
          targetAdmin: targetAdmin,
          targetCategories: targetCategories,
        ),
      );

      if (result == null || !mounted) return;

      final reason = result['reason']?.trim() ?? '';
      final category = result['category'] ?? '';

      if (reason.isEmpty || !targetCategories.contains(category)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please provide a valid category and reason.'),
          ),
        );
        return;
      }

      setState(() => isSaving = true);

      final db = FirebaseFirestore.instance;
      final reportRef = db.collection('defect_reports').doc(widget.reportId);

      String previousCategory = '';

      await db.runTransaction((transaction) async {
        final snapshot = await transaction.get(reportRef);

        if (!snapshot.exists) {
          throw Exception('This report no longer exists.');
        }

        final latest = snapshot.data()!;
        final currentAssignment =
        (latest['assignedAdmin'] ?? '').toString();

        if (currentAssignment != adminRole) {
          throw Exception(
            'This report is no longer assigned to your department. '
                'Please refresh the dashboard.',
          );
        }

        previousCategory = (latest['category'] ?? 'Unknown').toString();

        final history = latest['transferHistory'];
        final transferHistory = history is List
            ? List<dynamic>.from(history)
            : <dynamic>[];

        transferHistory.add({
          'fromAdmin': adminRole,
          'toAdmin': targetAdmin,
          'previousCategory': previousCategory,
          'newCategory': category,
          'reason': reason,
          'transferredBy': currentUser.uid,
          'transferredAt': Timestamp.now(),
        });

        transaction.update(reportRef, {
          'category': category,
          'assignedAdmin': targetAdmin,
          'updatedAt': FieldValue.serverTimestamp(),
          'transferHistory': transferHistory,
        });
      });

      bool notificationFailed = false;

      try {
        final adminDoc = await db
            .collection('admin_directory')
            .doc(targetAdmin)
            .get();

        final receivingAdminUid =
            adminDoc.data()?['uid']?.toString() ?? '';

        if (!adminDoc.exists || receivingAdminUid.isEmpty) {
          throw Exception(
            'The receiving admin UID is missing from admin_directory.',
          );
        }

        await NotificationService.createTransferNotification(
          receivingAdminUid: receivingAdminUid,
          reportId: widget.reportId,
          reportTitle: titleController.text.trim(),
          fromDepartment: adminRole == 'technical_admin'
              ? 'Technical Admin'
              : 'Facilities Admin',
          toDepartment: targetAdmin == 'technical_admin'
              ? 'Technical Admin'
              : 'Facilities Admin',
          previousCategory: previousCategory,
          newCategory: category,
          reason: reason,
        );
      } catch (e) {
        notificationFailed = true;
        debugPrint('TRANSFER NOTIFICATION ERROR: $e');
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            notificationFailed
                ? 'Report transferred, but the receiving admin could not be notified. Check admin_directory and Firestore Rules.'
                : 'Report transferred successfully. The receiving admin has been notified.',
          ),
          duration: const Duration(seconds: 5),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('TRANSFER REPORT ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to transfer report: $e'),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted && isSaving) {
        setState(() => isSaving = false);
      }
    }
  }

  Future<void> updateReport() async {
    if (isSaving || isDeleting || isCheckingRole) return;

    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    final location = locationController.text.trim();
    final infoRequest = additionalInfoController.text.trim();
    final dispositionReason = dispositionReasonController.text.trim();

    if (title.isEmpty || description.isEmpty || location.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please complete all fields.')),
      );
      return;
    }

    if (isStaff && selectedStatus == 'Needs Info' && infoRequest.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please explain what information is needed from the student.',
          ),
        ),
      );
      return;
    }

    if (isStaff &&
        selectedDisposition != 'Not Assessed' &&
        dispositionReason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please provide the reason for this decision.'),
        ),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in again.')),
      );
      return;
    }

    setState(() => isSaving = true);
    var notificationFailed = false;

    try {
      final db = FirebaseFirestore.instance;
      final reportRef = db.collection('defect_reports').doc(widget.reportId);

      final latestSnapshot = await reportRef.get();
      if (!latestSnapshot.exists) {
        throw Exception('This report no longer exists.');
      }

      final latestReport = latestSnapshot.data()!;
      final oldStatus = (latestReport['status'] ?? 'Pending').toString();
      final reporterId = (latestReport['reportedBy'] ?? '').toString();
      final oldAssignedAdmin =
      (latestReport['assignedAdmin'] ?? '').toString();
      final oldInfoRequest =
      (latestReport['additionalInfoRequested'] ?? '').toString();
      final oldDisposition =
      (latestReport['disposition'] ?? 'Not Assessed').toString();
      final oldDispositionReason =
      (latestReport['dispositionReason'] ?? '').toString();

      if (isStaff && oldAssignedAdmin != adminRole) {
        throw Exception(
          'You are not authorized to manage this department\'s report.',
        );
      }

      if (isStaff && assignedAdmin != oldAssignedAdmin) {
        throw Exception(
          'This category belongs to another department. '
              'Use Transfer to Another Admin to change the assignment.',
        );
      }

      final newSavedReason = selectedDisposition == 'Not Assessed'
          ? ''
          : dispositionReason;

      final updates = <String, dynamic>{
        'title': title,
        'description': description,
        'location': location,
        'urgency': selectedUrgency,
      };

      if (isStaff) {
        updates['category'] = selectedCategory;
        updates['status'] = selectedStatus;
        updates['additionalInfoRequested'] =
        selectedStatus == 'Needs Info' ? infoRequest : '';
        updates['disposition'] = selectedDisposition;
        updates['dispositionReason'] = newSavedReason;
        updates['dispositionUpdatedAt'] = FieldValue.serverTimestamp();
        updates['dispositionUpdatedBy'] = user.uid;
        updates['updatedAt'] = FieldValue.serverTimestamp();
      }

      await reportRef.update(updates);

      final statusChanged = isStaff && selectedStatus != oldStatus;
      final infoRequestChanged = isStaff &&
          selectedStatus == 'Needs Info' &&
          infoRequest != oldInfoRequest;
      final assessmentChanged = isStaff &&
          (selectedDisposition != oldDisposition ||
              newSavedReason != oldDispositionReason);

      final shouldNotify =
          statusChanged || infoRequestChanged || assessmentChanged;

      if (shouldNotify &&
          reporterId.isNotEmpty &&
          reporterId != user.uid) {
        try {
          await NotificationService.createStatusChangeNotification(
            userId: reporterId,
            reportId: widget.reportId,
            reportTitle: title,
            newStatus: selectedStatus,
            additionalInfoRequested: infoRequest,
            disposition: selectedDisposition,
            dispositionReason: newSavedReason,
          );
        } catch (e) {
          notificationFailed = true;
          debugPrint('STATUS NOTIFICATION ERROR: $e');
        }
      }

      if (!mounted) return;

      final message = notificationFailed
          ? 'Report updated, but the notification could not be created. '
          'Check Firestore Rules.'
          : 'Report updated successfully!';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );

      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('UPDATE REPORT ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update report: $e'),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  Future<void> deleteReport() async {
    if (!canDeleteReport || isDeleting || isSaving) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Report?'),
        content: const Text(
          'Are you sure you want to delete this report? '
              'The report and its associated notifications '
              'will be permanently deleted. This action cannot be undone.',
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

    setState(() => isDeleting = true);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final db = FirebaseFirestore.instance;
      final reportRef = db.collection('defect_reports').doc(widget.reportId);

      final reportSnapshot = await reportRef.get();

      if (!reportSnapshot.exists ||
          reportSnapshot.data()?['reportedBy'] != user.uid ||
          reportSnapshot.data()?['status'] != 'Pending') {
        throw Exception(
          'Only your own pending reports can be deleted.',
        );
      }

      final notificationsSnapshot = await db
          .collection('notifications')
          .where('userId', isEqualTo: user.uid)
          .get();

      final batch = db.batch();
      batch.delete(reportRef);

      for (final notification in notificationsSnapshot.docs) {
        if (notification.data()['reportId'] == widget.reportId) {
          batch.delete(notification.reference);
        }
      }

      await batch.commit();

      if (!mounted) return;

      Navigator.pop(context, true);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Report and notification deleted successfully!'),
        ),
      );
    } catch (e) {
      debugPrint('DELETE REPORT ERROR: $e');

      if (!mounted) return;

      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to delete report: $e'),
          duration: const Duration(seconds: 6),
        ),
      );
    } finally {
      if (mounted) setState(() => isDeleting = false);
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    locationController.dispose();
    additionalInfoController.dispose();
    dispositionReasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Report')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: formCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // REPORTER INFORMATION CARD
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFFF3F6EF),
                      Color(0xFFFFF9EC),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.sageBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      isAnonymous
                          ? Icons.visibility_off_outlined
                          : Icons.person_outline_rounded,
                      color: AppColors.darkGreen,
                      size: 23,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Reported by',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isAnonymous
                                ? 'Anonymous'
                                : isLoadingReporter
                                ? 'Loading reporter...'
                                : reporterName,
                            style: const TextStyle(
                              color: AppColors.darkGreen,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isAnonymous)
                      const Icon(
                        Icons.lock_outline_rounded,
                        color: AppColors.darkGreen,
                        size: 18,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Report Title',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                initialValue: selectedCategory,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(),
                ),
                items: allowedCategories.map((category) {
                  return DropdownMenuItem<String>(
                    value: category,
                    child: Text(category),
                  );
                }).toList(),
                onChanged: isStaff
                    ? (value) {
                  if (value != null) {
                    setState(() => selectedCategory = value);
                  }
                }
                    : null,
              ),
              if (!isStaff && !isCheckingRole) ...[
                const SizedBox(height: 6),
                const Text(
                  'Only administrators can change the report category.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.paleSage,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.sageBorder),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.darkGreen,
                      size: 19,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Examples of this category',
                            style: TextStyle(
                              color: AppColors.darkGreen,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            categoryExamples,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                          if (isStaff) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Assigned to: $adminRole',
                              style: const TextStyle(
                                color: AppColors.darkGreen,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: descriptionController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: locationController,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                initialValue: selectedUrgency,
                decoration: const InputDecoration(
                  labelText: 'Urgency',
                  border: OutlineInputBorder(),
                ),
                items: urgencies.map((urgency) {
                  return DropdownMenuItem<String>(
                    value: urgency,
                    child: Text(urgency),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => selectedUrgency = value);
                  }
                },
              ),
              const SizedBox(height: 15),
              if (isStaff)
                DropdownButtonFormField<String>(
                  initialValue: selectedStatus,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    border: OutlineInputBorder(),
                  ),
                  items: statuses.map((status) {
                    return DropdownMenuItem<String>(
                      value: status,
                      child: Text(status),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => selectedStatus = value);
                    }
                  },
                )
              else
                TextFormField(
                  key: ValueKey('status-$selectedStatus'),
                  initialValue: selectedStatus,
                  enabled: false,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    helperText:
                    'Only administrators can change the status.',
                    border: OutlineInputBorder(),
                  ),
                ),
              if (isStaff && selectedStatus == 'Needs Info') ...[
                const SizedBox(height: 15),
                TextField(
                  controller: additionalInfoController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Additional Info Requested',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              const SizedBox(height: 15),
              if (isStaff) ...[
                DropdownButtonFormField<String>(
                  initialValue: selectedDisposition,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Disposition Decision',
                    border: OutlineInputBorder(),
                  ),
                  items: dispositions.map((disposition) {
                    return DropdownMenuItem<String>(
                      value: disposition,
                      child: Text(disposition),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => selectedDisposition = value);
                    }
                  },
                ),
                if (selectedDisposition != 'Not Assessed') ...[
                  const SizedBox(height: 15),
                  TextField(
                    controller: dispositionReasonController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Disposition Reason / Notes',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 25),
              ElevatedButton.icon(
                onPressed: isSaving ? null : updateReport,
                icon: isSaving
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.save_rounded),
                label: Text(isSaving ? 'Saving Changes...' : 'Save Changes'),
              ),
              if (isStaff) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: isSaving ? null : transferReport,
                  icon: const Icon(Icons.swap_horiz_rounded),
                  label: const Text('Transfer to Other Admin'),
                ),
              ],
              if (canDeleteReport) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: isDeleting ? null : deleteReport,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(isDeleting ? 'Deleting...' : 'Delete Report'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Transfer dialog.
class _TransferReportDialog extends StatefulWidget {
  final String targetAdmin;
  final List<String> targetCategories;

  const _TransferReportDialog({
    required this.targetAdmin,
    required this.targetCategories,
  });

  @override
  State<_TransferReportDialog> createState() => _TransferReportDialogState();
}

class _TransferReportDialogState extends State<_TransferReportDialog> {
  final TextEditingController reasonController = TextEditingController();
  late String newCategory;

  @override
  void initState() {
    super.initState();
    newCategory = widget.targetCategories.first;
  }

  @override
  void dispose() {
    reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(
            Icons.swap_horiz_rounded,
            color: AppColors.darkGreen,
          ),
          SizedBox(width: 8),
          Expanded(child: Text('Transfer Report')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Transfer this report to the correct department.',
            ),
            const SizedBox(height: 16),
            const Text(
              'Receiving Department',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            InputDecorator(
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
              ),
              child: Text(
                widget.targetAdmin == 'technical_admin'
                    ? 'Technical Admin'
                    : 'Facilities Admin',
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: newCategory,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Correct Category',
                border: OutlineInputBorder(),
              ),
              items: widget.targetCategories.map((category) {
                return DropdownMenuItem<String>(
                  value: category,
                  child: Text(
                    category,
                    overflow: TextOverflow.ellipsis,
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => newCategory = value);
                }
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Reason for Transfer',
                hintText:
                'Explain why this report belongs to the other department.',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: () {
            final reason = reasonController.text.trim();

            if (reason.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Please provide a reason for the transfer.',
                  ),
                ),
              );
              return;
            }

            Navigator.of(context).pop(<String, String>{
              'category': newCategory,
              'reason': reason,
            });
          },
          icon: const Icon(Icons.send_rounded),
          label: const Text('Transfer'),
        ),
      ],
    );
  }
}