import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/database/app_database_provider.dart';
import '../../auth/application/auth_controller.dart';
import '../data/resource_report_repository.dart';

final resourceReportRepositoryProvider =
    FutureProvider<ResourceReportRepository>((ref) async {
      final database = await ref.watch(appDatabaseProvider.future);
      final userId = ref.watch(authControllerProvider).user?.id;
      final canSubmit =
          userId != null &&
          !AppConfig.isPreviewMode &&
          AppConfig.isSupabaseConfigured;
      return ResourceReportRepository(
        database: database,
        userId: userId,
        isPreviewMode: AppConfig.isPreviewMode,
        gateway: canSubmit
            ? SupabaseResourceReportGateway(Supabase.instance.client)
            : null,
      );
    });
