import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../../core/config/app_config.dart';
import '../../../core/database/app_database_provider.dart';
import '../../../core/l10n/app_strings.dart';
import '../application/download_queue.dart';
import '../application/download_service.dart';

class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key, this.myLibrary = false});

  final bool myLibrary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final downloads = ref.watch(downloadedResourcesProvider);
    final queue = ref.watch(downloadQueueProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(myLibrary ? strings.myLibrary : strings.downloads),
        actions: [
          IconButton(
            tooltip: strings.explore,
            onPressed: () => context.go('/explore'),
            icon: const Icon(Icons.explore_outlined),
          ),
        ],
      ),
      body: ValueListenableBuilder<List<DownloadJob>>(
        valueListenable: queue.jobs,
        builder: (context, jobs, _) {
          final visibleJobs = jobs
              .where((job) => job.status != DownloadJobStatus.completed)
              .toList(growable: false);
          return Column(
            children: [
              if (AppConfig.isPreviewMode)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.visibility_outlined),
                      title: Text(strings.previewMode),
                      subtitle: Text(strings.previewDownloadsDisabled),
                    ),
                  ),
                ),
              if (visibleJobs.isNotEmpty)
                _DownloadQueueSection(queue: queue, jobs: visibleJobs),
              Expanded(
                child: downloads.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(
                    child: Text(
                      strings.downloadFailed,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  data: (items) {
                    if (items.isEmpty) {
                      return Center(child: Text(strings.noDownloads));
                    }
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 850),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(20),
                          itemCount: items.length,
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return Card(
                              child: ListTile(
                                leading: const Icon(Icons.offline_pin_outlined),
                                title: Text(item.title),
                                subtitle: Text(
                                  '${item.fileFormat.toUpperCase()} · ${item.sizeBytes ~/ 1024} KB · ${strings.offlineAvailable}',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: strings.openOffline,
                                      icon: const Icon(
                                        Icons.open_in_new_rounded,
                                      ),
                                      onPressed: () =>
                                          _openDownload(context, item.filePath),
                                    ),
                                    IconButton(
                                      tooltip: strings.removeDownload,
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                      ),
                                      onPressed: () => _removeDownload(
                                        context,
                                        ref,
                                        item.fileId,
                                        item.filePath,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: myLibrary ? 2 : 3,
        onDestinationSelected: (index) {
          if (index == 0) context.go('/home');
          if (index == 1) context.go('/explore');
          if (index == 2) context.go('/my-library');
          if (index == 3) context.go('/downloads');
          if (index == 4) context.go('/profile');
        },
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            label: strings.appTitle,
          ),
          NavigationDestination(
            icon: const Icon(Icons.explore_outlined),
            label: strings.explore,
          ),
          NavigationDestination(
            icon: const Icon(Icons.bookmarks_outlined),
            label: strings.myLibrary,
          ),
          NavigationDestination(
            icon: const Icon(Icons.download_outlined),
            label: strings.downloads,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            label: strings.profile,
          ),
        ],
      ),
    );
  }

  Future<void> _openDownload(BuildContext context, String path) async {
    final strings = AppStrings.of(context);
    try {
      final result = await OpenFilex.open(path);
      if (result.type != ResultType.done && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.openOfflineFailed)));
      }
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.openOfflineFailed)));
      }
    }
  }

  Future<void> _removeDownload(
    BuildContext context,
    WidgetRef ref,
    String fileId,
    String path,
  ) async {
    final strings = AppStrings.of(context);
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
      final database = await ref.read(appDatabaseProvider.future);
      await (database.delete(
        database.downloadedResources,
      )..where((resource) => resource.fileId.equals(fileId))).go();
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.downloadFailed)));
      }
    }
  }
}

class _DownloadQueueSection extends StatelessWidget {
  const _DownloadQueueSection({required this.queue, required this.jobs});

  final DownloadQueue queue;
  final List<DownloadJob> jobs;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 850),
        child: Card(
          margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.downloadQueue,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                ...jobs.map((job) {
                  final active =
                      job.status == DownloadJobStatus.queued ||
                      job.status == DownloadJobStatus.downloading;
                  final statusLabel = switch (job.status) {
                    DownloadJobStatus.queued => strings.queued,
                    DownloadJobStatus.downloading => strings.downloadProgress,
                    DownloadJobStatus.failed ||
                    DownloadJobStatus.cancelled => strings.downloadFailed,
                    DownloadJobStatus.completed => strings.downloaded,
                  };
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(job.resource.title),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(statusLabel),
                        if (active)
                          LinearProgressIndicator(
                            value: job.status == DownloadJobStatus.downloading
                                ? job.progress
                                : null,
                          ),
                      ],
                    ),
                    trailing: active
                        ? IconButton(
                            tooltip: strings.cancelDownload,
                            onPressed: () => queue.cancel(job.file.id),
                            icon: const Icon(Icons.close_rounded),
                          )
                        : IconButton(
                            tooltip: strings.retry,
                            onPressed: () => queue.retry(job.file.id),
                            icon: const Icon(Icons.refresh_rounded),
                          ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
