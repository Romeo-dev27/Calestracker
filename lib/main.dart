import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app.dart';
import 'core/storage/storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Inter est embarquée (dossier google_fonts/) : aucune requête réseau.
  GoogleFonts.config.allowRuntimeFetching = false;
  await initStorage();
  runApp(const ProviderScope(child: CalisthenicsApp()));
}
