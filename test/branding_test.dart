import 'dart:convert';
import 'dart:io';

import 'package:calisthenics_app/core/theme/app_theme.dart';
import 'package:calisthenics_app/core/widgets/brand.dart';
import 'package:calisthenics_app/features/profile/domain/profile.dart';
import 'package:calisthenics_app/features/profile/presentation/onboarding_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('manifest et index.html : aucune icône manquante', () {
    // Casse exacte : le serveur de production est sensible à la casse.
    final files = {
      for (final e in Directory('web').listSync(recursive: true))
        e.path.replaceAll(r'\', '/').replaceFirst('web/', ''),
    };
    final manifest =
        jsonDecode(File('web/manifest.json').readAsStringSync())
            as Map<String, dynamic>;
    final refs = <String>[
      for (final i in manifest['icons'] as List) i['src'] as String,
      for (final s in manifest['shortcuts'] as List)
        for (final i in s['icons'] as List) i['src'] as String,
      for (final m in RegExp(
        r'href="([^"$]+\.(?:png|json))"',
      ).allMatches(File('web/index.html').readAsStringSync()))
        m.group(1)!,
    ];
    expect(refs, contains('favicon.png'));
    expect(refs, contains('apple-touch-icon.png'));
    for (final r in refs) {
      expect(files, contains(r));
    }
  });

  for (final size in const [Size(375, 812), Size(1280, 900)]) {
    testWidgets('Onboarding explicite à ${size.width.toInt()} px', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const OnboardingScreen(canCancel: true),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(BrandMark), findsOneWidget);
      expect(find.text('BIENVENUE SUR CALESTRACKER'), findsOneWidget);
      for (final l in Level.values) {
        expect(find.text(l.title), findsOneWidget);
        expect(find.text(l.hint), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
