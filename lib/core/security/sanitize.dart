/// Hygiène des textes saisis ou importés. Flutter dessine le texte lui-même
/// (aucune injection HTML possible), mais on retire quand même tout caractère
/// invisible ou trompeur et on borne la longueur.
library;

/// Caractères de contrôle et de réordonnancement bidirectionnel (texte
/// trompeur) : retirés de tout texte importé.
final _unsafeChars = RegExp(
  '[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F\u200B-\u200F\u202A-\u202E\u2066-\u2069\uFEFF]',
);

/// Nettoie un texte libre : caractères invisibles / de contrôle retirés,
/// espaces normalisés, longueur bornée.
String sanitizeText(String input, {int maxLength = 240}) {
  var s = input
      .replaceAll(_unsafeChars, '')
      .replaceAll(RegExp(r'[\r\n\t]+'), ' ')
      .replaceAll(RegExp(r' {2,}'), ' ')
      .trim();
  if (s.runes.length > maxLength) {
    s = String.fromCharCodes(s.runes.take(maxLength)).trim();
  }
  return s;
}
