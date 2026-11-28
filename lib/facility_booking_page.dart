
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'facility_booking_model.dart';
import 'facility_booking_service.dart';
import 'ui_kit.dart';

class FacilityBookingPage extends StatefulWidget {
  final String adminRole;

  const FacilityBookingPage({
    super.key,
    required this.adminRole,
  });

  @override
  State<FacilityBookingPage> createState() =>
      _FacilityBookingPageState();
}

class _FacilityBookingPageState extends State<FacilityBookingPage> {
  final FacilityBookingService _bookingService =
  FacilityBookingService();

  final TextEditingController _purposeController =
  TextEditingController();

  final TextEditingController _facilityController =
  TextEditingController();

  DateTime selectedDate = DateTime.now();
  TimeOfDay? startTime;
  TimeOfDay? endTime;

  final List<String> facilities = [
    'AVR Room',
    'Computer Laboratory 1',
    'Computer Laboratory 2',
    'Conference Room',
    'Classroom',
    'Other Facility',
  ];

  final List<String> availableEquipment = [
    'Projector',
    'Sound System',
    'Microphone',
    'Speakers',
    'Computer / Laptop',
    'Printer',
    'Extension Cord',
    'Other Equipment',
  ];

  final Set<String> selectedEquipment = {};

  bool isSaving = false;

  @override
  void dispose() {
    _purposeController.dispose();
    _facilityController.dispose();
    super.dispose();
  }

  // FORMAT TIME FOR DISPLAY
  String _formatTime(TimeOfDay? time) {
    if (time == null) return '';

    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';

    return '$hour:$minute $period';
  }

  // FORMAT TIME FOR FIRESTORE
  String _timeForDatabase(TimeOfDay? time) {
    if (time == null) return '';

    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  int _minutes(TimeOfDay time) {
    return time.hour * 60 + time.minute;
  }

  // SELECT BOOKING DATE
  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(
        const Duration(days: 365),
      ),
    );

