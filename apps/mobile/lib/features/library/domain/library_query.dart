enum LibrarySort { recent, popular, title }

class LibraryFilters {
  const LibraryFilters({
    this.countryId,
    this.educationLevelId,
    this.institutionId,
    this.programmeId,
    this.courseId,
    this.subjectId,
    this.topicId,
    this.licenceId,
    this.academicYear,
    this.resourceType,
    this.fileFormat,
  });

  final String? countryId;
  final String? educationLevelId;
  final String? institutionId;
  final String? programmeId;
  final String? courseId;
  final String? subjectId;
  final String? topicId;
  final String? licenceId;
  final String? academicYear;
  final String? resourceType;
  final String? fileFormat;

  Map<String, String> get databaseFilters => {
    'country_id': ?countryId,
    'education_level_id': ?educationLevelId,
    'institution_id': ?institutionId,
    'programme_id': ?programmeId,
    'course_id': ?courseId,
    'subject_id': ?subjectId,
    'topic_id': ?topicId,
    'licence_id': ?licenceId,
    if (academicYear != null && academicYear!.isNotEmpty)
      'academic_year': academicYear!,
    if (resourceType != null && resourceType!.isNotEmpty)
      'resource_type': resourceType!,
    if (fileFormat != null && fileFormat!.isNotEmpty)
      'file_format': fileFormat!,
  };
}

class LibraryQuery {
  const LibraryQuery({
    this.searchText = '',
    this.filters = const LibraryFilters(),
    this.sort = LibrarySort.recent,
    this.offset = 0,
    this.limit = 20,
  });

  final String searchText;
  final LibraryFilters filters;
  final LibrarySort sort;
  final int offset;
  final int limit;

  @override
  bool operator ==(Object other) =>
      other is LibraryQuery &&
      other.searchText == searchText &&
      other.sort == sort &&
      other.offset == offset &&
      other.limit == limit &&
      other.filters.databaseFilters.toString() ==
          filters.databaseFilters.toString();

  @override
  int get hashCode => Object.hash(
    searchText,
    sort,
    offset,
    limit,
    Object.hashAll(
      filters.databaseFilters.entries.map(
        (entry) => Object.hash(entry.key, entry.value),
      ),
    ),
  );
}
