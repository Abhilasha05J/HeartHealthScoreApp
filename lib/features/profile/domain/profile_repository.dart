import 'profile_data.dart';

/// Profile-call failure with a message already safe to show the user.
class ProfileException implements Exception {
  const ProfileException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class ProfileRepository {
  /// `GET /me/profile`. Null means the patient has not completed onboarding
  /// (the API returns `{patient_id, profile: null}`).
  Future<UserProfile?> fetch();

  /// `PUT /me/profile` — creates or replaces the whole profile. Keys not
  /// set on [profile] are stored as null. [name], if given, renames the
  /// account (it is not stored on the profile).
  Future<UserProfile> save(UserProfile profile, {String? name});

  /// `PATCH /me/profile` — send only what changed, keyed by [ProfileKeys].
  /// A value of `null` clears that field; the four required fields (sex,
  /// DOB, weight, height) cannot be cleared. Fails with 404 if no profile
  /// exists yet.
  Future<UserProfile> patch(Map<String, Object?> fields);
}