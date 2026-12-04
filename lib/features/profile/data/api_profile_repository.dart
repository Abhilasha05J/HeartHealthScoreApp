import 'package:dio/dio.dart';

import 'package:heart_health_score/features/profile/domain/profile_repository.dart';
import 'package:heart_health_score/features/profile/domain/profile_data.dart';

/// `GET / PUT / PATCH /api/v1/me/profile`.
///
/// Confirmed from real calls:
///   GET (new account) -> 200 {"patient_id": "HHS-U-...", "profile": null}
///   PUT  with a DOB of today -> 422, detail[0].msg = "Value error, age must
///        be between 1 and 120"
///   PATCH before any PUT     -> 404, detail = "No profile yet. Create one
///        with PUT /me/profile first."  (note: detail is a String here)
class ApiProfileRepository implements ProfileRepository {
  ApiProfileRepository(this._dio);

  final Dio _dio;

  @override
  Future<UserProfile?> fetch() async {
    try {
      final res = await _dio.get('/me/profile');
      return _fromResponse(res.data);
    } on DioException catch (e) {
      throw _mapError(e, fallback: "Couldn't load your profile.");
    }
  }

  @override
  Future<UserProfile> save(UserProfile profile, {String? name}) async {
    if (!profile.hasRequiredFields) {
      throw const ProfileException(
        'Sex, date of birth, weight and height are required.',
      );
    }
    try {
      final res = await _dio.put('/me/profile', data: profile.toPutJson(name: name));
      return _fromResponse(res.data) ?? await _refetch();
    } on DioException catch (e) {
      throw _mapError(e, fallback: "Couldn't save your profile.");
    }
  }

  @override
  Future<UserProfile> patch(Map<String, Object?> fields) async {
    try {
      final res = await _dio.patch('/me/profile', data: fields);
      return _fromResponse(res.data) ?? await _refetch();
    } on DioException catch (e) {
      throw _mapError(e, fallback: "Couldn't update your profile.");
    }
  }

  Future<UserProfile> _refetch() async {
    final profile = await fetch();
    if (profile == null) {
      throw const ProfileException("Couldn't read your profile after saving.");
    }
    return profile;
  }

  /// ASSUMPTION (response of PUT/PATCH not yet seen): either the same
  /// `{patient_id, profile: {...}}` wrapper as GET, or the bare profile
  /// object. Anything else returns null and the caller re-fetches.
  UserProfile? _fromResponse(Object? data) {
    if (data is! Map<String, dynamic>) return null;
    final nested = data['profile'];
    if (nested is Map<String, dynamic>) {
      return UserProfile.fromJson(nested, patientId: data['patient_id'] as String?);
    }
    if (data.containsKey('profile')) return null; // explicit null: not onboarded
    if (data.containsKey(ProfileKeys.biologicalSex)) {
      return UserProfile.fromJson(data, patientId: data['patient_id'] as String?);
    }
    return null;
  }

  ProfileException _mapError(DioException e, {required String fallback}) {
    final status = e.response?.statusCode;
    final data = e.response?.data;

    // `detail` is a List of {loc, msg, ...} on 422 but a plain String on
    // other errors (observed on the live server).
    String? detail;
    if (data is Map<String, dynamic>) {
      final d = data['detail'];
      if (d is String) {
        detail = d;
      } else if (d is List && d.isNotEmpty) {
        final first = d.first;
        if (first is Map<String, dynamic> && first['msg'] is String) {
          detail = (first['msg'] as String).replaceFirst('Value error, ', '');
        }
      }
    }

    switch (status) {
      case 404:
        return const ProfileException('Please finish setting up your profile first.');
      case 422:
        return ProfileException(detail ?? 'Some of the entered values look invalid.');
      case 403:
        return const ProfileException('This account cannot edit a patient profile.');
      default:
        if (e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.connectionError) {
          return const ProfileException(
            'Cannot reach the server. Check your connection and try again.',
          );
        }
        return ProfileException(detail ?? fallback);
    }
  }
}