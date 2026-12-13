import 'package:flutter/widgets.dart';

/// The same number in Arabic-Indic digits, for places that stay Arabic whatever
/// the interface language is, like the ayah numbers in a mushaf.
String arabicDigits(Object value) {
  const String latin = '0123456789';
  const String hindi = '٠١٢٣٤٥٦٧٨٩';
  final StringBuffer out = StringBuffer();
  for (final int rune in '$value'.runes) {
    final int at = latin.indexOf(String.fromCharCode(rune));
    out.write(at == -1 ? String.fromCharCode(rune) : hindi[at]);
  }
  return out.toString();
}

/// Tiny two-language string table. Arabic is the default; English is complete.
class L10n {
  const L10n(this.arabic);

  final bool arabic;

  String _s(String ar, String en) => arabic ? ar : en;

  /// Digits in the script the interface is in. A page that mixes `2` and `٥`
  /// reads as unfinished, so every count goes through here.
  String num(Object value) => arabic ? arabicDigits(value) : '$value';

  /// A measured value, like a temperature or a percentage: digits in the
  /// interface's own script, and the decimal mark that goes with them.
  String measured(String value) =>
      arabic ? arabicDigits(value).replaceAll('.', '\u066b') : value;

  String get appName => 'Lumen';
  String get tagline =>
      _s('مساعدك الشخصي على جهازك', 'Your personal assistant on this device');
  String get newChat => _s('محادثة جديدة', 'New chat');
  String get workspace => _s('مساحة العمل', 'Workspace');
  String get settings => _s('الإعدادات', 'Settings');
  String get profile => _s('الملف الشخصي', 'Profile');
  String get editProfile => _s('تعديل الملف', 'Edit profile');
  String get recentChats => _s('المحادثات', 'Chats');
  String get yesterday => _s('امبارح', 'Yesterday');

  /// No number in here: a count that starts a sentence in Arabic jumps to the
  /// wrong end of the line. The section header carries the number instead.
  String drawerSubtitle(int count) =>
      _s('مساعدك الشخصي على جهازك', 'Your assistant on this device');

