import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/bed_alert.dart';

class AlertRepository {
  AlertRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _alerts =>
      _firestore.collection('alerts');

  Stream<List<BedAlert>> streamAlerts() {
    return _alerts
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => BedAlert.fromFirestore(doc))
          .toList();
    });
  }

  Future<void> markAsRead(String alertId) async {
    await _alerts.doc(alertId).update({
      'isRead': true,
    });
  }

  Future<void> markAllAsRead() async {
    final snapshot = await _alerts
        .where('isRead', isEqualTo: false)
        .get();

    final batch = _firestore.batch();

    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {'isRead': true});
    }

    await batch.commit();
  }
}