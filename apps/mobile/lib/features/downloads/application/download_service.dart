import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/app_database_provider.dart';
import '../../../core/error/app_failure.dart';
import '../../library/domain/study_resource.dart';

final downloadServiceProvider = Provider<DownloadService>((ref) {
  if (AppConfig.isPreviewMode ||
      !AppConfig.isStorageConfigured ||
      !AppConfig.isSupabaseConfigured) {
    throw const AppFailure(AppFailureCode.configurationMissing);
  }
  return DownloadService(
    Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(minutes: 3),
      ),
    ),
    ref.watch(appDatabaseProvider.future),
  );
});

final downloadedResourcesProvider = StreamProvider<List<DownloadedResourceRow>>(
  (ref) async* {
    final database = await ref.watch(appDatabaseProvider.future);
    final query = database.select(database.downloadedResources)
      ..orderBy([(resource) => OrderingTerm.desc(resource.downloadedAt)]);
    yield* query.watch();
  },
);

class DownloadService {
  const DownloadService(this._dio, this._databaseFuture);

  final Dio _dio;
  final Future<AppDatabase> _databaseFuture;

  Future<String> download({
    required StudyResource resource,
    required StudyFile file,
    required CancelToken cancelToken,
    required void Function(int received, int total) onProgress,
  }) async {
    final hash = file.sha256Hash;
    if (hash == null || !RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)) {
      throw const AppFailure(AppFailureCode.downloadFailed);
    }
    final session = Supabase.instance.client.auth.currentSession;
    try {
      final accessResponse = await _dio.get<Map<String, dynamic>>(
        '${AppConfig.storageWorkerUrl.replaceFirst(RegExp(r'/+$'), '')}/v1/files/${file.id}/access',
        options: Options(
          headers: {
            if (session != null)
              'Authorization': 'Bearer ${session.accessToken}',
          },
        ),
      );
      final downloadUrl = accessResponse.data?['url'];
      if (downloadUrl is! String || !_isSignedR2Url(downloadUrl)) {
        throw const AppFailure(AppFailureCode.downloadFailed);
      }

      final directory = await getApplicationSupportDirectory();
      final downloadDirectory = Directory(p.join(directory.path, 'downloads'));
      await downloadDirectory.create(recursive: true);
      final extension = file.fileFormat ?? 'bin';
      final outputPath = p.join(
        downloadDirectory.path,
        '${file.id}.$extension',
      );
      final savedFile = File(outputPath);
      await _dio.download(
        downloadUrl,
        outputPath,
        cancelToken: cancelToken,
        deleteOnError: true,
        onReceiveProgress: onProgress,
      );

      final actualHash = sha256
          .convert(await savedFile.readAsBytes())
          .toString();
      if (actualHash != hash) {
        await savedFile.delete();
        throw const AppFailure(AppFailureCode.downloadFailed);
      }

      final database = await _databaseFuture;
      await database
          .into(database.downloadedResources)
          .insertOnConflictUpdate(
            DownloadedResourcesCompanion.insert(
              fileId: file.id,
              resourceId: resource.id,
              title: resource.title,
              description: Value(resource.description),
              filePath: outputPath,
              fileFormat: extension,
              sha256Hash: hash,
              sizeBytes: file.sizeBytes,
            ),
          );
      return outputPath;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }

  bool _isSignedR2Url(String value) {
    final url = Uri.tryParse(value);
    return url != null &&
        url.scheme == 'https' &&
        url.host.endsWith('.r2.cloudflarestorage.com') &&
        url.userInfo.isEmpty &&
        url.queryParameters.containsKey('X-Amz-Signature') &&
        url.pathSegments.isNotEmpty;
  }
}