  String get noChatsTitle => _s('مفيش محادثات لسه', 'No chats yet');
  String get noChatsBody => _s(
    'ابدأ محادثة جديدة و اسأل أي حاجة',
    'Start a new chat and ask anything',
  );
  String get delete => _s('حذف', 'Delete');
  String get rename => _s('إعادة تسمية', 'Rename');
  String get cancel => _s('إلغاء', 'Cancel');
  String get save => _s('حفظ', 'Save');
  String get done => _s('تم', 'Done');
  String get confirm => _s('تأكيد', 'Confirm');
  String get send => _s('إرسال', 'Send');
  String get stop => _s('إيقاف', 'Stop');
  String get thumbUpLabel => _s('أعجبني', 'Good reply');
  String get thumbDownLabel => _s('مش حلو', 'Bad reply');
  String get codeTab => _s('الكود', 'Code');
  String get previewTab => _s('معاينة', 'Preview');
  String get speakLabel => _s('نطق', 'Speak');
  String get stopSpeak => _s('وقّف الكلام', 'Stop speaking');
  String get cutOffNote => _s(
    'الرد اتقطع عند حد الطول.',
    'The reply was cut off at the length limit.',
  );
  String get muteLabel => _s('كتم', 'Mute');
  String get searchHint =>
      _s('دوّر على رسالة أو محادثة', 'Search messages and chats');
  String get searchNothing =>
      _s('مفيش نتايج للكلمة دي', 'No matches for that word');
  String get searchInChats => _s('المحادثات', 'CHATS');
  String get searchInMessages => _s('الرسائل', 'MESSAGES');
  String get searchJump => _s('افتح المحادثة', 'Open chat');
  String get sourcesLabel => _s('المصادر', 'Sources');
  String get open => _s('افتح', 'Open');
  String get openWithPhone =>
      _s('الملف ده بيتفتح بتطبيق الجهاز', 'This file opens in your phone app');
  String get licensesTitle => _s('تراخيص Lumen', 'Lumen licenses');
  String get errorTitle => _s('الرد مقطوع', 'The reply stopped');
  String get errorBody => _s(
    'حصلت مشكلة قبل ما الرد يكمل. جرّب تاني، أو افتح التفاصيل لو عايز تعرف '
        'السبب.',
    'Something broke before the reply finished. Try again, or open the '
        'details to see why.',
  );
  String get errorDetails => _s('التفاصيل', 'Details');
  String get authWelcome => _s('أهلاً بيك في Lumen', 'Welcome to Lumen');
  String get authWelcomeBack => _s('نورت تاني', 'Welcome back');
  String get authSub => _s(
    'اعمل حساب على جهازك و ابدأ. بياناتك مش بتطلع من الموبايل.',
    'Make an account on this device and start. Your data stays on your phone.',
  );
  String get authSubBack => _s(
    'ادخل بحسابك و كمّل من حيث ما وقفت.',
    'Sign in and pick up where you left off.',
  );
  String get authName => _s('الاسم', 'Name');
  String get authEmail => _s('الإيميل', 'Email');
  String get authPassword => _s('كلمة السر', 'Password');
  String get authCreate => _s('اعمل حساب', 'Create account');
  String get authSignIn => _s('دخول', 'Sign in');
  String get authOr => _s('أو', 'or');
  String get authGoogle => _s('المتابعة بجوجل', 'Continue with Google');
  String get authGateTitle => _s('أهلاً بيك في Lumen', 'Welcome to Lumen');
  String get linkedAccounts => _s('الحسابات المرتبطة', 'Linked accounts');
  String get reminders => _s('التذكيرات', 'Reminders');
  String get remindersEmpty => _s(
    'مفيش تذكيرات دلوقتي. قول للـ Lumen: فكرني بكرة الصبح الساعة ٩.',
    'No reminders yet. Ask Lumen: remind me tomorrow at 9.',
  );
  String get remindersNote => _s(
    'التذكيرات بتشتغل على تليفونك بتوقيت القاهرة، من غير نت.',
    'Reminders run on this phone in Cairo time, without a network.',
  );
  String get reminderCancel => _s('إلغاء', 'Cancel');
  String get speakReplies =>
      _s('اسمّع الردود لوحدها', 'Speak replies automatically');
  String get reminderFollowUps =>
      _s('متابعة لو مردتش', 'Follow up if I do not answer');
  String get reminderFollowUpsNote => _s(
    'لو التذكير جه و مجاوبتش، هيبعتلك تاني بعد ١٢ دقيقة، وبعدها ٣٠، وبعدها ٦٠.',
    'If a reminder fires and you do not answer, it comes back after 12, 30 and 60 minutes.',
  );
  String get googleConsentTitle =>
      _s('قبل ما نربط جوجل', 'Before we link Google');
  String get googleConsentBody => _s(
    'عشان النموذج يقرا و يبعت بريدك، محتوى الرسائل اللي بتطلبها بيتبعت للمزود اللي انت مختاره. مش بيتبعت لحد تاني و مش بيستخدم للتدريب.',
    'For a model to read and send your mail, the content it needs goes to the AI provider you picked. Nothing else receives it, and it is not used for training.',
  );
  String get continueLabel => _s('متابعة', 'Continue');
  String get googleRowBody => _s(
    'تقرا و تبعت بريدك من جوه المحادثة.',
    'Read and send your mail from inside the chat.',
  );
  String get githubRowBody => _s(
    'تشتغل على الريبوز بتاعتك و ترفع مشاريع.',
    'Work your repos and push projects.',
  );
  String get googleScopeLine => _s(
    'الصلاحية: قراءة البريد و البحث و التسميات و الأرشفة و الإرسال. مش بتقدر تغيّر كلمة السر.',
    'Scope: read, search, label, archive and send mail. It cannot change your password.',
  );
  String get githubScopeLine => _s(
    'الصلاحية: ريبوز و ملفات و كوميتات و برانشات و بول ريكوستس على حسابك.',
    'Scope: repos, files, commits, branches and pull requests on your account.',
  );
  String get linkedOn => _s('متربط من', 'Linked');
  String get linkGoogle => _s('ربط حساب جوجل', 'Link a Google account');
  String get linkGithub => _s('ربط حساب جيت هاب', 'Link a GitHub account');
  String get linkAction => _s('اربط', 'Link');
  String get unlinkAction => _s('إلغاء الربط', 'Unlink');
  String get notLinked => _s('غير مربوط', 'Not linked');
  String get githubTokenHint => _s('الصق التوكن هنا', 'Paste the token here');
  String get linkGithubBody => _s(
    'اعمل توكن من جيت هاب بصلاحية repo و الصقه هنا. بيتخزن مشفر على الجهاز و مش بيتبعت لحد.',
    'Create a GitHub token with repo scope and paste it here. It is stored encrypted on this device and never sent anywhere else.',
  );
  String get githubDeviceTitle => _s('ربط جيت هاب', 'Link GitHub');
  String get githubDeviceBody => _s(
    'افتح الرابط ده على الموبايل أو أي جهاز و اكتب الكود:',
    'Open this link on your phone or any device and enter the code:',
  );
  String get githubDeviceOpen =>
      _s('افتح github.com/login/device', 'Open github.com/login/device');
  String get githubDeviceWaiting =>
      _s('مستني الموافقة…', 'Waiting for approval…');
  String get githubDeviceDone => _s('اتربط', 'Linked');
  String get githubDeviceExpired =>
      _s('الكود انتهت صلاحيته، جرب تاني.', 'The code expired. Try again.');
  String get githubDeviceDenied =>
      _s('الطلب اترفض على جيت هاب.', 'The request was denied on GitHub.');
  String get githubTokenRoute =>
      _s('أو الصق توكن بدل كده', 'Or paste a token instead');
  String get githubTokenBad =>
      _s('التوكن مش مظبوط أو مش شغال.', 'That token is not valid.');
  String get authGateBody => _s(
    'سجّل دخولك تحفظ محادثاتك معاك، أو كمّل من غير حساب.',
    'Sign in to keep your chats with you, or carry on without an account.',
  );
  String get authWithout =>
      _s('متابعة بدون حساب', 'Continue without an account');
  String get authWithoutNote => _s(
    'محادثاتك بتفضل على الجهاز في الحالتين.',
    'Either way, your chats stay on this device.',
  );
  String get authEmailRoute => _s('الدخول بحساب تاني', 'Use another account');
  String get authFailed =>
      _s('مقدرتش أدخل، جرب تاني.', 'Could not sign in. Try again.');
  String get authApple => _s('المتابعة بآبل', 'Continue with Apple');
  String get authAppleLater =>
      _s('آبل متاحة على آيفون بس.', 'Apple sign-in is iOS only.');
  String get authHaveAccount =>
      _s('عندك حساب؟ ادخل', 'Already have an account? Sign in');
  String get authNoAccount =>
      _s('مفيش حساب؟ اعمل واحد', 'No account? Create one');
  String get accountTitle => _s('الحساب', 'Account');
  String get accountHeading => _s('بياناتك', 'Your details');
  String get accountSaved => _s('اتحفظ', 'Saved');
  String get accountViaGoogle =>
      _s('الحساب ده داخل بجوجل.', 'This account signs in with Google.');
  String get accountLocalOnly => _s(
    'الحساب محفوظ على الجهاز ده بس، و كلمة السر متخزنة مشفّرة.',
    'This account lives on this device only, and the password is stored hashed.',
  );
  String get accountDelete => _s('حذف الحساب', 'Delete account');
  String get accountDeleteBody => _s(
    'هيتشال الحساب و الجلسة من الجهاز. مفيش رجوع بعد كده.',
    'The account and the session are removed from this device. This cannot be undone.',
  );
  String get licensesIntro => _s(
    'دي الحاجات اللي التطبيق بيستخدمها فعلاً و الترخيص اللي بتشتغل تحته. '
        'مفيش هنا أي حاجة مش موجودة في التطبيق.',
    'What the app actually ships with, and the licence each piece runs under. '
        'Nothing is listed that is not in the app.',
  );
  String get licensesPackages => _s('المكتبات', 'PACKAGES');
  String get licensesFonts => _s('الخطوط', 'FONTS');
  String get licensesSfNote => _s(
    'خط SF Pro من آبل و مرخّص للاستخدام جوه تطبيقات آبل بس. هو مستخدم دلوقتي '
        'في التطبيق، و لازم يتشال أو يتبدل بخط حر قبل ما التطبيق يتنشر لأي حد '
        'غيرك.',
    'SF Pro belongs to Apple and is licensed for use inside Apple platform '
        'apps. It is in the app now and has to be replaced with a freely '
        'licensed face before the app is shared with anyone else.',
  );
  String thinkingFor(int s) => _s('بيفكر · ${_n(s)} ث', 'Thinking · ${s}s');
  String thoughtFor(int s) => _s('فكر ${_n(s)} ث', 'Thought for ${s}s');
  String _n(int v) => v.toString();
  String get retryLabel => _s('إعادة', 'Retry');

