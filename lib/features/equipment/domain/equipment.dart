import 'package:flutter/foundation.dart';

import '../../../core/security/sanitize.dart';

/// Groupe d'affichage d'un équipement.
enum GearGroup {
  essential('Indispensables'),
  accessory('Accessoires'),
  furniture('Mobilier de dépannage');

  const GearGroup(this.label);
  final String label;
}

/// Un équipement que l'on peut cocher. L'[id] est stable (stocké en JSON).
enum Gear {
  pullupBar('pullup_bar', 'Barre de traction', GearGroup.essential),
  dipBars('dip_bars', 'Barres à dips', GearGroup.essential),
  rings('rings', 'Anneaux', GearGroup.essential),
  floorOnly('floor_only', 'Sol uniquement', GearGroup.essential),
  bands('bands', 'Élastiques', GearGroup.accessory),
  weights('weights', 'Haltères', GearGroup.accessory),
  weightedVest(
    'weighted_vest',
    'Gilet / ceinture de lest',
    GearGroup.accessory,
  ),
  parallettes('parallettes', 'Parallettes', GearGroup.accessory),
  twoChairs('two_chairs', '2 chaises solides', GearGroup.furniture),
  sturdyTable('sturdy_table', 'Table robuste', GearGroup.furniture),
  clearWall('clear_wall', 'Mur dégagé', GearGroup.furniture);

  const Gear(this.id, this.label, this.group);
  final String id;
  final String label;
  final GearGroup group;

  static Gear? byId(Object? id) =>
      Gear.values.where((g) => g.id == id).firstOrNull;
}

/// Résistance des élastiques.
enum BandLevel {
  light('light', 'Léger'),
  medium('medium', 'Moyen'),
  strong('strong', 'Fort');

  const BandLevel(this.id, this.label);
  final String id;
  final String label;

  static BandLevel parse(Object? id) =>
      BandLevel.values.where((b) => b.id == id).firstOrNull ?? BandLevel.medium;
}

/// Un jeu de matériel (« Maison » ou « Parc »).
@immutable
class GearSetup {
  const GearSetup({this.gear = const {}, this.bandLevel = BandLevel.medium});

  final Set<Gear> gear;
  final BandLevel bandLevel;

  /// Tout le matériel : état des profils créés avant cette fonctionnalité
  /// (aucun exercice ne disparaît par surprise).
  static const all = GearSetup(gear: {...Gear.values});

  /// Réglage de départ « Maison » d'un nouveau profil.
  static const homeDefault = GearSetup(
    gear: {Gear.pullupBar, Gear.dipBars, Gear.floorOnly, Gear.clearWall},
  );

  /// Réglage de départ « Parc » : barres fixes, pas de mur ni de mobilier.
  static const parkDefault = GearSetup(
    gear: {Gear.pullupBar, Gear.dipBars, Gear.floorOnly},
  );

  bool has(Gear g) => gear.contains(g);
  bool hasAny(Iterable<Gear> gs) => gs.any(gear.contains);

  GearSetup toggle(Gear g) => GearSetup(
    gear: gear.contains(g) ? ({...gear}..remove(g)) : {...gear, g},
    bandLevel: bandLevel,
  );

  GearSetup withBandLevel(BandLevel l) => GearSetup(gear: gear, bandLevel: l);

  Map<String, dynamic> toJson() => {
    // Ordre stable : les sauvegardes restent comparables.
    'gear': [
      for (final g in Gear.values)
        if (gear.contains(g)) g.id,
    ],
    'band': bandLevel.id,
  };

