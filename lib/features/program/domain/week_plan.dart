/// Un jour du split.
class SplitDay {
  const SplitDay(
    this.title,
    this.exerciseIds, {
    this.restHint,
    this.rest = false,
  });

  final String title;

  /// Exercices du jour, dans l'ordre. Conservés même quand le jour est en
  /// repos : rebasculer le jour en entraînement les restitue.
  final List<String> exerciseIds;
  final String? restHint;

  /// Repos actif : aucun exercice demandé ce jour-là.
  final bool rest;

  bool get isRest => rest;

  SplitDay copyWith({
    String? title,
    List<String>? exerciseIds,
    bool? rest,
    String? restHint,
  }) => SplitDay(
    title ?? this.title,
    exerciseIds ?? this.exerciseIds,
    restHint: restHint ?? this.restHint,
    rest: rest ?? this.rest,
  );

  Map<String, dynamic> toJson() => {
    'title': title,
    'ids': exerciseIds,
    'rest': rest,
    if (restHint != null) 'hint': restHint,
  };

  /// null si [raw] n'est pas un jour lisible (le jour par défaut le remplace).
  static SplitDay? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final title = raw['title'];
    final ids = raw['ids'];
    if (title is! String || ids is! List) return null;
    final list = [
      for (final id in ids)
        if (id is String && id.isNotEmpty) id,
    ];
    final hint = raw['hint'];
    return SplitDay(
      title.trim().isEmpty ? 'Jour' : title,
      list,
      restHint: hint is String ? hint : null,
      rest: raw['rest'] is bool ? raw['rest'] as bool : list.isEmpty,
    );
  }
}

/// Split d'une semaine complète (clé = `DateTime.weekday`, 1 = lundi).
class WeekPlan {
  const WeekPlan(this.days);

  final Map<int, SplitDay> days;

  SplitDay dayOf(int weekday) =>
      days[weekday] ?? WeekPlan.defaults.days[weekday]!;

  WeekPlan withDay(int weekday, SplitDay day) =>
      WeekPlan({for (var d = 1; d <= 7; d++) d: d == weekday ? day : dayOf(d)});

  Map<String, dynamic> toJson() => {
    for (var d = 1; d <= 7; d++) '$d': dayOf(d).toJson(),
  };

  /// Jours illisibles ou absents : ceux du split par défaut.
  static WeekPlan? tryParse(Object? raw) {
    if (raw is! Map) return null;
    return WeekPlan({
      for (var d = 1; d <= 7; d++)
        d: SplitDay.tryParse(raw['$d']) ?? defaults.days[d]!,
    });
  }

  /// Split 5 jours par défaut.
  static const defaults = WeekPlan({
    DateTime.monday: SplitDay('Pull + Core', [
      'pullups',
      'neg-1arm-pullups',
      'chinups',
      'leg-raises',
    ]),
    DateTime.tuesday: SplitDay('Push + Skills', [
      'hspu',
      'no-wall-negatives',
      'dips',
      'pushups',
      'archer-push-ups',
    ]),
    DateTime.wednesday: SplitDay('Front Lever + Core', [
      'fl-raises',
      'fl-negatives',
      'hollow-body',
    ]),
    DateTime.thursday: SplitDay('Pull Volume', [
      'chinups',
      'pullups',
      'leg-raises',
    ]),
    DateTime.friday: SplitDay('Push Volume + Weekly Review', [
      'dips',
      'pushups',
      'diamond-push-ups',
      'hspu',
    ]),
    DateTime.saturday: SplitDay(
      'Repos actif',
      [],
      restHint: 'Mobilité, marche, et si l\'envie est là : tenues de skills.',
      rest: true,
    ),
    DateTime.sunday: SplitDay(
      'Repos actif',
      [],
      restHint: 'Récupération. Tenues de skills facultatives, sans pression.',
      rest: true,
    ),
  });
}
