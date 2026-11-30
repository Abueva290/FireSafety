import 'package:flutter/material.dart';

import '../../../app/theme.dart';
import '../../../core/models/job_completion.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/signature_pad.dart';

/// Shows a finished job's report (Step 22): photos, checklist,
/// serviced units, notes and the customer's signature.
class CompletionReportCard extends StatelessWidget {
  const CompletionReportCard({super.key, required this.report, this.onPdf});

  final JobCompletion report;

  /// Step 25: shows a "Service report (PDF)" button when set.
  final VoidCallback? onPdf;

  @override
  Widget build(BuildContext context) {
    const label = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
      color: AppColors.muted,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Completion report',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            'By ${report.completedBy} · ${formatDateTime(report.completedAt)}',
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          if (report.beforePhotoUrl != null || report.afterPhotoUrl != null) ...[
            const SizedBox(height: 14),
            const Text('PHOTOS', style: label),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _photo('Before', report.beforePhotoUrl)),
                const SizedBox(width: 10),
                Expanded(child: _photo('After', report.afterPhotoUrl)),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text('CHECKLIST (${report.checklist.length})', style: label),
          const SizedBox(height: 6),
          for (final item in report.checklist)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.check_circle, size: 18, color: AppColors.doneFg),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item, style: const TextStyle(fontSize: 13.5))),
                ],
              ),
            ),
          if (report.servicedSerials.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('UNITS SERVICED', style: label),
            const SizedBox(height: 6),
            Text(
              report.servicedSerials.join(', '),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
            if (report.nextServiceDue != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Next service: ${formatDate(report.nextServiceDue!)}',
                  style: const TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ),
          ],
          if (report.notes.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('NOTES', style: label),
            const SizedBox(height: 6),
            Text(report.notes, style: const TextStyle(fontSize: 13.5)),
          ],
          const SizedBox(height: 14),
          const Text('CUSTOMER SIGNATURE', style: label),
          const SizedBox(height: 8),
          Container(
            height: 110,
            decoration: BoxDecoration(
              color: AppColors.ground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: CustomPaint(
              painter: SignaturePainter(report.signature),
              size: Size.infinite,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Signed by ${report.signedBy}',
            style: const TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          if (onPdf != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: onPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: const Text('Service report (PDF)'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _photo(String text, String? url) {
    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          color: AppColors.ground,
          child: url == null
              ? Center(
                  child: Text('No $text photo',
                      style: const TextStyle(color: AppColors.muted)),
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(url, fit: BoxFit.cover),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        color: Colors.black54,
                        child: Text(text,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11)),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
