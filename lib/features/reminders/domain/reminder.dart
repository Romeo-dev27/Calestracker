import '../../../core/utils/date_utils.dart';

/// Réglages des rappels d'entraînement d'un profil.
class ReminderSettings {
  const ReminderSettings({
    this.enabled = false,
    this.weekdays = const {1, 2, 3, 4, 5},
    this.hour = 18,
    this.minute = 0,
    this.lastFired,
  });

  final bool enabled;

  /// Jours ISO : 1 = lundi … 7 = dimanche.
  final Set<int> weekdays;
  final int hour;
  final int minute;

  /// Dernier jour (« AAAA-MM-JJ ») où le rappel a été envoyé.
  final String? lastFired;

  /// Fenêtre après l'heure prévue pendant laquelle un rappel manqué (app
  /// fermée) est encore envoyé à l'ouverture.
  static const Duration catchUp = Duration(hours: 3);

  int get _minutes => hour * 60 + minute;

  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  /// « lun., mer., ven. à 18:00 ».
  String get summary {
    if (weekdays.isEmpty) return 'Aucun jour choisi';
    const names = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
    final days = weekdays.length == 7
        ? 'Tous les jours'
        : ([...weekdays]..sort()).map((d) => names[d - 1]).join(', ');
    return '$days à $timeLabel';
  }

  /// Le rappel doit-il partir maintenant ? Jamais deux fois le même jour, et
  /// jamais si la journée est déjà validée (rappel « intelligent »).
  bool isDue(DateTime now, {bool dayAlreadyDone = false}) {
    if (!enabled || dayAlreadyDone) return false;
    if (!weekdays.contains(now.weekday)) return false;
    if (lastFired == dayKey(now)) return false;
    final m = now.hour * 60 + now.minute;
    return m >= _minutes && m - _minutes <= catchUp.inMinutes;
  }

  /// Prochaine échéance (null si désactivé ou aucun jour).
  DateTime? nextAfter(DateTime now) {
    if (!enabled || weekdays.isEmpty) return null;
    for (var i = 0; i <= 7; i++) {
      final d = DateTime(now.year, now.month, now.day + i, hour, minute);
      if (!weekdays.contains(d.weekday)) continue;
      if (d.isAfter(now)) return d;
    }
    return null;
  }

  ReminderSettings copyWith({
    bool? enabled,
    Set<int>? weekdays,
    int? hour,
    int? minute,
    String? lastFired,
  }) => ReminderSettings(
    enabled: enabled ?? this.enabled,
    weekdays: weekdays ?? this.weekdays,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    lastFired: lastFired ?? this.lastFired,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'weekdays': ([...weekdays]..sort()),
    'hour': hour,
    'minute': minute,
    if (lastFired != null) 'lastFired': lastFired,
  };

  /// Lecture tolérante : toute valeur invalide retombe sur le défaut.
  factory ReminderSettings.fromJson(Object? raw) {
    if (raw is! Map) return const ReminderSettings();
    int clampInt(Object? v, int min, int max, int fallback) =>
        v is int && v >= min && v <= max ? v : fallback;
    final days = raw['weekdays'];
    final last = raw['lastFired'];
    return ReminderSettings(
      enabled: raw['enabled'] == true,
      weekdays: days is List
          ? {
              for (final d in days)
                if (d is int && d >= 1 && d <= 7) d,
            }
          : const {1, 2, 3, 4, 5},
      hour: clampInt(raw['hour'], 0, 23, 18),
      minute: clampInt(raw['minute'], 0, 59, 0),
      lastFired: last is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(last)
          ? last
          : null,
    );
  }
}
