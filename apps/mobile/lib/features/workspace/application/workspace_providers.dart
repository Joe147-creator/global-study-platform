import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/database/app_database_provider.dart';
import '../../auth/application/auth_controller.dart';
import '../data/workspace_repository.dart';
import '../domain/workspace_sync_status.dart';

final workspaceRepositoryProvider = FutureProvider<WorkspaceRepository>((
  ref,
) async {
  final database = await ref.watch(appDatabaseProvider.future);
  final user = ref.watch(authControllerProvider).user;
  final canSync =
      user != null &&
      !AppConfig.isPreviewMode &&
      AppConfig.isSupabaseConfigured;
  final repository = WorkspaceRepository(
    database: database,
    ownerId: user?.id ?? 'device-local',
    gateway: canSync
        ? SupabaseWorkspaceSyncGateway(Supabase.instance.client)
        : null,
  );
  ref.onDispose(() => unawaited(repository.dispose()));
  if (canSync) unawaited(repository.sync());
  return repository;
});

final workspaceSyncStatusProvider = StreamProvider<WorkspaceSyncStatus>((
  ref,
) async* {
  final repository = await ref.watch(workspaceRepositoryProvider.future);
  yield* repository.syncStatus;
});