  /// The same idea said the way a person says it, for a failure he is looking
  /// at rather than a control he is reading.
  String get tryAgain => _s('جرّب تاني', 'Try again');
  String get shareLabel => _s('مشاركة', 'Share');
  String get searchLabel => _s('بحث', 'Search');
  String get thinkLabel => _s('تفكير', 'Think');
  String get effortFast => _s('سريع', 'Fast');
  String get effortBalanced => _s('متوازن', 'Balanced');
  String get effortDeep => _s('عميق', 'Deep');
  String effortChip(String level) => _s('تفكير $level', 'Effort: $level');
  String get chatSection => _s('المحادثة', 'Chat');
  String get memoryRow => _s('ذاكرة Lumen', 'Lumen memory');
  String get memoryTitle => _s('اللي فاكره عنك', 'What it remembers');
  String get memoryBody => _s(
    'حاجات صغيرة بتفضل معاه من محادثة للتانية. تقدر تمسح أي واحدة، و هو بيقدر يضيف لوحده.',
    'Small things that stay with it between chats. You can delete any of them, and it can add its own.',
  );
  String get memoryAddHint =>
      _s('اكتب حاجة تفتكرها', 'Add something to remember');
  String get memoryEmpty => _s('مفيش حاجة متسجلة لسه', 'Nothing saved yet');
  String get browserBack => _s('رجوع', 'Back');
  String get browserForward => _s('قدام', 'Forward');
  String get browserReload => _s('تحديث', 'Reload');
  String get browserAsk =>
      _s('اسأل Lumen عن الصفحة', 'Ask Lumen about this page');
  String get browserAskDraft => _s(
    'لخص لي الصفحة اللي فاتحة في المتصفح',
    'Summarise the page I have open in the browser',
  );
  String get browserRow => _s('المتصفح', 'Browser');
  String get browserFill => _s('املأ الدخول', 'Fill login');
  String get browserSave => _s('احفظ دخول', 'Save login');
  String get browserNoLogin =>
      _s('مفيش دخول محفوظ للموقع ده', 'No saved login for this site');
  String get browserFilled => _s('اتملى', 'Filled');
  String get browserNoFields =>
      _s('مفيش خانات دخول في الصفحة دي', 'No sign-in fields on this page');
  String browserSaveTitle(String host) =>
      _s('حفظ دخول $host', 'Save login for $host');
  String get browserUser => _s('اسم المستخدم', 'Username');
  String get browserPass => _s('الباسورد', 'Password');
  String get browserSaved => _s(
    'اتحفظ في تخزين آمن على الموبايل',
    'Saved in encrypted storage on the phone',
  );
  String todayReminders(int n) => _s(
    n == 1 ? 'عندك تذكير النهاردة' : 'عندك $n تذكيرات النهاردة',
    n == 1 ? 'one reminder today' : '$n reminders today',
  );
  String get apiKeysTitle => _s('مفاتيح API', 'API keys');
  String get apiKeysBody => _s(
    'المفاتيح اللي Lumen جابها من المواقع و هو شغال. متخزنة مشفرة على الموبايل، مش بتظهر كاملة ولا بتتبعت لحاجة.',
    'Keys Lumen picked up from sites while working. They sit encrypted on the phone, never shown in full and never sent anywhere.',
  );
  String get apiKeysEmpty => _s(
    'لسه مفيش مفاتيح. قوله «جيب لي مفتاح API من الموقع ده» و هو هيجبه.',
    'No keys yet. Tell it "get me an API key from this site" and it will.',
  );
  String get apiKeysAdd => _s('ضيف مفتاح', 'Add a key');
  String get apiKeysAddTitle => _s('الصق مفتاحك', 'Paste your key');
  String get apiKeysField => _s('المفتاح', 'Key');
  String get apiKeysDelete => _s('امسح', 'Delete');
  String get apiKeysUse => _s('استخدمه في Lumen', 'Use it in Lumen');
  String get apiKeysInUse => _s('شغال في Lumen', 'In use');
  String get suggestApi => _s('هات لي API قرآن', 'Bring me a Quran API');
  String get suggestPage => _s('لخص لي صفحة', 'Summarise a page for me');
  String get suggestAccount =>
      _s('اعمل حساب على موقع', 'Make an account on a site');
  String get capTitle => _s('قدرات Lumen', 'What Lumen can do');
  String get capBody => _s(
    'مش شات بس. دوس على أي واحدة و هو يمشيها لوحده على الموقع و يرجعلك بالنتيجة.',
    'Not just chat. Tap any of these and it carries the task on the site itself and comes back with the result.',
  );
  String get capFindApiTitle => _s('يجيب API', 'Finds an API');
  String get capFindApi => _s(
    'هات لي API قرآن مجاني و قولي إزاي أستعمله',
    'Bring me a free Quran API and tell me how to use it',
  );
  String get capKeyTitle => _s('يجيب مفتاح', 'Gets a key');
  String get capKey => _s(
    'روح على موقع و جيب لي مفتاح API',
    'Go to a site and bring me an API key',
  );
  String get capSignupTitle => _s('يعمل حساب', 'Creates an account');
  String get capSignup => _s(
    'اعمل لي حساب على الموقع ده و خلص التسجيل',
    'Create an account for me on this site and finish the signup',
  );
  String get capSiteTitle =>
      _s('يخلص حاجة على موقع', 'Finishes something on a site');
  String get capSite => _s(
    'دخل الموقع ده و هات لي سعر كذا',
    'Open this site and bring me the price of this',
  );
  String get capCompareTitle => _s('يقارن', 'Compares');
  String get capCompare => _s(
    'قارن لي الأسعار من ٣ مواقع و قولي الأرخص',
    'Compare the prices on three sites and tell me the cheapest',
  );
  String get capFillTitle => _s('يدخل بحسابك', 'Signs in for you');
  String get capFill => _s(
    'دخل على الموقع ده بحسابي المحفوظ و هات لي آخر حاجة فيه',
    'Sign in to this site with my saved login and bring me the latest thing on it',
  );
  String resumeTask(String site) => _s(
    site.isEmpty ? 'فيه مهمة وقفت في النص' : 'كان شغال على $site و وقف',
    site.isEmpty
        ? 'A task stopped halfway'
        : 'It was working on $site and stopped',
  );
  String resumeAsk(String site) => _s(
    'كمّل المهمة اللي وقفت عندها على $site من نفس الصفحة',
    'Continue the task you stopped on $site from the same page',
  );
  String get resumeContinue => _s('كمّل', 'Continue');
  String get agentWorking => _s('شغال على الموقع', 'Working on the page');
  String get agentCancel => _s('وقّف', 'Stop');
  String get agentWaitingTitle => _s('محتاجك في حاجة', 'Need you for a second');
  String get agentDone => _s('خلصت', 'Done');
  String get agentOpenPage => _s('افتح الصفحة كاملة', 'Open the full page');
  String get agentWaitingHint => _s(
    'حل اللي قدامك هنا و اضغط خلصت، و أنا هكمل من نفس المكان.',
    'Clear what is in front of you here, tap done, and I carry on from the same step.',
  );

