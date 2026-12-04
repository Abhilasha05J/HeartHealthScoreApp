/// Time helpers for the wearable / water API.
///
/// The backend returns 422 for any time without an offset. Flutter's
/// DateTime.toIso8601String() leaves the offset out for local times, so
/// every time sent to the API goes through [isoWithOffset].

String _two(int n) => n.toString().padLeft(2, '0');

/// 2026-12-04T00:10:00+05:30 (local time with the phone's offset, no
/// fractional seconds).
String isoWithOffset(DateTime t) {
  final l = t.toLocal();
  final o = l.timeZoneOffset;
  final sign = o.isNegative ? '-' : '+';
  final oh = _two(o.inHours.abs());
  final om = _two(o.inMinutes.abs() % 60);
  return '${l.year.toString().padLeft(4, '0')}-${_two(l.month)}-${_two(l.day)}'
      'T${_two(l.hour)}:${_two(l.minute)}:${_two(l.second)}$sign$oh:$om';
}

/// YYYY-MM-DD in the phone's local time.
String dateOnly(DateTime t) {
  final l = t.toLocal();
  return '${l.year.toString().padLeft(4, '0')}-${_two(l.month)}-${_two(l.day)}';
}
