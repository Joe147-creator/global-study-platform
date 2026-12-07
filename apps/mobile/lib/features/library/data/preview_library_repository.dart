import '../domain/library_query.dart';
import '../domain/study_resource.dart';
import 'library_repository.dart';

class PreviewLibraryRepository implements LibraryDataSource {
  const PreviewLibraryRepository();

  static const _resources = <StudyResource>[
    StudyResource(
      id: 'preview-biology',
      title: 'Cell Biology: Core Concepts',
      description: 'A sample set of notes covering cells, membranes, and essential processes.',
      language: 'en',
      resourceType: 'notes',
      downloadCount: 128,
      academicYear: '2025',
      fileFormat: 'pdf',
      countryId: 'country-kenya',
      educationLevelId: 'level-undergraduate',
      courseId: 'course-cell-biology',
      subjectId: 'subject-biology',
      topicId: 'topic-cells',
      licenceId: 'licence-cc-by',
      licenceName: 'Creative Commons Attribution',
      files: [
        StudyFile(
          id: 'preview-file-biology',
          originalFilename: 'cell-biology-notes.pdf',
          sizeBytes: 860000,
          visibility: 'public',
          validationStatus: 'approved',
          moderationStatus: 'approved',
          detectedMimeType: 'application/pdf',
          fileFormat: 'pdf',
        ),
      ],
    ),
    StudyResource(
      id: 'preview-algebra',
      title: 'Algebra Practice Set',
      description:
          'Practice equations, functions, and problem-solving strategies.',
      language: 'en',
      resourceType: 'worksheet',
      downloadCount: 94,
      academicYear: '2025',
      fileFormat: 'pdf',
      countryId: 'country-tanzania',
      educationLevelId: 'level-secondary',
      courseId: 'course-algebra',
      subjectId: 'subject-mathematics',
      licenceId: 'licence-cc-by',
      licenceName: 'Creative Commons Attribution',
      files: [
        StudyFile(
          id: 'preview-file-algebra',
          originalFilename: 'algebra-practice.pdf',
          sizeBytes: 540000,
          visibility: 'public',
          validationStatus: 'approved',
          moderationStatus: 'approved',
          detectedMimeType: 'application/pdf',
          fileFormat: 'pdf',
        ),
      ],
    ),
    StudyResource(
      id: 'preview-history',
      title: 'East African History Revision',
      description:
          'A sample revision guide for historical themes and source analysis.',
      language: 'en',
      resourceType: 'revision guide',
      downloadCount: 71,
      academicYear: '2024',
      fileFormat: 'pdf',
      countryId: 'country-kenya',
      educationLevelId: 'level-secondary',
      courseId: 'course-history',
      subjectId: 'subject-history',
      topicId: 'topic-east-africa',
      licenceId: 'licence-public-domain',
      licenceName: 'Public domain',
      files: [
        StudyFile(
          id: 'preview-file-history',
          originalFilename: 'east-african-history.pdf',
          sizeBytes: 410000,
          visibility: 'public',
          validationStatus: 'approved',
          moderationStatus: 'approved',
          detectedMimeType: 'application/pdf',
          fileFormat: 'pdf',
        ),
      ],
    ),
    StudyResource(
      id: 'preview-physics',
      title: 'Mechanics and Motion',
      description:
          'Introductory physics material with worked examples and diagrams.',
      language: 'en',
      resourceType: 'study guide',
      downloadCount: 45,
      academicYear: '2025',
      fileFormat: 'pdf',
      countryId: 'country-tanzania',
      educationLevelId: 'level-undergraduate',
      courseId: 'course-mechanics',
      subjectId: 'subject-physics',
      licenceId: 'licence-cc-by',
      licenceName: 'Creative Commons Attribution',
      files: [
        StudyFile(
          id: 'preview-file-physics',
          originalFilename: 'mechanics-and-motion.pdf',
          sizeBytes: 720000,
          visibility: 'public',
          validationStatus: 'approved',
          moderationStatus: 'approved',
          detectedMimeType: 'application/pdf',
          fileFormat: 'pdf',
        ),
      ],
    ),
  ];

