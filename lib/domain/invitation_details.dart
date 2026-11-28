import '../l10n/translate.dart';
import 'package:timezone/data/latest.dart' as database;
import 'package:timezone/timezone.dart' as tz;
import 'models.dart';

bool _zonesReady = false;

DateTime eventLocalTime(
  Celebration event,
  DateTime instant, {
  String? timeZone,
}) {
  if (!_zonesReady) {
    database.initializeTimeZones();
    _zonesReady = true;
  }
  try {
    return tz.TZDateTime.from(
      instant,
      tz.getLocation(timeZone ?? event.timeZone),
    );
  } on tz.LocationNotFoundException {
    return instant.toUtc();
  }
}

bool eventEnded(Celebration event, DateTime now) {
  if (event.startsAt == null) return false;
  final day = eventLocalTime(event, event.startsAt!);
  final today = eventLocalTime(event, now);
  return DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).isAfter(DateTime.utc(day.year, day.month, day.day));
}

Uri privateInvitationUri(
  Celebration event,
  String product, {
  String tab = 'invitation',
}) => Uri.https(
  product == 'wedding' ? 'studio.save.thedate.now' : 'crea.thedate.now',
  '/editor/${Uri.encodeComponent(event.id)}',
  {'tab': tab},
);

String? eventCountdown(Celebration event, DateTime now) {
  if (event.startsAt == null) return null;
  final day = eventLocalTime(event, event.startsAt!);
  final today = eventLocalTime(event, now);
  // Compare calendar dates, avoiding daylight-saving days of 23 or 25 hours.
  final days = DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  if (days == 0) return tr("¡Hoy es el día!");
  if (days == 1) return tr("Falta 1 día");
  if (days > 1) return tr("Faltan {v0} días", {'v0': days});
  return tr("Celebración realizada");
}

Uri? generalInvitationUri(Celebration event, String product) {
  final slug = event.slug;
  const reserved = {
    'www',
    'api',
    'app',
    'admin',
    'backoffice',
    'crea',
    'studio',
    'save',
    'mail',
    'static',
    'assets',
    'support',
  };
  if (eventEnded(event, DateTime.now()) ||
      event.publishedAt == null ||
      !{'general', 'wedding'}.contains(product) ||
      !RegExp(r'^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$').hasMatch(slug) ||
      slug.contains('--') ||
      reserved.contains(slug)) {
    return null;
  }
  // Root URL only: never add a guest route, token, query or session.
  return Uri.https(
    '$slug.${product == 'wedding' ? 'save.' : ''}thedate.now',
    '/',
  );
}
