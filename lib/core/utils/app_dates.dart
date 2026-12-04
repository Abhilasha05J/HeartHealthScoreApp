/// Whole years between [dob] and [now] (defaults to today).
///
/// Mirrors how the backend validates `date_of_birth`: "age must be between
/// 1 and 120" (a DOB of today returns 422).
int ageFromDob(DateTime dob, {DateTime? now}) {
  final today = now ?? DateTime.now();
  var age = today.year - dob.year;
  if (today.month < dob.month ||
      (today.month == dob.month && today.day < dob.day)) {
    age--;
  }
  return age;
}

/// `YYYY-MM-DD`, the format `/me/profile` expects for `date_of_birth`.
String toApiDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';