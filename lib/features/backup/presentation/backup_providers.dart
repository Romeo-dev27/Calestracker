import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../../../core/storage/storage.dart';
import '../../profile/presentation/profile_providers.dart';
import '../data/backup_repository.dart';

final backupRepositoryProvider = Provider<BackupRepository>(
  (ref) => BackupRepository(
    daysBox: Hive.box<String>(Boxes.days),
    programBox: Hive.box<String>(Boxes.program),
    prefix: ref.watch(profilePrefixProvider),
  ),
);
