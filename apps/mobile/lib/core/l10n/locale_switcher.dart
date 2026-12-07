import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_strings.dart';
import 'locale_controller.dart';

class LocaleSwitcher extends ConsumerWidget {
  const LocaleSwitcher({super.key, this.value});

  final Locale? value;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final locale = ref.watch(appLocaleProvider) ?? value ?? const Locale('en');
    return Semantics(
      label: strings.language,
      child: DropdownButton<Locale>(
        value: locale,
        onChanged: (value) {
          if (value != null) {
            ref.read(appLocaleProvider.notifier).setLocale(value);
          }
        },
        items: const [
          DropdownMenuItem(
            value: Locale('en'),
            child: Text('English'),
          ),
          DropdownMenuItem(
            value: Locale('sw'),
            child: Text('Kiswahili'),
          ),
        ],
      ),
    );
  }
}
