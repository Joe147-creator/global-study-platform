import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../application/library_providers.dart';
import '../data/library_repository.dart';

class TaxonomyDropdown extends ConsumerWidget {
  const TaxonomyDropdown({
    super.key,
    required this.type,
    required this.label,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final TaxonomyType type;
  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final options = ref.watch(taxonomyOptionsProvider(type));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: options.when(
        loading: () => InputDecorator(
          decoration: InputDecoration(labelText: label),
          child: Text(strings.loading),
        ),
        error: (_, _) => InputDecorator(
          decoration: InputDecoration(labelText: label),
          child: Text(strings.libraryLoadFailed),
        ),
        data: (items) => DropdownButtonFormField<String?>(
          initialValue: value,
          decoration: InputDecoration(labelText: label),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(strings.optional),
            ),
            ...items.map(
              (item) => DropdownMenuItem<String?>(
                value: item.id,
                child: Text(item.name, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: enabled ? onChanged : null,
        ),
      ),
    );
  }
}
