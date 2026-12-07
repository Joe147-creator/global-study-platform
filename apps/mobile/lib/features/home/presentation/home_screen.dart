import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/l10n/app_strings.dart';
import '../../auth/application/auth_controller.dart';
import 'offline_status_indicator.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(authControllerProvider);
    final strings = AppStrings.of(context);

    if (state.isLoading && state.user == null) {
      return _HomeMessage(
        icon: Icons.hourglass_top_rounded,
        message: strings.loading,
        showProgress: true,
      );
    }
    if (state.failure != null && state.user == null) {
      return _HomeMessage(
        icon: Icons.cloud_off_rounded,
        message: state.failure!.userMessage(strings),
        actionLabel: strings.retry,
        onAction: () => context.go('/login'),
      );
    }
    final user = state.user;
    if (user == null) {
      return _HomeMessage(
        icon: Icons.auto_stories_outlined,
        message: strings.emptyHomeTitle,
        details: strings.emptyHomeBody,
        actionLabel: strings.login,
        onAction: () => context.go('/login'),
      );
    }

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.appTitle),
        actions: [
          IconButton(
            key: const ValueKey('open-profile'),
            tooltip: strings.profile,
            onPressed: () => context.go('/profile'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
          IconButton(
            tooltip: strings.signOut,
            onPressed: () async {
              try {
                await ref.read(authControllerProvider.notifier).signOut();
                if (context.mounted) {
                  context.go('/onboarding');
                }
              } on AppFailure catch (failure) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(failure.userMessage(strings))),
                  );
                }
              }
            },
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
              children: [
                if (AppConfig.isPreviewMode)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.visibility_outlined),
                      title: Text(strings.previewMode),
                      subtitle: Text(strings.previewDescription),
                    ),
                  ),
                Text(
                  strings.homeGreeting,
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  strings.homeSubtitle,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                OfflineStatusIndicator(key: const ValueKey('offline-status')),
                const SizedBox(height: 28),
                Text(strings.quickActions, style: theme.textTheme.titleLarge),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    _QuickActionCard(
                      icon: Icons.person_outline_rounded,
                      title: strings.profile,
                      subtitle:
                          '${user.displayName.isEmpty ? user.email : user.displayName} · ${user.role}',
                      onTap: () => context.go('/profile'),
                    ),
                    _QuickActionCard(
                      icon: Icons.menu_book_rounded,
                      title: strings.explore,
                      subtitle: strings.discoverMaterials,
                      onTap: () => context.go('/explore'),
                    ),
                    if (const {
                      'contributor',
                      'educator',
                      'moderator',
                      'admin',
                    }.contains(user.role))
                      _QuickActionCard(
                        icon: Icons.file_upload_outlined,
                        title: strings.upload,
                        subtitle: strings.uploadTitle,
                        onTap: () => context.go('/upload'),
                      ),
                    _QuickActionCard(
                      icon: Icons.bookmarks_outlined,
                      title: strings.myLibrary,
                      subtitle: strings.myDownloads,
                      onTap: () => context.go('/my-library'),
                    ),
                    _QuickActionCard(
                      icon: Icons.download_outlined,
                      title: strings.downloads,
                      subtitle: strings.offlineReady,
                      onTap: () => context.go('/downloads'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 310,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary, size: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeMessage extends StatelessWidget {
  const _HomeMessage({
    required this.icon,
    required this.message,
    this.details,
    this.actionLabel,
    this.onAction,
    this.showProgress = false,
  });

  final IconData icon;
  final String message;
  final String? details;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showProgress)
                  const CircularProgressIndicator()
                else
                  Icon(icon, size: 48, color: theme.colorScheme.primary),
                const SizedBox(height: 20),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
                if (details != null) ...[
                  const SizedBox(height: 8),
                  Text(details!, textAlign: TextAlign.center),
                ],
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 20),
                  FilledButton(onPressed: onAction, child: Text(actionLabel!)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
