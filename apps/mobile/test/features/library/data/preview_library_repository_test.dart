import 'package:flutter_test/flutter_test.dart';
import 'package:global_study_platform/features/library/data/library_repository.dart';
import 'package:global_study_platform/features/library/data/preview_library_repository.dart';
import 'package:global_study_platform/features/library/domain/library_query.dart';
import 'package:global_study_platform/features/library/domain/study_resource.dart';

void main() {
  const repository = PreviewLibraryRepository();

  test('sample library supports text and taxonomy filtering', () async {
    final results = await repository.search(
      const LibraryQuery(
        searchText: 'cells',
        filters: LibraryFilters(countryId: 'country-kenya'),
      ),
    );

    expect(results, hasLength(1));
    expect(results.single.id, 'preview-biology');
  });

  test('popular sort and pagination return stable pages', () async {
    final firstPage = await repository.search(
      const LibraryQuery(sort: LibrarySort.popular, limit: 2),
    );
    final secondPage = await repository.search(
      const LibraryQuery(sort: LibrarySort.popular, offset: 2, limit: 2),
    );

    expect(firstPage.map((resource) => resource.downloadCount), [128, 94]);
    expect(secondPage.map((resource) => resource.downloadCount), [71, 45]);
  });

  test('resource details include sample files and taxonomy options', () async {
    final resource = await repository.getResource('preview-biology');
    final countries = await repository.loadOptions(TaxonomyType.countries);

    expect(resource?.files.single.originalFilename, 'cell-biology-notes.pdf');
    expect(countries.map((option) => option.name), ['Kenya', 'Tanzania']);
  });

  test('related samples exclude the current resource', () async {
    const resource = StudyResource(
      id: 'preview-biology',
      title: 'Cell Biology: Core Concepts',
      description: '',
      language: 'en',
      resourceType: 'notes',
      downloadCount: 128,
      subjectId: 'subject-biology',
    );

    expect(await repository.loadRelated(resource), isEmpty);
  });
}
