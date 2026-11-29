import 'dart:ui';

import 'package:firesafe/core/models/job_completion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('signature survives saving to Firestore format and back', () {
    final strokes = [
      [const Offset(0.1, 0.2), const Offset(0.3, 0.4)],
      [const Offset(0.5, 0.5)],
    ];
    final saved = JobCompletion.encodeStrokes(strokes);
    expect(saved.first['p'], [0.1, 0.2, 0.3, 0.4]); // flat list in a map
    expect(JobCompletion.decodeStrokes(saved), strokes);
  });

  test('each service type has its own checklist', () {
    expect(JobCompletion.checklistFor('refilling'),
        contains('Refilled with the correct extinguishing agent'));
    expect(JobCompletion.checklistFor('inspection'),
        contains('Pressure gauge checked'));
    expect(JobCompletion.checklistFor('maintenance'), isNotEmpty);
  });
}
