import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/l10n/app_strings.dart';
import '../../downloads/application/download_queue.dart';
import '../../downloads/application/download_service.dart';
import '../../moderation/presentation/report_resource_sheet.dart';
import '../../workspace/application/workspace_providers.dart';
import '../../workspace/data/workspace_repository.dart';
import '../application/library_providers.dart';
import '../domain/study_resource.dart';

class ResourceDetailScreen extends ConsumerWidget {
  const ResourceDetailScreen({super.key, required this.resourceId});

  final String resourceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final resourceAsync = ref.watch(resourceDetailProvider(resourceId));
    final downloads = ref.watch(downloadedResourcesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.resourceDetails),
        actions: [
          IconButton(
            tooltip: strings.myLibrary,
            onPressed: () => context.go('/my-library'),
            icon: const Icon(Icons.bookmarks_outlined),
          ),
        ],
      ),
      body: resourceAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => _DetailMessage(
          message: error is AppFailure
              ? error.userMessage(strings)
              : strings.libraryLoadFailed,
          action: () => ref.invalidate(resourceDetailProvider(resourceId)),
        ),
        data: (resource) {
          if (resource == null) {
            return Center(child: Text(strings.resourceNotFound));
          }
          final files = resource.files
              .where((file) => file.validationStatus == 'approved')
              .toList(growable: false);
          final downloadedIds =
              downloads.asData?.value.map((item) => item.fileId).toSet() ??
              const <String>{};

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 850),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    resource.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (resource.description.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(resource.description),
                  ],
                  const SizedBox(height: 18),
                  _MetadataRow(
                    label: strings.resourceType,
                    value: resource.resourceType,
                  ),
                  if (resource.academicYear != null)
                    _MetadataRow(
                      label: strings.academicYear,
                      value: resource.academicYear!,
                    ),
                  if (resource.fileFormat != null)
                    _MetadataRow(
                      label: strings.fileFormat,
                      value: resource.fileFormat!.toUpperCase(),
                    ),
                  _MetadataRow(
                    label: strings.language,
                    value: resource.language,
                  ),
                  if (resource.licenceName != null)
                    _MetadataRow(
                      label: strings.licence,
                      value: resource.licenceName!,
                    ),
                  _MetadataRow(
                    label: strings.downloadCount,
                    value: '${resource.downloadCount}',
                  ),
                  const SizedBox(height: 20),
                  Text(
                    strings.resourceDetails,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  _PersonalStudyActions(resource: resource),
                  const SizedBox(height: 16),
                  if (files.isEmpty)
                    Text(strings.validationPending)
                  else
                    ...files.map(
                      (file) => _ResourceFileCard(
                        resource: resource,
                        file: file,
                        isDownloaded: downloadedIds.contains(file.id),
                      ),
                    ),
                  const SizedBox(height: 24),
                  Text(
                    strings.relatedMaterials,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  _RelatedResources(resource: resource),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PersonalStudyActions extends ConsumerWidget {
  const _PersonalStudyActions({required this.resource});

  final StudyResource resource;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final repository = ref.watch(workspaceRepositoryProvider);
    return repository.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => Text(strings.libraryLoadFailed),
      data: (workspace) => StreamBuilder<List<LocalBookmark>>(
        stream: workspace.watchBookmarks(resourceId: resource.id),
        builder: (context, bookmarkSnapshot) {
          final bookmarks = bookmarkSnapshot.data ?? const <LocalBookmark>[];
          LocalBookmark? resourceBookmark;
          for (final bookmark in bookmarks) {
            if (bookmark.pageNumber == null && bookmark.section == null) {
              resourceBookmark = bookmark;
              break;
            }
          }
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _OfflineSaveButton(resource: resource, repository: workspace),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => _toggleBookmark(
                          context,
                          workspace,
                          resourceBookmark,
                        ),
                        icon: Icon(
                          resourceBookmark == null
                              ? Icons.bookmark_add_outlined
                              : Icons.bookmark_remove_outlined,
                        ),
                        label: Text(
                          resourceBookmark == null
                              ? strings.bookmark
                              : strings.removeBookmark,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _addHighlight(context, workspace),
                        icon: const Icon(Icons.format_color_text),
                        label: Text(strings.addHighlight),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _updateProgress(context, workspace),
                        icon: const Icon(Icons.menu_book_outlined),
                        label: Text(strings.updateProgress),
                      ),
                      TextButton.icon(
                        onPressed: () => context.push(
                          '/workspace/notes/new?resourceId=${Uri.encodeComponent(resource.id)}',
                        ),
                        icon: const Icon(Icons.note_add_outlined),
                        label: Text(strings.createNote),
                      ),
                      ReportResourceButton(resourceId: resource.id),
                    ],
                  ),
                  if (bookmarkSnapshot.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(strings.libraryLoadFailed),
                    ),
                  StreamBuilder<List<LocalHighlight>>(
                    stream: workspace.watchHighlights(resourceId: resource.id),
                    builder: (context, highlightSnapshot) {
                      final highlights =
                          highlightSnapshot.data ?? const <LocalHighlight>[];
                      if (highlightSnapshot.hasError) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(strings.libraryLoadFailed),
                        );
                      }
                      if (highlights.isEmpty) return const SizedBox.shrink();
                      return Column(
                        children: highlights
                            .map(
                              (highlight) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.format_color_text),
                                title: Text(
                                  highlight.selectedText,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: highlight.annotationNote == null
                                    ? null
                                    : Text(highlight.annotationNote!),
                                trailing: IconButton(
                                  tooltip: strings.deleteNote,
                                  onPressed: () => _deleteHighlight(
                                    context,
                                    workspace,
                                    highlight.id,
                                  ),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ),
                            )
                            .toList(growable: false),
                      );
                    },
                  ),
                  StreamBuilder<List<LocalStudyProgressData>>(
                    stream: workspace.watchProgress(),
                    builder: (context, progressSnapshot) {
                      LocalStudyProgressData? progress;
                      for (final entry
                          in progressSnapshot.data ??
                              const <LocalStudyProgressData>[]) {
                        if (entry.resourceId == resource.id) {
                          progress = entry;
                          break;
                        }
                      }
                      if (progress == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '${strings.pageNumber}: ${progress.lastReadPage} · ${progress.completionStatus == 'completed' ? strings.progressCompleted : strings.progressInProgress}',
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _toggleBookmark(
    BuildContext context,
    WorkspaceRepository repository,
    LocalBookmark? bookmark,
  ) async {
    try {
      if (bookmark == null) {
        await repository.toggleBookmark(
          resourceId: resource.id,
          label: resource.title,
        );
      } else {
        await repository.deleteBookmark(bookmark.id);
      }
    } on Object {
      if (context.mounted) _showWorkspaceError(context);
    }
  }

  Future<void> _addHighlight(
    BuildContext context,
    WorkspaceRepository repository,
  ) async {
    final strings = AppStrings.of(context);
    final selectedText = TextEditingController();
    final annotation = TextEditingController();
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.addHighlight),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: selectedText,
              decoration: InputDecoration(labelText: strings.selectedText),
            ),
            TextField(
              controller: annotation,
              decoration: InputDecoration(labelText: strings.annotation),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(strings.cancelUpload),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.saveNote),
          ),
        ],
      ),
    );
    if (shouldSave == true && selectedText.text.trim().isNotEmpty) {
      try {
        await repository.addHighlight(
          resourceId: resource.id,
          selectedText: selectedText.text.trim(),
          annotationNote: annotation.text.trim().isEmpty
              ? null
              : annotation.text.trim(),
        );
      } on Object {
        if (context.mounted) _showWorkspaceError(context);
      }
    }
    selectedText.dispose();
    annotation.dispose();
  }

  Future<void> _updateProgress(
    BuildContext context,
    WorkspaceRepository repository,
  ) async {
    final strings = AppStrings.of(context);
    final page = TextEditingController();
    var completed = false;
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(strings.updateProgress),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: page,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: strings.pageNumber),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(strings.markCompleted),
                value: completed,
                onChanged: (value) =>
                    setDialogState(() => completed = value ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(strings.cancelUpload),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(strings.saveChanges),
            ),
          ],
        ),
      ),
    );
    if (shouldSave == true) {
      final pageNumber = int.tryParse(page.text.trim()) ?? 0;
      try {
        await repository.saveProgress(
          resourceId: resource.id,
          pageNumber: pageNumber,
          completed: completed,
        );
      } on Object {
        if (context.mounted) _showWorkspaceError(context);
      }
    }
    page.dispose();
  }

  void _deleteHighlight(
    BuildContext context,
    WorkspaceRepository repository,
    String id,
  ) {
    repository.deleteHighlight(id).catchError((Object _) {
      if (context.mounted) _showWorkspaceError(context);
    });
  }

  void _showWorkspaceError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.of(context).libraryLoadFailed)),
    );
  }
}

