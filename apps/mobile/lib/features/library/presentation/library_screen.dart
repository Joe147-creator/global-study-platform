import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';
import '../../../core/l10n/app_strings.dart';
import '../application/library_providers.dart';
import '../data/library_repository.dart';
import '../domain/library_query.dart';
import '../domain/study_resource.dart';
import 'taxonomy_dropdown.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  static const _pageSize = 20;

  final _searchController = TextEditingController();
  LibraryFilters _filters = const LibraryFilters();
  LibrarySort _sort = LibrarySort.recent;
  final List<StudyResource> _additionalResources = [];
  int _nextOffset = _pageSize;
  bool _hasMore = true;
  bool _isLoadingMore = false;
  String? _paginationError;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final query = LibraryQuery(
      searchText: _searchController.text,
      filters: _filters,
      sort: _sort,
      limit: _pageSize,
    );
    final page = ref.watch(libraryPageProvider(query));
    final activeFilterCount = _filters.databaseFilters.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.explore),
        actions: [
          IconButton(
            tooltip: strings.myLibrary,
            onPressed: () => context.go('/my-library'),
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          IconButton(
            tooltip: strings.profile,
            onPressed: () => context.go('/profile'),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              children: [
                if (AppConfig.isPreviewMode)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.visibility_outlined),
                        title: Text(strings.previewMode),
                        subtitle: Text(strings.previewDescription),
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) => setState(_resetPagination),
                          decoration: InputDecoration(
                            hintText: strings.searchMaterials,
                            prefixIcon: const Icon(Icons.search_rounded),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: strings.filter,
                        onPressed: _openFilters,
                        icon: Badge(
                          isLabelVisible: activeFilterCount > 0,
                          label: Text('$activeFilterCount'),
                          child: const Icon(Icons.tune_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      Text('${strings.sort}:'),
                      SegmentedButton<LibrarySort>(
                        segments: [
                          ButtonSegment(
                            value: LibrarySort.recent,
                            label: Text(strings.recent),
                            icon: const Icon(Icons.schedule_rounded),
                          ),
                          ButtonSegment(
                            value: LibrarySort.popular,
                            label: Text(strings.popular),
                            icon: const Icon(Icons.trending_up_rounded),
                          ),
                        ],
                        selected: {_sort},
                        onSelectionChanged: (selection) => setState(() {
                          _sort = selection.first;
                          _resetPagination();
                        }),
                      ),
                    ],
                  ),
                ),
                if (_sort == LibrarySort.popular)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 4,
                    ),
                    child: Text(
                      strings.popularityDisclaimer,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                Expanded(
                  child: page.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (error, _) => _LoadError(
                      message: error is AppFailure
                          ? error.userMessage(strings)
                          : strings.libraryLoadFailed,
                      onRetry: () => ref.invalidate(libraryPageProvider(query)),
                    ),
                    data: (resources) {
                      if (resources.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.search_off_rounded,
                                  size: 40,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  strings.noResults,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      final allResources = [
                        ...resources,
                        ..._additionalResources,
                      ];
                      return RefreshIndicator(
                        onRefresh: () async {
                          setState(_resetPagination);
                          ref.invalidate(libraryPageProvider(query));
                        },
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                          itemCount:
                              1 +
                              resources.length +
                              _additionalResources.length +
                              (_canLoadMore(resources) ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Text(
                                  _sort == LibrarySort.recent
                                      ? strings.recent
                                      : strings.popular,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                              );
                            }
                            if (index == allResources.length + 1) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Column(
                                  children: [
                                    if (_paginationError != null)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: Text(
                                          _paginationError!,
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    OutlinedButton(
                                      onPressed: _isLoadingMore
                                          ? null
                                          : () => _loadMore(),
                                      child: _isLoadingMore
                                          ? const CircularProgressIndicator()
                                          : Text(
                                              _paginationError == null
                                                  ? strings.loadMore
                                                  : strings.retry,
                                            ),
                                    ),
                                  ],
                                ),
                              );
                            }
                            final resource = allResources[index - 1];
                            return _ResourceCard(
                              resource: resource,
                              onTap: () =>
                                  context.push('/resources/${resource.id}'),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 1,
        onDestinationSelected: (index) {
          if (index == 0) context.go('/home');
          if (index == 2) context.go('/upload');
          if (index == 3) context.go('/profile');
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
            icon: const Icon(Icons.person_outline),
            label: strings.profile,
          ),
        ],
      ),
    );
  }

  bool _canLoadMore(List<StudyResource> firstPage) =>
      firstPage.length == _pageSize && _hasMore;

  void _resetPagination() {
    _additionalResources.clear();
    _nextOffset = _pageSize;
    _hasMore = true;
    _isLoadingMore = false;
    _paginationError = null;
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore) return;
    setState(() {
      _isLoadingMore = true;
      _paginationError = null;
    });
    final nextQuery = LibraryQuery(
      searchText: _searchController.text,
      filters: _filters,
      sort: _sort,
      offset: _nextOffset,
      limit: _pageSize,
    );
    try {
      final nextPage = await ref.read(libraryPageProvider(nextQuery).future);
      if (!mounted) return;
      setState(() {
        _additionalResources.addAll(nextPage);
        _nextOffset += nextPage.length;
        _hasMore = nextPage.length == _pageSize;
      });
    } on Object {
      if (mounted) {
        ref.invalidate(libraryPageProvider(nextQuery));
        setState(() {
          _paginationError = AppStrings.of(context).libraryLoadFailed;
        });
      }
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _openFilters() async {
    final updated = await showModalBottomSheet<LibraryFilters>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _LibraryFilterSheet(initial: _filters),
    );
    if (updated != null && mounted) {
      setState(() {
        _filters = updated;
        _resetPagination();
      });
    }
  }
}

class _ResourceCard extends StatelessWidget {
  const _ResourceCard({required this.resource, required this.onTap});

  final StudyResource resource;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        onTap: onTap,
        leading: Icon(
          resource.fileFormat == 'pdf'
              ? Icons.picture_as_pdf_outlined
              : Icons.menu_book_outlined,
          color: theme.colorScheme.primary,
          size: 30,
        ),
        title: Text(
          resource.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (resource.description.isNotEmpty)
                Text(
                  resource.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(resource.resourceType),
                  if (resource.academicYear != null)
                    Text(resource.academicYear!),
                  Text('${strings.downloadCount}: ${resource.downloadCount}'),
                ],
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 40),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onRetry,
            child: Text(AppStrings.of(context).retry),
          ),
        ],
      ),
    ),
  );
}

