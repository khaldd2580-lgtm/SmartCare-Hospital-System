import 'package:cloud_firestore/cloud_firestore.dart';

class BedStatus {
  BedStatus._();

  static const String available = 'Available';
  static const String occupied = 'Occupied';
  static const String cleaningRequired = 'Cleaning Required';

  static const List<String> all = [
    available,
    occupied,
    cleaningRequired,
  ];
}

class Bed {
  final String id;
  final String bedNumber;
  final String status;

  const Bed({
    required this.id,
    required this.bedNumber,
    required this.status,
  });

  factory Bed.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};

    return Bed(
      id: doc.id,
      bedNumber: (data['bedNumber'] ?? doc.id).toString(),
      status: (data['status'] ?? '').toString(),
    );
  }
}