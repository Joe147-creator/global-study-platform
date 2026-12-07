import 'package:flutter_test/flutter_test.dart';
import 'package:global_study_platform/features/library/domain/library_query.dart';

void main() {
  test('filters map every supported library facet to database columns', () {
    const filters = LibraryFilters(
      countryId: 'country',
      educationLevelId: 'level',
      institutionId: 'institution',
      programmeId: 'programme',
      courseId: 'course',
      subjectId: 'subject',
      topicId: 'topic',
      licenceId: 'licence',
      academicYear: '2025',
      resourceType: 'exam',
      fileFormat: 'pdf',
    );

    expect(filters.databaseFilters, {
      'country_id': 'country',
      'education_level_id': 'level',
      'institution_id': 'institution',
      'programme_id': 'programme',
      'course_id': 'course',
      'subject_id': 'subject',
      'topic_id': 'topic',
      'licence_id': 'licence',
      'academic_year': '2025',
      'resource_type': 'exam',
      'file_format': 'pdf',
    });
  });

  test('query values support stable provider caching and pagination', () {
    const first = LibraryQuery(
      searchText: 'biology',
      sort: LibrarySort.popular,
      offset: 0,
      limit: 20,
      filters: LibraryFilters(subjectId: 'subject-1'),
    );
    const same = LibraryQuery(
      searchText: 'biology',
      sort: LibrarySort.popular,
      offset: 0,
      limit: 20,
      filters: LibraryFilters(subjectId: 'subject-1'),
    );
    const nextPage = LibraryQuery(
      searchText: 'biology',
      sort: LibrarySort.popular,
      offset: 20,
      limit: 20,
      filters: LibraryFilters(subjectId: 'subject-1'),
    );

    expect(first, same);
    expect(first.hashCode, same.hashCode);
    expect(first, isNot(nextPage));
    expect(
      first,
      isNot(
        const LibraryQuery(
          searchText: 'physics',
          sort: LibrarySort.popular,
          offset: 0,
          limit: 20,
          filters: LibraryFilters(subjectId: 'subject-1'),
        ),
      ),
    );
  });
}
