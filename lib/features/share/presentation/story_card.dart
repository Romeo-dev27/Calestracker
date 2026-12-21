import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/share_card_data.dart';

/// Taille logique de la carte (9:16). Exportée à pixelRatio 3 = 1080 × 1920.
const Size kStoryLogicalSize = Size(360, 640);
const double kStoryPixelRatio = 3;

/// Carte récapitulative au format story Instagram.
class StoryCard extends StatelessWidget {
  const StoryCard({super.key, required this.data});

  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme;
    // Avec badges : espacements resserrés, la carte garde son format exact.
    final compact = data.badges.isNotEmpty;
    return MediaQuery(
      // La carte doit être identique quel que soit le réglage de taille de texte.
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SizedBox.fromSize(
        size: kStoryLogicalSize,
        child: DecoratedBox(
          decoration: const BoxDecoration(color: AppColors.background),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 40, 28, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.flame,
                      size: 16,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'CALESTRACKER · 2027',
                      style: base.labelSmall?.copyWith(
                        color: AppColors.textMuted,
                        letterSpacing: 1.6,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 14 : 22),
                Text(
                  data.title,
                  style: base.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 26,
                  ),
                ),
                Text(
                  data.subtitle,
                  style: base.bodyMedium?.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 14,
                  ),
                ),
                SizedBox(height: compact ? 14 : 22),
                Text(
                  data.bigValue,
                  key: const Key('story-big-value'),
                  style: base.displayMedium?.copyWith(
                    fontSize: 64,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accent,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  data.bigLabel,
                  style: base.bodyMedium?.copyWith(
                    color: AppColors.textMuted,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    for (var i = 0; i < data.stats.length; i++) ...[
                      Expanded(child: _Stat(data.stats[i])),
                      if (i != data.stats.length - 1) const SizedBox(width: 8),
                    ],
                  ],
                ),
                if (data.badges.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _Badges(data.badges),
                ],
                SizedBox(height: compact ? 14 : 20),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [for (final r in data.rows) _Row(r)],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Badge vedette (premier) puis derniers badges débloqués.
class _Badges extends StatelessWidget {
  const _Badges(this.titles);
  final List<String> titles;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('story-badges'),
      children: [
        for (var i = 0; i < titles.length; i++) ...[
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: i == 0
                    ? AppColors.accent.withValues(alpha: 0.14)
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: i == 0
                      ? AppColors.accent.withValues(alpha: 0.5)
                      : AppColors.border,
                  width: 0.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.award,
                    size: 11,
                    color: i == 0 ? AppColors.accent : AppColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      titles[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: i == 0
                            ? AppColors.textPrimary
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (i != titles.length - 1) const SizedBox(width: 6),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.stat);
  final ShareStat stat;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border, width: 0.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Column(
          children: [
            Text(
              stat.value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              stat.label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.row);
  final ShareRow row;

  @override
  Widget build(BuildContext context) {
    final done = row.ratio >= 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              '${row.value} / ${row.target}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: done ? AppColors.accent : AppColors.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: row.ratio,
            minHeight: 5,
            backgroundColor: AppColors.surfaceHigh,
            color: done ? AppColors.accent : AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

/// Capture le RepaintBoundary en PNG 1080 × 1920.
Future<Uint8List> captureStoryPng(GlobalKey boundaryKey) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: kStoryPixelRatio);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
