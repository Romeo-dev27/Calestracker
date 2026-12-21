import 'package:flutter/material.dart';

import '../../../core/security/pin_hasher.dart';

/// Niveau déclaré : sert à dimensionner le programme initial.
enum Level {
  beginner('Débutant', 'Je construis mes bases', 0.3),
  intermediate('Intermédiaire', 'Je m\'entraîne régulièrement', 0.6),
  advanced('Avancé', 'Gros volume, figures en vue', 1.0);

  const Level(this.label, this.hint, this.scale);
  final String label;
  final String hint;

  /// Part du volume de référence (programme 2027 complet = 1.0).
  final double scale;

  static Level parse(String? raw) =>
      Level.values.where((l) => l.name == raw).firstOrNull ??
      Level.intermediate;
}

/// Objectif principal : la figure mise en avant.
enum Goal {
  pull('pull', 'Muscle-up / 1-Arm Pull-up', 'Tirage'),
  handstand('handstand', '1-Arm Handstand / HSPU', 'Poussée'),
  frontLever('front-lever', 'Front Lever', 'Gainage'),
  balanced('', 'Équilibré', 'Tout');

  const Goal(this.skillId, this.label, this.badge);

  /// Id du Skill du programme visé ('' = aucun en particulier).
  final String skillId;
  final String label;
  final String badge;

  static Goal parse(String? raw) =>
      Goal.values.where((g) => g.skillId == raw).firstOrNull ?? Goal.balanced;
}

/// Couleurs proposées pour l'avatar.
const List<Color> kAvatarColors = [
  Color(0xFFFF5A2B), // ember
  Color(0xFF6BB8FF), // ice
  Color(0xFFB79CFF), // lavender
  Color(0xFFC5E84B), // volt
  Color(0xFFFFC247), // amber
  Color(0xFFFF8FB1), // rose
];

@immutable
class Profile {
  const Profile({
    required this.id,
    required this.name,
    this.level = Level.advanced,
    this.goal = Goal.pull,
    this.colorIndex = 0,
    required this.createdAt,
    this.pin,
  });

  final String id;
  final String name;
  final Level level;
  final Goal goal;
  final int colorIndex;
  final DateTime createdAt;

  /// PIN optionnel (empreinte salée uniquement, jamais le PIN en clair).
  final PinHash? pin;

  bool get isLocked => pin != null;

  Color get color => kAvatarColors[colorIndex % kAvatarColors.length];

  String get initial =>
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();

  Profile copyWith({String? name, Level? level, Goal? goal, int? colorIndex}) =>
      Profile(
        id: id,
        name: name ?? this.name,
        level: level ?? this.level,
        goal: goal ?? this.goal,
        colorIndex: colorIndex ?? this.colorIndex,
        createdAt: createdAt,
        pin: pin,
      );

  /// Définit (ou retire, avec null) le PIN du profil.
  Profile withPin(PinHash? value) => Profile(
    id: id,
    name: name,
    level: level,
    goal: goal,
    colorIndex: colorIndex,
    createdAt: createdAt,
    pin: value,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'level': level.name,
    'goal': goal.skillId,
    'color': colorIndex,
    'createdAt': createdAt.toIso8601String(),
    if (pin != null) 'pin': pin!.toJson(),
  };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    id: j['id'] as String,
    name: (j['name'] as String?)?.trim().isNotEmpty == true
        ? j['name'] as String
        : 'Sans nom',
    level: Level.parse(j['level'] as String?),
    goal: Goal.parse(j['goal'] as String?),
    colorIndex: (j['color'] as num?)?.toInt() ?? 0,
    createdAt:
        DateTime.tryParse(j['createdAt'] as String? ?? '') ?? DateTime(2027),
    // Absent des profils existants : aucun PIN, rien ne change.
    pin: PinHash.fromJson(j['pin']),
  );
}
