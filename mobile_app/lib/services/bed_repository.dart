import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/bed.dart';

class BedRepository {
  BedRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _beds =>
      _firestore.collection('beds');

  CollectionReference<Map<String, dynamic>> get _alerts =>
      _firestore.collection('alerts');

  Stream<List<Bed>> streamBeds() {
    return _beds.snapshots().map((snapshot) {
      final beds = snapshot.docs
          .map((doc) => Bed.fromFirestore(doc))
          .toList();

      beds.sort(_compareBeds);
      return beds;
    });
  }

  Future<void> updateBedStatus({
    required String bedId,
    required String newStatus,
  }) async {
    if (!BedStatus.all.contains(newStatus)) {
      throw ArgumentError('Invalid bed status: $newStatus');
    }

    final bedRef = _beds.doc(bedId);
    final bedSnapshot = await bedRef.get();

    if (!bedSnapshot.exists) {
      throw Exception('Bed not found');
    }

    final data = bedSnapshot.data()!;
    final oldStatus = (data['status'] ?? '').toString();
    final bedNumber = (data['bedNumber'] ?? bedId).toString();

    if (oldStatus == newStatus) return;

    final batch = _firestore.batch();

    batch.update(bedRef, {
      'status': newStatus,
    });

    final alertRef = _alerts.doc();

    final message = newStatus == BedStatus.cleaningRequired
        ? '$bedNumber requires cleaning'
        : '$bedNumber status changed from $oldStatus to $newStatus';

    final type = newStatus == BedStatus.cleaningRequired
        ? 'cleaning_required'
        : newStatus == BedStatus.available
            ? 'bed_available'
            : 'status_changed';

    batch.set(alertRef, {
      'bedId': bedId,
      'bedNumber': bedNumber,
      'type': type,
      'message': message,
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': false,
    });
final historyRef = _firestore.collection('bedHistory').doc();

batch.set(historyRef, {
  'bedId': bedId,
  'bedNumber': bedNumber,
  'oldStatus': oldStatus,
  'newStatus': newStatus,
  'source': 'Flutter',
  'createdAt': FieldValue.serverTimestamp(),
});
    await batch.commit();
  }

  static int _compareBeds(Bed a, Bed b) {
    final digits = RegExp(r'\d+');

    final ma = digits.firstMatch(a.bedNumber);
    final mb = digits.firstMatch(b.bedNumber);

    if (ma != null && mb != null) {
      final na = int.parse(ma.group(0)!);
      final nb = int.parse(mb.group(0)!);

      if (na != nb) {
        return na.compareTo(nb);
      }
    }

    return a.bedNumber.toLowerCase().compareTo(
          b.bedNumber.toLowerCase(),
        );
  }
}