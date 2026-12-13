/// The commit this build was cut from.
///
/// CI passes the short sha with `--dart-define`; a local run leaves it empty,
/// which is why the About page only shows the line when it has one. It exists
/// so he can tell whether the APK he just installed is the one he was sent.
///
/// A test may set it to a fixed value to shoot the line, so it is a variable
/// rather than a const.
String kBuildStamp = const String.fromEnvironment('LUMEN_BUILD');
