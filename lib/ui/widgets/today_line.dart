import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/reminders.dart';
import '../../data/weather.dart';

/// One quiet line under the greeting: the sky over Cairo and how many
/// reminders are still coming today. Nothing here invents a value: with no
/// network and no reminders it renders nothing at all.
class TodayLine extends StatefulWidget {
  const TodayLine({super.key});

  @override
  State<TodayLine> createState() => _TodayLineState();
}

class _TodayLineState extends State<TodayLine> {
  int _left = 0;

  @override
  void initState() {
    super.initState();
    Weather.instance.load().then((_) {
      if (mounted) setState(() {});
    });
    ReminderService.instance.pending().then((List<Reminder> list) {
      final DateTime now = DateTime.now();
      final int left = list
          .where(
            (Reminder r) =>
                r.when.year == now.year &&
                r.when.month == now.month &&
                r.when.day == now.day &&
                r.when.isAfter(now),
          )
          .length;
      if (mounted) setState(() => _left = left);
    });
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color dim = dark ? Palette.textDim : Palette.textDimLight;
    final List<String> parts = <String>[
      if (Weather.instance.line != null) Weather.instance.line!,
      if (_left > 0) l.todayReminders(_left),
    ];
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        parts.join(' · '),
        textAlign: TextAlign.center,
        style: appText(size: 12, color: dim, height: 1.3),
      ),
    );
  }
}
