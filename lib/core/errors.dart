/// What a failure sounds like to him.
///
/// The raw exception is plumbing: "HTTP 402", a socket error, a stack trace.
/// He cannot act on any of it, and on an Arabic screen it reads as an app that
/// came apart at the moment something went wrong. Everything user-facing goes
/// through here instead, and the technical line stays in the logs.
String friendlyError(Object error) {
  final String raw = error.toString();
  final String lower = raw.toLowerCase();

  if (lower.contains('402') ||
      lower.contains('quota') ||
      lower.contains('429')) {
    return 'المزوّد مش راضي يرد دلوقتي (الكوتا خلصت). جرّب مزوّد تاني من صفحة الموديلات، أو جرّب بعد شوية.';
  }
  if (lower.contains('401') || lower.contains('403')) {
    return 'المفتاح مش مقبول. راجع المفتاح في صفحة المفاتيح.';
  }
  if (lower.contains('404')) {
    return 'الموديل مش موجود عند المزوّد ده. اختار موديل تاني.';
  }
  if (lower.contains('500') ||
      lower.contains('502') ||
      lower.contains('503') ||
      lower.contains('504')) {
    return 'السيرفر واقع دلوقتي. جرّب تاني بعد شوية.';
  }
  if (lower.contains('timeout') || lower.contains('timed out')) {
    return 'الرد اتأخر زيادة عن اللزوم. جرّب تاني.';
  }
  if (lower.contains('socket') ||
      lower.contains('network') ||
      lower.contains('connection') ||
      lower.contains('failed host lookup') ||
      lower.contains('handshake')) {
    return 'النت مش واصل. اتأكد من الاتصال وجرّب تاني.';
  }
  if (raw.trim().isEmpty) {
    return 'حصلت مشكلة ومفيش تفاصيل. جرّب تاني.';
  }
  return 'حصلت مشكلة. جرّب تاني.';
}

/// True when a failure is really about the connection, so a caller can choose
/// to say something narrower than the generic line.
bool isOffline(Object error) {
  final String lower = error.toString().toLowerCase();
  return lower.contains('socket') ||
      lower.contains('network') ||
      lower.contains('failed host lookup') ||
      lower.contains('handshake');
}
