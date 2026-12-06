import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';

class OfflineStatusIndicator extends StatelessWidget {
  const OfflineStatusIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cloud_done_outlined, color: colors.onSecondaryContainer),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.offlineReady,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(color: colors.onSecondaryContainer),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.offlineReadyDescription,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: colors.onSecondaryContainer),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
