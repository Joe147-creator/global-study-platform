import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../library/domain/study_resource.dart';
import 'download_service.dart';

enum DownloadJobStatus { queued, downloading, completed, failed, cancelled }

class DownloadJob {
  const DownloadJob({
    required this.resource,
    required this.file,
    required this.status,
    this.progress = 0,
  });

  final StudyResource resource;
  final StudyFile file;
  final DownloadJobStatus status;
  final double progress;

  DownloadJob copyWith({DownloadJobStatus? status, double? progress}) =>
      DownloadJob(
        resource: resource,
        file: file,
        status: status ?? this.status,
        progress: progress ?? this.progress,
      );
}

final downloadQueueProvider = Provider<DownloadQueue>((ref) {
  final service =
      !AppConfig.isPreviewMode &&
          AppConfig.isStorageConfigured &&
          AppConfig.isSupabaseConfigured
      ? ref.watch(downloadServiceProvider)
      : null;
  final queue = DownloadQueue(service);
  ref.onDispose(queue.dispose);
  return queue;
});

class DownloadQueue {
  DownloadQueue(this._service);

  final DownloadService? _service;
  final jobs = ValueNotifier<List<DownloadJob>>([]);
  final Map<String, CancelToken> _cancelTokens = {};
  bool _isDraining = false;
  bool _isDisposed = false;

  void enqueue(StudyResource resource, StudyFile file) {
    if (_isDisposed) return;
    final existing = _find(file.id);
    if (existing?.status == DownloadJobStatus.completed ||
        existing?.status == DownloadJobStatus.queued ||
        existing?.status == DownloadJobStatus.downloading) {
      return;
    }
    final job = DownloadJob(
      resource: resource,
      file: file,
      status: _service == null
          ? DownloadJobStatus.failed
          : DownloadJobStatus.queued,
    );
    _put(job);
    if (_service == null) return;
    unawaited(_drain());
  }

  void retry(String fileId) {
    final job = _find(fileId);
    if (job == null ||
        (job.status != DownloadJobStatus.failed &&
            job.status != DownloadJobStatus.cancelled)) {
      return;
    }
    enqueue(job.resource, job.file);
  }

  void cancel(String fileId) {
    final token = _cancelTokens[fileId];
    if (token != null) {
      token.cancel();
      return;
    }
    final job = _find(fileId);
    if (job?.status == DownloadJobStatus.queued) {
      _update(fileId, job!.copyWith(status: DownloadJobStatus.cancelled));
    }
  }

  void dispose() {
    _isDisposed = true;
    for (final token in _cancelTokens.values) {
      token.cancel();
    }
    jobs.dispose();
  }

  Future<void> _drain() async {
    if (_isDraining || _service == null) return;
    _isDraining = true;
    try {
      while (true) {
        if (_isDisposed) return;
        final next = _nextQueued();
        if (next == null) return;
        final token = CancelToken();
        _cancelTokens[next.file.id] = token;
        _update(
          next.file.id,
          next.copyWith(status: DownloadJobStatus.downloading, progress: 0),
        );
        try {
          await _service.download(
            resource: next.resource,
            file: next.file,
            cancelToken: token,
            onProgress: (received, total) {
              if (total > 0) {
                _update(
                  next.file.id,
                  _find(next.file.id)!.copyWith(
                    progress: (received / total).clamp(0, 1).toDouble(),
                  ),
                );
              }
            },
          );
          _update(
            next.file.id,
            next.copyWith(status: DownloadJobStatus.completed, progress: 1),
          );
        } on DioException catch (error) {
          _update(
            next.file.id,
            next.copyWith(
              status: CancelToken.isCancel(error)
                  ? DownloadJobStatus.cancelled
                  : DownloadJobStatus.failed,
            ),
          );
        } on Object {
          _update(
            next.file.id,
            next.copyWith(status: DownloadJobStatus.failed),
          );
        } finally {
          _cancelTokens.remove(next.file.id);
        }
      }
    } finally {
      _isDraining = false;
      if (!_isDisposed && _nextQueued() != null) unawaited(_drain());
    }
  }

  DownloadJob? _nextQueued() {
    for (final job in jobs.value) {
      if (job.status == DownloadJobStatus.queued) return job;
    }
    return null;
  }

  DownloadJob? _find(String fileId) {
    for (final job in jobs.value) {
      if (job.file.id == fileId) return job;
    }
    return null;
  }

  void _put(DownloadJob job) {
    if (_isDisposed) return;
    final updated = [...jobs.value];
    final index = updated.indexWhere((item) => item.file.id == job.file.id);
    if (index == -1) {
      updated.add(job);
    } else {
      updated[index] = job;
    }
    jobs.value = updated;
  }

  void _update(String fileId, DownloadJob job) {
    if (!_isDisposed && _find(fileId) != null) _put(job);
  }
}
