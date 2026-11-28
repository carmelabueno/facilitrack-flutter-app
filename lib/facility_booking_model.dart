
import 'package:cloud_firestore/cloud_firestore.dart';

class FacilityBooking {
  final String id;

  // Room / Facility details
  final String facilityName;
  final String building;
  final String floor;
  final String department;

  // Equipment details
  final List<String> equipment;

  // Booking schedule
  final DateTime bookingDate;
  final String startTime;
  final String endTime;

  // Booking information
  final String purpose;
  final String requestedBy;
  final String requestedByName;
  final String adminRole;
  final String status;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const FacilityBooking({
    required this.id,
    this.facilityName = '',
    this.building = '',
    this.floor = '',
    this.department = '',
    this.equipment = const [],
    required this.bookingDate,
    required this.startTime,
    required this.endTime,
    required this.purpose,
    required this.requestedBy,
    required this.requestedByName,
    required this.adminRole,
    this.status = 'confirmed',
    this.createdAt,
    this.updatedAt,
  });

  factory FacilityBooking.fromMap(
      String id,
      Map<String, dynamic> data,
      ) {
    return FacilityBooking(
      id: id,
      facilityName: data['facilityName'] ?? '',
      building: data['building'] ?? '',
      floor: data['floor'] ?? '',
      department: data['department'] ?? '',
      equipment: List<String>.from(data['equipment'] ?? []),
      bookingDate: (data['bookingDate'] as Timestamp).toDate(),
      startTime: data['startTime'] ?? '',
      endTime: data['endTime'] ?? '',
      purpose: data['purpose'] ?? '',
      requestedBy: data['requestedBy'] ?? '',
      requestedByName: data['requestedByName'] ?? '',
      adminRole: data['adminRole'] ?? '',
      status: data['status'] ?? 'confirmed',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'facilityName': facilityName,
      'building': building,
      'floor': floor,
      'department': department,
      'equipment': equipment,
      'bookingDate': Timestamp.fromDate(bookingDate),
      'startTime': startTime,
      'endTime': endTime,
      'purpose': purpose,
      'requestedBy': requestedBy,
      'requestedByName': requestedByName,
      'adminRole': adminRole,
      'status': status,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}
