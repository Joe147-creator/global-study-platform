import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/l10n/app_strings.dart';
import '../application/workspace_providers.dart';
import '../data/workspace_repository.dart';

class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.noteId, this.resourceId});

  final String? noteId;
  final String? resourceId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _tagsController = TextEditingController();
  final _resourceController = TextEditingController();
  String? _folderId;
  bool _isPinned = false;
  bool _isArchived = false;
  bool _loadedExisting = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _resourceController.text = widget.resourceId ?? '';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _tagsController.dispose();
    _resourceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final repository = ref.watch(workspaceRepositoryProvider);
    return repository.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(strings.editNote)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: Text(strings.editNote)),
        body: Center(child: Text(strings.libraryLoadFailed)),
      ),
      data: (workspace) {
        if (widget.noteId != null && !_loadedExisting) {
          _loadedExisting = true;
          unawaited(_loadExisting(workspace));
        }
        final isEditing = widget.noteId != null;
        return Scaffold(
          appBar: AppBar(
            title: Text(isEditing ? strings.editNote : strings.createNote),
            actions: [
              if (isEditing)
                IconButton(
                  tooltip: strings.deleteNote,
                  onPressed: _isSaving
                      ? null
                      : () => _deleteNote(context, workspace),
                  icon: const Icon(Icons.delete_outline),
                ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  TextField(
                    controller: _titleController,
                    decoration: InputDecoration(labelText: strings.noteTitle),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _bodyController,
                    minLines: 8,
                    maxLines: 18,
                    decoration: InputDecoration(
                      labelText: strings.noteBody,
                      alignLabelWithHint: true,
                    ),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _tagsController,
                    decoration: InputDecoration(labelText: strings.tags),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _resourceController,
                    decoration: InputDecoration(
                      labelText: strings.linkedResource,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _FolderSelector(
                    repository: workspace,
                    selectedFolderId: _folderId,
                    onChanged: (id) => setState(() => _folderId = id),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.pinNote),
                    value: _isPinned,
                    onChanged: (value) =>
                        setState(() => _isPinned = value ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.archiveNote),
                    value: _isArchived,
                    onChanged: (value) =>
                        setState(() => _isArchived = value ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => _saveNote(context, workspace),
                    icon: const Icon(Icons.save_outlined),
                    label: Text(strings.saveNote),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _loadExisting(WorkspaceRepository repository) async {
    final note = await repository.getNote(widget.noteId!);
    if (!mounted || note == null) return;
    setState(() {
      _titleController.text = note.title;
      _bodyController.text = note.bodyMarkdown;
      _tagsController.text = (jsonDecode(note.tagsJson) as List)
          .cast<String>()
          .join(', ');
      _resourceController.text = note.resourceId ?? '';
      _folderId = note.folderId;
      _isPinned = note.isPinned;
      _isArchived = note.isArchived;
    });
  }

  Future<void> _saveNote(
    BuildContext context,
    WorkspaceRepository repository,
  ) async {
    final strings = AppStrings.of(context);
    setState(() => _isSaving = true);
    try {
      final tags = _tagsController.text
          .split(',')
          .map((tag) => tag.trim())
          .where((tag) => tag.isNotEmpty)
          .toSet()
          .toList(growable: false);
      await repository.saveNote(
        id: widget.noteId,
        title: _titleController.text.trim(),
        bodyMarkdown: _bodyController.text,
        tags: tags,
        folderId: _folderId,
        resourceId: _resourceController.text.trim().isEmpty
            ? null
            : _resourceController.text.trim(),
        isPinned: _isPinned,
        isArchived: _isArchived,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.noteSaved)));
      Navigator.of(context).pop();
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.libraryLoadFailed)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteNote(
    BuildContext context,
    WorkspaceRepository repository,
  ) async {
    final strings = AppStrings.of(context);
    try {
      await repository.deleteNote(widget.noteId!);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.noteDeleted)));
      Navigator.of(context).pop();
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.libraryLoadFailed)));
      }
    }
  }
}

class _FolderSelector extends StatelessWidget {
  const _FolderSelector({
    required this.repository,
    required this.selectedFolderId,
    required this.onChanged,
  });

  final WorkspaceRepository repository;
  final String? selectedFolderId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return StreamBuilder<List<LocalStudyFolder>>(
      stream: repository.watchFolders(),
      builder: (context, snapshot) {
        final folders = snapshot.data ?? const <LocalStudyFolder>[];
        return DropdownButtonFormField<String>(
          initialValue: folders.any((folder) => folder.id == selectedFolderId)
              ? selectedFolderId!
              : '',
          decoration: InputDecoration(labelText: strings.folder),
          items: [
            DropdownMenuItem(value: '', child: Text(strings.noFolder)),
            ...folders.map(
              (folder) =>
                  DropdownMenuItem(value: folder.id, child: Text(folder.name)),
            ),
          ],
          onChanged: (value) =>
              onChanged(value == null || value.isEmpty ? null : value),
        );
      },
    );
  }
}
