import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:global_study_platform/core/database/app_database.dart';
import 'package:global_study_platform/features/moderation/data/resource_report_repository.dart';
import 'package:global_study_platform/features/moderation/domain/resource_report.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() => database.close());

  test('report submission rejects empty resource ids and oversized details', () async {
    final repository = ResourceReportRepository(
      database: database,
      userId: 'student-a',
      isPreviewMode: false,
    );

    await expectLater(
      repository.submitReport(
        resourceId: ' ',
        reason: ResourceReportReason.other,
        details: '',
      ),
      throwsArgumentError,
    );
    await expectLater(
      repository.submitReport(
        resourceId: 'resource-a',
        reason: ResourceReportReason.other,
        details: List.filled(2001, 'x').join(),
      ),
      throwsArgumentError,
    );
    expect(await database.select(database.localResourceReports).get(), isEmpty);
  });

  test('preview reports are clearly handled without pretending to submit', () async {
    final repository = ResourceReportRepository(
      database: database,
      userId: 'preview-local-user',
      isPreviewMode: true,
    );

    final result = await repository.submitReport(
      resourceId: 'resource-a',
      reason: ResourceReportReason.other,
      details: '',
    );

    expect(result, ResourceReportSubmissionResult.previewOnly);
    expect(await database.select(database.localResourceReports).get(), isEmpty);
  });

  test('offline reports persist and retry idempotently', () async {
    final gateway = FakeResourceReportGateway()..failNext = true;
    final repository = ResourceReportRepository(
      database: database,
      userId: 'student-a',
      isPreviewMode: false,
      gateway: gateway,
    );

    final result = await repository.submitReport(
      resourceId: 'resource-a',
      reason: ResourceReportReason.inaccurateInformation,
      details: 'The title does not match the document.',
    );
    var report = await database
        .select(database.localResourceReports)
        .getSingle();
    expect(result, ResourceReportSubmissionResult.queuedOffline);
    expect(report.state, 'error');
    expect(report.retryCount, 1);
    expect(await repository.watchPendingCount().first, 1);

    await repository.retryPendingReports();
    await repository.retryPendingReports();
    report = await database.select(database.localResourceReports).getSingle();
    expect(report.state, 'submitted');
    expect(report.serverStatus, 'open');
    expect(report.retryCount, 1);
    expect(await repository.watchPendingCount().first, 0);
    expect(gateway.submittedReports, hasLength(1));
  });
}

class FakeResourceReportGateway implements ResourceReportGateway {
  final Map<String, String> submittedReports = {};
  bool failNext = false;

  @override
  Future<bool> existsForUser(String reportId, String userId) async =>
      submittedReports[reportId] == userId;

  @override
  Future<void> submit({
    required String reportId,
    required String userId,
    required String resourceId,
    required String reason,
    required String details,
  }) async {
    if (failNext) {
      failNext = false;
      throw const ResourceReportGatewayException('Network unavailable');
    }
    submittedReports[reportId] = userId;
  }
}
