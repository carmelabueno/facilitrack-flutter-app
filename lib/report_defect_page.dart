import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'notification_service.dart';
import 'ui_kit.dart';

enum _DuplicateDecision { goBack, submitAnyway }

class ReportDefectPage extends StatefulWidget {
  const ReportDefectPage({super.key});

  @override
  State<ReportDefectPage> createState() => _ReportDefectPageState();
}

class _ReportDefectPageState extends State<ReportDefectPage> {
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final locationController = TextEditingController();

  String? selectedCategory;
  String? selectedUrgency;

  bool categoryHasError = false;
  bool urgencyHasError = false;
  bool isSubmitting = false;
  bool isAnonymous = false;
  final ImagePicker _picker = ImagePicker();

  XFile? selectedMedia;

  bool isPickingMedia = false;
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

  String getAssignedAdmin(String category) {
    return technicalCategories.contains(category)
        ? 'technical_admin'
        : 'facilities_admin';
  }

  String getAssignedDepartment(String category) {
    return technicalCategories.contains(category)
        ? 'technical'
        : 'facilities';
  }

  bool _hasLetter(String value) =>
      RegExp(r'[a-zA-Z]').hasMatch(value);

  bool _hasMeaningfulText(String value) {
    return RegExp(r'[a-zA-Z]')
        .allMatches(value.trim())
        .length >=
        3;
  }

  String? _validateTitle(String value) {
    final text = value.trim();

    if (text.isEmpty) return 'Please enter a report title.';
    if (text.length < 5) {
      return 'Title must be at least 5 characters.';
    }
    if (!_hasMeaningfulText(text)) {
      return 'Please enter a meaningful title, not symbols only.';
    }

    return null;
  }

  String? _validateDescription(String value) {
    final text = value.trim();

    if (text.isEmpty) return 'Please describe the defect.';
    if (text.length < 15) {
      return 'Description must be at least 15 characters.';
    }
    if (!_hasLetter(text)) {
      return 'Description must contain actual words.';
    }

    final letters = RegExp(r'[a-zA-Z]').allMatches(text).length;
    if (letters < 8) {
      return 'Please provide more details about the defect.';
    }

    return null;
  }

