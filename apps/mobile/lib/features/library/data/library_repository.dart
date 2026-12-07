import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/library_query.dart';
import '../domain/study_resource.dart';

enum TaxonomyType {
  countries('countries'),
  educationLevels('education_levels'),
  institutions('institutions'),
  programmes('programmes'),
  courses('courses'),
  subjects('subjects'),
  topics('topics'),
  licences('licences');

  const TaxonomyType(this.table);

  final String table;
}

abstract interface class LibraryDataSource {
  Future<List<StudyResource>> search(LibraryQuery query);
  Future<StudyResource?> getResource(String id);
  Future<List<TaxonomyOption>> loadOptions(TaxonomyType type);
  Future<List<StudyResource>> loadRelated(StudyResource resource);
}

class TaxonomyOption {
  const TaxonomyOption({required this.id, required this.name});

  final String id;
  final String name;

  factory TaxonomyOption.fromJson(Map<String, dynamic> json) => TaxonomyOption(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
  );
}

class LibraryRepository implements LibraryDataSource {
  const LibraryRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<StudyResource>> search(LibraryQuery query) async {
    var request = _client
        .from('public_library_index')
        .select(
          'id,title,description,language,resource_type,academic_year,file_format,country_id,education_level_id,institution_id,programme_id,course_id,subject_id,topic_id,licence_id,download_count',
        );
    final searchText = query.searchText.trim();
    if (searchText.isNotEmpty) {
      request = request.textSearch(
        'search_vector',
        searchText,
        config: 'simple',
        type: TextSearchType.websearch,
      );
    }
    for (final filter in query.filters.databaseFilters.entries) {
      request = request.eq(filter.key, filter.value);
    }
    final sortColumn = switch (query.sort) {
      LibrarySort.recent => 'created_at',
      LibrarySort.popular => 'download_count',
      LibrarySort.title => 'title',
    };
    final rows = await request
        .order(sortColumn, ascending: query.sort == LibrarySort.title)
        .range(query.offset, query.offset + query.limit - 1);
    return rows.map(StudyResource.fromIndexJson).toList(growable: false);
  }

  @override
  Future<StudyResource?> getResource(String id) async {
    final rows = await _client
        .from('resources')
        .select(
          'id,title,description,language,resource_type,academic_year,file_format,country_id,education_level_id,institution_id,programme_id,course_id,subject_id,topic_id,licence_id,licences(name),resource_versions(id,version_number,resource_files(id,original_filename,detected_mime_type,size_bytes,sha256_hash,file_format,visibility,moderation_status,validation_status))',
        )
        .eq('id', id)
        .limit(1);
    if (rows.isEmpty) return null;
    final counts = await _client
        .from('public_resource_download_counts')
        .select('download_count')
        .eq('resource_id', id)
        .limit(1);
    final detail = Map<String, dynamic>.from(
      rows.first,
    )..['download_count'] = counts.isEmpty ? 0 : counts.first['download_count'];
    return StudyResource.fromDetailJson(detail);
  }

  @override
  Future<List<TaxonomyOption>> loadOptions(TaxonomyType type) async {
    final rows = await _client
        .from(type.table)
        .select('id,name')
        .order('name')
        .limit(250);
    return rows.map(TaxonomyOption.fromJson).toList(growable: false);
  }

  @override
  Future<List<StudyResource>> loadRelated(StudyResource resource) {
    final filter = resource.subjectId != null
        ? LibraryFilters(subjectId: resource.subjectId)
        : resource.courseId != null
        ? LibraryFilters(courseId: resource.courseId)
        : null;
    if (filter == null) return Future.value(const []);
    return search(
      LibraryQuery(filters: filter, sort: LibrarySort.popular, limit: 6),
    ).then(
      (resources) => resources
          .where((related) => related.id != resource.id)
          .toList(growable: false),
    );
  }
}
