import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/l10n/locale_switcher.dart';
import '../../moderation/application/resource_report_providers.dart';
import '../../workspace/application/workspace_providers.dart';
import '../../workspace/data/workspace_repository.dart';
import '../../workspace/domain/workspace_sync_status.dart';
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
    final isPreview = AppConfig.isPreviewMode;
    if (state.isLoading && user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final visibleName = user == null || user.displayName.isEmpty
        ? user?.email ?? strings.guestAccount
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 34,
                          child: Text(
                            initial,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          isPreview
                              ? strings.previewAccount
                              : user == null
                              ? strings.guestAccount
                              : strings.signedInAccount,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user?.email ?? strings.guestAccountExplanation,
                          textAlign: TextAlign.center,
                        ),
                        if (isPreview) ...[
                          const SizedBox(height: 12),
                          Text(
                            strings.previewAccountExplanation,
                            textAlign: TextAlign.center,
                          ),
                        ],
                        if (state.failure != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            state.failure!.userMessage(strings),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        if (user == null && !isPreview) ...[
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: () => context.go('/login'),
                            child: Text(strings.login),
                          ),
                        ],
                        if (user != null && !isPreview) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: state.isLoading ? null : _confirmSignOut,
                            icon: const Icon(Icons.logout),
                            label: Text(strings.signOut),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                _AccountSyncControls(),
                const SizedBox(height: 12),
                if (user != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!isPreview)
                            TextFormField(
                              controller: _displayNameController,
                              decoration: InputDecoration(
                                labelText: strings.displayName,
                                prefixIcon: const Icon(
                                  Icons.person_outline_rounded,
                                ),
                              ),
                            )
                          else
                            Text(strings.profilePreviewReadOnly),
                          const SizedBox(height: 12),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(strings.role),
                            subtitle: Text(user.role),
                            leading: const Icon(Icons.verified_user_outlined),
                          ),
                          Row(
                            children: [
                              Expanded(child: Text(strings.language)),
                              LocaleSwitcher(value: Locale(user.locale)),
                            ],
                          ),
                          if (!isPreview) ...[
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: state.isLoading ? null : _save,
                              child: state.isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(strings.saveChanges),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.public),
                    title: Text(strings.appTitle),
                    subtitle: Text(strings.appInfo),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    final strings = AppStrings.of(context);
    final shouldSignOut = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.signOutConfirmation),
        content: Text(strings.signOutDescription),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(strings.cancelUpload),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.signOut),
          ),
        ],
      ),
    );
    if (shouldSignOut != true) return;
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (mounted) context.go('/onboarding');
    } on AppFailure catch (failure) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.userMessage(strings))),
        );
      }
    }
  }
}

class _AccountSyncControls extends ConsumerWidget {
  const _AccountSyncControls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final isPreview = AppConfig.isPreviewMode;
    final user = ref.watch(authControllerProvider).user;
    final canSync =
        user != null && !isPreview && AppConfig.isSupabaseConfigured;
    final repository = ref.watch(workspaceRepositoryProvider);
    final reports = ref.watch(resourceReportRepositoryProvider);
    final status = ref.watch(workspaceSyncStatusProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              strings.accountAndSync,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            repository.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => Text(strings.libraryLoadFailed),
              data: (workspace) => Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.sync),
                    title: Text(strings.syncStatusLabel),
                    subtitle: Text(
                      status.when(
                        data: (value) => _syncLabel(strings, value),
                        loading: () => strings.loading,
                        error: (_, _) => strings.syncError,
                      ),
                    ),
                  ),
                  _AccountCount(
                    label: strings.pendingOutboxCount,
                    stream: workspace.watchPendingOutboxCount(),
                  ),
                  _AccountCount(
                    label: strings.cachedResourceCount,
                    stream: workspace.watchCachedResources().map(
                      (items) => items.length,
                    ),
                  ),
                  _AccountCount(
                    label: strings.downloadedFileCount,
                    stream: workspace.watchDownloadedFileCount(),
                  ),
                  reports.when(
                    data: (reportRepository) => _AccountCount(
                      label: strings.pendingReportsCount,
                      stream: reportRepository.watchPendingCount(),
                    ),
                    loading: () => _AccountCount(
                      label: strings.pendingReportsCount,
                      count: 0,
                    ),
                    error: (_, _) => const SizedBox.shrink(),
                  ),
                  const Divider(),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(strings.localStorageOverview),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: canSync
                            ? () => _runSync(context, ref, workspace, false)
                            : null,
                        icon: const Icon(Icons.sync),
                        label: Text(strings.syncNow),
                      ),
                      OutlinedButton.icon(
                        onPressed: canSync
                            ? () => _runSync(context, ref, workspace, true)
                            : null,
                        icon: const Icon(Icons.refresh),
                        label: Text(strings.retryFailed),
                      ),
                    ],
                  ),
                  if (!canSync) ...[
                    const SizedBox(height: 8),
                    Text(strings.syncUnavailable),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _runSync(
    BuildContext context,
    WidgetRef ref,
    WorkspaceRepository workspace,
    bool retry,
  ) async {
    if (retry) {
      await workspace.retryPendingNow();
    } else {
      await workspace.sync();
    }
    final reportRepository = await ref.read(
      resourceReportRepositoryProvider.future,
    );
    await reportRepository.retryPendingReports();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.of(context).syncActionComplete)),
      );
    }
  }

  String _syncLabel(AppStrings strings, WorkspaceSyncStatus status) =>
      switch (status) {
        WorkspaceSyncStatus.synced => strings.syncSynced,
        WorkspaceSyncStatus.pending => strings.syncPending,
        WorkspaceSyncStatus.syncing => strings.syncSyncing,
        WorkspaceSyncStatus.offline => strings.syncOffline,
        WorkspaceSyncStatus.error => strings.syncError,
      };
}

class _AccountCount extends StatelessWidget {
  const _AccountCount({required this.label, this.stream, this.count});

  final String label;
  final Stream<int>? stream;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final source = stream;
    if (source == null) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label),
        trailing: Text('$count'),
      );
    }
    return StreamBuilder<int>(
      stream: source,
      initialData: 0,
      builder: (context, snapshot) => ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label),
        trailing: snapshot.hasError
            ? Text(stringsLoadFailed(context))
            : Text('${snapshot.data ?? 0}'),
      ),
    );
  }

  String stringsLoadFailed(BuildContext context) =>
      AppStrings.of(context).libraryLoadFailed;
}