  String get loginsTitle => _s('المواقع اللي محفوظ لها دخول', 'Saved logins');
  String get loginsBody => _s(
    'كل موقع حفظت له دخول في المتصفح. الباسوردات متخزنة مشفرة على الموبايل و مش بتتعرض هنا، تقدر تمسح أي واحد.',
    'Every site you saved a login for in the browser. The passwords sit encrypted on the phone and are not shown here; you can delete any of them.',
  );
  String get loginsEmpty => _s(
    'لسه مفيش دخول محفوظ. افتح موقع من المتصفح و اضغط أيقونة الحفظ.',
    'No saved logins yet. Open a site in the browser and tap the save icon.',
  );
  String get deleteMessageAsk => _s(
    'الرسالة هتتشال من المحادثة ومش هينفع ترجعها. نمشي؟',
    'This message will be removed from the conversation for good. Delete it?',
  );
  String get loginsDelete => _s('امسح', 'Delete');
  String get loginsDeleteAsk => _s(
    'تمسح بيانات الدخول دي من التطبيق؟ مش هقدر أرجّعها.',
    'Delete this saved login from the app? It cannot be restored.',
  );
  String get browserLogins => _s('الدخولات المحفوظة', 'Saved logins');
  String get quranRow => _s('القرآن', 'Quran');
  String get quranTitle => _s('القرآن الكريم', 'Quran');
  String get quranSearch => _s('دوّر على سورة', 'Find a surah');
  String get quranTextFailed => _s(
    'مش عارف أجيب نص السورة دلوقتي. التلاوة شغالة من غير النص لحد ما النت يرجع.',
    'Could not fetch the text right now. The recitation still plays without it.',
  );
  String get quranFailed => _s(
    'مش عارف أوصل للتلاوة دلوقتي. جرّب تاني.',
    'Could not reach the recitation right now.',
  );
  String get prayerTitle => _s('مواقيت الصلاة', 'Prayer times');
  String prayerRemindersToday(int n) =>
      _s('فاضل $n تذكير النهاردة', '$n reminders left today');

  String prayerNext(String name) => _s('الصلاة الجاية: $name', 'Next: $name');
  String get prayerDoneToday =>
      _s('خلصت صلوات النهاردة', "Today's prayers are done");
  String get prayerTomorrow => _s('الفجر بكرة الصبح', 'Fajr tomorrow morning');

  String get terminalRow => _s('الطرفية', 'Terminal');
  String get terminalAskTitle => _s('أمر في الطرفية', 'A terminal command');
  String get terminalAskRun => _s('شغّله', 'Run it');

  String get terminalLinkedShort => _s('مربوطة', 'Linked');
  String get terminalWaitingShort => _s('مستنية', 'Waiting');
  String get terminalOff => _s('مقفولة', 'Off');

  String get terminalTitle => _s('اربط طرفية', 'Link a terminal');
  String get terminalBody => _s(
    'كود بيتنسخ و يتلزق في أي طرفية على الموبايل. بعد كده Lumen يقدر يشغّل أوامر جوه الطرفية دي و يقرأ اللي رجع منها.',
    'A code to paste into any terminal on the phone. After that Lumen can run commands inside that terminal and read what comes back.',
  );
  String get terminalMakeCode => _s('اعمل كود', 'Make a code');
  String get terminalWorking => _s('لحظة…', 'One moment…');
  String get terminalCopy => _s('انسخ', 'Copy');
  String get terminalCopied => _s('اتنسخ', 'Copied');
  String get terminalStop => _s('اقفل', 'Disconnect');
  String get terminalLinked => _s(
    'الطرفية مربوطة و شغالة. لو قفلت نافذة الطرفية، الرابط بيموت لوحده.',
    'Linked and running. Closing the terminal window ends the link.',
  );
  String get terminalWaiting => _s(
    'مستني إن الكود يتلزق في الطرفية.',
    'Waiting for the code to be pasted in the terminal.',
  );
  String get terminalConfirmTitle =>
      _s('اسألني قبل كل أمر', 'Ask before each command');
  String get terminalConfirmBody => _s(
    'مقفول يعني إنك وافقت مرة واحدة وقت الربط.',
    'Off means you approved once, when you linked it.',
  );
  String get terminalLimits => _s(
    'الكود بيتغير كل مرة، و البورت على ١٢٧.٠.٠.١ بس: مفيش حاجة من برّه الموبايل توصل. الأوامر بتشتغل بصلاحيات تطبيق الطرفية، مش بصلاحيات Lumen.',
    'The code changes every time, and the port is on 127.0.0.1 only: nothing outside the phone can reach it. Commands run with the terminal app\'s permissions, not Lumen\'s.',
  );

  String get effortRow => _s('قوة الرد', 'Reply effort');
  String quickCommandsCount(int n) =>
      arabic ? '${num(n)} أوامر' : '$n commands';

  /// A percentage in the script of the interface, with the Arabic percent sign
  /// when the page is Arabic.
  String percent(int n) => arabic ? '${num(n)}٪' : '$n%';

  /// A file size a person reads, not the byte count a computer prints.
  String size(int bytes) {
    String number(double v) {
      final String raw = v.toStringAsFixed(1);
      return arabic ? arabicDigits(raw).replaceAll('.', '٫') : raw;
    }

    final String unit;
    final String amount;
    if (bytes < 1024) {
      unit = _s('بايت', 'B');
      amount = num(bytes);
    } else if (bytes < 1024 * 1024) {
      unit = _s('كيلو', 'KB');
      amount = number(bytes / 1024);
    } else {
      unit = _s('ميجا', 'MB');
      amount = number(bytes / (1024 * 1024));
    }
    return '\u2066$amount $unit\u2069';
  }

  String get quickCommandsHint => _s(
    'اكتب / في خانة الكتابة وتطلعلك القايمة على طول.',
    'Type / in the message field and the same list appears.',
  );
  String get quickCommands => _s('أوامر سريعة', 'Quick commands');
  String get quickCommandsChip => _s('أوامر', 'Commands');
  String get cmdRemind => _s('تذكير', 'Remind me');
  String get cmdSearch => _s('بحث', 'Search the web');
  String get cmdVoice => _s('ريكورد', 'Voice note');
  String get cmdCode => _s('كود', 'Write code');
  String get cmdSummarize => _s('تلخيص', 'Summarize');
  String get cmdRemindBody => 'ذكرني ';
  String get cmdSearchBody => 'دوّر لي على ';
  String get cmdVoiceBody => 'ابعتلي ريكورد بتقول فيه ';
  String get cmdCodeBody => 'اكتب لي كود ';
  String get cmdSummarizeBody => 'لخّص لي ';

