import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/l10n/app_strings.dart';
import '../../downloads/application/download_queue.dart';
import '../../downloads/application/download_service.dart';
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
