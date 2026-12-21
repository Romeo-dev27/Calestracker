import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/date_utils.dart';
import '../../../core/utils/file_saver.dart';
import '../../badges/presentation/badges_providers.dart';
import '../../stats/domain/stats.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../today/presentation/today_providers.dart';
import '../domain/share_card_data.dart';
import 'story_card.dart';

enum ShareKind { day, week }

class ShareScreen extends ConsumerStatefulWidget {
  const ShareScreen({super.key, this.initial = ShareKind.day});

  final ShareKind initial;

  @override
  ConsumerState<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends ConsumerState<ShareScreen> {
  final _boundaryKey = GlobalKey();
  late ShareKind _kind = widget.initial;
  bool _saving = false;
  bool _showBadges = true;

  ShareCardData _data() {
    final data = _baseData();
    final badges = ref.read(recentBadgeTitlesProvider);
    return _showBadges && badges.isNotEmpty ? data.withBadges(badges) : data;
  }

  ShareCardData _baseData() {
    final program = ref.read(programProvider);
    final now = clock.now();
    if (_kind == ShareKind.day) {
      return ShareCardData.day(
        log: ref.read(todayProvider),
        program: program,
        date: DateTime(now.year, now.month, now.day),
        streak: ref.read(streakProvider).current,
      );
    }
    return ShareCardData.week(
      summary: weeklySummary(ref.read(allDaysProvider), program, now, now),
      program: program,
    );
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final png = await captureStoryPng(_boundaryKey);
      final name =
          'calestracker-${_kind == ShareKind.day ? 'jour' : 'semaine'}-${dayKey(clock.now())}.png';
      final saved = await saveBytes(
        fileName: name,
        bytes: png,
        extension: 'png',
        dialogTitle: 'Enregistrer la carte',
      );
      if (saved) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Carte enregistrée (1080 × 1920).')),
        );
      }
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Enregistrement impossible : $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Reconstruit quand les données changent (jour en cours, programme).
    ref.watch(todayProvider);
    final hasBadges = ref.watch(recentBadgeTitlesProvider).isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Partager')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SegmentedButton<ShareKind>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: ShareKind.day, label: Text('Jour')),
                  ButtonSegment(value: ShareKind.week, label: Text('Semaine')),
                ],
                selected: {_kind},
                onSelectionChanged: (v) => setState(() => _kind = v.first),
              ),
            ),
            if (hasBadges)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FilterChip(
                  key: const Key('story-badges-toggle'),
                  label: const Text('Afficher mes badges'),
                  selected: _showBadges,
                  onSelected: (v) => setState(() => _showBadges = v),
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  child: FittedBox(
                    child: RepaintBoundary(
                      key: _boundaryKey,
                      child: StoryCard(data: _data()),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const Key('save-card'),
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Création…' : 'Enregistrer en PNG'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
