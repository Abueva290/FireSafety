import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Temporary page for screens we haven't built yet.
/// Each one gets replaced by the real screen in a later step.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.buildStep,
  });

  final String title;
  final int buildStep;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.ground,
        scrolledUnderElevation: 0,
        title: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.construction, size: 48, color: AppColors.muted),
              const SizedBox(height: 12),
              Text(
                '$title is built in Step $buildStep',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