  String? _validateLocation(String value) {
    final text = value.trim();

    if (text.isEmpty) return 'Please enter the defect location.';
    if (!_hasMeaningfulText(text)) {
      return 'Enter a valid location, e.g. Room 203.';
    }

    return null;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
  Future<void> _showMediaOptions() async {
    if (isSubmitting || isPickingMedia) return;

    showModalBottomSheet(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take a Photo'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickMedia(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose Photo or Video'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _pickMedia(ImageSource.gallery);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickMedia(ImageSource source) async {
    if (isSubmitting || isPickingMedia) return;

    setState(() => isPickingMedia = true);

    try {
      final XFile? file;

      if (source == ImageSource.camera) {
        file = await _picker.pickImage(
          source: ImageSource.camera,
        );
      } else {
        file = await _picker.pickMedia();
      }

      if (file == null || !mounted) return;

      final extension = file.name.split('.').last.toLowerCase();

      const allowedExtensions = ['jpg', 'jpeg', 'png', 'mp4'];

      if (!allowedExtensions.contains(extension)) {
        _showMessage('Only JPG, PNG, and MP4 files are allowed.');
        return;
      }

      final fileSize = await file.length();

      if (fileSize > 20 * 1024 * 1024) {
        _showMessage('File size must not exceed 20 MB.');
        return;
      }

      if (!mounted) return;

      setState(() {
        selectedMedia = file;
      });
    } catch (error) {
      _showMessage('Unable to select media. Please try again.');
      debugPrint('Media selection error: $error');
    } finally {
      if (mounted) {
        setState(() => isPickingMedia = false);
      }
    }
  }

  void _removeMedia() {
    setState(() {
      selectedMedia = null;
    });
  }
  List<String> _generateAiSuggestions() {
    final category = selectedCategory ?? '';
    final description = descriptionController.text.toLowerCase();

    if (category == 'Computer / Laptop') {
      return [
        'Check whether the device is properly connected to its power source.',
        'Take note of any error messages displayed on the screen.',
        'Avoid attempting internal repairs. Refer the issue to the Technical Admin.',
      ];
    }

    if (category == 'Projector / Display') {
      return [
        'Check whether the display cable is properly connected.',
        'Note any error message or unusual display behavior.',
        'Request assistance from the Technical Admin if the issue continues.',
      ];
    }

    if (category == 'Internet / Network') {
      return [
        'Check whether other nearby devices are experiencing the same issue.',
        'Take note of when the connection problem started.',
        'Refer network-related concerns to the Technical Admin.',
      ];
    }

    if (category == 'Printer / Scanner') {
      return [
        'Check whether the device displays an error message.',
        'Note whether the issue affects printing, scanning, or both.',
        'Request assistance from the Technical Admin.',
      ];
    }

    if (category == 'Lighting / Electrical Fixtures') {
      return [
        'Keep the affected area clear if there is a visible electrical concern.',
        'Avoid touching or attempting to repair the fixture.',
        'Report the issue to authorized maintenance personnel.',
      ];
    }

    if (category == 'Plumbing / Water Supply') {
      return [
        'Describe whether the issue involves leakage or water supply.',
        'Keep the affected area clear if it becomes slippery.',
        'Request assistance from authorized maintenance personnel.',
      ];
    }

    if (category == 'Restrooms') {
      return [
        'Specify the affected restroom and exact location.',
        'Describe the sanitation, plumbing, or fixture concern.',
        'Notify the Facilities Admin for assessment.',
      ];
    }

    if (category.contains('Furniture') ||
        category.contains('Doors') ||
        category.contains('Ceiling') ||
        category.contains('Other Facility')) {
      return [
        'Identify the exact location of the affected facility.',
        'Keep the affected area clear if it may pose a safety concern.',
        'Request an inspection from the Facilities Admin.',
      ];
    }

    if (description.contains('broken') ||
        description.contains('damaged')) {
      return [
        'Describe the damaged part and its exact location.',
        'Avoid using the affected equipment if it may be unsafe.',
        'Request an inspection from the assigned maintenance team.',
      ];
    }

    return [
      'Provide a clear description of the defect.',
      'Include the exact location and any visible signs of the problem.',
      'Wait for the assigned admin to assess the reported issue.',
    ];
  }
  String _normalizeLocation(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  Set<String> _getMeaningfulWords(String title, String description) {
    const ignoredWords = {
      'the', 'and', 'for', 'with', 'from', 'this', 'that',
      'there', 'here', 'has', 'have', 'had', 'was', 'were',
      'are', 'not', 'but', 'its', 'into', 'near', 'when',
      'where', 'while', 'because', 'please', 'problem',
      'issue', 'defect', 'does', 'will', 'after', 'even',
      'though', 'then', 'pressing',
    };

    final words = ('$title $description')
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'));

    return words
        .where((word) => word.length >= 3 && !ignoredWords.contains(word))
        .toSet();
  }

  bool _isPotentiallySimilar(
      Map<String, dynamic> existing,
      String newTitle,
      String newDescription,
      String newLocation,
      ) {
    final oldLocation = (existing['location'] ?? '').toString();

    if (_normalizeLocation(oldLocation) !=
        _normalizeLocation(newLocation)) {
      return false;
    }

    final oldTitle = (existing['title'] ?? '').toString();
    final oldDescription = (existing['description'] ?? '').toString();

    if (oldTitle.trim().toLowerCase() == newTitle.trim().toLowerCase()) {
      return true;
    }

    final oldWords = _getMeaningfulWords(oldTitle, oldDescription);
    final newWords = _getMeaningfulWords(newTitle, newDescription);

    return newWords.intersection(oldWords).length >= 2;
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
  _findPossibleDuplicates({
    required String userId,
    required String title,
    required String description,
    required String location,
    required String category,
  }) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('defect_reports')
        .where('reportedBy', isEqualTo: userId)
        .get();

    debugPrint(
      '[FaciliTrack] Duplicate check fetched '
          '${snapshot.docs.length} of this user’s reports.',
    );

    final matches = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

    for (final doc in snapshot.docs) {
      final data = doc.data();

      if ((data['category'] ?? '').toString() != category) {
        continue;
      }

      final status =
      (data['status'] ?? '').toString().trim().toLowerCase();

      if (status != 'pending' && status != 'in progress') {
        continue;
      }

      if (_isPotentiallySimilar(
        data,
        title,
        description,
        location,
      )) {
        matches.add(doc);
      }
    }

    debugPrint(
      '[FaciliTrack] Possible duplicate matches: ${matches.length}',
    );

    return matches;
  }


  Future<_DuplicateDecision?> _confirmPossibleDuplicates(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> duplicates,
      ) async {
    if (duplicates.isEmpty || !mounted) return null;

    return showDialog<_DuplicateDecision>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 24,
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAF6),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.9),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkGreen.withValues(alpha: 0.16),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // HEADER
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(23),
                    topRight: Radius.circular(23),
                  ),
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
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.17),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.orange.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFFFFC078),
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Possible Similar Report',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Please review before submitting',
                            style: TextStyle(
                              color: Color(0xFFD9E8DC),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // CONTENT
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF4E6),
                          borderRadius: BorderRadius.circular(14),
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
                                'We found active reports that may describe '
                                    'the same defect at this location. '
                                    'Please check them before continuing.',
                                style: TextStyle(
                                  color: Colors.brown.shade800,
                                  fontSize: 12,
                                  height: 1.45,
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
                              'Existing Reports',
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
                              '${duplicates.length} found',
                              style: const TextStyle(
                                color: Color(0xFFB96822),
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 11),

                      ...duplicates.take(3).map((doc) {
                        final data = doc.data();

                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(13),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(
                              color: AppColors.sageBorder,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.darkGreen.withValues(
                                  alpha: 0.04,
                                ),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.description_outlined,
                                    color: AppColors.darkGreen,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      (data['title'] ?? 'Untitled report')
                                          .toString(),
                                      style: const TextStyle(
                                        color: AppColors.darkGreen,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _duplicateInfoRow(
                                Icons.location_on_outlined,
                                'Location',
                                (data['location'] ?? 'Unknown').toString(),
                              ),
                              const SizedBox(height: 6),
                              _duplicateInfoRow(
                                Icons.circle_outlined,
                                'Status',
                                (data['status'] ?? 'Pending').toString(),
                              ),
                            ],
                          ),
                        );
                      }),

