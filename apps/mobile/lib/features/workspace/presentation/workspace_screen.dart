import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../../core/database/app_database.dart';
import '../../../core/l10n/app_strings.dart';
import '../../downloads/application/download_service.dart';
import '../../library/domain/study_resource.dart';
import '../application/workspace_providers.dart';
import '../data/workspace_repository.dart';
import '../domain/workspace_sync_status.dart';

class WorkspaceScreen extends ConsumerWidget {
  const WorkspaceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final repository = ref.watch(workspaceRepositoryProvider);
    return repository.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(strings.workspaceTitle)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
              Text(strings.loading),
            ],
          ),
        ),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: Text(strings.workspaceTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.storage_outlined, size: 40),
                const SizedBox(height: 12),
                Text(strings.libraryLoadFailed, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => ref.invalidate(workspaceRepositoryProvider),
                  child: Text(strings.retry),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (workspace) => DefaultTabController(
        length: 5,
        child: Scaffold(
          appBar: AppBar(
            title: Text(strings.workspaceTitle),
            actions: [_SyncAction(repository: workspace)],
            bottom: TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: strings.workspaceSaved),
                Tab(text: strings.workspaceFolders),
                Tab(text: strings.workspaceNotes),
                Tab(text: strings.workspaceBookmarks),
                Tab(text: strings.workspaceProgress),
              ],
            ),
          ),
          body: Column(
            children: [
              _ConflictPanel(repository: workspace),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: TabBarView(
                      children: [
                        _SavedResourcesTab(repository: workspace),
                        _FoldersTab(repository: workspace),
                        _NotesTab(repository: workspace),
                        _AnnotationsTab(repository: workspace),
                        _ProgressTab(repository: workspace),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => context.push('/workspace/notes/new'),
            icon: const Icon(Icons.note_add_outlined),
            label: Text(strings.createNote),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: 2,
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
        ),
      ),
    );
  }
}

class _ConflictPanel extends StatelessWidget {
  const _ConflictPanel({required this.repository});

  final WorkspaceRepository repository;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<SyncConflictRow>>(
    stream: repository.watchConflicts(),
    builder: (context, snapshot) {
      final conflicts = snapshot.data ?? const <SyncConflictRow>[];
      if (conflicts.isEmpty) return const SizedBox.shrink();
      final strings = AppStrings.of(context);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Column(
          children: conflicts
              .map(
                (conflict) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(strings.syncConflict),
                        Text(
                          _conflictTitle(conflict),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            TextButton(
                              onPressed: () => _resolve(
                                context,
                                conflict.id,
                                keepLocal: true,
                              ),
                              child: Text(strings.keepLocalChanges),
                            ),
                            TextButton(
                              onPressed: () => _resolve(
                                context,
                                conflict.id,
                                keepLocal: false,
                              ),
                              child: Text(strings.useServerVersion),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(growable: false),
        ),
      );
    },
  );

  String _conflictTitle(SyncConflictRow conflict) {
    final payload = jsonDecode(conflict.localPayloadJson);
    if (payload is Map<String, dynamic>) {
      final title = payload['title'];
      if (title is String && title.isNotEmpty) return title;
    }
    return conflict.entityType;
  }

  Future<void> _resolve(
    BuildContext context,
    String conflictId, {
    required bool keepLocal,
  }) async {
    try {
      await repository.resolveConflict(conflictId, keepLocal: keepLocal);
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context).syncError)),
        );
      }
    }
  }
}

class _SyncAction extends StatelessWidget {
  const _SyncAction({required this.repository});

  final WorkspaceRepository repository;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return StreamBuilder<WorkspaceSyncStatus>(
      stream: repository.syncStatus,
      initialData: repository.currentSyncStatus,
      builder: (context, snapshot) {
        final status = snapshot.data ?? WorkspaceSyncStatus.offline;
        final label = switch (status) {
          WorkspaceSyncStatus.synced => strings.syncSynced,
          WorkspaceSyncStatus.pending => strings.syncPending,
          WorkspaceSyncStatus.syncing => strings.syncSyncing,
          WorkspaceSyncStatus.offline => strings.syncOffline,
          WorkspaceSyncStatus.error => strings.syncError,
        };
        final icon = switch (status) {
          WorkspaceSyncStatus.synced => Icons.cloud_done_outlined,
          WorkspaceSyncStatus.pending => Icons.cloud_upload_outlined,
          WorkspaceSyncStatus.syncing => Icons.sync_rounded,
          WorkspaceSyncStatus.offline => Icons.cloud_off_outlined,
          WorkspaceSyncStatus.error => Icons.sync_problem_rounded,
        };
        return IconButton(
          tooltip: label,
          onPressed: status == WorkspaceSyncStatus.syncing
              ? null
              : repository.retryPendingNow,
          icon: Icon(icon),
        );
      },
    );
  }
}

