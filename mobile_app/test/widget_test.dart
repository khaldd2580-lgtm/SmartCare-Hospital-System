import 'package:flutter_test/flutter_test.dart';

import '../lib/models/bed.dart';

void main() {
  test('Bed statuses are correct', () {
    expect(BedStatus.all.length, 3);
    expect(BedStatus.all, contains('Available'));
    expect(BedStatus.all, contains('Occupied'));
    expect(BedStatus.all, contains('Cleaning Required'));
  });

  test('Bed model stores its data', () {
    const bed = Bed(
      id: 'test-id',
      bedNumber: 'BED-101',
      status: BedStatus.available,
    );

    expect(bed.id, 'test-id');
    expect(bed.bedNumber, 'BED-101');
    expect(bed.status, 'Available');
  });
}