                      if (duplicates.length > 3)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'And ${duplicates.length - 3} more possible match(es).',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                      const SizedBox(height: 5),

                      const Text(
                        'These reports may still describe different defects. '
                            'You can continue if this is a new issue.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // BUTTONS
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.of(dialogContext).pop(
                            _DuplicateDecision.goBack,
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.darkGreen,
                          side: const BorderSide(
                            color: AppColors.sageBorder,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Go Back',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(dialogContext).pop(
                            _DuplicateDecision.submitAnyway,
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.darkGreen,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Submit Anyway',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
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
  }

  Widget _duplicateInfoRow(
      IconData icon,
      String label,
      String value,
      ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 15,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: 7),
        Text(
          '$label: ',
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.darkGreen,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> submitReport() async {
    if (isSubmitting) return;

    FocusScope.of(context).unfocus();

    final category = selectedCategory;
    final urgency = selectedUrgency;

    setState(() {
      categoryHasError = category == null;
      urgencyHasError = urgency == null;
    });

    if (category == null || urgency == null) {
      if (category == null && urgency == null) {
        _showMessage('Please select a category and urgency level.');
      } else if (category == null) {
        _showMessage('Please select a category.');
      } else {
        _showMessage('Please select an urgency level.');
      }
      return;
    }

    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    final location = locationController.text.trim();

    final titleError = _validateTitle(title);
    if (titleError != null) {
      _showMessage(titleError);
      return;
    }

    final descriptionError = _validateDescription(description);
    if (descriptionError != null) {
      _showMessage(descriptionError);
      return;
    }

    final locationError = _validateLocation(location);
    if (locationError != null) {
      _showMessage(locationError);
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showMessage('Please log in to submit a report.');
      return;
    }

    setState(() => isSubmitting = true);

    try {
      final db = FirebaseFirestore.instance;

      List<QueryDocumentSnapshot<Map<String, dynamic>>> duplicates;

      try {
        duplicates = await _findPossibleDuplicates(
          userId: user.uid,
          title: title,
          description: description,
          location: location,
          category: category,
        );
      } on FirebaseException catch (error, stackTrace) {
        debugPrint(
          '[FaciliTrack] Duplicate check Firebase error: '
              '${error.code} - ${error.message}',
        );
        debugPrint('$stackTrace');

        _showMessage(
          'Could not check duplicates (${error.code}). '
              'No report was submitted.',
        );
        return;
      } catch (error, stackTrace) {
        debugPrint('[FaciliTrack] Duplicate check error: $error');
        debugPrint('$stackTrace');

        _showMessage(
          'Could not check duplicates. No report was submitted.',
        );
        return;
      }

      if (duplicates.isNotEmpty) {
        final decision = await _confirmPossibleDuplicates(duplicates);

        if (!mounted) return;

        if (decision != _DuplicateDecision.submitAnyway) {
          debugPrint('[FaciliTrack] Submission cancelled by user.');
          return;
        }
      }

      if (!mounted) return;

      debugPrint('[FaciliTrack] Submission approved; creating report.');

      final reportRef = db.collection('defect_reports').doc();
      final batch = db.batch();
      final assignedRole = getAssignedAdmin(category);
      final assignedDepartment = getAssignedDepartment(category);

      // Save a standardized and organized defect report.
      batch.set(reportRef, {
        // Identification
        'reportId': reportRef.id,

        // Original fields preserved for compatibility
        'title': title,
        'category': category,
        'description': description,
        'location': location,
        'urgency': urgency,
        'status': 'Pending',
        'reportedBy': user.uid,
        'assignedAdmin': assignedRole,

        // Additional fields for easier filtering and organization
        'urgencyLevel': urgency.toLowerCase(),
        'assignedDepartment': assignedDepartment,
        'locationNormalized': _normalizeLocation(location),

        // Anonymous Reporting
        'isAnonymous': isAnonymous,

        // AI Assistance
        'aiAssistanceLabel': 'Prototype Suggestions',
        'aiSuggestions': _generateAiSuggestions(),

        // Attachment Information
        'hasAttachment': selectedMedia != null,
        'attachmentName': selectedMedia?.name,
        'attachmentType': selectedMedia == null
            ? null
            : selectedMedia!.name.toLowerCase().endsWith('.mp4')
            ? 'video'
            : 'image',
        'attachmentSize': selectedMedia == null
            ? null
            : await selectedMedia!.length(),
        'attachmentStorageStatus': selectedMedia == null
            ? 'none'
            : 'local_only_prototype',

        // Timestamps
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Notify the student who submitted the report.
      NotificationService.addSubmittedToBatch(
        batch,
        userId: user.uid,
        reportId: reportRef.id,
        reportTitle: title,
      );

      // Find the assigned admin based on the report category.
      final adminDoc =
      await db.collection('admin_directory').doc(assignedRole).get();

      final adminData = adminDoc.data();
      final adminUid = adminData?['uid'];

      debugPrint('[FaciliTrack] Assigned role: $assignedRole');
      debugPrint('[FaciliTrack] Admin document exists: ${adminDoc.exists}');
      debugPrint('[FaciliTrack] Admin UID from directory: $adminUid');
      debugPrint('[FaciliTrack] Current user UID: ${user.uid}');
      debugPrint('[FaciliTrack] Report ID: ${reportRef.id}');

      if (adminUid is String && adminUid.isNotEmpty) {
        final adminNotificationRef =
        db.collection('admin_notifications').doc();

        batch.set(adminNotificationRef, {
          'userId': adminUid,
          'recipientRole': 'admin',
          'reportId': reportRef.id,
          'title': 'New Defect Report',
          'message':
          'A new report "$title" has been submitted and requires your review.',
          'type': 'report_submitted',
          'isRead': false,
          'notificationStatus': 'unread',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        debugPrint(
          '[FaciliTrack] Admin UID not found for role: $assignedRole',
        );
      }

      await batch.commit();
      debugPrint('[FaciliTrack] AI label: Prototype Suggestions');
      debugPrint('[FaciliTrack] AI suggestions: ${_generateAiSuggestions()}');
      debugPrint('[FaciliTrack] Has attachment: ${selectedMedia != null}');

      final check = await reportRef.get(
        const GetOptions(source: Source.server),
      );

      if (!mounted) return;

      if (check.exists) {
        _showMessage('Defect report submitted successfully!');
        Navigator.pop(context);
      } else {
        _showMessage('Report verification failed. Please try again.');
      }
    } on FirebaseException catch (error, stackTrace) {
      debugPrint(
        '[FaciliTrack] Report submission Firebase error: '
            '${error.code} - ${error.message}',
      );
      debugPrint('$stackTrace');

      _showMessage(
        'Firebase error (${error.code}): ${error.message ?? ''}',
      );
    } catch (error, stackTrace) {
      debugPrint('[FaciliTrack] Report submission error: $error');
      debugPrint('$stackTrace');

      _showMessage('Failed to submit report. Please try again.');
    } finally {
      if (mounted) {
        setState(() => isSubmitting = false);
      }
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report a Defect')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: formCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: titleController,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Report Title',
                  hintText: 'Example: Broken Electric Fan',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              DropdownButtonFormField<String>(
                initialValue: selectedCategory,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Category *',
                  hintText: 'Select a category',
                  helperText:
                  'Choose the category that best matches the defect.',
                  border: const OutlineInputBorder(),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: categoryHasError ? Colors.red : Colors.grey,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: categoryHasError
                          ? Colors.red
                          : AppColors.darkGreen,
                      width: 2,
                    ),
                  ),
                  errorText: categoryHasError
                      ? 'Please select a category.'
                      : null,
                ),
                items: [
                  const DropdownMenuItem<String>(
                    enabled: false,
                    child: Text(
                      'TECHNICAL',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  ...technicalCategories.map(
                        (category) => DropdownMenuItem<String>(
                      value: category,
                      child: Text(category),
                    ),
                  ),
                  const DropdownMenuItem<String>(
                    enabled: false,
                    child: Text(
                      'FACILITIES',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  ...facilitiesCategories.map(
                        (category) => DropdownMenuItem<String>(
                      value: category,
                      child: Text(category),
                    ),
                  ),
                ],
                onChanged: isSubmitting
                    ? null
                    : (value) {
                  setState(() {
                    selectedCategory = value;
                    categoryHasError = value == null;
                  });
                },
              ),
              const SizedBox(height: 15),
              TextField(
                controller: descriptionController,
                onChanged: (_) => setState(() {}),
                textCapitalization: TextCapitalization.sentences,
                maxLength: 1000,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Describe the problem...',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: locationController,
                textCapitalization: TextCapitalization.words,
                maxLength: 150,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'Example: Room 203',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),

              const Text(
                'Photo or Video',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              InkWell(
                onTap: isSubmitting || isPickingMedia
                    ? null
                    : _showMediaOptions,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.paleSage.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.sageBorder,
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.cloud_upload_outlined,
                        size: 35,
                        color: const Color(0xFFC49A45),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isPickingMedia
                            ? 'Opening media picker...'
                            : 'Add a Photo or Video',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkGreen,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'JPG, PNG, or MP4 · Up to 20 MB',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: isSubmitting || isPickingMedia
                            ? null
                            : _showMediaOptions,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Choose File'),
                      ),
                    ],
                  ),
                ),
              ),

              if (selectedMedia != null) ...[
                const SizedBox(height: 12),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.sageBorder),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!selectedMedia!.name.toLowerCase().endsWith('.mp4'))
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.file(
                            File(selectedMedia!.path),
                            width: double.infinity,
                            height: 180,
                            fit: BoxFit.cover,
                          ),
                        )
                      else
                        Container(
                          height: 120,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: AppColors.paleSage,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.play_circle_outline,
                            size: 55,
                            color: AppColors.darkGreen,
                          ),
                        ),

                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              selectedMedia!.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            onPressed: isSubmitting ? null : _removeMedia,
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            tooltip: 'Remove attachment',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (selectedCategory != null) ...[
                const SizedBox(height: 20),

                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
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
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.psychology_outlined,
                            color: const Color(0xFFC49A45),
                            size: 28,
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'FaciliTrack AI Assist',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 5),

                      const Text(
                        'Prototype Suggestions',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkGreen,
                        ),
                      ),

                      const SizedBox(height: 12),

                      const Text(
                        'Suggested actions based on the selected category:',
                        style: TextStyle(fontSize: 13),
                      ),

                      const SizedBox(height: 10),

                      ..._generateAiSuggestions().map(
                            (suggestion) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                color: const Color(0xFF789B83),
                                size: 18,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  suggestion,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const Divider(),

                      const Text(
                        'These are sample recommendations only. '
                            'They are not actual ML predictions or a substitute '
                            'for an authorized inspection.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 15),

              const SizedBox(height: 15),

              DropdownButtonFormField<String>(
                initialValue: selectedUrgency,
                decoration: InputDecoration(
                  labelText: 'Urgency *',
                  hintText: 'Select urgency level',
                  helperText: 'Choose how urgent the defect is.',
                  border: const OutlineInputBorder(),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: urgencyHasError ? Colors.red : Colors.grey,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: urgencyHasError
                          ? Colors.red
                          : AppColors.darkGreen,
                      width: 2,
                    ),
                  ),
                  errorText: urgencyHasError
                      ? 'Please select an urgency level.'
                      : null,
                ),
                items: const [
                  DropdownMenuItem(value: 'Low', child: Text('Low')),
                  DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                  DropdownMenuItem(value: 'High', child: Text('High')),
                ],
                onChanged: isSubmitting
                    ? null
                    : (value) {
                  setState(() {
                    selectedUrgency = value;
                    urgencyHasError = value == null;
                  });
                },
              ),

              const SizedBox(height: 20),

// Anonymous Reporting Toggle
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFF3F6EF),
                      Color(0xFFFFF9EC),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: AppColors.sageBorder,
                  ),
                ),
                child: SwitchListTile(
                  value: isAnonymous,
                  onChanged: isSubmitting
                      ? null
                      : (value) {
                    setState(() {
                      isAnonymous = value;
                    });
                  },
                  activeThumbColor: AppColors.darkGreen,
                  secondary: const Icon(
                    Icons.visibility_off_outlined,
                    color: Color(0xFFC49A45),
                    size: 26,
                  ),
                  title: const Text(
                    'Submit Anonymously',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: AppColors.darkGreen,
                    ),
                  ),
                  subtitle: const Text(
                    'Hide your name from the assigned admin. '
                        'You can still track your report.',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                ),
              ),

              const SizedBox(height: 25),

              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  onPressed: isSubmitting ? null : submitReport,
                  icon: isSubmitting
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(Icons.send),
                  label: Text(
                    isSubmitting
                        ? 'Checking / Submitting...'
                        : 'Submit Report',
                  ),
                ),
              ),

            ],
          ),
        ),
      ),
    );
  }
}