class _LibraryFilterSheet extends ConsumerStatefulWidget {
  const _LibraryFilterSheet({required this.initial});

  final LibraryFilters initial;

  @override
  ConsumerState<_LibraryFilterSheet> createState() =>
      _LibraryFilterSheetState();
}

class _LibraryFilterSheetState extends ConsumerState<_LibraryFilterSheet> {
  late String? _countryId = widget.initial.countryId;
  late String? _educationLevelId = widget.initial.educationLevelId;
  late String? _institutionId = widget.initial.institutionId;
  late String? _programmeId = widget.initial.programmeId;
  late String? _courseId = widget.initial.courseId;
  late String? _subjectId = widget.initial.subjectId;
  late String? _topicId = widget.initial.topicId;
  late String? _licenceId = widget.initial.licenceId;
  late final _academicYearController = TextEditingController(
    text: widget.initial.academicYear ?? '',
  );
  late final _resourceTypeController = TextEditingController(
    text: widget.initial.resourceType ?? '',
  );
  late final _fileFormatController = TextEditingController(
    text: widget.initial.fileFormat ?? '',
  );

  @override
  void dispose() {
    _academicYearController.dispose();
    _resourceTypeController.dispose();
    _fileFormatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                strings.filters,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    TaxonomyDropdown(
                      type: TaxonomyType.countries,
                      label: strings.country,
                      value: _countryId,
                      onChanged: (value) => setState(() => _countryId = value),
                    ),
                    TaxonomyDropdown(
                      type: TaxonomyType.educationLevels,
                      label: strings.educationLevel,
                      value: _educationLevelId,
                      onChanged: (value) =>
                          setState(() => _educationLevelId = value),
                    ),
                    TaxonomyDropdown(
                      type: TaxonomyType.institutions,
                      label: strings.institution,
                      value: _institutionId,
                      onChanged: (value) =>
                          setState(() => _institutionId = value),
                    ),
                    TaxonomyDropdown(
                      type: TaxonomyType.programmes,
                      label: strings.programme,
                      value: _programmeId,
                      onChanged: (value) =>
                          setState(() => _programmeId = value),
                    ),
                    TaxonomyDropdown(
                      type: TaxonomyType.courses,
                      label: strings.course,
                      value: _courseId,
                      onChanged: (value) => setState(() => _courseId = value),
                    ),
                    TaxonomyDropdown(
                      type: TaxonomyType.subjects,
                      label: strings.subject,
                      value: _subjectId,
                      onChanged: (value) => setState(() => _subjectId = value),
                    ),
                    TaxonomyDropdown(
                      type: TaxonomyType.topics,
                      label: strings.topic,
                      value: _topicId,
                      onChanged: (value) => setState(() => _topicId = value),
                    ),
                    TaxonomyDropdown(
                      type: TaxonomyType.licences,
                      label: strings.licence,
                      value: _licenceId,
                      onChanged: (value) => setState(() => _licenceId = value),
                    ),
                    _FilterTextField(
                      controller: _academicYearController,
                      label: strings.academicYear,
                    ),
                    _FilterTextField(
                      controller: _resourceTypeController,
                      label: strings.resourceType,
                    ),
                    _FilterTextField(
                      controller: _fileFormatController,
                      label: strings.fileFormat,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  TextButton(
                    onPressed: () =>
                        Navigator.pop(context, const LibraryFilters()),
                    child: Text(strings.clearFilters),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.pop(
                      context,
                      LibraryFilters(
                        countryId: _countryId,
                        educationLevelId: _educationLevelId,
                        institutionId: _institutionId,
                        programmeId: _programmeId,
                        courseId: _courseId,
                        subjectId: _subjectId,
                        topicId: _topicId,
                        licenceId: _licenceId,
                        academicYear: _normalized(_academicYearController.text),
                        resourceType: _normalized(_resourceTypeController.text),
                        fileFormat: _normalized(_fileFormatController.text),
                      ),
                    ),
                    child: Text(strings.applyFilters),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _normalized(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

class _FilterTextField extends StatelessWidget {
  const _FilterTextField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: IconButton(
          tooltip: AppStrings.of(context).clearFilters,
          onPressed: controller.clear,
          icon: const Icon(Icons.clear_rounded),
        ),
      ),
    ),
  );
}
