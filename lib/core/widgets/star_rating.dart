import 'package:flutter/material.dart';

/// Shows 1–5 stars. With [onChanged], the stars can be tapped.
class StarRating extends StatelessWidget {
  const StarRating({
    super.key,
    required this.value,
    this.onChanged,
    this.size = 22,
  });

  final int value; // 0..5
  final ValueChanged<int>? onChanged;
  final double size;

  static const color = Color(0xFFF2A900); // amber

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          onChanged == null
              ? Icon(
                  i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: size,
                  color: color,
                )
              : IconButton(
                  tooltip: '$i star${i == 1 ? '' : 's'}',
                  onPressed: () => onChanged!(i),
                  iconSize: size,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    i <= value
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: color,
                  ),
                ),
      ],
    );
  }
}
