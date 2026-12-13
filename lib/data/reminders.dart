import 'dart:convert';
import '../core/l10n.dart';
import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter/services.dart';
import 'sounds.dart';

/// One reminder the model set, kept here so it can be listed and cancelled
/// after the app restarts.
class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    required this.body,
    required this.when,
    this.eventAt,
  });

  final int id;
  final String title;
  final String body;

  /// Wall-clock time in [ReminderService.zoneName] when the notification fires.
  final DateTime when;

  /// What he has to be ready for, when the reminder was set with a lead time
  /// ("صحيني قبل الدرس"), so the card can say what it is waking him for.
  final DateTime? eventAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'body': body,
    'when': when.toIso8601String(),
    if (eventAt != null) 'eventAt': eventAt!.toIso8601String(),
  };

  static Reminder? fromJson(Map<String, dynamic> json) {
    final Object? id = json['id'];
    final Object? when = json['when'];
    if (id is! int || when is! String) return null;
    final DateTime? parsed = DateTime.tryParse(when);
    if (parsed == null) return null;
    final Object? event = json['eventAt'];
    return Reminder(
      id: id,
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      when: parsed,
      eventAt: event is String ? DateTime.tryParse(event) : null,
    );
  }
}

/// Schedules local notifications. Everything is on the device: no network, no
/// One adhan, ready to be scheduled: the prayer's name and the moment it is
/// called, in Cairo's own clock.
class PrayerAlarm {
  const PrayerAlarm({
    required this.label,
    required this.body,
    required this.at,
  });

  final String label;
  final String body;
  final DateTime at;
}

/// account, no key. The zone is pinned to Cairo because that is where he lives,
/// so "بكرة الصبح ٩" always means nine in the morning in Cairo whatever the
/// phone's own clock setting says.
///
/// A reminder is not one notification. It fires when he asked, and if he does
/// not come back to the app it follows up three more times on its own, at the
/// minutes in [followUpMinutes]: those are scheduled up front, so they still
/// arrive with the app closed, killed or never opened. Opening the app after
/// the reminder stops the rest.
class ReminderService {
  ReminderService._();

  static final ReminderService instance = ReminderService._();

  static const String zoneName = 'Africa/Cairo';
  static const String channelId = 'lumen_reminders';
  static const String channelName = 'تذكيرات Lumen';

  /// Every channel Lumen can post on, with the sound that belongs to it. The
  /// name is what he sees in Android's own notification settings, so it has to
  /// read like a sentence and not like an id.
  static const List<List<String>> channels = <List<String>>[
    <String>['lumen_reminders', 'تذكيرات · نغمة هادية', 'reminder_soft'],
    <String>['lumen_reminders_clear', 'تذكيرات · نغمة واضحة', 'reminder_clear'],
    <String>['lumen_adhan', 'الأذان', 'adhan_tone'],
    <String>['lumen_reply', 'الردود', 'reply_ready'],
    <String>['lumen_quiet', 'صامت', ''],
  ];

  /// The human name of a channel, for the notification's own header.
  static String labelFor(String channel) {
    for (final List<String> c in channels) {
      if (c[0] == channel) return c[1];
    }
    return channelName;
  }

  static const String _storeKey = 'lumen.reminders';

  /// How long after the reminder the follow-ups land. Chosen so the first one
  /// arrives while he is still meant to be awake, and the last one is a
  /// check-in rather than a nag.
  static const List<int> followUpMinutes = <int>[12, 30, 60];

  /// The words of the follow-ups, one per entry in [followUpMinutes].
  static const List<String> followUpBodies = <String>[
    'صحيت؟ أنا مستني أطمن عليك 🙏',
    'لسه في الوقت، بس قوم بقى عشان متتأخرش.',
    'أنا هنا لو محتاج حاجة، قولي وأنا أظبطلك.',
  ];

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;
  String? _error;