  /// Lecture tolérante : identifiants inconnus ignorés, jamais d'exception.
  factory GearSetup.fromJson(Object? raw) {
    if (raw is! Map) return const GearSetup();
    final list = raw['gear'];
    return GearSetup(
      gear: {
        if (list is List)
          for (final id in list.take(Gear.values.length * 2)) ?Gear.byId(id),
      },
      bandLevel: BandLevel.parse(raw['band']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GearSetup &&
      setEquals(other.gear, gear) &&
      other.bandLevel == bandLevel;

  @override
  int get hashCode => Object.hash(Object.hashAllUnordered(gear), bandLevel);
}

/// Identifiants des deux configurations.
abstract final class SetupId {
  static const home = 'home';
  static const park = 'park';
  static const all = [home, park];

  static String label(String id) => id == park ? 'Parc' : 'Maison';
}

/// Configuration matériel d'un profil : deux jeux (Maison / Parc), celui qui
/// est actif, et les variantes choisies à la main (exercice -> variante).
@immutable
class EquipmentConfig {
  const EquipmentConfig({
    required this.home,
    required this.park,
    this.active = SetupId.home,
    this.choices = const {},
  });

  final GearSetup home;
  final GearSetup park;
  final String active;

  /// Variante choisie par l'utilisateur pour un exercice (ou une étape).
  /// Seul l'identifiant de variante est stocké : la progression, elle,
  /// reste toujours rattachée à l'identifiant d'origine.
  final Map<String, String> choices;

  /// Profil existant (rien d'enregistré) : tout le matériel, rien ne change.
  static const legacy = EquipmentConfig(
    home: GearSetup.all,
    park: GearSetup.all,
  );

  /// Départ d'un nouveau profil.
  static const initial = EquipmentConfig(
    home: GearSetup.homeDefault,
    park: GearSetup.parkDefault,
  );

  GearSetup get activeSetup => active == SetupId.park ? park : home;

  GearSetup setup(String id) => id == SetupId.park ? park : home;

  EquipmentConfig copyWith({
    GearSetup? home,
    GearSetup? park,
    String? active,
    Map<String, String>? choices,
  }) => EquipmentConfig(
    home: home ?? this.home,
    park: park ?? this.park,
    active: active ?? this.active,
    choices: choices ?? this.choices,
  );

  /// Remplace le jeu [id] (« home » ou « park »).
  EquipmentConfig withSetup(String id, GearSetup s) =>
      id == SetupId.park ? copyWith(park: s) : copyWith(home: s);

  /// Mémorise (ou oublie, avec null) la variante choisie pour [key].
  EquipmentConfig withChoice(String key, String? variantId) {
    final next = {...choices};
    if (variantId == null) {
      next.remove(key);
    } else {
      next[key] = variantId;
    }
    return copyWith(choices: next);
  }

  static const int _maxChoices = 200;
  static final _idRe = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  Map<String, dynamic> toJson() => {
    'v': 1,
    'active': active,
    'setups': {SetupId.home: home.toJson(), SetupId.park: park.toJson()},
    if (choices.isNotEmpty) 'choices': choices,
  };

  /// Lecture tolérante d'une donnée stockée ou importée. Retourne null si
  /// [raw] n'est pas une configuration (le profil garde alors son état actuel).
  static EquipmentConfig? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final setups = raw['setups'];
    if (setups is! Map) return null;
    final choicesRaw = raw['choices'];
    final choices = <String, String>{};
    if (choicesRaw is Map) {
      for (final e in choicesRaw.entries) {
        final k = e.key, v = e.value;
        if (k is String &&
            v is String &&
            _idRe.hasMatch(k) &&
            _idRe.hasMatch(v) &&
            choices.length < _maxChoices) {
          choices[sanitizeText(k, maxLength: 64)] = sanitizeText(
            v,
            maxLength: 64,
          );
        }
      }
    }
    return EquipmentConfig(
      home: GearSetup.fromJson(setups[SetupId.home]),
      park: GearSetup.fromJson(setups[SetupId.park]),
      active: raw['active'] == SetupId.park ? SetupId.park : SetupId.home,
      choices: choices,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EquipmentConfig &&
      other.home == home &&
      other.park == park &&
      other.active == active &&
      mapEquals(other.choices, choices);

  @override
  int get hashCode => Object.hash(home, park, active, choices.length);
}
