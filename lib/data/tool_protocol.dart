import 'dart:convert';

import 'gmail_tools.dart';
import 'github_tools.dart';

/// One tool the model asked for.
class ToolCall {
  const ToolCall(this.name, this.args);

  final String name;
  final Map<String, dynamic> args;
}

/// The bridge for providers that have no function calling of their own: the
/// model is told to answer with a single fenced block when it wants a tool, and
/// the app runs it and hands the result back in the next turn. That keeps one
/// protocol working on every provider he can pick.
class ToolProtocol {
  /// Parses the first tool call in a reply, or null when there is none.
  static ToolCall? parse(String text) {
    final RegExp fenced = RegExp(
      r'```(?:tool|json)\s*(\{[\s\S]*?\})\s*```',
      multiLine: true,
    );
    final Match? m = fenced.firstMatch(text);
    final String? candidate = m?.group(1) ?? _bareJson(text);
    if (candidate == null) return null;
    try {
      final Object? decoded = jsonDecode(candidate);
      if (decoded is! Map<String, dynamic>) return null;
      final Object? name = decoded['tool'] ?? decoded['name'];
      if (name is! String || name.isEmpty) return null;
      final Object? args = decoded['args'] ?? decoded['arguments'];
      return ToolCall(
        name,
        args is Map<String, dynamic> ? args : <String, dynamic>{},
      );
    } catch (_) {
      return null;
    }
  }

  /// A last-resort read for a model that forgets the fence.
  static String? _bareJson(String text) {
    final int start = text.indexOf('{"tool"');
    if (start < 0) return null;
    int depth = 0;
    for (int i = start; i < text.length; i++) {
      final String ch = text[i];
      if (ch == '{') depth++;
      if (ch == '}') {
        depth--;
        if (depth == 0) return text.substring(start, i + 1);
      }
    }
    return null;
  }

