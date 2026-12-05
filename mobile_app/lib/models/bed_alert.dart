import 'package:cloud_firestore/cloud_firestore.dart';

class BedAlert {
  final String id;
  final String bedNumber;
  final String message;
  final String type;
  final bool isRead;
  final DateTime? createdAt;

  const BedAlert({
    required this.id,
    required this.bedNumber,
    required this.message,
    required this.type,
    required this.isRead,
    this.createdAt,
  });

  factory BedAlert.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return BedAlert(
      id: doc.id,
      bedNumber: (data['bedNumber'] ?? '').toString(),
      message: (data['message'] ?? '').toString(),
      type: (data['type'] ?? '').toString(),
      isRead: data['isRead'] == true,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}