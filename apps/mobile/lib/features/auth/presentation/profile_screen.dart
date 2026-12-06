import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/l10n/locale_switcher.dart';
import '../application/auth_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _displayNameController;

  @override
  void initState() {
    super.initState();
    _displayNameController = TextEditingController(
      text: ref.read(authControllerProvider).user?.displayName ?? '',
    );
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final strings = AppStrings.of(context);
    final userLocale = ref.read(authControllerProvider).user?.locale ?? 'en';
    try {
      await ref
          .read(authControllerProvider.notifier)
          .updateProfile(
            displayName: _displayNameController.text.trim(),
            locale: ref.read(appLocaleProvider)?.languageCode ?? userLocale,
          );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.changesSaved)));
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(failure.userMessage(strings))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final state = ref.watch(authControllerProvider);
    final user = state.user;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final visibleName = user.displayName.isEmpty
        ? user.email
        : user.displayName;
    final initial = visibleName.isEmpty
        ? '?'
        : visibleName.characters.first.toUpperCase();
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(strings.profile),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Center(
              child: CircleAvatar(
                radius: 38,
                child: Text(
                  initial,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(child: Text(user.email)),
            const SizedBox(height: 28),
            TextFormField(
              controller: _displayNameController,
              decoration: InputDecoration(
                labelText: strings.displayName,
                prefixIcon: const Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(strings.role),
              subtitle: Text(user.role),
              leading: const Icon(Icons.verified_user_outlined),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text(strings.language)),
                LocaleSwitcher(value: Locale(user.locale)),
              ],
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: state.isLoading ? null : _save,
              child: state.isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(strings.saveChanges),
            ),
          ],
        ),
      ),
    );
  }
}
