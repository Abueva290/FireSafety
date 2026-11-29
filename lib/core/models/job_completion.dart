import 'dart:ui';

/// The completion report the technician fills in (Step 22):
/// photos, checklist, serviced units, notes and the customer's signature.
class JobCompletion {
  const JobCompletion({
    required this.completedBy,
    required this.completedAt,
    required this.checklist,
    required this.servicedSerials,
    required this.signedBy,
    required this.signature,
    this.nextServiceDue,
    this.notes = '',
    this.beforePhotoUrl,
    this.afterPhotoUrl,
  });

  final String completedBy; // staff name
  final DateTime completedAt;
  final List<String> checklist; // items that were ticked
  final List<String> servicedSerials; // customer units that were serviced
  final DateTime? nextServiceDue; // next refill/test date given to them
  final String notes;
  final String? beforePhotoUrl; // Cloudinary links
  final String? afterPhotoUrl;
  final String signedBy; // name of the person who signed

  /// Signature strokes. Points are 0..1 of the pad's width/height,
  /// so it draws the same on any screen size.
  final List<List<Offset>> signature;

  // Firestore cannot keep a list inside a list, so each stroke is saved
  // as a map: {'p': [x1, y1, x2, y2, ...]}.
  static List<Map<String, dynamic>> encodeStrokes(List<List<Offset>> s) => [
        for (final stroke in s)
          {
            'p': [
              for (final o in stroke) ...[
                double.parse(o.dx.toStringAsFixed(3)),
                double.parse(o.dy.toStringAsFixed(3)),
              ]
            ],
          }
      ];

  static List<List<Offset>> decodeStrokes(dynamic raw) {
    if (raw is! List) return const [];
    final strokes = <List<Offset>>[];
    for (final s in raw) {
      final p = (s is Map ? s['p'] : null);
      if (p is! List) continue;
      final pts = <Offset>[];
      for (var i = 0; i + 1 < p.length; i += 2) {
        pts.add(Offset((p[i] as num).toDouble(), (p[i + 1] as num).toDouble()));
      }
      strokes.add(pts);
    }
    return strokes;
  }

  /// What to tick for each kind of service.
  static List<String> checklistFor(String serviceType) => switch (serviceType) {
        'refilling' => const [
            'Old content emptied and cylinder inspected',
            'Refilled with the correct extinguishing agent',
            'Pressure gauge is in the green',
            'Safety pin and seal replaced',
            'New service tag attached',
          ],
        'inspection' => const [
            'Pressure gauge checked',
            'Hose and nozzle checked',
            'Cylinder checked for rust or dents',
            'Safety pin and seal in place',
            'Inspection tag signed',
          ],
        'installation' => const [
            'Mounted at the correct height',
            'Fire safety sign posted',
            'Unit tested after installing',
            'Customer shown how to use it',
          ],
        _ => const [
            'Problem checked',
            'Parts cleaned or replaced',
            'Unit tested after the work',
            'Area cleaned after the work',
          ],
      };
}