  /// Whether Android will let an alarm ring exactly on time. Exact-alarm
  /// access is a separate grant from notifications, and a fresh Android 14
  /// install does not have it, so this starts optimistic and is corrected by
  /// the platform the first time it answers.
  bool exactAllowed = true;

  /// Null when the service is usable; otherwise why it is not.
  String? get error => _error;
  bool get ready => _ready;

  /// A follow-up id is derived from its reminder so cancelling one cancels the
  /// whole chain without a second store.
  static int followUpId(int reminderId, int index) =>
      reminderId * 10 + index + 1;

  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation(zoneName));

      const AndroidInitializationSettings android =
          AndroidInitializationSettings('lumen_small_icon');
      await _plugin.initialize(
        settings: const InitializationSettings(android: android),
      );

      final AndroidFlutterLocalNotificationsPlugin? androidPlugin = _android;
      for (final List<String> c in channels) {
        final bool silent = c[2].isEmpty;
        await androidPlugin?.createNotificationChannel(
          AndroidNotificationChannel(
            c[0],
            c[1],
            description: 'من Lumen',
            importance: Importance.max,
            playSound: !silent,
            sound: silent ? null : RawResourceAndroidNotificationSound(c[2]),
            enableVibration: true,
            vibrationPattern: Int64List.fromList(<int>[0, 220, 120, 260]),
          ),
        );
      }
      _ready = true;
      await refreshExact();
    } catch (e) {
      _error = e.toString();
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Asks the platform whether exact alarms are allowed, and remembers it.
  Future<bool> refreshExact() async {
    try {
      final bool? ok = await _android?.canScheduleExactNotifications();
      if (ok != null) exactAllowed = ok;
    } catch (_) {
      // No answer means no reason to assume the worst: keep the last value.
    }
    return exactAllowed;
  }

  /// Asks for the two grants an alarm actually needs, in the right order:
  /// notifications first, then exact alarms. Returns whether alarms will be
  /// exact, so the screen can say so plainly when they will not.
  Future<bool> askPermissions() async {
    await init();
    try {
      await _android?.requestNotificationsPermission();
    } catch (_) {}
    try {
      final bool? exact = await _android?.canScheduleExactNotifications();
      if (exact == false) {
        await _android?.requestExactAlarmsPermission();
      }
    } catch (_) {}
    return refreshExact();
  }

  /// The current moment in Cairo, which is what the model is told.
  DateTime now() => tz.TZDateTime.now(tz.getLocation(zoneName));

  /// Schedules a reminder. [when] is a wall-clock time already expressed in
  /// Cairo's zone. Returns the stored reminder, or throws with a reason.
  Future<Reminder> schedule({
    required String title,
    required String body,
    required DateTime when,
    DateTime? eventAt,
    bool followUps = true,
  }) async {
    await init();
    if (!_ready) {
      throw StateError(_error ?? 'الإشعارات مش متاحة على الجهاز ده.');
    }
    // Asked here rather than at launch: the prompts make sense the first time
    // he actually asks for a reminder, not the first time he opens the app.
    // Both grants go through the same door, so a reminder can never be
    // scheduled into a phone that will not ring it.
    await askPermissions();
    final DateTime nowLocal = now();
    if (!when.isAfter(nowLocal)) {
      throw StateError('الوقت اللي طلبته عدّى بالفعل.');
    }

    final SoundChoice sound = await Sounds.instance.choice(SoundKind.reminder);
    final List<Reminder> all = await pending();
    final int id = all.isEmpty
        ? 1
        : all
                  .map((Reminder r) => r.id)
                  .reduce((int a, int b) => a > b ? a : b) +
              1;

    await _scheduleOne(
      id: id,
      title: title.isEmpty ? 'تذكير من Lumen' : title,
      body: body,
      when: when,
      channel: sound.channel,
      channelLabel: labelFor(sound.channel),
      subText: 'تذكير',
    );

    if (followUps) {
      for (int i = 0; i < followUpMinutes.length; i++) {
        final DateTime follow = when.add(Duration(minutes: followUpMinutes[i]));
        if (!follow.isAfter(nowLocal)) continue;
        await _scheduleOne(
          id: followUpId(id, i),
          title: title.isEmpty ? 'Lumen' : title,
          body: followUpBodies[i],
          when: follow,
          channel: sound.channel,
          channelLabel: labelFor(sound.channel),
          subText: 'متابعة',
        );
      }
    }

    final Reminder reminder = Reminder(
      id: id,
      title: title,
      body: body,
      when: when,
      eventAt: eventAt,
    );
    all.add(reminder);
    await _save(all);
    return reminder;
  }

  Future<void> _scheduleOne({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    String channel = channelId,
    String channelLabel = channelName,
    String? subText,
  }) async {
    final tz.TZDateTime fire = tz.TZDateTime(
      tz.getLocation(zoneName),
      when.year,
      when.month,
      when.day,
      when.hour,
      when.minute,
    );
    // What the notification looks like is built from fields Android itself
    // renders: the app's own clay as the accent, the real app icon as the large
    // icon, Lumen's name in the sub-text and the full sentence in the expanded
    // view. Nothing here depends on a colour Android might invert, and nothing
    // is a picture of a notification.
    final NotificationDetails details = NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        channelLabel,
        channelDescription: 'من Lumen',
        importance: Importance.max,
        priority: Priority.high,
        color: const Color(0xFFC15F3C),
        largeIcon: const DrawableResourceAndroidBitmap('lumen_mark'),
        subText: subText ?? 'Lumen',
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
        styleInformation: BigTextStyleInformation(
          body,
          contentTitle: title,
          summaryText: 'Lumen',
        ),
        actions: <AndroidNotificationAction>[
          const AndroidNotificationAction(
            'lumen_done',
            'تم',
            showsUserInterface: true,
            cancelNotification: true,
          ),
        ],
      ),
    );
    Future<void> schedule(AndroidScheduleMode mode) => _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: fire,
      notificationDetails: details,
      androidScheduleMode: mode,
    );
    if (exactAllowed) {
      try {
        await schedule(AndroidScheduleMode.exactAllowWhileIdle);
        return;
      } on PlatformException catch (e) {
        // Android says no at the moment of scheduling even though it said yes
        // a second ago. Rather than losing the alarm, it goes in inexact and
        // the screens say it may arrive a little late.
        if (e.code != 'exact_alarms_not_permitted') rethrow;
        exactAllowed = false;
      }
    }
    await schedule(AndroidScheduleMode.inexactAllowWhileIdle);
  }

  /// The adhan lives in its own id range, so clearing a reminder can never
  /// take a prayer alert with it, and the other way round.
  static const int prayerIdBase = 800000;
  static int prayerId(int dayOfMonth, int index) =>
      prayerIdBase + dayOfMonth * 10 + index;

  /// Replaces one day of prayer alerts. Times already gone are skipped rather
  /// than ringing late.
  Future<void> schedulePrayers(int dayOfMonth, List<PrayerAlarm> alarms) async {
    await init();
    if (!_ready) return;
    final SoundChoice sound = await Sounds.instance.choice(SoundKind.adhan);
    for (int i = 0; i < alarms.length; i++) {
      final int id = prayerId(dayOfMonth, i);
      await _plugin.cancel(id: id);
      final PrayerAlarm alarm = alarms[i];
      if (!alarm.at.isAfter(DateTime.now())) continue;
      await _scheduleOne(
        id: id,
        title: alarm.label,
        body: alarm.body,
        when: alarm.at,
        channel: sound.channel,
        channelLabel: labelFor(sound.channel),
        subText: 'الأذان',
      );
    }
  }

  /// A reply finished while he was somewhere else: one short note, so he knows
  /// without coming back to the app. Silenced by the same choice as the rest.
  Future<void> notifyReplyReady(String preview) async {
    await init();
    if (!_ready) return;
    final SoundChoice sound = await Sounds.instance.choice(SoundKind.reply);
    final String body = preview.trim();
    if (body.isEmpty) return;
    try {
      await _plugin.show(
        id: 700001,
        title: 'Lumen',
        body: body.length <= 140 ? body : '${body.substring(0, 140)}…',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            sound.channel,
            labelFor(sound.channel),
            channelDescription: 'من Lumen',
            importance: Importance.high,
            priority: Priority.high,
            color: const Color(0xFFC15F3C),
            largeIcon: const DrawableResourceAndroidBitmap('lumen_mark'),
            subText: 'رد جديد',
            category: AndroidNotificationCategory.message,
            styleInformation: BigTextStyleInformation(body),
          ),
        ),
      );
    } catch (_) {}
  }

  /// Drops every prayer alert, for when he turns the switch off.
  Future<void> cancelPrayers() async {
    await init();
    if (!_ready) return;
    for (int day = 1; day <= 31; day++) {
      for (int i = 0; i < 5; i++) {
        await _plugin.cancel(id: prayerId(day, i));
      }
    }
  }

  Future<List<Reminder>> pending() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_storeKey);
    if (raw == null || raw.isEmpty) return <Reminder>[];
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! List) return <Reminder>[];
      final List<Reminder> out = <Reminder>[];
      for (final Object? item in decoded) {
        if (item is Map<String, dynamic>) {
          final Reminder? r = Reminder.fromJson(item);
          if (r != null) out.add(r);
        }
      }
      out.sort((Reminder a, Reminder b) => a.when.compareTo(b.when));
      return out;
    } catch (_) {
      return <Reminder>[];
    }
  }

  Future<void> cancel(int id) async {
    await init();
    await _plugin.cancel(id: id);
    for (int i = 0; i < followUpMinutes.length; i++) {
      await _plugin.cancel(id: followUpId(id, i));
    }
    final List<Reminder> all = await pending();
    all.removeWhere((Reminder r) => r.id == id);
    await _save(all);
  }

  Future<void> cancelAll() async {
    await init();
    await _plugin.cancelAll();
    await _save(<Reminder>[]);
  }

  /// Called when the app opens: a reminder whose time has passed does not need
  /// to chase him any more, because he is here.
  Future<int> silencePassed() async {
    await init();
    if (!_ready) return 0;
    final List<Reminder> all = await pending();
    final DateTime nowLocal = now();
    int silenced = 0;
    for (final Reminder r in all) {
      if (r.when.isAfter(nowLocal)) continue;
      for (int i = 0; i < followUpMinutes.length; i++) {
        await _plugin.cancel(id: followUpId(r.id, i));
      }
      silenced++;
    }
    return silenced;
  }

  Future<void> _save(List<Reminder> all) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storeKey,
      jsonEncode(all.map((Reminder r) => r.toJson()).toList()),
    );
  }

  /// A reminder written the way he would say it, for the confirmation line and
  /// the step row.
  static String describe(DateTime when, {bool arabic = true}) {
    const List<String> weekdaysAr = <String>[
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    const List<String> monthsAr = <String>[
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    final String weekday = weekdaysAr[when.weekday - 1];
    final String month = monthsAr[when.month - 1];
    final int hour12 = when.hour % 12 == 0 ? 12 : when.hour % 12;
    final String period = when.hour < 12
        ? 'الصبح'
        : (when.hour < 18 ? 'بعد الضهر' : 'بالليل');
    final String minute = when.minute.toString().padLeft(2, '0');
    if (!arabic) {
      return '${when.year}-${when.month.toString().padLeft(2, '0')}-'
          '${when.day.toString().padLeft(2, '0')} $hour12:$minute $period';
    }
    final String h = arabicDigits(hour12);
    final String m = arabicDigits(minute);
    return '$weekday ${arabicDigits(when.day)} $month، الساعة $h:$m $period';
  }
}
