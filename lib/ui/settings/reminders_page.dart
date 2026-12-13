import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../data/reminders.dart';
import '../../state/app_state.dart';

/// The reminders he has set, in the order they will fire, with a way to cancel
/// one. Nothing here needs a network: it is the same list the notification
/// scheduler is holding.
class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key, required this.state});

  final AppState state;

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  late Future<List<Reminder>> _future;

  @override
  void initState() {
    super.initState();
    _future = ReminderService.instance.pending();
    // This is the page where reminders matter, so it is where the two grants
    // are asked for, and where the truth about timing is shown.
    unawaited(
      ReminderService.instance.askPermissions().then((bool _) {
        if (mounted) setState(() {});
      }),
    );
  }

  void _reload() {
    setState(() {
      _future = ReminderService.instance.pending();
    });
  }

  Future<void> _cancel(Reminder reminder) async {
    final L10n l = L10nScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await ReminderService.instance.cancel(reminder.id);
    } catch (e) {
      debugPrint('cancel reminder failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(l.reminderCancelFailed)));
      return;
    }
    await widget.state.refreshReminders();
    _reload();
    if (!mounted) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l.reminderCancelled),
        action: SnackBarAction(
          label: l.undo,
          onPressed: () async {
            if (!reminder.when.isAfter(DateTime.now())) {
              messenger.showSnackBar(
                SnackBar(content: Text(l.reminderUndoMissed)),
              );
              return;
            }
            try {
              await ReminderService.instance.schedule(
                title: reminder.title,
                body: reminder.body,
                when: reminder.when,
                eventAt: reminder.eventAt,
                followUps: widget.state.settings.reminderFollowUps,
              );
              await widget.state.refreshReminders();
              if (mounted) _reload();
              messenger.showSnackBar(
                SnackBar(content: Text(l.reminderRestored)),
              );
            } catch (e) {
              debugPrint('restore reminder failed: $e');
              messenger.showSnackBar(
                SnackBar(content: Text(l.reminderUndoMissed)),
              );
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final L10n l = L10nScope.of(context);
    final AppColors c = context.c;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: Text(l.reminders)),
      body: FutureBuilder<List<Reminder>>(
        future: _future,
        builder:
            (BuildContext context, AsyncSnapshot<List<Reminder>> snapshot) {
              final List<Reminder> items = snapshot.data ?? const <Reminder>[];
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              if (items.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Icon(
                        Icons.notifications_none_rounded,
                        size: 34,
                        color: c.textFaint,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        l.remindersEmpty,
                        style: appText(
                          size: 16,
                          weight: FontWeight.w600,
                          color: c.text,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l.remindersNote,
                        style: appText(
                          size: 13.5,
                          color: c.textDim,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
                itemCount: items.length + 2,
                separatorBuilder: (BuildContext context, int i) =>
                    const SizedBox(height: 10),
                itemBuilder: (BuildContext context, int index) {
                  if (index == items.length) {
                    // The follow-up switch sits under the list, so the fact
                    // that a reminder chases him is something he can see and
                    // turn off rather than a hidden behaviour.
                    return Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
                      decoration: BoxDecoration(
                        color: c.surface1,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  l.reminderFollowUps,
                                  style: appText(
                                    size: 14.5,
                                    weight: FontWeight.w600,
                                    color: c.text,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l.reminderFollowUpsNote,
                                  style: appText(
                                    size: 12,
                                    color: c.textDim,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: widget.state.settings.reminderFollowUps,
                            activeThumbColor:
                                Theme.of(context).brightness == Brightness.dark
                                ? const Color(0xFF17150F)
                                : Colors.white,
                            activeTrackColor: c.accent,
                            inactiveThumbColor: c.surface1,
                            inactiveTrackColor: c.surface3,
                            onChanged: (bool v) async {
                              await widget.state.updateSettings(
                                widget.state.settings.copyWith(
                                  reminderFollowUps: v,
                                ),
                              );
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                    );
                  }
                  if (index == items.length + 1) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4, right: 4),
                      child: Text(
                        l.remindersNote,
                        style: appText(
                          size: 12.5,
                          color: c.textFaint,
                          height: 1.6,
                        ),
                      ),
                    );
                  }
                  final Reminder r = items[index];
                  return Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                    decoration: BoxDecoration(
                      color: c.surface1,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(Icons.alarm_rounded, size: 20, color: c.accent),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                r.body,
                                style: appText(
                                  size: 15.5,
                                  weight: FontWeight.w600,
                                  color: c.text,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                ReminderService.describe(
                                  r.when,
                                  arabic: l.arabic,
                                ),
                                style: appText(size: 12.5, color: c.textDim),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => _cancel(r),
                          child: Text(
                            l.reminderCancel,
                            style: appText(
                              size: 13,
                              weight: FontWeight.w600,
                              color: c.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
      ),
    );
  }
}
