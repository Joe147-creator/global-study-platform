import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/database/app_database.dart';
import '../domain/resource_report.dart';

abstract interface class ResourceReportGateway {
  Future<bool> existsForUser(String reportId, String userId);

  Future<void> submit({
    required String reportId,
    required String userId,
    required String resourceId,
    required String reason,
    required String details,
  });
}

class SupabaseResourceReportGateway implements ResourceReportGateway {
  const SupabaseResourceReportGateway(this._client);

  final SupabaseClient _client;

  @override
  Future<bool> existsForUser(String reportId, String userId) async {
    try {
      final row = await _client
          .from('resource_reports')
          .select('id')
          .eq('id', reportId)
          .eq('user_id', userId)
          .maybeSingle();
      return row != null;
    } on PostgrestException {
      throw const ResourceReportGatewayException(
        'The report submission could not be verified.',
      );
    } on SocketException {
      throw const ResourceReportGatewayException(
        'The service is unreachable. The report is saved on this device.',
      );
    } on TimeoutException {
      throw const ResourceReportGatewayException(
        'The request timed out. The report is saved on this device.',
      );
    }
  }

  @override
  Future<void> submit({
    required String reportId,
    required String userId,
    required String resourceId,
    required String reason,
    required String details,
  }) async {
    try {
      await _client.from('resource_reports').insert({
        'id': reportId,
        'user_id': userId,
        'resource_id': resourceId,
        'reason': reason,
        'details': details,
      });
    } on PostgrestException catch (error) {
      if (error.code == '23505' && await existsForUser(reportId, userId)) {
        return;
      }
      throw const ResourceReportGatewayException(
        'The service rejected the report. It is saved on this device.',
      );
    } on SocketException {
      throw const ResourceReportGatewayException(
        'The service is unreachable. The report is saved on this device.',
      );
    } on TimeoutException {
      throw const ResourceReportGatewayException(
        'The request timed out. The report is saved on this device.',
      );
    }
  }
}

class ResourceReportGatewayException implements Exception {
  const ResourceReportGatewayException(this.message);

  final String message;
}

class ResourceReportRepository {
  ResourceReportRepository({
    required this.database,
    required this.userId,
    required this.isPreviewMode,
    this.gateway,
  });

  final AppDatabase database;
  final String? userId;
  final bool isPreviewMode;
  final ResourceReportGateway? gateway;

  Stream<int> watchPendingCount() {
    final id = userId;
    if (id == null) return Stream<int>.value(0);
    final query = database.select(database.localResourceReports)
      ..where(
        (report) =>
            report.userId.equals(id) &
            report.state.isIn(const ['pending', 'error']),
      );
    return query.watch().map((reports) => reports.length);
  }

  Future<ResourceReportSubmissionResult> submitReport({
    required String resourceId,
    required ResourceReportReason reason,
    required String details,
  }) async {
    if (resourceId.trim().isEmpty) {
      throw ArgumentError.value(resourceId, 'resourceId', 'Must not be empty.');
    }
    final trimmedDetails = details.trim();
    if (trimmedDetails.length > 2000) {
      throw ArgumentError.value(
        details,
        'details',
        'Must be at most 2000 characters.',
      );
    }
    if (isPreviewMode) return ResourceReportSubmissionResult.previewOnly;
    final ownerId = userId;
    if (ownerId == null) return ResourceReportSubmissionResult.signInRequired;

    final now = DateTime.now().toUtc();
    final reportId = _newUuid();
    await database.into(database.localResourceReports).insert(
      LocalResourceReportsCompanion.insert(
        id: reportId,
        userId: ownerId,
        resourceId: resourceId,
        reason: reason.backendValue,
        details: Value(trimmedDetails),
        createdAt: now,
        updatedAt: now,
      ),
    );
    await retryPendingReports(reportId: reportId);
    final saved = await (database.select(database.localResourceReports)
          ..where((report) => report.id.equals(reportId)))
        .getSingle();
    return saved.state == 'submitted'
        ? ResourceReportSubmissionResult.submitted
        : ResourceReportSubmissionResult.queuedOffline;
  }

  Future<void> retryPendingReports({String? reportId}) async {
    final ownerId = userId;
    final remote = gateway;
    if (isPreviewMode || ownerId == null || remote == null) return;
    final query = database.select(database.localResourceReports)
      ..where(
        (report) =>
            report.userId.equals(ownerId) &
            report.state.isIn(const ['pending', 'error']) &
            (reportId == null ? const Constant(true) : report.id.equals(reportId)),
      )
      ..orderBy([(report) => OrderingTerm.asc(report.createdAt)]);
    final reports = await query.get();
    for (final report in reports) {
      try {
        final exists = await remote.existsForUser(report.id, ownerId);
        if (!exists) {
          await remote.submit(
            reportId: report.id,
            userId: ownerId,
            resourceId: report.resourceId,
            reason: report.reason,
            details: report.details,
          );
        }
        final submittedAt = DateTime.now().toUtc();
        await (database.update(database.localResourceReports)
              ..where((row) => row.id.equals(report.id)))
            .write(
          LocalResourceReportsCompanion(
            state: const Value('submitted'),
            serverStatus: const Value('open'),
            lastError: const Value(null),
            submittedAt: Value(submittedAt),
            updatedAt: Value(submittedAt),
          ),
        );
      } on ResourceReportGatewayException catch (error) {
        await (database.update(database.localResourceReports)
              ..where((row) => row.id.equals(report.id)))
            .write(
          LocalResourceReportsCompanion(
            state: const Value('error'),
            retryCount: Value(report.retryCount + 1),
            lastError: Value(error.message),
            updatedAt: Value(DateTime.now().toUtc()),
          ),
        );
      }
    }
  }

  static String _newUuid() {
    final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0'));
    final value = hex.join();
    return '${value.substring(0, 8)}-${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-${value.substring(16, 20)}-'
        '${value.substring(20)}';
  }
}
