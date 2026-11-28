
import 'package:cloud_firestore/cloud_firestore.dart';

import 'facility_booking_model.dart';

class FacilityBookingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _firestore.collection('facility_bookings');

  // CREATE BOOKING

  Future<String> createBooking(FacilityBooking booking) async {
    // Check existing bookings for the selected date.
    final conflicts = await checkBookingConflicts(
      bookingDate: booking.bookingDate,
      startTime: booking.startTime,
      endTime: booking.endTime,
      facilityName: booking.facilityName,
      equipment: booking.equipment,
    );

    if (conflicts.isNotEmpty) {
      throw Exception(
        'Booking Conflict Detected!\n\n'
            'The following resources are unavailable:\n\n'
            '${conflicts.map((item) => '• $item').join('\n')}\n\n'
            'Please choose another time or remove the unavailable resources.',
      );
    }

    final docRef = _bookings.doc();

    await docRef.set({
      ...booking.toMap(),
      'status': 'confirmed',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return docRef.id;
  }

  // CHECK BOOKING CONFLICTS
  Future<List<String>> checkBookingConflicts({
    required DateTime bookingDate,
    required String startTime,
    required String endTime,
    String facilityName = '',
    List<String> equipment = const [],
    String? excludeBookingId,
  }) async {
    final snapshot = await _bookings
        .where(
      'bookingDate',
      isGreaterThanOrEqualTo: Timestamp.fromDate(
        DateTime(
          bookingDate.year,
          bookingDate.month,
          bookingDate.day,
        ),
      ),
    )
        .where(
      'bookingDate',
      isLessThan: Timestamp.fromDate(
        DateTime(
          bookingDate.year,
          bookingDate.month,
          bookingDate.day + 1,
        ),
      ),
    )
        .get();

    final existingBookings = snapshot.docs
        .where((doc) => doc.id != excludeBookingId)
        .map((doc) => FacilityBooking.fromMap(doc.id, doc.data()))
        .where((booking) => booking.status.toLowerCase() != 'cancelled')
        .toList();

    final requestedBooking = FacilityBooking(
      id: '',
      facilityName: facilityName,
      equipment: equipment,
      bookingDate: bookingDate,
      startTime: startTime,
      endTime: endTime,
      purpose: '',
      requestedBy: '',
      requestedByName: '',
      adminRole: '',
    );

    return _findConflicts(
      requestedBooking,
      existingBookings,
    );
  }

  // FIND CONFLICTING ROOMS OR EQUIPMENT

  List<String> _findConflicts(
      FacilityBooking requested,
      List<FacilityBooking> existingBookings,
      ) {
    final conflicts = <String>{};

    int? toMinutes(String time) {
      final parts = time.split(':');
      if (parts.length != 2) return null;

      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);

      if (hour == null ||
          minute == null ||
          hour < 0 ||
          hour > 23 ||
          minute < 0 ||
          minute > 59) {
        return null;
      }

      return hour * 60 + minute;
    }

    String formatTime(String time) {
      final parts = time.split(':');
      if (parts.length != 2) return time;

      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);

      if (hour == null || minute == null) return time;

      final period = hour >= 12 ? 'PM' : 'AM';
      final displayHour = hour % 12 == 0 ? 12 : hour % 12;

      return '$displayHour:${minute.toString().padLeft(2, '0')} $period';
    }

    final requestedStart = toMinutes(requested.startTime);
    final requestedEnd = toMinutes(requested.endTime);

    if (requestedStart == null ||
        requestedEnd == null ||
        requestedStart >= requestedEnd) {
      throw Exception('Invalid booking time.');
    }

    for (final existing in existingBookings) {
      final sameDate =
          existing.bookingDate.year == requested.bookingDate.year &&
              existing.bookingDate.month == requested.bookingDate.month &&
              existing.bookingDate.day == requested.bookingDate.day;

      if (!sameDate) continue;

      final existingStart = toMinutes(existing.startTime);
      final existingEnd = toMinutes(existing.endTime);

      if (existingStart == null || existingEnd == null) continue;

      final overlaps =
          requestedStart < existingEnd &&
              requestedEnd > existingStart;

      if (!overlaps) continue;

      final schedule =
          '${formatTime(existing.startTime)} - '
          '${formatTime(existing.endTime)}';

      if (requested.facilityName.trim().isNotEmpty &&
          requested.facilityName.toLowerCase().trim() ==
              existing.facilityName.toLowerCase().trim()) {
        conflicts.add(
          '${requested.facilityName} — Already booked from $schedule.',
        );
      }

      for (final item in requested.equipment) {
        final alreadyBooked = existing.equipment.any(
              (existingItem) =>
          existingItem.toLowerCase().trim() ==
              item.toLowerCase().trim(),
        );

        if (alreadyBooked) {
          conflicts.add(
            '$item — Already booked from $schedule.',
          );
        }
      }
    }

    return conflicts.toList();
  }

  // ALL BOOKINGS
  Stream<List<FacilityBooking>> watchBookings() {
    return _bookings
        .orderBy('bookingDate')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
          .map(
            (doc) => FacilityBooking.fromMap(
          doc.id,
          doc.data(),
        ),
      )
          .toList(),
    );
  }

  // BOOKINGS BY ADMIN ROLE
  Stream<List<FacilityBooking>> watchBookingsByRole(
      String adminRole,
      ) {
    return _bookings
        .where('adminRole', isEqualTo: adminRole)
        .orderBy('bookingDate')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
          .map(
            (doc) => FacilityBooking.fromMap(
          doc.id,
          doc.data(),
        ),
      )
          .toList(),
    );
  }

  // BOOKINGS FOR A SELECTED DATE
  Future<List<FacilityBooking>> getBookingsForDate(
      DateTime date,
      ) async {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    final snapshot = await _bookings
        .where(
      'bookingDate',
      isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
    )
        .where(
      'bookingDate',
      isLessThan: Timestamp.fromDate(endOfDay),
    )
        .get();

    return snapshot.docs
        .map(
          (doc) => FacilityBooking.fromMap(
        doc.id,
        doc.data(),
      ),
    )
        .toList();
  }

  // UPDATE BOOKING
  Future<void> updateBooking(
      String bookingId,
      Map<String, dynamic> updates,
      ) async {
    updates['updatedAt'] = FieldValue.serverTimestamp();

    await _bookings.doc(bookingId).update(updates);
  }

  // CANCEL BOOKING
  Future<void> cancelBooking(String bookingId) async {
    await _bookings.doc(bookingId).update({
      'status': 'cancelled',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // DELETE BOOKING
  Future<void> deleteBooking(String bookingId) async {
    await _bookings.doc(bookingId).delete();
  }
}