  String get attachImage => _s('إرفاق صورة', 'Attach image');
  String get attachFile => _s('إرفاق ملف', 'Attach file');
  String get typeMessage => _s('اكتب رسالة', 'Message');
  String get systemPrompt => _s('برومبت المحادثة', 'Chat prompt');
  String get systemPromptHint => _s(
    'تعليمات بتتطبق على كل رسالة في المحادثة دي',
    'Instructions applied to every message in this chat',
  );
  String get defaultSystemPrompt => _s('البرومبت الافتراضي', 'Default prompt');
  String get defaultSystemPromptHint => _s(
    'بيتطبق تلقائياً على كل محادثة جديدة',
    'Applied automatically to every new chat',
  );
  String get appearance => _s('المظهر', 'Appearance');
  String get themeMode => _s('وضع العرض', 'Appearance mode');
  String get systemMode => _s('حسب النظام', 'System');
  String get lightMode => _s('فاتح', 'Light');
  String get darkMode => _s('غامق', 'Dark');
  String get accent => _s('لون التمييز', 'Accent color');
  String get language => _s('اللغة', 'Language');
  String get arabicLabel => _s('العربية', 'Arabic');
  String get englishLabel => _s('الإنجليزية', 'English');
  String get systemLanguage => _s('حسب النظام', 'System');
  String get fontSize => _s('حجم الخط', 'Text size');
  String get animations => _s('الحركات', 'Animations');
  String get glassQuality => _s('جودة الزجاج', 'Glass quality');
  String get qualityPremium => _s('بريميوم', 'Premium');
  String get qualityStandard => _s('متوازن', 'Balanced');
  String get qualityMinimal => _s('خفيف', 'Light');
  String get models => _s('النماذج', 'Models');
  String get provider => _s('المزوّد', 'Provider');
  String get providers => _s('المزوّدون', 'Providers');
  String get addProvider => _s('إضافة مزوّد', 'Add provider');
  String get editProvider => _s('تعديل المزوّد', 'Edit provider');
  String get providerName => _s('الاسم', 'Name');
  String get baseUrl => _s('رابط الـ API', 'API base URL');
  String get apiKey => _s('مفتاح الـ API', 'API key');
  String get apiKeyHint =>
      _s('سيبها فاضية لو مش محتاجة مفتاح', 'Leave empty if no key is needed');
  String get model => _s('النموذج', 'Model');
  String get fetchModels => _s('تحميل النماذج', 'Load models');
  String get testConnection => _s('اختبار الاتصال', 'Test connection');
  String get testOk => _s('الاتصال شغال', 'Connected');
  String get testFailed => _s('فشل الاتصال', 'Connection failed');
  String get reminderCancelFailed => _s(
    'مش عارف ألغي التذكير دلوقتي. جرب تاني.',
    'Could not cancel the reminder just now. Try again.',
  );
  String get reminderCancelled => _s('التذكير اتلغى', 'Reminder canceled');
  String get reminderRestored =>
      _s('التذكير رجع زي ما كان', 'Reminder restored');
  String get reminderUndoMissed => _s(
    'وقت التذكير ده عدّى، فمش هرجّعه.',
    'That reminder time has passed, so it cannot be restored.',
  );
  String get undo => _s('رجّع', 'Undo');
  String get keySaved => _s('مفتاح محفوظ', 'Key saved');
  String get keyMissing => _s('مفتاح مش متسجل', 'No key yet');
  String get noKeyNeeded => _s('من غير مفتاح', 'No key needed');
  String get modelsLoadFailed => _s(
    'مش عارف أجيب قائمة الموديلات دلوقتي. اتأكد من الرابط والمفتاح، وجرب تاني.',
    'Could not load the model list. Check the URL and key, then try again.',
  );
  String modelsCount(int n) => arabic
      ? (n == 1 ? 'موديل واحد' : '${num(n)} موديل')
      : (n == 1 ? '1 model' : '$n models');
  String get chatBehavior => _s('سلوك المحادثة', 'Chat behavior');
  String get streaming => _s('الرد المباشر كلمة بكلمة', 'Stream replies');
  String get temperature => _s('درجة الإبداع', 'Temperature');
  String get maxTokens => _s('أقصى طول للرد', 'Max reply length');
  String get autoTitle => _s('عنوان تلقائي للمحادثة', 'Automatic chat titles');
  String get haptics => _s('اهتزاز خفيف', 'Haptics');
  String get attachments => _s('المرفقات', 'Attachments');
  String get imageQuality => _s('جودة الصور المرفقة', 'Attached image quality');
  String get data => _s('البيانات', 'Data');
  String get exportChats => _s('تصدير المحادثات', 'Export chats');
  String get selectMessages => _s('تحديد رسائل', 'Select messages');
  String selectedCount(int n) => _s('$n رسائل محددة', '$n selected');
  String get copySelected => _s('انسخ المحدد', 'Copy selected');
  String get forwardSelected => _s('حوّل المحدد', 'Forward selected');
  String get deleteSelected => _s('امسح المحدد', 'Delete selected');
  String get closeSelection => _s('اقفل التحديد', 'Close selection');
  String get editResend => _s('عدّل و أعد الإرسال', 'Edit and resend');
  String get editingMessage => _s('بتعدّل رسالة', 'Editing a message');
  String get cancelEdit => _s('إلغاء التعديل', 'Cancel edit');
  String get forwardMessage => _s('حوّلها لمحادثة', 'Forward to a chat');
  String get pickChat => _s('حوّلها إلى', 'Forward to');
  String get forwardedTo => _s('اتحوّلت إلى', 'Forwarded to');
  String get backupTitle => _s('نسخة احتياطية', 'Backup');
  String get backupSaved => _s('اتحفظت النسخة', 'Backup saved');
  String get backupFailed =>
      _s('مقدرتش أحفظ النسخة', 'Could not save the backup');
  String get restoreTitle => _s('استعادة نسخة', 'Restore');
  String get restoreDone => _s('اترجعت المحادثات', 'Chats restored');
  String get restoreFailed =>
      _s('الملف مش نسخة صالحة', 'That file is not a valid backup');
  String get restoreNothing => _s('مفيش ملف اتفتح', 'Nothing was opened');
  String get clearChats => _s('مسح كل المحادثات', 'Delete all chats');
  String get clearWorkspace => _s('مسح مساحة العمل', 'Clear workspace');
  String get licensesAnimations => _s('رسوم متحركة', 'Animations');
  String get onDevice => _s('على الجهاز', 'On this device');
  String get storageUsed => _s('المساحة المستخدمة', 'Storage used');
  String get about => _s('حول التطبيق', 'About');
  String get alertsMayBeLate => _s(
    'الإشعارات ممكن توصل متأخرة دقيقة أو دقيقتين، لأن أندرويد مش سامح للتطبيق بالتوقيت الدقيق.',
    'Alerts may arrive a minute or two late, because Android has not allowed exact timing for this app.',
  );
  String get callTitle => _s('اتكلم مع Lumen', 'Talk to Lumen');
  String get callReady =>
      _s('اضغط الميكروفون واتكلم', 'Tap the microphone and talk');
  String get callListening => _s('بسمعك…', 'Listening…');
  String get callThinking => _s('بيفكر…', 'Thinking…');
  String get callSpeaking => _s('بيتكلم…', 'Speaking…');
  String get callStopped =>
      _s('وقفنا. اضغط عشان تكمّل.', 'Paused. Tap to carry on.');
  String get callMuted => _s(
    'المايك مقفول. دوس عليه عشان تكمّل.',
    'The microphone is off. Tap it to carry on.',
  );
  String get callTalk => _s('اتكلم', 'Talk');
  String get callStopListening =>
      _s('دوس عشان توقف السماع', 'Tap to stop listening');
  String get callStopSpeaking =>
      _s('دوس عشان توقف الصوت', 'Tap to stop the voice');
  String get callMute => _s('اقفل المايك', 'Mute the mic');
  String get callAgain => _s('اتكلم تاني', 'Talk again');
  String get callNoMic => _s(
    'الميكروفون مش متاح. لازم تسمح للتطبيق يستخدمه.',
    'The microphone is not available. Lumen needs permission to use it.',
  );
  String get callNoChat => _s('المحادثة مش موجودة.', 'That chat is gone.');
  String get callHeardNothing => _s(
    'مسمعتش حاجة. اضغط الميكروفون واتكلم تاني.',
    'I did not catch that. Tap the microphone and try again.',
  );
  String get callNoAnswer =>
      _s('مفيش رد وصل. جرّب تاني.', 'No reply came back. Try again.');
  String get summaryTitle => _s('ملخص المحادثة', 'Chat summary');
  String get summarizeChat => _s('لخصلي المحادثة', 'Summarise this chat');
  String get summaryWorking => _s('بلخص…', 'Summarising…');
  String get summaryNothing => _s(
    'المحادثة قصيرة، مفيش حاجة تتلخص.',
    'This chat is too short to summarise.',
  );
  String get summaryFailed =>
      _s('مقدرتش ألخص دلوقتي.', 'Could not summarise just now.');
  String get sounds => _s('الأصوات', 'Sounds');
  String get soundReminder => _s('نغمة المنبه', 'Reminder tone');
  String get soundAdhan => _s('نغمة الأذان', 'Adhan tone');
  String get soundReply => _s('نغمة الرد', 'Reply tone');
  String get soundSoft => _s('هادية', 'Soft');
  String get soundClear => _s('واضحة', 'Clear');
  String get soundBell => _s('نغمة', 'Tone');
  String get soundOff => _s('صامت', 'Silent');
  String get listen => _s('اسمع', 'Hear it');
  String get soundsNote => _s(
    'كل الأصوات دي معمولة جوه التطبيق نفسه، مش متحمّلة من أي مكان، فمفيش حقوق لمكتبة تانية. الصامت وعدم الإزعاج في الموبايل بيوقّفوها زي أي إشعار تاني.',
    'Every tone here is generated inside the app rather than downloaded, so there is no third-party audio and no licence to track. Silent mode and Do Not Disturb silence them like any other notification.',
  );
  String get adhanNote => _s(
    'نغمة الأذان نغمة هادية مميزة، مش تسجيل أذان ولا تقليد لصوت مؤذن.',
    'The adhan is a distinct quiet tone, not a recording of a recitation and not an imitation of a muezzin.',
  );
  String get prayerAlerts => _s('تنبيه الأوقات', 'Prayer alerts');
  String get quranContinue =>
      _s('كمّل من حيث وقفت', 'Continue where you left off');
  String get quranFromStart => _s('من الأول', 'From the start');
  String get quranAyah => _s('آية', 'Ayah');
  String get quranOpenedAt => _s('تبدأ من هنا', 'Starting here');
  String get credits => _s('الحقوق', 'Credits');
  String get madeBy => _s('التطبيق لـ', 'Made for');
  String get telegram => _s('تلجرام', 'Telegram');
  String get drawerCredit => _s('Lumen · ديشا', 'Lumen · Desha');
  String get version => _s('الإصدار', 'Version');
  String get licenses => _s('التراخيص', 'Licenses');
  String get advanced => _s('متقدم', 'Advanced');
  String get retry => _s('إعادة المحاولة', 'Retry');
  String get copy => _s('نسخ', 'Copy');
  String get copied => _s('اتنسخ', 'Copied');
  String get saveToWorkspace => _s('حفظ في مساحة العمل', 'Save to workspace');
  String get savedToWorkspace =>
      _s('اتحفظ في مساحة العمل', 'Saved to workspace');
  String get emptyWorkspace => _s('مساحة العمل فاضية', 'Workspace is empty');
  String get emptyWorkspaceBody => _s(
    'الملفات اللي تحفظها من الردود أو تضيفها من جهازك هتظهر هنا',
    'Files you save from replies or add from your device appear here',
  );
  String get addFile => _s('إضافة ملف', 'Add file');
  String get deleteFile => _s('حذف الملف', 'Delete file');
  String get thinking => _s('بيفكر', 'Thinking');
  String get you => _s('أنت', 'You');
  String get errorOccurred => _s('حصل خطأ', 'Something went wrong');
  String get noModelSelected =>
      _s('اختار نموذج من الإعدادات الأول', 'Pick a model in settings first');
  String get clearChat => _s('مسح المحادثة', 'Clear chat');
  String get chatDetails => _s('تفاصيل المحادثة', 'Chat details');
  String get chatTitle => _s('العنوان', 'Title');
  String get deleteChat => _s('حذف المحادثة', 'Delete chat');
  String get confirmDeleteChat => _s(
    'هتتمسح المحادثة بكل رسائلها. متأكد؟',
    'This chat and all its messages will be deleted. Sure?',
  );
  String get confirmClearAll => _s(
    'هيتم مسح كل المحادثات. متأكد؟',
    'All chats will be deleted. Are you sure?',
  );
  String get confirmClearWorkspace => _s(
    'هيتم مسح كل ملفات مساحة العمل. متأكد؟',
    'All workspace files will be deleted. Are you sure?',
  );
  String get remove => _s('إزالة', 'Remove');
  String get profileName => _s('الاسم', 'Name');
  String get profileBio => _s('الوصف', 'Subtitle');
  String get changePhoto => _s('تغيير الصورة', 'Change photo');
  String get providersEmpty =>
      _s('مفيش مزوّدين. ضيف واحد.', 'No providers yet. Add one.');
  String get builtinFree => _s('Free.ai (من غير مفتاح)', 'Free.ai (no key)');
  String get openAiCompatible => _s('متوافق مع OpenAI', 'OpenAI compatible');
  String get selectModel => _s('اختيار النموذج', 'Choose model');
  String get addToChat => _s('أضف للمحادثة', 'Add to chat');
  String get filesLabel => _s('ملفات', 'Files');
  String get photosLabel => _s('صور', 'Photos');
  String get cameraLabel => _s('كاميرا', 'Camera');
  String get addToProject => _s('أضف لمشروع', 'Add to project');
  String get projectNone => _s('بدون', 'None');
  String get webSearchRow => _s('بحث الويب', 'Web search');
  String get connectors => _s('الموصلات', 'Connectors');
  String get modelSheetNote => _s(
    'الموديلات دي متاحة من المزوّدين اللي في التطبيق. تقدر تضيف مزوّد تاني من صفحة النماذج.',
    'These models come from the providers set up in the app. Add another provider from the models page.',
  );
  String get effort => _s('الجهد', 'Effort');
  String get moreModels => _s('كل الموديلات', 'All models');
  String get promptSaved => _s('البرومبت اتحفظ', 'Prompt saved');
  String get builtIn => _s('افتراضي', 'Default');
  String get composerHint => _s(
    'اكتب رسالة، أو / للسياق و @ للمصادر',
    'Message, or use / for context, @ for resources',
  );
  String get homeWelcome => _s('أهلاً', 'Welcome');
  String welcomeName(String name) => _s('أهلاً، $name', 'Welcome, $name');
  String get homeComposerHint => _s('اتكلم مع Lumen...', 'Chat with Lumen...');
  String get webSearchPill => _s('بحث في الويب', 'Search the web');
  String get webSearchOn => _s('البحث شغّال', 'Search is on');
  String get webSearchOff => _s('يدور على الإنترنت', 'Looks things up online');
  String get voiceMode => _s('كلام مباشر', 'Voice mode');
  String get dictate => _s('إملاء', 'Dictate');
  String get listeningNow => _s('بتكلم...', 'Listening...');
  String get replying => _s('Lumen بيرد', 'Lumen is replying');
  String get attachVideo => _s('فيديو', 'Video');
  String get micUnavailable => _s(
    'مفيش صلاحية للمايك على الجهاز ده',
    'No microphone available on this device',
  );
  String get greetingMorning => _s('صباح الخير.', 'Good morning.');
  String get greetingToday =>
      _s('إيه اللي في دماغك النهاردة؟', 'What is on your mind today?');
  String get greetingBuild =>
      _s('يلا نبني حاجة جديدة.', 'Let us build something new.');
  String get greetingAsk => _s('اسألني أي حاجة.', 'Ask me anything.');
  String get searchChats => _s('ابحث في المحادثات', 'Search chats');
  String get findInChat => _s('ابحث في المحادثة', 'Find in chat');
  String get today => _s('النهاردة', 'Today');
  String get findNoMatches => _s('مفيش نتايج', 'No matches');
  String get matchOf => _s('من', 'of');
  String get deleteMessage => _s('امسح الرسالة', 'Delete message');
  String get messageActions => _s('الرسالة', 'Message');
  String get archiveChat => _s('أرشف المحادثة', 'Archive chat');
  String get unarchiveChat => _s('رجّعها من الأرشيف', 'Unarchive');
  String get archiveTitle => _s('الأرشيف', 'Archive');
  String get archiveEmpty => _s('مفيش محادثات في الأرشيف', 'Nothing archived');
  String get starredTitle => _s('المحفوظات', 'Saved');
  String get starredEmpty => _s('لسه محفظتش رسالة', 'Nothing saved yet');
  String get starredNote =>
      _s('الرسايل اللي عملتلها نجمة', 'Messages you starred');
  String get starMessage => _s('احفظ الرسالة', 'Star message');
  String get unstarMessage => _s('شيل النجمة', 'Unstar');
  String get newest => _s('الأحدث', 'Latest');
  String get textSize => _s('حجم الخط', 'Text size');
  String get textSmall => _s('أصغر', 'Smaller');
  String get textLarge => _s('أكبر', 'Bigger');
  String get copyQuote => _s('انسخ كاقتباس', 'Copy as quote');
  String get archivedNote => _s(
    'المحادثات المؤرشفة مخفية من القايمة',
    'Archived chats are hidden from the list',
  );
  String get suggestionExplain => _s('اشرحلي فكرة', 'Explain an idea');
  String get suggestionBuild => _s('ابني صفحة HTML', 'Build an HTML page');
  String get suggestionWrite => _s('اكتبلي رسالة', 'Draft a message');
  String get skip => _s('تخطي', 'Skip');
  String get next => _s('التالي', 'Next');
  String get enterApp => _s('ابدأ الاستخدام', 'Enter');
  String get onboardingWelcome => _s(
    'مساعدك للمحادثة و الكتابة و الكود.',
    'Your assistant for chat, writing and code.',
  );
  String get onboardingLanguageTitle =>
      _s('اختار اللغة', 'Choose your language');
  String get onboardingLanguageBody => _s(
    'هتتغير لغة التطبيق و اتجاه النص فوراً، و تقدر تغيرها بعدين من الإعدادات.',
    'The app language and text direction change right away, and you can change it later in settings.',
  );
  String get onboardingReadyTitle => _s('كل حاجة جاهزة', 'Everything is ready');
  String get onboardingFeatureChat => _s(
    'محادثات بترد كلمة بكلمة، و كل محادثة ليها برومبتها.',
    'Chats that stream word by word, each with its own prompt.',
  );
  String get onboardingFeatureWorkspace => _s(
    'مساحة عمل تحفظ فيها الأكواد و الملفات من الردود.',
    'A workspace that keeps code and files from replies.',
  );
  String get onboardingFeatureModels => _s(
    'نماذج جاهزة من غير مفاتيح، و أي مزوّد متوافق مع OpenAI.',
    'Ready models with no keys, plus any OpenAI-compatible provider.',
  );
  String get voiceRow => _s('صوت التطبيق', 'App voice');
  String get voiceRowNote => _s(
    'دوس تسمع الصوت اللي شغال دلوقتي.',
    'Tap to hear the phone voice. If nothing plays, install an Arabic voice in the device settings.',
  );
  String get voiceModelTitle => _s('صوت Lumen', 'Lumen voice');
  String get voiceModelBody => _s(
    'صوت عربي بيشتغل جوه التطبيق نفسه، من غير نت ومن غير أي حاجة تتسطّب على تليفونك. بينزل مرة واحدة وقت ما تحب.',
    'An Arabic voice that runs inside the app: no network, nothing to install on your phone. It downloads once, when you want it.',
  );
  String get voiceModelReadyBody => _s(
    'الصوت متحمل وجاهز، وبقى هو اللي بيتكلم في التطبيق.',
    'The voice is downloaded and ready, and it is the one the app speaks with.',
  );
  String get voiceModelDownload => _s('نزّل الصوت', 'Download the voice');
  String get voiceModelNotAvailable =>
      _s('الصوت مش متاح دلوقتي', 'Not available yet');
  String get voiceModelDelete => _s('امسحه', 'Delete');
  String voiceModelProgress(int percent) =>
      _s('بيتحمل $percent٪', 'Downloading $percent%');
  String voiceModelSize(String size) =>
      _s('متحمل على الجهاز$size', 'On the device: $size');
  String get voiceModelNote => _s(
    'لو النت قطع، التحميل بيكمل من الأول لما ترجع تجرب. مش بيأثر على أي حاجة تانية في التطبيق.',
    'If the connection drops, try again later. Nothing else in the app is affected.',
  );
  String get voicePickerTitle => _s('صوت Lumen', 'Lumen voice');
  String get voicePickerBody => _s(
    'اختار الصوت اللي يكلّمك. جرّب أي واحد الأول، واللي تختاره هو اللي هيكلّمك بعد كده.',
    'Pick the voice that talks to you. Try any of them first; the one you pick speaks from then on.',
  );
  String get voicePickerNoKey => _s(
    'الصوت الأونلاين مش متظبط في النسخة دي، فالتطبيق بينطق بالصوت المدمج.',
    'The online voice is not set up in this build, so the bundled voice speaks.',
  );
  String get voicePlayOne => _s('سمّعني', 'Play');
  String voiceLeftToday(int n) => _s(
    'فاضل $n طلبات النهاردة. الأمثلة بتتخزن، فتسميعها تاني مش بياخد حصة.',
    '$n requests left today. Samples are cached, so replaying them costs nothing.',
  );
  String get voiceLeftNone => _s(
    'خلصت حصة النهاردة. الصوت المدمج هيشتغل لحد بكرة.',
    'Today is used up. The bundled voice speaks until tomorrow.',
  );
  String get voiceTestTitle => _s('اختبار الصوت', 'Voice check');
  String get voiceTestSpeak => _s('النطق المباشر', 'Speaking out loud');
  String get voiceTestSpeakOk =>
      _s('المحرك نطق الكلام، يبقى الصوت شغال.', 'The engine spoke the words.');
  String get voiceTestRender => _s('تسجيل ملف صوتي', 'Recording to a file');
  String get voiceTestRenderOk => _s(
    'اتسجل ملف فعلاً، يبقى الريكورد هيشتغل.',
    'A file was written, so voice notes will work.',
  );
  String get voiceTestArabic => _s('الأصوات العربية', 'Arabic voices');
  String get voiceTestArabicYes => _s(
    'المحرك بيقول إن العربي متاح.',
    'The engine reports Arabic as available.',
  );
  String get voiceTestArabicNo => _s(
    'مفيش صوت شغال دلوقتي. جرّب تاني بعد شوية.',
    'No Arabic voice installed. Add one in the device text-to-speech settings.',
  );
  String get voiceTestOnline =>
      _s('الصوت المصري الأونلاين', 'Egyptian online voice');
  String voiceTestOnlineOk(String name, int left) => _s(
    '$name شغال، فاضل $left طلبات النهاردة',
    '$name is live, $left requests left today',
  );
  String get voiceTestOnlineOff => _s(
    'مش متظبط في النسخة دي، فالتطبيق بيستعمل الصوت اللي تحته',
    'Not set up in this build, so the app uses the voice below it',
  );
  String get voiceTestBundled => _s('الصوت المدمج', 'Built-in voice');
  String get voiceTestBundledOk => _s(
    'شغال، التطبيق بينطق بالصوت اللي نزّلته',
    'Running: the app speaks with the downloaded voice',
  );
  String get voiceTestBundledOff => _s(
    'مش متحمّل، فالتطبيق بينطق بصوت الموبايل',
    'Not downloaded, so the phone voice speaks',
  );
  String get voiceTestEngine => _s('المحرك', 'Engine');
  String voiceTestChosen(String code) =>
      _s('اللغة المستخدمة $code', 'using $code');
  String get voiceTestHear => _s('سمّعني', 'Hear it');
  String get voiceTestPlayFile => _s('سمّع الملف', 'Play the file');
  String get voiceTestAgain => _s('جرّب تاني', 'Run it again');
  String get voiceTest => _s(
    'أهلاً يا مصطفى، ده صوتي على تليفونك. لو سمعتني يبقى كل حاجة تمام.',
    'Hello, this is my voice on your phone.',
  );
  String get voiceNoteTitle => _s('تسجيل صوتي', 'Voice note');
  String get voiceNoteRecording => _s('بسجّل دلوقتي', 'Recording');
  String get voiceNoteHint => _s(
    'اتكلم عادي، وأول ما تخلص دوس إرسال. التسجيل بيتم على تليفونك.',
    'Just talk, then send. The recording stays on your phone.',
  );
  String get voiceNoteSend => _s('إرسال', 'Send');
  String get voiceNoteDenied =>
      _s('محتاج إذن الميكروفون عشان أسجل', 'Microphone permission is needed');
  String get voiceNoteSettingsHint => _s(
    'افتح إعدادات التليفون واسمح للميكروفون لتطبيق Lumen، وبعدها جرّب تاني.',
    'Allow the microphone for Lumen in the phone settings, then try again.',
  );
  String get voiceNotePlayHint => _s('دوس تسمعها', 'Tap to play');
  String get voiceRecordLabel => _s('ريكورد', 'Record');
  String get reminderCardTitle => _s('التذكير اتضبط', 'Reminder set');
  String get reminderCardOk => _s('تمام', 'Got it');
  String get reminderCardCancel => _s('شيله', 'Remove');
  String stepsWorked(int seconds) =>
      arabic ? 'اشتغلت $seconds ث' : 'Worked for ${seconds}s';
  String secondsShort(int seconds) => arabic ? '$seconds ث' : '${seconds}s';
  String stepsTitle(int n) =>
      arabic ? 'نفّذ $n خطوة' : (n == 1 ? 'Ran 1 step' : 'Ran $n steps');
  String get pinned => _s('مثبتة', 'Pinned');
  String get exportDone =>
      _s('التصدير اتحفظ في مساحة العمل', 'Export saved to the workspace');
  String get noProvider =>
      _s('ضيف مزوّد من الإعدادات', 'Add a provider in settings');
  String get replyLanguageNote => _s(
    'الردود بتجيلك بنفس لغة سؤالك',
    'Replies follow the language you write in',
  );
  String get showMore => _s('المزيد', 'More');
  String get newChatHint => _s('اسأل أي حاجة', 'Ask anything');

