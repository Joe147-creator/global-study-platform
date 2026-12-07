import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';
import '../data/library_repository.dart';
import '../data/preview_library_repository.dart';
import '../domain/library_query.dart';
import '../domain/study_resource.dart';

final libraryRepositoryProvider = Provider<LibraryDataSource>((ref) {
  if (AppConfig.isPreviewMode) {
    return const PreviewLibraryRepository();
  }
  if (!AppConfig.isSupabaseConfigured) {
    throw const AppFailure(AppFailureCode.configurationMissing);
  }
  return LibraryRepository(Supabase.instance.client);
});

final libraryPageProvider =
    FutureProvider.family<List<StudyResource>, LibraryQuery>(
      (ref, query) => ref.watch(libraryRepositoryProvider).search(query),
    );

final resourceDetailProvider = FutureProvider.family<StudyResource?, String>(
  (ref, id) => ref.watch(libraryRepositoryProvider).getResource(id),
);

final relatedResourcesProvider =
    FutureProvider.family<List<StudyResource>, StudyResource>(
      (ref, resource) =>
          ref.watch(libraryRepositoryProvider).loadRelated(resource),
    );

final taxonomyOptionsProvider =
    FutureProvider.family<List<TaxonomyOption>, TaxonomyType>(
      (ref, type) => ref.watch(libraryRepositoryProvider).loadOptions(type),
    );
