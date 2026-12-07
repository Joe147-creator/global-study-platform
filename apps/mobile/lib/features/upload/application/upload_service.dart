import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/error/app_failure.dart';

final uploadServiceProvider = Provider<UploadService>((ref) {
  if (AppConfig.isPreviewMode ||
      !AppConfig.isStorageConfigured ||
      !AppConfig.isSupabaseConfigured) {
    throw const AppFailure(AppFailureCode.configurationMissing);
  }
  return UploadService(
    Dio(
      BaseOptions(
        baseUrl: AppConfig.storageWorkerUrl.replaceFirst(RegExp(r'/+$'), ''),
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(minutes: 2),
        sendTimeout: const Duration(minutes: 2),
      ),
    ),
  );
});

class UploadReceipt {
  const UploadReceipt({
    required this.fileId,
    required this.validationStatus,
    this.sha256Hash,
  });

  final String fileId;
  final String? sha256Hash;
  final String validationStatus;
}

class UploadAttemptException implements Exception {
  const UploadAttemptException({this.fileId});

  final String? fileId;
}

class UploadCancelled implements Exception {
  const UploadCancelled({this.fileId});

  final String? fileId;
}

class UploadService {
  const UploadService(this._dio);

  final Dio _dio;

  Future<String> createResource({
    required String title,
    required String description,
    required String licenceId,
    required String visibility,
    String? countryId,
    String? educationLevelId,
    String? institutionId,
    String? programmeId,
    String? courseId,
    String? subjectId,
    String? topicId,
    String? academicYear,
    String? resourceType,
  }) async {
    try {
      final response = await _authorizedRequest(
        (accessToken) => _dio.post<Map<String, dynamic>>(
          '/v1/resources',
          data: {
            'title': title,
            'description': description,
            'licence_id': licenceId,
            'visibility': visibility,
            'country_id': countryId,
            'education_level_id': educationLevelId,
            'institution_id': institutionId,
            'programme_id': programmeId,
            'course_id': courseId,
            'subject_id': subjectId,
            'topic_id': topicId,
            'academic_year': academicYear,
            'resource_type': resourceType ?? 'document',
          },
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        ),
      );
      final id = response.data?['id'];
      if (id is! String || id.isEmpty) throw const UploadAttemptException();
      return id;
    } on DioException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }

  Future<UploadReceipt> uploadFile({
    required String resourceId,
    required File file,
    required String filename,
    required String mimeType,
    required String visibility,
    required CancelToken cancelToken,
    required void Function(int sent, int total) onProgress,
  }) async {
    final sizeBytes = await file.length();
    String? fileId;
    try {
      final targetResponse = await _authorizedRequest(
        (accessToken) => _dio.post<Map<String, dynamic>>(
          '/v1/resources/$resourceId/files',
          data: {
            'filename': filename,
            'mimeType': mimeType,
            'sizeBytes': sizeBytes,
            'visibility': visibility,
          },
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        ),
      );
      fileId = _stringValue(targetResponse.data?['fileId']);
      final uploadUrl = _stringValue(targetResponse.data?['uploadUrl']);
      if (fileId == null || uploadUrl == null) {
        throw const UploadAttemptException();
      }
      await _putFile(
        uploadUrl: uploadUrl,
        file: file,
        sizeBytes: sizeBytes,
        mimeType: mimeType,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
      return await _completeUpload(fileId);
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) throw UploadCancelled(fileId: fileId);
      throw UploadAttemptException(fileId: fileId);
    }
  }

  Future<UploadReceipt> retryUpload({
    required String fileId,
    required File file,
    required String mimeType,
    required CancelToken cancelToken,
    required void Function(int sent, int total) onProgress,
  }) async {
    try {
      final response = await _authorizedRequest(
        (accessToken) => _dio.post<Map<String, dynamic>>(
          '/v1/files/$fileId/upload-url',
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        ),
      );
      final data = response.data;
      if (data == null) throw UploadAttemptException(fileId: fileId);
      if (data['alreadyComplete'] == true) {
        if (data['validationStatus'] == 'pending') {
          await retryValidation(fileId);
        }
        return UploadReceipt(
          fileId: fileId,
          validationStatus: data['validationStatus'] as String? ?? 'pending',
          sha256Hash: data['sha256Hash'] as String?,
        );
      }
      final uploadUrl = _stringValue(data['uploadUrl']);
      if (uploadUrl == null) throw UploadAttemptException(fileId: fileId);
      final sizeBytes = await file.length();
      await _putFile(
        uploadUrl: uploadUrl,
        file: file,
        sizeBytes: sizeBytes,
        mimeType: mimeType,
        cancelToken: cancelToken,
        onProgress: onProgress,
      );
      return await _completeUpload(fileId);
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) throw UploadCancelled(fileId: fileId);
      throw UploadAttemptException(fileId: fileId);
    }
  }

  Future<void> _putFile({
    required String uploadUrl,
    required File file,
    required int sizeBytes,
    required String mimeType,
    required CancelToken cancelToken,
    required void Function(int sent, int total) onProgress,
  }) async {
    await _dio.put<void>(
      uploadUrl,
      data: file.openRead(),
      cancelToken: cancelToken,
      options: Options(
        contentType: mimeType,
        headers: {'Content-Length': sizeBytes},
        responseType: ResponseType.plain,
      ),
      onSendProgress: onProgress,
    );
  }

  Future<UploadReceipt> _completeUpload(String fileId) async {
    final response = await _authorizedRequest(
      (accessToken) => _dio.post<Map<String, dynamic>>(
        '/v1/files/$fileId/complete-upload',
        options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
      ),
    );
    return UploadReceipt(
      fileId: fileId,
      validationStatus:
          response.data?['validationStatus'] as String? ?? 'pending',
      sha256Hash: response.data?['sha256Hash'] as String?,
    );
  }

  Future<void> retryValidation(String fileId) async {
    try {
      await _authorizedRequest(
        (accessToken) => _dio.post<void>(
          '/v1/files/$fileId/retry-validation',
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        ),
      );
    } on DioException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }

  Future<void> withdraw(String resourceId) async {
    try {
      await _authorizedRequest(
        (accessToken) => _dio.post<void>(
          '/v1/resources/$resourceId/withdraw',
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        ),
      );
    } on DioException {
      throw const AppFailure(AppFailureCode.networkUnavailable);
    }
  }

  Future<Response<T>> _authorizedRequest<T>(
    Future<Response<T>> Function(String accessToken) request,
  ) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) {
      throw const AppFailure(AppFailureCode.authenticationFailed);
    }
    return request(session.accessToken);
  }

  String? _stringValue(Object? value) =>
      value is String && value.isNotEmpty ? value : null;
}

String? mimeTypeForFilename(String filename) {
  final extension = filename.split('.').last.toLowerCase();
  return switch (extension) {
    'pdf' => 'application/pdf',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    _ => null,
  };
}
