import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// PIN d'un profil, tel qu'il est stocké : sel aléatoire + empreinte
/// PBKDF2-HMAC-SHA256. Le PIN lui-même n'est jamais enregistré.
class PinHash {
  const PinHash({
    required this.salt,
    required this.hash,
    required this.iterations,
  });

  /// Sel aléatoire (base64, 16 octets).
  final String salt;

  /// Empreinte dérivée (base64, 32 octets).
  final String hash;
  final int iterations;

  static const String algorithm = 'pbkdf2-sha256';

  Map<String, dynamic> toJson() => {
    'alg': algorithm,
    'iter': iterations,
    'salt': salt,
    'hash': hash,
  };

  /// Lecture stricte : null si le format est inconnu ou incohérent.
  static PinHash? fromJson(Object? raw) {
    if (raw is! Map || raw['alg'] != algorithm) return null;
    final iter = raw['iter'];
    final salt = raw['salt'];
    final hash = raw['hash'];
    if (iter is! int || iter < 1 || iter > 10000000) return null;
    if (salt is! String || hash is! String) return null;
    try {
      if (base64Decode(salt).length < 8 || base64Decode(hash).length != 32) {
        return null;
      }
    } catch (_) {
      return null;
    }
    return PinHash(salt: salt, hash: hash, iterations: iter);
  }
}

abstract final class PinHasher {
  /// Coût par défaut : assez lent pour freiner une attaque hors ligne, assez
  /// rapide pour rester instantané à la saisie (même sur le Web).
  static const int defaultIterations = 20000;

  static final _pinRe = RegExp(r'^\d{4}$');

  static bool isValidPin(String pin) => _pinRe.hasMatch(pin);

  /// Crée l'empreinte salée d'un PIN à 4 chiffres.
  static PinHash hash(
    String pin, {
    int iterations = defaultIterations,
    Random? random,
  }) {
    if (!isValidPin(pin)) {
      throw ArgumentError('Le PIN doit comporter exactement 4 chiffres.');
    }
    final rng = random ?? Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => rng.nextInt(256)),
    );
    final dk = pbkdf2(utf8.encode(pin), salt, iterations, 32);
    return PinHash(
      salt: base64Encode(salt),
      hash: base64Encode(dk),
      iterations: iterations,
    );
  }

  /// Vérifie un PIN saisi (comparaison en temps constant).
  static bool verify(String pin, PinHash stored) {
    if (!isValidPin(pin)) return false;
    final dk = pbkdf2(
      utf8.encode(pin),
      base64Decode(stored.salt),
      stored.iterations,
      32,
    );
    return constantTimeEquals(dk, base64Decode(stored.hash));
  }

  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// PBKDF2 (RFC 8018) avec HMAC-SHA256.
  static Uint8List pbkdf2(
    List<int> password,
    List<int> salt,
    int iterations,
    int length,
  ) {
    final hmac = Hmac(sha256, password);
    final out = BytesBuilder();
    var block = 1;
    while (out.length < length) {
      final b = [
        ...salt,
        (block >> 24) & 0xff,
        (block >> 16) & 0xff,
        (block >> 8) & 0xff,
        block & 0xff,
      ];
      var u = hmac.convert(b).bytes;
      final t = List<int>.from(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      out.add(t);
      block++;
    }
    return Uint8List.fromList(out.toBytes().sublist(0, length));
  }
}
