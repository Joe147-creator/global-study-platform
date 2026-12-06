import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:global_study_platform/core/theme/app_theme.dart';

void main() {
  test(
    'light and dark themes use the platform brand and readable surfaces',
    () {
      expect(AppTheme.light.brightness, Brightness.light);
      expect(AppTheme.light.colorScheme.primary, AppTheme.navy);
      expect(AppTheme.light.colorScheme.onPrimary, Colors.white);
      expect(AppTheme.light.scaffoldBackgroundColor, AppTheme.lightSurface);

      expect(AppTheme.dark.brightness, Brightness.dark);
      expect(AppTheme.dark.scaffoldBackgroundColor, AppTheme.darkSurface);
      expect(AppTheme.light.textTheme.bodyLarge!.height, 1.5);
    },
  );
}
