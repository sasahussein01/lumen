import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_settings.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/prayer_times.dart';
import '../../data/reminders.dart';

/// Today's prayers as a quiet card on the home screen: the next one, how long
/// is left, and the rest of the day underneath. Tapping it opens the full day.
class PrayerCard extends StatefulWidget {
  const PrayerCard({super.key});

  @override
  State<PrayerCard> createState() => _PrayerCardState();
}

class _PrayerCardState extends State<PrayerCard> {
  Timer? _tick;

  List<Reminder> _today = <Reminder>[];

  @override
  void initState() {
    super.initState();
    PrayerTimes.instance.load().then((_) {
      if (mounted) setState(() {});
    });
    ReminderService.instance.pending().then((List<Reminder> list) {
      final DateTime now = PrayerTimes.instance.now;
      if (!mounted) return;
      setState(() {
        _today = list
            .where(
              (Reminder r) =>
                  r.when.year == now.year &&
                  r.when.month == now.month &&
                  r.when.day == now.day &&
                  r.when.isAfter(now),
            )
            .toList();
      });
    });
    // A minute is enough for a countdown that shows minutes.
    _tick = Timer.periodic(const Duration(minutes: 1), (Timer _) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final List<PrayerTime> today = PrayerTimes.instance.today;
    if (today.isEmpty) return const SizedBox.shrink();
    final PrayerTime? next = PrayerTimes.instance.next;

    return GestureDetector(
      onTap: () => PrayerSheet.show(context),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: dark ? Palette.surface : Palette.surfaceLight,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: dark ? Palette.stroke : const Color(0x11000000),
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(Icons.mosque_rounded, size: 19, color: accent),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    next == null ? l.prayerDoneToday : l.prayerNext(next.label),
                    style: appText(
                      size: 14,
                      weight: FontWeight.w600,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    <String>[
                      if (next != null)
                        '${PrayerTimes.clock(next.at)} · '
                            '${PrayerTimes.instance.untilText(next.at)}',
                      if (_today.isNotEmpty)
                        l.prayerRemindersToday(_today.length),
                    ].join(' · '),
                    style: appText(size: 12, color: dim),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, size: 18, color: dim),
          ],
        ),
      ),
    );
  }
}

/// The whole day, in order, with the one that is coming marked.
class PrayerSheet extends StatelessWidget {
  const PrayerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) => const PrayerSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color ink = dark ? Palette.text : Palette.textLight;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final Color accent = accentColorOf(AccentChoice.sand, dark: dark);
    final List<PrayerTime> today = PrayerTimes.instance.today;
    final PrayerTime? next = PrayerTimes.instance.next;

    return Material(
      type: MaterialType.transparency,
      child: Container(
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF171614) : const Color(0xFFF7F6F2),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: dim.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l.prayerTitle,
                  textAlign: TextAlign.center,
                  style: appText(size: 16, weight: FontWeight.w700, color: ink),
                ),
                const SizedBox(height: 14),
                for (final PrayerTime p in today)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: p == next
                            ? accent.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: p == next
                              ? accent.withValues(alpha: 0.4)
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              p.label,
                              style: appText(
                                size: 15,
                                weight: p == next
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: p == next ? accent : ink,
                              ),
                            ),
                          ),
                          Text(
                            PrayerTimes.clock(p.at),
                            style: appText(
                              size: 13.5,
                              color: p == next ? accent : dim,
                            ),
                          ),
                        ],
                      ),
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
