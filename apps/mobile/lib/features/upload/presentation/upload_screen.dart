import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/l10n/app_strings.dart';
import '../../library/data/library_repository.dart';
import '../../library/presentation/taxonomy_dropdown.dart';
import '../application/upload_service.dart';

class UploadScreen extends ConsumerStatefulWidget {
  const UploadScreen({super.key});

  @override
  ConsumerState<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends ConsumerState<UploadScreen> {
  static const _maxFileBytes = 20 * 1024 * 1024;

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _academicYearController = TextEditingController();
  PlatformFile? _selectedFile;
  int? _selectedFileSize;
  String? _licenceId;
  String? _countryId;
  String? _educationLevelId;
  String? _institutionId;
  String? _programmeId;
  String? _courseId;
  String? _subjectId;
  String? _topicId;
  String _visibility = 'private';
  String? _resourceId;
  String? _fileId;
  String? _message;
  double? _progress;
  CancelToken? _cancelToken;
  bool _isWorking = false;
  bool _retryUpload = false;
  bool _submitted = false;
  bool _withdrawn = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _academicYearController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.uploadTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Form(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (AppConfig.isPreviewMode)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.visibility_outlined),
                        title: Text(strings.previewMode),
                        subtitle: Text(strings.previewUploadsDisabled),
                      ),
                    ),
                  Text(
                    strings.uploadDescription,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _titleController,
                    enabled: !_isWorking && !_submitted,
                    maxLength: 300,
                    decoration: InputDecoration(
                      labelText: strings.title,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descriptionController,
                    enabled: !_isWorking && !_submitted,
                    maxLines: 3,
                    maxLength: 10000,
                    decoration: InputDecoration(
                      labelText: strings.description,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TaxonomyDropdown(
                    type: TaxonomyType.licences,
                    label: strings.selectLicence,
                    value: _licenceId,
                    enabled: !_isWorking && !_submitted,
                    onChanged: (value) => setState(() => _licenceId = value),
                  ),
                  TaxonomyDropdown(
                    type: TaxonomyType.countries,
                    label: strings.country,
                    value: _countryId,
                    enabled: !_isWorking && !_submitted,
                    onChanged: (value) => setState(() => _countryId = value),
                  ),
                  TaxonomyDropdown(
                    type: TaxonomyType.educationLevels,
                    label: strings.educationLevel,
                    value: _educationLevelId,
                    enabled: !_isWorking && !_submitted,
                    onChanged: (value) =>
                        setState(() => _educationLevelId = value),
                  ),
                  TaxonomyDropdown(
                    type: TaxonomyType.institutions,
                    label: strings.institution,
                    value: _institutionId,
                    enabled: !_isWorking && !_submitted,
                    onChanged: (value) =>
                        setState(() => _institutionId = value),
                  ),
                  TaxonomyDropdown(
                    type: TaxonomyType.programmes,
                    label: strings.programme,
                    value: _programmeId,
                    enabled: !_isWorking && !_submitted,
                    onChanged: (value) => setState(() => _programmeId = value),
                  ),
                  TaxonomyDropdown(
                    type: TaxonomyType.courses,
                    label: strings.course,
                    value: _courseId,
                    enabled: !_isWorking && !_submitted,
                    onChanged: (value) => setState(() => _courseId = value),
                  ),
                  TaxonomyDropdown(
                    type: TaxonomyType.subjects,
                    label: strings.subject,
                    value: _subjectId,
                    enabled: !_isWorking && !_submitted,
                    onChanged: (value) => setState(() => _subjectId = value),
                  ),
                  TaxonomyDropdown(
                    type: TaxonomyType.topics,
                    label: strings.topic,
                    value: _topicId,
                    enabled: !_isWorking && !_submitted,
                    onChanged: (value) => setState(() => _topicId = value),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _academicYearController,
                    enabled: !_isWorking && !_submitted,
                    decoration: InputDecoration(
                      labelText: strings.academicYear,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    strings.chooseVisibility,
                    style: theme.textTheme.titleMedium,
                  ),
                  IgnorePointer(
                    ignoring: _isWorking || _submitted,
                    child: RadioGroup<String>(
                      groupValue: _visibility,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _visibility = value);
                        }
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            value: 'public',
                            title: Text(strings.publicVisibility),
                            subtitle: Text(strings.publicUpload),
                          ),
                          RadioListTile<String>(
                            value: 'private',
                            title: Text(strings.privateVisibility),
                            subtitle: Text(strings.privateUpload),
                          ),
                        ],
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _isWorking || _submitted ? null : _pickFile,
                    icon: const Icon(Icons.attach_file_rounded),
                    label: Text(
                      _selectedFile == null
                          ? strings.chooseFile
                          : '${strings.fileSelected}: ${_selectedFile!.name}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (_selectedFile != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        '${(_selectedFileSize ?? 0) ~/ 1024} KB · ${mimeTypeForFilename(_selectedFile!.name) ?? strings.unsupportedFile}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  if (_isWorking && _progress != null) ...[
                    const SizedBox(height: 16),
                    LinearProgressIndicator(value: _progress),
                    const SizedBox(height: 6),
                    Text(
                      '${strings.uploadProgress} (${(_progress! * 100).round()}%)',
                      textAlign: TextAlign.center,
                    ),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 16),
                    Card(
                      color: _submitted
                          ? theme.colorScheme.primaryContainer
                          : theme.colorScheme.errorContainer,
                      child: ListTile(
                        leading: Icon(
                          _submitted
                              ? Icons.check_circle_outline
                              : Icons.error_outline,
                        ),
                        title: Text(_message!, textAlign: TextAlign.start),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  if (_isWorking)
                    OutlinedButton.icon(
                      onPressed: () => _cancelToken?.cancel(),
                      icon: const Icon(Icons.close_rounded),
                      label: Text(strings.cancelUpload),
                    )
                  else ...[
                    FilledButton.icon(
                      onPressed: _submitted || AppConfig.isPreviewMode
                          ? null
                          : _submit,
                      icon: const Icon(Icons.cloud_upload_outlined),
                      label: Text(
                        _retryUpload
                            ? strings.retryUpload
                            : _fileId != null
                            ? strings.uploadComplete
                            : _resourceId != null
                            ? strings.retryUpload
                            : strings.startUpload,
                      ),
                    ),
                    if (_resourceId != null && _submitted && !_withdrawn)
                      TextButton.icon(
                        onPressed: _withdraw,
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: Text(strings.withdraw),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 2,
        onDestinationSelected: (index) {
          if (index == 0) context.go('/home');
          if (index == 1) context.go('/explore');
          if (index == 3) context.go('/my-library');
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
            icon: const Icon(Icons.file_upload_outlined),
            label: strings.upload,
          ),
          NavigationDestination(
            icon: const Icon(Icons.bookmarks_outlined),
            label: strings.myLibrary,
          ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline),
            label: strings.profile,
          ),
        ],
      ),
    );
  }

  Future<void> _pickFile() async {
    final strings = AppStrings.of(context);
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (file == null || !mounted) return;
    final fileSize = await file.length();
    if (!mounted) return;
    if (fileSize == null ||
        fileSize <= 0 ||
        fileSize > _maxFileBytes ||
        mimeTypeForFilename(file.name) == null ||
        file.path == null) {
      setState(() {
        _message = strings.unsupportedFile;
        _selectedFile = null;
        _selectedFileSize = null;
      });
      return;
    }
    setState(() {
      _selectedFile = file;
      _selectedFileSize = fileSize;
      _message = null;
      _resourceId = null;
      _fileId = null;
      _retryUpload = false;
    });
  }

  Future<void> _submit() async {
    if (AppConfig.isPreviewMode) return;
    final strings = AppStrings.of(context);
    final title = _titleController.text.trim();
    final file = _selectedFile;
    final licenceId = _licenceId;
    if (title.isEmpty || file == null || licenceId == null) {
      setState(() => _message = strings.uploadFailed);
      return;
    }
    final mimeType = mimeTypeForFilename(file.name);
    if (mimeType == null || file.path == null) {
      setState(() => _message = strings.unsupportedFile);
      return;
    }

    setState(() {
      _isWorking = true;
      _message = null;
      _progress = 0;
    });
    final cancelToken = CancelToken();
    _cancelToken = cancelToken;
    try {
      final service = ref.read(uploadServiceProvider);
      if (_retryUpload && _fileId != null) {
        final receipt = await service.retryUpload(
          fileId: _fileId!,
          file: File(file.path!),
          mimeType: mimeType,
          cancelToken: cancelToken,
          onProgress: (sent, total) {
            if (mounted && total > 0) {
              setState(() => _progress = (sent / total).clamp(0, 1).toDouble());
            }
          },
        );
        if (mounted) {
          setState(() {
            _retryUpload = false;
            _submitted = true;
            _message = receipt.validationStatus == 'pending'
                ? strings.validationPending
                : strings.uploadComplete;
            _progress = 1;
          });
        }
        return;
      }

      _resourceId ??= await service.createResource(
        title: title,
        description: _descriptionController.text.trim(),
        licenceId: licenceId,
        visibility: _visibility,
        countryId: _countryId,
        educationLevelId: _educationLevelId,
        institutionId: _institutionId,
        programmeId: _programmeId,
        courseId: _courseId,
        subjectId: _subjectId,
        topicId: _topicId,
        academicYear: _academicYearController.text.trim().isEmpty
            ? null
            : _academicYearController.text.trim(),
      );
      final receipt = await service.uploadFile(
        resourceId: _resourceId!,
        file: File(file.path!),
        filename: file.name,
        mimeType: mimeType,
        visibility: _visibility,
        cancelToken: cancelToken,
        onProgress: (sent, total) {
          if (mounted && total > 0) {
            setState(() => _progress = (sent / total).clamp(0, 1).toDouble());
          }
        },
      );
      if (mounted) {
        setState(() {
          _fileId = receipt.fileId;
          _submitted = true;
          _message = strings.uploadComplete;
          _progress = 1;
        });
      }
    } on UploadCancelled catch (error) {
      if (mounted) {
        setState(() {
          _fileId = error.fileId ?? _fileId;
          _retryUpload = _fileId != null;
          _message = strings.cancelUpload;
        });
      }
    } on UploadAttemptException catch (error) {
      if (mounted) {
        setState(() {
          _fileId = error.fileId ?? _fileId;
          _retryUpload = error.fileId != null;
          _message = strings.uploadFailed;
        });
      }
    } on AppFailure catch (failure) {
      if (mounted) {
        setState(() => _message = failure.userMessage(strings));
      }
    } on Object {
      if (mounted) setState(() => _message = strings.uploadFailed);
    } finally {
      _cancelToken = null;
      if (mounted) setState(() => _isWorking = false);
    }
  }

  Future<void> _withdraw() async {
    if (AppConfig.isPreviewMode) return;
    final strings = AppStrings.of(context);
    final resourceId = _resourceId;
    if (resourceId == null) return;
    setState(() => _isWorking = true);
    try {
      await ref.read(uploadServiceProvider).withdraw(resourceId);
      if (mounted) {
        setState(() {
          _withdrawn = true;
          _message = strings.withdrawn;
        });
      }
    } on AppFailure catch (failure) {
      if (mounted) setState(() => _message = failure.userMessage(strings));
    } on Object {
      if (mounted) setState(() => _message = strings.uploadFailed);
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
  }
}