class _SavedResourcesTab extends ConsumerWidget {
  const _SavedResourcesTab({required this.repository});

  final WorkspaceRepository repository;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppStrings.of(context);
    final downloads = ref.watch(downloadedResourcesProvider);
    return StreamBuilder<List<CachedResource>>(
      stream: repository.watchCachedResources(),
      builder: (context, cacheSnapshot) {
        final items =
            downloads.asData?.value ?? const <DownloadedResourceRow>[];
        final cached = cacheSnapshot.data ?? const <CachedResource>[];
        if (downloads.isLoading && !cacheSnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (downloads.hasError || cacheSnapshot.hasError) {
          return Center(child: Text(strings.downloadFailed));
        }
        final downloadedIds = items.map((item) => item.resourceId).toSet();
        final metadataOnly = cached
            .where((item) => !downloadedIds.contains(item.id))
            .toList(growable: false);
        if (items.isEmpty && metadataOnly.isEmpty) {
          return Center(child: Text(strings.noDownloads));
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...items.map(
              (item) => Card(
                child: ListTile(
                  leading: const Icon(Icons.offline_pin_outlined),
                  title: Text(item.title),
                  subtitle: Text(
                    '${item.fileFormat.toUpperCase()} · ${strings.offlineAvailable}',
                  ),
                  trailing: IconButton(
                    tooltip: strings.openOffline,
                    icon: const Icon(Icons.open_in_new_rounded),
                    onPressed: () async {
                      try {
                        final result = await OpenFilex.open(item.filePath);
                        if (result.type == ResultType.done ||
                            !context.mounted) {
                          return;
                        }
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(strings.openOfflineFailed)),
                        );
                      } on Object {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(strings.openOfflineFailed)),
                          );
                        }
                      }
                    },
                  ),
                ),
              ),
            ),
            ...metadataOnly.map(
              (item) => Card(
                child: ListTile(
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text(item.title),
                  subtitle: Text(
                    item.description.isEmpty
                        ? '${strings.language}: ${item.language}'
                        : item.description,
                  ),
                  trailing: IconButton(
                    tooltip: strings.removeSavedResource,
                    icon: const Icon(Icons.bookmark_remove_outlined),
                    onPressed: () => repository.toggleOfflineResource(
                      _asStudyResource(item),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  StudyResource _asStudyResource(CachedResource cached) => StudyResource(
    id: cached.id,
    title: cached.title,
    description: cached.description,
    language: cached.language,
    resourceType: 'document',
    downloadCount: 0,
  );
}

class _FoldersTab extends StatelessWidget {
  const _FoldersTab({required this.repository});

  final WorkspaceRepository repository;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return StreamBuilder<List<LocalStudyFolder>>(
      stream: repository.watchFolders(),
      builder: (context, snapshot) {
        final folders = snapshot.data ?? const <LocalStudyFolder>[];
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: () => _createFolder(context, repository),
                icon: const Icon(Icons.create_new_folder_outlined),
                label: Text(strings.createFolder),
              ),
            ),
            if (snapshot.hasError)
              Text(strings.libraryLoadFailed)
            else if (folders.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 28),
                child: Center(child: Text(strings.noFolders)),
              )
            else
              ...folders.map(
                (folder) => Padding(
                  padding: EdgeInsets.only(
                    left: folder.parentFolderId == null ? 0 : 24,
                  ),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.folder_outlined),
                      title: Text(folder.name),
                      subtitle: folder.description.isEmpty
                          ? null
                          : Text(folder.description),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _createFolder(
    BuildContext context,
    WorkspaceRepository repository,
  ) async {
    final strings = AppStrings.of(context);
    final name = TextEditingController();
    final description = TextEditingController();
    String? parentFolderId;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => StreamBuilder<List<LocalStudyFolder>>(
          stream: repository.watchFolders(),
          builder: (context, snapshot) {
            final folders = snapshot.data ?? const <LocalStudyFolder>[];
            return AlertDialog(
              title: Text(strings.createFolder),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    autofocus: true,
                    decoration: InputDecoration(labelText: strings.folderName),
                  ),
                  TextField(
                    controller: description,
                    decoration: InputDecoration(
                      labelText: strings.folderDescription,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: parentFolderId ?? '',
                    decoration: InputDecoration(
                      labelText: strings.parentFolder,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: '',
                        child: Text(strings.noFolder),
                      ),
                      ...folders.map(
                        (folder) => DropdownMenuItem(
                          value: folder.id,
                          child: Text(folder.name),
                        ),
                      ),
                    ],
                    onChanged: (value) => setDialogState(
                      () => parentFolderId =
                          value == null || value.isEmpty ? null : value,
                    ),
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
                  child: Text(strings.createFolder),
                ),
              ],
            );
          },
        ),
      ),
    );
    if (result == true && name.text.trim().isNotEmpty) {
      await repository.createFolder(
        name: name.text.trim(),
        description: description.text.trim(),
        parentFolderId: parentFolderId,
      );
    }
    name.dispose();
    description.dispose();
  }
}

