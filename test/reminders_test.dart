import 'package:calisthenics_app/core/platform/web_bridge.dart';
import 'package:calisthenics_app/core/router/app_router.dart';
import 'package:calisthenics_app/core/storage/profile_kv.dart';
import 'package:calisthenics_app/core/utils/date_utils.dart';
import 'package:calisthenics_app/features/reminders/domain/reminder.dart';
import 'package:calisthenics_app/features/reminders/presentation/reminders_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'feature_harness.dart';

class FakePlatform extends ReminderPlatform {
  FakePlatform(this.perm, {this.deliver = true});
  NotifyPermission perm;
  final bool deliver;
  int requests = 0;
  final sent = <String>[];

  @override
  NotifyPermission permission() => perm;
  @override
  Future<NotifyPermission> request() async {
    requests++;
    return perm = deliver ? NotifyPermission.granted : NotifyPermission.denied;
  }

  @override
  Future<bool> notify(String title, String body) async {
    if (!deliver) return false;
    sent.add(body);
    return true;
  }
}

void main() {
  // Lundi 4 janvier 2027.
  const on = ReminderSettings(enabled: true, weekdays: {1, 3, 5}, hour: 18);

  group('rappels : règles', () {
    test('dû à l\'heure, les bons jours uniquement', () {
      expect(on.isDue(DateTime(2027, 1, 4, 17, 59)), isFalse);
      expect(on.isDue(DateTime(2027, 1, 4, 18, 0)), isTrue);
      expect(on.isDue(DateTime(2027, 1, 5, 18, 30)), isFalse); // mardi
      expect(const ReminderSettings().isDue(DateTime(2027, 1, 4, 18)), isFalse);
    });

    test('jamais deux fois le même jour, ni si la journée est validée', () {
      final fired = on.copyWith(lastFired: '2027-01-04');
      expect(fired.isDue(DateTime(2027, 1, 4, 19)), isFalse);
      expect(fired.isDue(DateTime(2027, 1, 6, 18, 5)), isTrue);
      expect(
        on.isDue(DateTime(2027, 1, 4, 18, 5), dayAlreadyDone: true),
        isFalse,
      );
    });

    test('rattrapage limité à 3 h après l\'heure prévue', () {
      expect(on.isDue(DateTime(2027, 1, 4, 21, 0)), isTrue);
      expect(on.isDue(DateTime(2027, 1, 4, 21, 1)), isFalse);
    });

    test('prochaine échéance et résumé', () {
      expect(on.nextAfter(DateTime(2027, 1, 4, 19)), DateTime(2027, 1, 6, 18));
      expect(on.summary, 'lun., mer., ven. à 18:00');
      expect(
        on.copyWith(weekdays: {1, 2, 3, 4, 5, 6, 7}).summary,
        'Tous les jours à 18:00',
      );
    });

    test('lecture tolérante et JSON aller-retour', () {
      expect(ReminderSettings.fromJson('n\'importe quoi').enabled, isFalse);
      final bad = ReminderSettings.fromJson({
        'enabled': true,
        'weekdays': [0, 3, 9, 'x'],
        'hour': 99,
        'minute': -4,
        'lastFired': '<script>',
      });
      expect(bad.weekdays, {3});
      expect(bad.hour, 18);
      expect(bad.minute, 0);
      expect(bad.lastFired, isNull);
      final back = ReminderSettings.fromJson(
        on.copyWith(minute: 45, lastFired: '2027-01-04').toJson(),
      );
      expect(back.weekdays, {1, 3, 5});
      expect(back.minute, 45);
      expect(back.lastFired, '2027-01-04');
    });
  });

  testWidgets(
    'Plus > Rappels : activation, permission, jours (stocké par profil)',
    (tester) async {
      final kv = MemoryProfileKv();
      final platform = FakePlatform(NotifyPermission.prompt);
      await pumpApp(
        tester,
        route: Routes.more,
        size: const Size(1280, 1400),
        kv: kv,
        overrides: [reminderPlatformProvider.overrideWithValue(platform)],
      );
      expect(find.text('Rappels d\'entraînement'), findsOneWidget);
      await tester.tap(find.byKey(const Key('reminders-switch')));
      await tester.pumpAndSettle();
      expect(platform.requests, 1);
      expect((kv.data['reminders'] as Map)['enabled'], isTrue);
      expect(find.byKey(const Key('reminder-day-7')), findsOneWidget);
      await tester.tap(find.byKey(const Key('reminder-day-7')));
      await tester.pump();
      expect((kv.data['reminders'] as Map)['weekdays'], [1, 2, 3, 4, 5, 7]);
      expect(
        find.text(
          'Notifications autorisées. Pas de rappel si ta journée est déjà validée.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('rappel dû : notification système, une seule fois', (
    tester,
  ) async {
    final now = DateTime.now();
    final kv = MemoryProfileKv()
      ..data['reminders'] = {
        'enabled': true,
        'weekdays': [1, 2, 3, 4, 5, 6, 7],
        'hour': now.hour,
        'minute': 0,
      };
    final platform = FakePlatform(NotifyPermission.granted);
    await pumpApp(
      tester,
      route: Routes.today,
      kv: kv,
      overrides: [reminderPlatformProvider.overrideWithValue(platform)],
    );
    await tester.pump(const Duration(seconds: 1));
    expect(platform.sent.length, 1);
    expect((kv.data['reminders'] as Map)['lastFired'], dayKey(now));
    await tester.pump(const Duration(seconds: 31));
    expect(platform.sent.length, 1);
  });

  testWidgets('permission refusée : repli silencieux en toast dans l\'app', (
    tester,
  ) async {
    final now = DateTime.now();
    final kv = MemoryProfileKv()
      ..data['reminders'] = {
        'enabled': true,
        'weekdays': [1, 2, 3, 4, 5, 6, 7],
        'hour': now.hour,
        'minute': 0,
      };
    await pumpApp(
      tester,
      route: Routes.today,
      kv: kv,
      overrides: [
        reminderPlatformProvider.overrideWithValue(
          FakePlatform(NotifyPermission.denied, deliver: false),
        ),
      ],
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('reminder-toast')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
