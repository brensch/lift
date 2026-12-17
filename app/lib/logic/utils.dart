import 'package:flutter/services.dart';
import 'package:passkeys/exceptions.dart';
import '../gen/copy.dart';
import 'clock.dart';

String formatPlatformError(PlatformException error) {
  final message = error.message?.trim();
  if (message == null || message.isEmpty) {
    return copy.errors.platform.replaceAll('{code}', error.code);
  }
  return '${copy.errors.platform.replaceAll('{code}', error.code)}: $message';
}

String formatPasskeyError(AuthenticatorException error) {
  if (error is DomainNotAssociatedException) {
    return _passkeyError('domain-not-associated', error.message);
  }
  if (error is TimeoutException) {
    return _passkeyError('timeout', error.message);
  }
  if (error is UnhandledAuthenticatorException) {
    return _passkeyError(error.code, error.message, error.details);
  }
  if (error is PasskeyAuthCancelledException) {
    return _passkeyError('cancelled', copy.passkeyErrors.cancelled);
  }
  if (error is NoCredentialsAvailableException) {
    return _passkeyError(
      'no-credentials-available',
      copy.passkeyErrors.noneFound,
    );
  }
  if (error is ExcludeCredentialsCanNotBeRegisteredException) {
    return _passkeyError(
      'exclude-credentials-match',
      copy.passkeyErrors.alreadyRegistered,
    );
  }
  if (error is DeviceNotSupportedException) {
    return _passkeyError(
      'device-not-supported',
      copy.passkeyErrors.notSupported,
    );
  }
  if (error is MissingGoogleSignInException) {
    return _passkeyError(
      'android-missing-google-sign-in',
      copy.passkeyErrors.googleSignIn,
    );
  }
  if (error is SyncAccountNotAvailableException) {
    return _passkeyError(
      'android-sync-account-not-available',
      copy.passkeyErrors.syncUnavailable,
    );
  }
  if (error is NoCreateOptionException) {
    return _passkeyError('android-no-create-option', error.message);
  }
  if (error is MalformedBase64Url) {
    return _passkeyError('malformed-base64url', error.toString());
  }
  return _passkeyError(error.runtimeType.toString(), error.toString());
}

String _passkeyError(String code, String? message, [Object? details]) {
  final detailText = details == null ? '' : ' [$details]';
  final messageText = message == null || message.trim().isEmpty
      ? copy.passkeyErrors.failed
      : message.trim();
  return copy.passkeyErrors.withCode
      .replaceAll('{code}', code)
      .replaceAll('{message}', '$messageText$detailText');
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "Oct": a month, short.
String shortMonth(DateTime d) => _months[d.month - 1];

/// Whole calendar days from [a]'s date to [b]'s, ignoring the time of day.
/// Counted on UTC dates, so a daylight-saving change (a 23- or 25-hour
/// day) never makes it one short.
int calendarDaysBetween(DateTime a, DateTime b) => DateTime.utc(
  b.year,
  b.month,
  b.day,
).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// "Oct 3": a day as the charts and plan reasons show it.
String shortDate(DateTime d) => '${_months[d.month - 1]} ${d.day}';

/// "Oct 3", or "Oct 3, 2024" outside this year.
String dayDate(DateTime d) =>
    d.year == Clock.now().year ? shortDate(d) : '${shortDate(d)}, ${d.year}';

/// "2026/12/09": a day in figures, as a list of sessions dates its rows.
String numericDate(DateTime d) =>
    '${d.year}/${d.month.toString().padLeft(2, '0')}/'
    '${d.day.toString().padLeft(2, '0')}';

/// "October 2026": a month heading.
String monthYear(DateTime d) => '${_monthNames[d.month - 1]} ${d.year}';

/// A chart's date label: "Oct 3", or "Oct '25" on an axis spanning a year.
String axisDate(DateTime d, {required bool withYear}) => withYear
    ? "${_months[d.month - 1]} '${(d.year % 100).toString().padLeft(2, '0')}"
    : shortDate(d);

/// A date axis's labels, at [from], halfway and [to]: null where one would
/// repeat its neighbour's, as on a span of a day or two ("Dec 4, Dec 5,
/// Dec 5"). The ends always show; the middle only when it says something
/// neither end does.
List<String?> spanAxisLabels(
  DateTime from,
  DateTime to, {
  required bool withYear,
}) {
  final mid = from.add(to.difference(from) ~/ 2);
  final first = axisDate(from, withYear: withYear);
  final middle = axisDate(mid, withYear: withYear);
  final last = axisDate(to, withYear: withYear);
  return [
    first,
    middle == first || middle == last ? null : middle,
    last == first ? null : last,
  ];
}

/// The spans a progress chart can show, longest first; null days is all
/// of it.
const chartWindows = <({String label, int? days})>[
  (label: 'All', days: null),
  (label: '1Y', days: 365),
  (label: '6M', days: 183),
  (label: '3M', days: 92),
  (label: '1M', days: 31),
];

/// The span a chart covers for `window` (an index into [chartWindows]):
/// that long before now, or for all time from `first`. Never under a day.
({DateTime from, DateTime to}) chartSpan(int window, DateTime? first) {
  final to = Clock.now();
  final days = chartWindows[window].days;
  var from = days != null ? to.subtract(Duration(days: days)) : (first ?? to);
  if (to.difference(from) < const Duration(days: 1)) {
    from = to.subtract(const Duration(days: 1));
  }
  return (from: from, to: to);
}

/// How long to wait before retry number [failures] (from 0) of a call to
/// the server that failed: 5 s, doubling, at most 5 minutes.
Duration retryDelay(int failures) {
  const most = Duration(minutes: 5);
  final wait = Duration(seconds: 5 << failures.clamp(0, 6));
  return wait > most ? most : wait;
}

/// A day as History says it: today, yesterday, so many days ago, last
/// week, or the date.
String relativeDay(DateTime d) {
  final days = calendarDaysBetween(d, Clock.now());
  final h = copy.history;
  if (days == 0) return h.today;
  if (days == 1) return h.yesterday;
  if (days < 7) return h.daysAgo.replaceAll('{days}', '$days');
  if (days < 14) return h.lastWeek;
  return '${d.month}/${d.day}/${d.year}';
}