  static const _taxonomy = <TaxonomyType, List<TaxonomyOption>>{
    TaxonomyType.countries: [
      TaxonomyOption(id: 'country-kenya', name: 'Kenya'),
      TaxonomyOption(id: 'country-tanzania', name: 'Tanzania'),
    ],
    TaxonomyType.educationLevels: [
      TaxonomyOption(id: 'level-secondary', name: 'Secondary'),
      TaxonomyOption(id: 'level-undergraduate', name: 'Undergraduate'),
    ],
    TaxonomyType.institutions: [
      TaxonomyOption(id: 'institution-sample', name: 'Sample institution'),
    ],
    TaxonomyType.programmes: [
      TaxonomyOption(id: 'programme-science', name: 'Science programme'),
    ],
    TaxonomyType.courses: [
      TaxonomyOption(id: 'course-cell-biology', name: 'Cell biology'),
      TaxonomyOption(id: 'course-algebra', name: 'Algebra'),
      TaxonomyOption(id: 'course-history', name: 'History'),
      TaxonomyOption(id: 'course-mechanics', name: 'Mechanics'),
    ],
    TaxonomyType.subjects: [
      TaxonomyOption(id: 'subject-biology', name: 'Biology'),
      TaxonomyOption(id: 'subject-mathematics', name: 'Mathematics'),
      TaxonomyOption(id: 'subject-history', name: 'History'),
      TaxonomyOption(id: 'subject-physics', name: 'Physics'),
    ],
    TaxonomyType.topics: [
      TaxonomyOption(id: 'topic-cells', name: 'Cells'),
      TaxonomyOption(id: 'topic-east-africa', name: 'East Africa'),
    ],
    TaxonomyType.licences: [
      TaxonomyOption(id: 'licence-cc-by', name: 'Creative Commons Attribution'),
      TaxonomyOption(id: 'licence-public-domain', name: 'Public domain'),
    ],
  };

  @override
  Future<List<StudyResource>> search(LibraryQuery query) async {
    final searchText = query.searchText.trim().toLowerCase();
    final filtered = _resources.where((resource) {
      if (searchText.isNotEmpty &&
          !'${resource.title} ${resource.description} ${resource.resourceType} ${resource.fileFormat}'
              .toLowerCase()
              .contains(searchText)) {
        return false;
      }
      for (final filter in query.filters.databaseFilters.entries) {
        final value = switch (filter.key) {
          'country_id' => resource.countryId,
          'education_level_id' => resource.educationLevelId,
          'institution_id' => resource.institutionId,
          'programme_id' => resource.programmeId,
          'course_id' => resource.courseId,
          'subject_id' => resource.subjectId,
          'topic_id' => resource.topicId,
          'licence_id' => resource.licenceId,
          'academic_year' => resource.academicYear,
          'resource_type' => resource.resourceType,
          'file_format' => resource.fileFormat,
          _ => null,
        };
        if (value != filter.value) return false;
      }
      return true;
    }).toList();

    switch (query.sort) {
      case LibrarySort.recent:
        break;
      case LibrarySort.popular:
        filtered.sort(
          (left, right) => right.downloadCount.compareTo(left.downloadCount),
        );
        break;
      case LibrarySort.title:
        filtered.sort((left, right) => left.title.compareTo(right.title));
        break;
    }

    final start = query.offset.clamp(0, filtered.length);
    final end = (start + query.limit).clamp(start, filtered.length);
    return filtered.sublist(start, end);
  }

  @override
  Future<StudyResource?> getResource(String id) async {
    for (final resource in _resources) {
      if (resource.id == id) return resource;
    }
    return null;
  }

  @override
  Future<List<TaxonomyOption>> loadOptions(TaxonomyType type) async =>
      _taxonomy[type] ?? const [];

  @override
  Future<List<StudyResource>> loadRelated(StudyResource resource) async {
    final matching =
        _resources
            .where(
              (candidate) =>
                  candidate.id != resource.id &&
                  (candidate.subjectId == resource.subjectId ||
                      candidate.courseId == resource.courseId),
            )
            .toList()
          ..sort(
            (left, right) => right.downloadCount.compareTo(left.downloadCount),
          );
    return matching.take(6).toList(growable: false);
  }
}