    if (picked != null && mounted) {
      setState(() {
        selectedDate = picked;
      });
    }
  }

  // SELECT BOOKING TIME
  Future<void> _selectTime({
    required bool isStart,
  }) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart
          ? (startTime ?? const TimeOfDay(hour: 8, minute: 0))
          : (endTime ?? const TimeOfDay(hour: 9, minute: 0)),
    );

    if (picked == null || !mounted) return;

    setState(() {
      if (isStart) {
        startTime = picked;
      } else {
        endTime = picked;
      }
    });
  }

  // GET ADMIN NAME
  Future<String> _getAdminName(String uid) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();

    final data = snapshot.data();

    return (data?['fullName'] ?? 'Admin').toString();
  }

  // SUBMIT BOOKING
  Future<void> _submitBooking() async {
    if (isSaving) return;

    final facility = _facilityController.text.trim();

    if (facility.isEmpty && selectedEquipment.isEmpty) {
      _showMessage(
        'Please select a facility or at least one equipment.',
      );
      return;
    }

    if (startTime == null || endTime == null) {
      _showMessage('Please select the booking time.');
      return;
    }

    if (_minutes(startTime!) >= _minutes(endTime!)) {
      _showMessage(
        'End time must be later than start time.',
      );
      return;
    }

    if (_purposeController.text.trim().isEmpty) {
      _showMessage(
        'Please enter the purpose of your booking.',
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Please sign in again.');
      return;
    }

    setState(() {
      isSaving = true;
    });

    try {
      // CHECK FOR EXISTING BOOKING CONFLICTS
      final conflicts =
      await _bookingService.checkBookingConflicts(
        bookingDate: selectedDate,
        startTime: _timeForDatabase(startTime),
        endTime: _timeForDatabase(endTime),
        facilityName: facility,
        equipment: selectedEquipment.toList(),
      );

      if (conflicts.isNotEmpty) {
        throw Exception(
          'Booking Conflict Detected!\n\n'
              'The following resources are unavailable:\n\n'
              '${conflicts.map((item) => '• $item').join('\n')}',
        );
      }

      // GET ADMIN INFORMATION
      final adminName = await _getAdminName(user.uid);
      final booking = FacilityBooking(
        id: '',
        facilityName: facility,
        equipment: selectedEquipment.toList(),
        bookingDate: selectedDate,
        startTime: _timeForDatabase(startTime),
        endTime: _timeForDatabase(endTime),
        purpose: _purposeController.text.trim(),
        requestedBy: user.uid,
        requestedByName: adminName,
        adminRole: widget.adminRole,
      );

      // SAVE BOOKING
      await _bookingService.createBooking(booking);

      if (!mounted) return;

      _showMessage('Booking created successfully.');

      setState(() {
        _facilityController.clear();
        _purposeController.clear();
        selectedEquipment.clear();
        startTime = null;
        endTime = null;
        selectedDate = DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;

      final message = e
          .toString()
          .replaceFirst('Exception: ', '');

      if (message.startsWith('Booking Conflict Detected!')) {
        final conflictItems = message
            .split('\n')
            .map((item) => item.trim())
            .where((item) => item.startsWith('•'))
            .map((item) => item.substring(1).trim())
            .toList();

        _showConflictDialog(conflictItems);
      } else {
        _showErrorDialog(message);
      }
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  // BOOKING CONFLICT DIALOG
  void _showConflictDialog(List<String> conflictItems) {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      height: 64,
                      width: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.event_busy_rounded,
                        color: Color(0xFFE58A22),
                        size: 34,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  const Center(
                    child: Text(
                      'Booking Conflict',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF234B3A),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  const Center(
                    child: Text(
                      'Some of your selected resources are already reserved.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'UNAVAILABLE RESOURCES',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                      color: Color(0xFF718078),
                    ),
                  ),
                  const SizedBox(height: 10),

                  ...conflictItems.map((item) {
                    final parts = item.split(' — ');
                    final resourceName = parts.first.trim();

                    final schedule = parts.length > 1
                        ? parts.sublist(1).join(' — ').trim()
                        : 'Unavailable for the selected schedule.';

                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 9),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF8F0),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFF2DFC6),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.event_busy_rounded,
                            color: Color(0xFFD88935),
                            size: 21,
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  resourceName,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF34483C),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  schedule,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.4,
                                    color: Color(0xFF85633E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 12),

                  const Text(
                    'Please select another time or remove the unavailable resources before submitting again.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 22),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(dialogContext);
                      },
                      child: const Text(
                        'Okay, Got It',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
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

  // GENERAL ERROR DIALOG
  void _showErrorDialog(String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.error_outline_rounded,
                color: Colors.redAccent,
                size: 27,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Unable to Create Booking',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: Text(
                'Okay',
                style: TextStyle(
                  color: AppColors.darkGreen,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // SNACKBAR MESSAGE
  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // INPUT DECORATION
  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 13,
      ),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.65),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: AppColors.sageBorder.withValues(alpha: 0.7),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: AppColors.sageBorder.withValues(alpha: 0.7),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(
          color: AppColors.darkGreen,
          width: 1.5,
        ),
      ),
    );
  }

  // TRANSPARENT CARD STYLE
  Widget _glassCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: const Color(0xFFE8C979).withValues(alpha: 0.85),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD6B65D).withValues(alpha: 0.13),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }

  // SECTION TITLE
  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  // SECTION CARD
  Widget _sectionCard({
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return _glassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(title, subtitle),
          const SizedBox(height: 17),
          child,
        ],
      ),
    );
  }

  // SELECTION CARD
  Widget _selectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 15,
          ),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.sageBorder.withValues(alpha: 0.7),
            ),
          ),
          child: Row(
            children: [
              Container(
                height: 39,
                width: 39,
                decoration: BoxDecoration(
                  color: AppColors.mintSoft.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: AppColors.darkGreen,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
                size: 21,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // EQUIPMENT ICON
  IconData _equipmentIcon(String equipment) {
    switch (equipment) {
      case 'Projector':
        return Icons.videocam_rounded;
      case 'Sound System':
      case 'Speakers':
        return Icons.speaker_rounded;
      case 'Microphone':
        return Icons.mic_rounded;
      case 'Computer / Laptop':
        return Icons.computer_rounded;
      case 'Printer':
        return Icons.print_rounded;
      case 'Extension Cord':
        return Icons.power_rounded;
      default:
        return Icons.devices_other_rounded;
    }
  }

  // EQUIPMENT SELECTION
  Widget _buildEquipmentSelection() {
    return Wrap(
      spacing: 9,
      runSpacing: 9,
      children: availableEquipment.map((equipment) {
        final selected = selectedEquipment.contains(equipment);

        return InkWell(
          onTap: () {
            setState(() {
              if (selected) {
                selectedEquipment.remove(equipment);
              } else {
                selectedEquipment.add(equipment);
              }
            });
          },
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.mintSoft.withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? AppColors.darkGreen
                    : AppColors.sageBorder.withValues(alpha: 0.75),
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _equipmentIcon(equipment),
                  size: 17,
                  color: AppColors.darkGreen,
                ),
                const SizedBox(width: 7),
                Text(
                  equipment,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight:
                    selected ? FontWeight.w700 : FontWeight.w500,
                    color: AppColors.darkGreen,
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Icon(
                    Icons.check_circle_rounded,
                    size: 15,
                    color: AppColors.darkGreen,
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // BUILD PAGE
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background.withValues(alpha: 0.95),
        foregroundColor: AppColors.darkGreen,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Facility Booking',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.background,
              AppColors.paleSage.withValues(alpha: 0.35),
              AppColors.background,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // HEADER BANNER
              Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.darkGreen,
                    AppColors.forest,
                  ],
                ),
                borderRadius: BorderRadius.circular(23),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.darkGreen.withValues(alpha: 0.18),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 48,
                    width: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                    ),
                    child: const Icon(
                      Icons.event_available_rounded,
                      color: Colors.white,
                      size: 25,
                    ),
                  ),
                  const SizedBox(height: 17),
                  const Text(
                    'Reserve a Facility or Equipment',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  const Text(
                    'Schedule rooms and school equipment for maintenance or other administrative tasks.',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.admin_panel_settings_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Admin Reservation',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

                // FACILITY SELECTION
                _sectionCard(
                  title: 'Facility Selection',
                  subtitle:
                  'Choose a room or facility. You may skip this if booking equipment only.',
                  child: DropdownButtonFormField<String>(
                    initialValue: _facilityController.text.isEmpty
                        ? null
                        : _facilityController.text,
                    decoration: _inputDecoration('Select Facility').copyWith(
                      prefixIcon: Icon(
                        Icons.meeting_room_rounded,
                        color: AppColors.darkGreen,
                        size: 20,
                      ),
                    ),
                    isExpanded: true,
                    icon: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppColors.darkGreen,
                    ),
                    items: facilities.map((facility) {
                      return DropdownMenuItem<String>(
                        value: facility,
                        child: Text(
                          facility,
                          style: const TextStyle(fontSize: 13),
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _facilityController.text = value ?? '';
                      });
                    },
                  ),
                ),
                const SizedBox(height: 15),

          // EQUIPMENT SELECTION
          _sectionCard(
            title: 'Equipment Selection',
            subtitle: 'Select one or more equipment items.',
            child: _buildEquipmentSelection(),
          ),
          const SizedBox(height: 15),

          // BOOKING SCHEDULE
          _sectionCard(
            title: 'Booking Schedule',
            subtitle: 'Choose the date and time for your reservation.',
            child: Column(
              children: [
                _selectionCard(
                  title: 'Booking Date',
                  subtitle:
                  '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                  icon: Icons.calendar_month_rounded,
                  onTap: _selectDate,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _selectionCard(
                        title: 'Start Time',
                        subtitle: startTime == null
                            ? 'Select time'
                            : _formatTime(startTime),
                        icon: Icons.play_circle_outline_rounded,
                        onTap: () => _selectTime(isStart: true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _selectionCard(
                        title: 'End Time',
                        subtitle: endTime == null
                            ? 'Select time'
                            : _formatTime(endTime),
                        icon: Icons.stop_circle_outlined,
                        onTap: () => _selectTime(isStart: false),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),

          // BOOKING PURPOSE
          _sectionCard(
            title: 'Booking Purpose',
            subtitle:
            'Explain why the facility or equipment is needed.',
            child: TextField(
              controller: _purposeController,
              maxLines: 4,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.darkGreen,
              ),
              decoration: _inputDecoration(
                'Enter booking purpose...',
              ).copyWith(
                alignLabelWithHint: true,
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(bottom: 58),
                  child: Icon(
                    Icons.edit_note_rounded,
                    color: AppColors.darkGreen,
                    size: 21,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 22),

          // SUBMIT BUTTON
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: isSaving ? null : _submitBooking,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.darkGreen,
                disabledBackgroundColor:
                AppColors.darkGreen.withValues(alpha: 0.55),
                foregroundColor: Colors.white,
                elevation: 2,
                shadowColor: AppColors.darkGreen.withValues(alpha: 0.2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: isSaving
                  ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 19,
                  ),
                  SizedBox(width: 9),
                  Text(
                    'Submit Booking',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          Center(
            child: Text(
              'Please check your selected schedule before submitting.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10.5,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ],
        ),
      ),
    ),
    ),
    );
  }
}