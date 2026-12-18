/// Clé de jour stable "YYYY-MM-DD" (heure locale), utilisée pour le stockage.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
