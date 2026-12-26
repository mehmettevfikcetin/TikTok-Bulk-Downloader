import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/app_localizations.dart';
import '../../common/split_ring.dart';

/// Counts the videos while they are looked for.
class FetchProgress extends StatelessWidget {
  const FetchProgress({super.key, required this.stream});

  /// How many videos were found so far, or -1 while the engine is updated.
  final Stream<int> stream;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return StreamBuilder<int>(
      stream: stream,
      initialData: 0,
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SplitSpinner(
                size: 128,
                child: count <= 0
                    ? Icon(
                        count == 0
                            ? Icons.search_rounded
                            : Icons.system_update_alt_rounded,
                        size: 44,
                      )
                    : Padding(
                        padding: const EdgeInsets.all(24),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$count',
                            style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 20),
              Text(
                switch (count) {
                  0 => l10n.fetchConnecting,
                  < 0 => l10n.fetchUpdating,
                  _ => l10n.fetchFound(count),
                },
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: context.colors.muted),
              ),
            ],
          ),
        );
      },
    );
  }
}
