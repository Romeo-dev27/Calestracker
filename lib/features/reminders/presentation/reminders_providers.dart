import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/platform/web_bridge.dart';
import '../../../core/storage/profile_kv.dart';
import '../../../core/utils/date_utils.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/reminder.dart';

const _key = 'reminders';

/// Rappels du profil actif (stockés dans Hive sous `user:<id>:reminders`).
class RemindersNotifier extends Notifier<ReminderSettings> {
  @override
  ReminderSettings build() =>
      ReminderSettings.fromJson(ref.watch(profileKvProvider).read(_key));

  Future<void> save(ReminderSettings next) async {
    state = next;
    await ref.read(profileKvProvider).write(_key, next.toJson());
  }

  Future<void> markFired(DateTime now) =>
      save(state.copyWith(lastFired: dayKey(now)));
}

final remindersProvider = NotifierProvider<RemindersNotifier, ReminderSettings>(
  RemindersNotifier.new,
);

/// Accès aux notifications du système (remplaçable en test).
class ReminderPlatform {
  const ReminderPlatform();
  NotifyPermission permission() => notificationPermission();
  Future<NotifyPermission> request() => requestNotificationPermission();
  Future<bool> notify(String title, String body) =>
      showSystemNotification(title, body);
}

final reminderPlatformProvider = Provider<ReminderPlatform>(
  (ref) => const ReminderPlatform(),
);

const kReminderTitle = 'Calestracker';

String reminderBody(String? name) => name == null || name.isEmpty
    ? 'C\'est l\'heure de ta séance. Un jour de plus !'
    : 'C\'est l\'heure de ta séance, $name. Un jour de plus !';

/// Vérifie les rappels toutes les 30 s tant que l'app est ouverte (et à
/// l'ouverture). Notification système si autorisée, sinon toast discret.
class ReminderTicker extends ConsumerStatefulWidget {
  const ReminderTicker({super.key, required this.child, this.profileName});

  final Widget child;
  final String? profileName;

  @override
  ConsumerState<ReminderTicker> createState() => _ReminderTickerState();
}

class _ReminderTickerState extends ConsumerState<ReminderTicker> {
  Timer? _timer;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _check());
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    if (!mounted || _busy) return;
    final now = clock.now();
    final settings = ref.read(remindersProvider);
    final program = ref.read(programProvider);
    final done = ref.read(todayProvider).progress(program) >= 0.999;
    if (!settings.isDue(now, dayAlreadyDone: done)) return;
    _busy = true;
    try {
      await ref.read(remindersProvider.notifier).markFired(now);
      final body = reminderBody(widget.profileName);
      final sent = await ref
          .read(reminderPlatformProvider)
          .notify(kReminderTitle, body);
      if (!sent && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(key: const Key('reminder-toast'), content: Text(body)),
        );
      }
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