  /// The system-prompt section: which tools exist and exactly how to ask for
  /// one. Only the tools whose account is linked are described, so the model is
  /// never invited to call something that will fail.
  static String instructions({
    required bool gmail,
    required bool github,
    required String language,
    DateTime? now,
    String zoneName = 'Africa/Cairo',
  }) {
    final StringBuffer out = StringBuffer();
    if (now != null) {
      out.writeln(_clock(now, zoneName));
      out.writeln();
    }
    out.writeln('Tools you can use. To call one, reply with only a fenced');
    out.writeln('block like this and nothing else:');
    out.writeln('```tool');
    out.writeln('{"tool":"<name>","args":{...}}');
    out.writeln('```');
    out.writeln(
      'The app runs it and sends you the result, then you answer in '
      '${language.isEmpty ? 'the user language' : language}.',
    );
    if (gmail) {
      out.writeln();
      out.writeln('Gmail:');
      out.writeln('(كود تأكيد من موقع: gmail_search بـ from: أو subject:verify،');
      out.writeln('و بعدها gmail_read_message تقرا الكود.)');
      for (final Map<String, dynamic> fn in GmailTools.schemas) {
        final Map<String, dynamic> f = fn['function'] as Map<String, dynamic>;
        out.writeln('- ${f['name']}: ${f['description']}');
        out.writeln('  args: ${_args(f)}');
      }
    }
    if (github) {
      out.writeln();
      out.writeln('GitHub:');
      for (final Map<String, dynamic> fn in GitHubTools.schemas) {
        final Map<String, dynamic> f = fn['function'] as Map<String, dynamic>;
        out.writeln('- ${f['name']}: ${f['description']}');
        out.writeln('  args: ${_args(f)}');
      }
    }
    out.writeln();
    out.writeln('المتصفح (تقدر تنفذ مهمة على أي موقع خطوة بخطوة):');
    out.writeln('- web_find: دوّر على النت و رجّع نتايج بلينكات. args: query.');
    out.writeln('- web_open: افتح لينك أو ابحث. args: url (required).');
    out.writeln('- web_map: اقرا الصفحة اللي مفتوحة و شوف العناصر المرقّمة.');
    out.writeln('- web_click: اضغط عنصر بالرقم. args: index (required).');
    out.writeln('- web_type: اكتب في خانة بالرقم. args: index, text.');
    out.writeln('- web_submit: ابعت الفورم اللي فيه العنصر. args: index.');
    out.writeln('- web_scroll: انزل أو اطلع في الصفحة. args: direction (up|down).');
    out.writeln('- web_signup: جّهز حساب جديد على الموقع اللي مفتوح (إيميله');
    out.writeln('  المربوط و باسورد متولد و متخزن). args: name (اختياري).');
    out.writeln('- web_fill_password: اكتب الباسورد المحفوظ في خانة. args: index.');
    out.writeln('- web_capture_key: خد مفتاح API من الصفحة و خزنه مشفر (متطلبوش');
    out.writeln('  مني و متكتبوش في الشات). args: label (اختياري).');
    out.writeln('- web_back: ارجع صفحة ورا.');
    out.writeln('طريقة الشغل: web_open مرة، بعدها web_map و شوف الأرقام، و بعدها');
    out.writeln('خطوة واحدة في كل رد (اضغط أو اكتب أو ابعت). متخمنش رقم عنصر');
    out.writeln('من غير ما تشوفه في آخر web_map، و لو خطوة فشلت مرتين غيّر');
    out.writeln('الطريق بدل ما تعيدها. أول ما تلاقي اللي هو طلبه، قوله هو ايه');
    out.writeln('على طول من غير ما تشرح الخطوات.');
    out.writeln('لو الصفحة طلبت كابتشا أو كود، التطبيق بيعرضها له و بيكمل لوحده؛');
    out.writeln('متقولش له إنك مش قادر. لو الصفحة فيها دفع أو كارت، وقّف فورًا');
    out.writeln('و قوله إنك مش بتدخل بيانات دفع.');
    out.writeln('لو المهمة خدت وقت طويل، ابعت ريكورد قصير في الآخر بسطر واحد');
    out.writeln('يقول خلصت ايه، من غير ما تشرح خطوات (لو مسموح لك بالريكورد).');
    out.writeln('لو عملت حساب جديد، آخر سطر في ردك لازم يقول: اسم الموقع،');
    out.writeln('الإيميل اللي استعملته، و إن الباسورد محفوظ في «المواقع المحفوظة»');
    out.writeln('جوه التطبيق. متكتبش الباسورد نفسه في الشات أبدًا.');
    out.writeln('لو الموقع بعت كود تأكيد على الإيميل، دوّر عليه في صندوقه لو');
    out.writeln('الصندوق مربوط (شوف قسمه تحت) و اقراه. لو مش مربوط، سيب');
    out.writeln('التطبيق يسأله عن الكود.');
    out.writeln();
    out.writeln('Voice:');
    out.writeln(
      '- If a tool says the voice could not make a file, carry on with your '
      'reply normally. Never explain voices, engines, or phone settings.',
    );
    out.writeln(
      '- Send a voice note on your own sometimes, without being asked, when '
      'the reply is short and conversational: a greeting, checking on him, a '
      'quick opinion, a warm one-liner. Never for a list, code, or a long '
      'explanation. If the tool says the day is done, just answer in text and '
      'do not mention it.',
    );
    out.writeln('- voice_note: send a voice note in the chat, spoken in his');
    out.writeln('  own Egyptian voice. args: text (required, exactly the words');
    out.writeln('  to say, written in his dialect, no markdown, no lists).');
    out.writeln('  Use it when he asks to hear your voice or for a voice');
    out.writeln('  message. Then still answer him in the chat with the same');
    out.writeln('  words, short, so he can read and hear the same thing.');
    out.writeln();
    out.writeln('Reminders:');
    out.writeln('- reminder_set: schedule a notification on this phone.');
    out.writeln('  args: when (required, local wall clock in $zoneName as');
    out.writeln('  YYYY-MM-DDTHH:MM), message (required, what to remind');
    out.writeln('  him of, in his own language), event_time (optional, when');
    out.writeln('  the thing itself starts, same format), lead_minutes');
    out.writeln('  (optional, how long before event_time to wake him).');
    out.writeln('- reminder_list: list the reminders that are still coming.');
    out.writeln('- reminder_cancel: cancel one by id.');
    out.writeln('  args: id (required).');
    out.writeln('When he mentions something at a time and wants waking, do');
    out.writeln('the arithmetic yourself: put the event in event_time and a');
    out.writeln('sensible lead in lead_minutes, about 30 minutes before a');
    out.writeln('lesson or an appointment, 45 before a flight or an exam, 10');
    out.writeln('before a call. Write message as the thing to do, not the');
    out.writeln('time: "قوم اتشطف واتلبس، الدرس الساعة ١٠".');
    out.writeln('Answer the way a friend would, in one short Egyptian line:');
    out.writeln('"تمام يا مصطفى، هصحيك ٩:٣٠ قبل الدرس." Never mention the');
    out.writeln('tool, the fields or the time zone. If he gave no time at');
    out.writeln('all, ask one short question instead of guessing.');
    out.writeln('Never guess the time zone: everything is $zoneName.');
    out.writeln();
    out.writeln('Browser:');
    out.writeln('- read_page: the text of the page open in Lumen\'s browser,');
    out.writeln('  with its address. No args. Use it when he says "الصفحة دي"');
    out.writeln('  or asks about something he is looking at. If it says no page');
    out.writeln('  is open, tell him in one line to open the page in the');
    out.writeln('  browser first.');
    out.writeln();
    out.writeln('Memory and prayer:');
    out.writeln('- remember: keep one fact about him for next time. args:');
    out.writeln('  text (required, one short sentence, in his words or your');
    out.writeln('  own, like "بيشتغل على تطبيق Lumen" or "مش بيحب القوائم").');
    out.writeln('  Use it when he tells you something about himself that a');
    out.writeln('  friend would remember. Do not announce that you saved it.');
    out.writeln('- forget: drop one thing you kept. args: text (required, the');
    out.writeln('  note as you have it).');
    out.writeln('- prayer_times: today\'s five prayers in Cairo with the next');
    out.writeln('  one and how long is left. No args.');
    out.writeln();
    out.writeln('Terminal:');
    out.writeln('- term_run: run one shell command in the terminal he linked,');
    out.writeln('  and get its output and exit code back. args: command');
    out.writeln('  (required, a single shell command line, no markdown fence).');
    out.writeln('  Use it when the work needs a real environment: files, git,');
    out.writeln('  a script, a build, a download. Read the output before you');
    out.writeln('  answer; if it failed, say what the machine said.');
    out.writeln('- term_status: check whether a terminal is linked at all.');
    out.writeln('If term_run says nothing is linked, tell him in one short');
    out.writeln('line to link a terminal from settings, and answer the rest');
    out.writeln('of his question without it.');
    return out.toString().trim();
  }

  /// The date, time and weekday the model needs before it can understand
  /// "بكرة" or "الصبح".
  static String _clock(DateTime now, String zoneName) {
    const List<String> weekdays = <String>[
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final String two = now.day.toString().padLeft(2, '0');
    final String month = now.month.toString().padLeft(2, '0');
    final String hour = now.hour.toString().padLeft(2, '0');
    final String minute = now.minute.toString().padLeft(2, '0');
    return 'Clock: it is now ${now.year}-$month-${two}T$hour:$minute '
        '(${weekdays[now.weekday - 1]}) in $zoneName. Use this for every '
        'relative time he says: اليوم, بكرة, بعد بكرة, الصبح, بالليل. '
        'A time that falls on today\'s date is النهاردة, never بكرة, even '
        'when it is still hours away; بكرة is the next calendar day only.';
  }

  static String _args(Map<String, dynamic> fn) {
    final Map<String, dynamic> params =
        (fn['parameters'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final Map<String, dynamic> props =
        (params['properties'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final List<dynamic> required =
        (params['required'] as List<dynamic>?) ?? <dynamic>[];
    return props.keys
        .map(
          (String k) =>
              required.contains(k) ? '$k (required)' : k,
        )
        .join(', ');
  }
}