class _NotesTab extends StatelessWidget {
  const _NotesTab({required this.repository});

  final WorkspaceRepository repository;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return StreamBuilder<List<LocalStudyNote>>(
      stream: repository.watchNotes(),
      builder: (context, snapshot) {
        final notes = snapshot.data ?? const <LocalStudyNote>[];
        if (snapshot.hasError) {
          return Center(child: Text(strings.libraryLoadFailed));
        }
        if (notes.isEmpty) return Center(child: Text(strings.noNotes));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: notes
              .map(
                (note) => Card(
                  child: ListTile(
                    leading: Icon(
                      note.isPinned ? Icons.push_pin : Icons.note_outlined,
                    ),
                    title: Text(
                      note.title.isEmpty ? strings.noteBody : note.title,
                    ),
                    subtitle: Text(
                      _noteSubtitle(note, strings),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => context.push('/workspace/notes/${note.id}'),
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }

  String _noteSubtitle(LocalStudyNote note, AppStrings strings) {
    final tags = (jsonDecode(note.tagsJson) as List).cast<String>();
    final pieces = <String>[
      if (note.bodyMarkdown.isNotEmpty) note.bodyMarkdown,
      if (tags.isNotEmpty) '${strings.tags}: ${tags.join(', ')}',
    ];
    return pieces.join(' · ');
  }
}

class _AnnotationsTab extends StatelessWidget {
  const _AnnotationsTab({required this.repository});

  final WorkspaceRepository repository;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return StreamBuilder<List<LocalBookmark>>(
      stream: repository.watchBookmarks(),
      builder: (context, bookmarkSnapshot) {
        return StreamBuilder<List<LocalHighlight>>(
          stream: repository.watchHighlights(),
          builder: (context, highlightSnapshot) {
            final bookmarks = bookmarkSnapshot.data ?? const <LocalBookmark>[];
            final highlights =
                highlightSnapshot.data ?? const <LocalHighlight>[];
            if (bookmarkSnapshot.hasError || highlightSnapshot.hasError) {
              return Center(child: Text(strings.libraryLoadFailed));
            }
            if (bookmarks.isEmpty && highlights.isEmpty) {
              return Center(child: Text(strings.noAnnotations));
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ...bookmarks.map(
                  (bookmark) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.bookmark_outline),
                      title: Text(
                        bookmark.label.isEmpty
                            ? strings.bookmark
                            : bookmark.label,
                      ),
                      subtitle: Text(
                        '${bookmark.resourceId}${bookmark.pageNumber == null ? '' : ' · ${strings.pageNumber} ${bookmark.pageNumber}'}',
                      ),
                    ),
                  ),
                ),
                ...highlights.map(
                  (highlight) => Card(
                    child: ListTile(
                      leading: Icon(
                        Icons.format_color_text,
                        color: _highlightColor(highlight.color),
                      ),
                      title: Text(
                        highlight.label.isEmpty
                            ? highlight.selectedText
                            : highlight.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(highlight.resourceId),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Color _highlightColor(String name) => switch (name) {
    'green' => Colors.green,
    'blue' => Colors.blue,
    'pink' => Colors.pink,
    _ => Colors.amber,
  };
}

class _ProgressTab extends StatelessWidget {
  const _ProgressTab({required this.repository});

  final WorkspaceRepository repository;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return StreamBuilder<List<LocalStudyProgressData>>(
      stream: repository.watchProgress(),
      builder: (context, snapshot) {
        final progress = snapshot.data ?? const <LocalStudyProgressData>[];
        if (snapshot.hasError) {
          return Center(child: Text(strings.libraryLoadFailed));
        }
        if (progress.isEmpty) return Center(child: Text(strings.noProgress));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: progress
              .map(
                (item) => Card(
                  child: ListTile(
                    leading: Icon(
                      item.completionStatus == 'completed'
                          ? Icons.check_circle_outline
                          : Icons.menu_book_outlined,
                    ),
                    title: Text(item.resourceId),
                    subtitle: Text(
                      '${strings.pageNumber}: ${item.lastReadPage} · ${_completionLabel(item.completionStatus, strings)}',
                    ),
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }

  String _completionLabel(String status, AppStrings strings) =>
      switch (status) {
        'completed' => strings.progressCompleted,
        'in_progress' => strings.progressInProgress,
        _ => strings.progressNotStarted,
      };
}
