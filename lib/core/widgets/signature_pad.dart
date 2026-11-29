import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Draws signature strokes. Points are 0..1 of the box size.
class SignaturePainter extends CustomPainter {
  SignaturePainter(this.strokes, {this.color = AppColors.ink});

  final List<List<Offset>> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      final path = Path()
        ..moveTo(stroke.first.dx * size.width, stroke.first.dy * size.height);
      for (final p in stroke.skip(1)) {
        path.lineTo(p.dx * size.width, p.dy * size.height);
      }
      if (stroke.length == 1) {
        canvas.drawCircle(
          Offset(stroke.first.dx * size.width, stroke.first.dy * size.height),
          1.5,
          paint..style = PaintingStyle.fill,
        );
        paint.style = PaintingStyle.stroke;
      } else {
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(SignaturePainter oldDelegate) => true;
}

/// A box the customer signs in with their finger.
/// [strokes] is filled in as they draw; [onChanged] runs after each stroke.
class SignaturePad extends StatefulWidget {
  const SignaturePad({
    super.key,
    required this.strokes,
    required this.onChanged,
    this.height = 160,
  });

  final List<List<Offset>> strokes;
  final VoidCallback onChanged;
  final double height;

  @override
  State<SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<SignaturePad> {
  Offset _normal(Offset local, Size size) => Offset(
        (local.dx / size.width).clamp(0.0, 1.0),
        (local.dy / size.height).clamp(0.0, 1.0),
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, widget.height);
        return Container(
          height: widget.height,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line, width: 1.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: GestureDetector(
              // Claim the drag so the page does not scroll while signing.
              onPanStart: (d) => setState(() =>
                  widget.strokes.add([_normal(d.localPosition, size)])),
              onPanUpdate: (d) => setState(() =>
                  widget.strokes.last.add(_normal(d.localPosition, size))),
              onPanEnd: (_) => widget.onChanged(),
              child: CustomPaint(
                size: size,
                painter: SignaturePainter(widget.strokes),
                child: widget.strokes.isEmpty
                    ? const Center(
                        child: Text(
                          'Customer signs here',
                          style: TextStyle(color: AppColors.muted),
                        ),
                      )
                    : null,
              ),
            ),
          ),
        );
      },
    );
  }
}