class _OfflineSaveButton extends StatelessWidget {
  const _OfflineSaveButton({required this.resource, required this.repository});

  final StudyResource resource;
  final WorkspaceRepository repository;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return StreamBuilder<List<CachedResource>>(
      stream: repository.watchCachedResources(),
      builder: (context, snapshot) {
        final saved =
            snapshot.data?.any((item) => item.id == resource.id) ?? false;
        return OutlinedButton.icon(
          onPressed: snapshot.hasError
              ? null
              : () async {
                  try {
                    await repository.toggleOfflineResource(resource);
                  } on Object {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(strings.libraryLoadFailed)),
                      );
                    }
                  }
                },
          icon: Icon(
            saved
                ? Icons.bookmark_remove_outlined
                : Icons.bookmark_add_outlined,
          ),
          label: Text(
            saved ? strings.removeSavedResource : strings.saveResourceOffline,
          ),
        );
      },
    );
  }
}

class _ResourceFileCard extends ConsumerWidget {
  const _ResourceFileCard({
    required this.resource,
    required this.file,
    required this.isDownloaded,
  });

  final StudyResource resource;
  final StudyFile file;
  final bool isDownloaded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final queue = ref.watch(downloadQueueProvider);
    return ValueListenableBuilder<List<DownloadJob>>(
      valueListenable: queue.jobs,
      builder: (context, jobs, _) {
        DownloadJob? job;
        for (final candidate in jobs) {
          if (candidate.file.id == file.id) {
            job = candidate;
            break;
          }
        }
        final active =
            job?.status == DownloadJobStatus.queued ||
            job?.status == DownloadJobStatus.downloading;
        final availableOffline =
            isDownloaded || job?.status == DownloadJobStatus.completed;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.originalFilename,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  '${file.fileFormat?.toUpperCase() ?? file.detectedMimeType ?? ''} · ${file.sizeBytes ~/ 1024} KB',
                ),
                const SizedBox(height: 12),
                if (AppConfig.isPreviewMode)
                  OutlinedButton.icon(
                    onPressed: null,
                    icon: const Icon(Icons.visibility_outlined),
                    label: Text(strings.previewDownloadsDisabled),
                  )
                else if (availableOffline)
                  FilledButton.tonalIcon(
                    onPressed: null,
                    icon: const Icon(Icons.offline_pin_outlined),
                    label: Text(strings.downloaded),
                  )
                else if (active)
                  OutlinedButton.icon(
                    onPressed: () => queue.cancel(file.id),
                    icon: const Icon(Icons.close_rounded),
                    label: Text(strings.cancelDownload),
                  )
                else if (job?.status == DownloadJobStatus.failed ||
                    job?.status == DownloadJobStatus.cancelled)
                  FilledButton.icon(
                    onPressed: () => queue.retry(file.id),
                    icon: const Icon(Icons.refresh_rounded),
                    label: Text(strings.retry),
                  )
                else
                  FilledButton.icon(
                    onPressed: () => queue.enqueue(resource, file),
                    icon: const Icon(Icons.download_rounded),
                    label: Text(strings.download),
                  ),
                if (active) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: job?.status == DownloadJobStatus.downloading
                        ? job!.progress
                        : null,
                  ),
                  const SizedBox(height: 4),
                  Text(strings.downloadProgress),
                ],
                if (job?.status == DownloadJobStatus.failed)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      strings.downloadFailed,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 140,
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

class _RelatedResources extends ConsumerWidget {
  const _RelatedResources({required this.resource});

  final StudyResource resource;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final related = ref.watch(relatedResourcesProvider(resource));
    return related.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => Text(strings.libraryLoadFailed),
      data: (items) {
        if (items.isEmpty) return Text(strings.noResults);
        return Column(
          children: items
              .map(
                (item) => Card(
                  child: ListTile(
                    title: Text(item.title),
                    subtitle: Text(item.resourceType),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => context.push('/resources/${item.id}'),
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _DetailMessage extends StatelessWidget {
  const _DetailMessage({required this.message, required this.action});

  final String message;
  final VoidCallback action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: action,
            child: Text(AppStrings.of(context).retry),
          ),
        ],
      ),
    ),
  );
}
