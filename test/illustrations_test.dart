import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:calisthenics_app/core/theme/app_theme.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/anatomy.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/form_illustration.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/pose_painter.dart';
import 'package:calisthenics_app/features/skills/widgets/form_illustrations/pose_spec.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  test(
    'les 34 postures sont définies (24 de base + 7 variantes matériel + 3 fondations)',
    () {
      expect(PoseId.values.length, 34);
      for (final id in PoseId.values) {
        expect(kPoses[id], isNotNull, reason: '$id');
      }
    },
  );

  group('géométrie anatomique', () {
    for (final id in PoseId.values) {
      test('$id : tête dégagée de tous les bras', () {
        final sk = Skeleton(kPoses[id]!);
        for (final seg in sk.armSegs) {
          final gap = seg.clearance(sk.head) - sk.headR;
          expect(
            gap,
            greaterThanOrEqualTo(0.2),
            reason: 'la tête chevauche un bras (écart $gap)',
          );
        }
      });

      test('$id : la tête ne touche pas les jambes', () {
        final sk = Skeleton(kPoses[id]!);
        for (final seg in [sk.thigh, sk.shin, sk.thigh2, sk.shin2]) {
          expect(seg.clearance(sk.head) - sk.headR, greaterThan(0));
        }
      });

      test('$id : aucune figure ne touche les bords de la carte', () {
        final l = PoseLayout(kPoses[id]!);
        const box = Rect.fromLTWH(0, 0, kBoxW, kBoxH);
        final safe = box.deflate(kBoxMargin);
        for (final r in [l.content, l.bodyBox]) {
          expect(r.left, greaterThanOrEqualTo(safe.left), reason: '$r');
          expect(r.top, greaterThanOrEqualTo(safe.top), reason: '$r');
          expect(r.right, lessThanOrEqualTo(safe.right), reason: '$r');
          expect(r.bottom, lessThanOrEqualTo(safe.bottom), reason: '$r');
        }
        expect(l.scale, greaterThan(0.5)); // jamais écrasée
      });

      test('$id : proportions identiques (segments de longueur fixe)', () {
        final sk = Skeleton(kPoses[id]!);
        expect((sk.hip - sk.shoulder).distance, closeTo(kTorsoLen, 1e-6));
        expect((sk.elbow - sk.shoulder).distance, closeTo(kUpperArm, 1e-6));
        expect((sk.wrist - sk.elbow).distance, closeTo(kForearm, 1e-6));
        expect((sk.knee - sk.hip).distance, closeTo(kThigh, 1e-6));
        expect((sk.ankle - sk.knee).distance, closeTo(kShin, 1e-6));
      });
    }
  });

  group('contrastes (palette active)', () {
    for (final p in [AppPalette.light, AppPalette.dark]) {
      test(p.isDark ? 'sombre' : 'clair', () {
        final card = p.surfaceHigh.withValues(alpha: p.isDark ? 0.55 : 0.7);
        final backdrop = Color.alphaBlend(card, p.surface);
        expect(
          _contrast(p.text, backdrop),
          greaterThanOrEqualTo(7),
          reason: 'corps',
        );
        expect(
          _contrast(p.muted, backdrop),
          greaterThanOrEqualTo(3.5),
          reason: 'décor',
        );
        expect(
          _contrast(p.accent, backdrop),
          greaterThanOrEqualTo(3),
          reason: 'repères',
        );
        expect(
          _contrast(p.danger, backdrop),
          greaterThanOrEqualTo(3),
          reason: 'erreur',
        );
        final back = Color.lerp(p.text, backdrop, 0.58)!;
        expect(
          _contrast(back, backdrop),
          greaterThanOrEqualTo(2),
          reason: 'plan arrière',
        );
      });
    }
  });

  group('rendu widget', () {
    for (final mode in [Brightness.light, Brightness.dark]) {
      for (final width in [320.0, 375.0, 768.0, 1280.0]) {
        testWidgets(
          'Toutes les postures sans exception ni overflow ($mode, ${width.toInt()}px)',
          (tester) async {
            tester.view.physicalSize = Size(width, 6000);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(
              MaterialApp(
                theme: mode == Brightness.dark
                    ? AppTheme.dark()
                    : AppTheme.light(),
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final id in PoseId.values) ...[
                          FormIllustration(pose: id),
                          FormIllustration(pose: id, height: 130),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            );
            expect(tester.takeException(), isNull);
            expect(
              find.byType(FormIllustration),
              findsNWidgets(PoseId.values.length * 2),
            );
          },
        );
      }
    }

    testWidgets('le dessin ne déborde pas du canvas (enregistrement)', (
      tester,
    ) async {
      // Peint chaque posture sur un canvas enregistré, tailles étroite et large.
      for (final size in const [
        Size(280, 130),
        Size(600, 160),
        Size(900, 230),
      ]) {
        for (final id in PoseId.values) {
          final rec = ui.PictureRecorder();
          final canvas = Canvas(rec);
          PosePainter(
            spec: kPoses[id]!,
            body: Colors.white,
            scene: Colors.grey,
            cue: Colors.orange,
            danger: Colors.red,
            backdrop: Colors.black,
          ).paint(canvas, size);
          rec.endRecording().dispose();
        }
      }
    });
  });
}