  String chatsCount(int n) =>
      arabic ? '${num(n)} محادثة' : (n == 1 ? '1 chat' : '$n chats');
  String messagesCount(int n) =>
      arabic ? '${num(n)} رسالة' : (n == 1 ? '1 message' : '$n messages');
  String get pinnedLabel => _s('مثبتة', 'Pinned');
  String get pinChat => _s('ثبّت المحادثة', 'Pin chat');
  String get unpinChat => _s('شيل التثبيت', 'Unpin chat');
  String get draftPrefix => _s('مسودة: ', 'Draft: ');
  String get searchNoResults => _s('مفيش نتايج', 'No matches');
  String get statistics => _s('الإحصائيات', 'Statistics');
  String get statsChats => _s('محادثات', 'Chats');
  String get statsMessages => _s('رسايل', 'Messages');
  String get statsWords => _s('كلمات', 'Words');
  String get statsDays => _s('أيام نشاط', 'Days active');
  String get statsPinned => _s('محادثات مثبتة', 'Pinned chats');
  String get statsTopModel => _s('أكتر موديل', 'Most used model');
  String get statsLongest => _s('أطول محادثة', 'Longest chat');
  String get statsNone => _s('لسه مفيش', 'Nothing yet');
  String get exportChat => _s('صدّر المحادثة', 'Export chat');
  String get appLock => _s('قفل التطبيق', 'App lock');
  String get appLockOn => _s('مقفول', 'On');
  String get appLockOff => _s('مفتوح', 'Off');
  String get lockChoosePin => _s('اختار ٤ أرقام', 'Choose 4 digits');
  String get lockEnterPin => _s('اكتب الرقم السري', 'Enter your PIN');
  String get lockWrong => _s('الرقم غلط', 'Wrong PIN');
  String get lockSaved => _s('اتقفل', 'Lock is on');
  String get lockRemoved => _s('اتفتح', 'Lock is off');
  String get lockChange => _s('غيّر الرقم', 'Change PIN');
}

class L10nScope extends InheritedWidget {
  const L10nScope({super.key, required this.l10n, required super.child});

  final L10n l10n;

  static L10n of(BuildContext context) {
    final L10nScope? scope = context
        .dependOnInheritedWidgetOfExactType<L10nScope>();
    return scope?.l10n ?? const L10n(false);
  }

  @override
  bool updateShouldNotify(L10nScope oldWidget) =>
      oldWidget.l10n.arabic != l10n.arabic;
}
