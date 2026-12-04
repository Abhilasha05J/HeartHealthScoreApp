import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'package:heart_health_score/features/onboarding/domain/onboarding_data.dart';
import 'package:heart_health_score/features/onboarding/domain/onboarding_exception.dart';
import 'package:heart_health_score/features/onboarding/domain/onboarding_repository.dart';
import 'package:heart_health_score/features/profile/domain/profile_repository.dart';
import 'package:heart_health_score/features/profile/domain/profile_data.dart';

/// Onboarding submit = `PUT /me/profile` (source of truth for "onboarded"),
/// then `PATCH /me/profile` for the contact section. No encounter is
/// created here: the first score comes from the Assessment.
class ApiOnboardingRepository implements OnboardingRepository {
  ApiOnboardingRepository(
      this._dio,
      this._profiles, {
        required this.userEmail,
      });

  final Dio _dio;
  final ProfileRepository _profiles;
  final String? Function() userEmail;

  @override
  Future<void> submitOnboarding(OnboardingData data, {bool includeVitals = true}) async {
    final profile = UserProfile(
      biologicalSex: data.sex,
      dateOfBirth: data.dateOfBirth,
      weightKg: data.weightKg,
      heightCm: data.heightCm,
      sleepBand: bucketSleep(data.sleepBand, data.customSleepHours),
      activityBand: data.activityBand == ActivityBand.custom ? null : data.activityBand,
      // Skipped vitals are omitted so the server stores null, not defaults.
      sbp: includeVitals ? data.systolic : null,
      dbp: includeVitals ? data.diastolic : null,
      restingHr: includeVitals ? data.restingHeartRate : null,
    );

    if (!profile.hasRequiredFields) {
      throw const OnboardingException(
        'Please complete your profile details (sex, date of birth, weight and height).',
      );
    }

    try {
      final saved = await _profiles.save(profile, name: data.fullName);
      if (kDebugMode) debugPrint('[ONBOARD] profile saved: age=${saved.age} bmi=${saved.bmi}');
    } on ProfileException catch (e) {
      throw OnboardingException(e.message);
    }

    await _saveContact(data);
  }

  /// Non-fatal: the profile is already saved, so a contact failure must not
  /// bounce the user back into onboarding. Only non-empty keys are sent
  /// (the API treats "" as "clear"), and `notification_preferences` is left
  /// untouched, so notifications stay off until the user turns them on.
  ///
  /// `contact.email` is the *notification* email, separate from the login
  /// email; it is seeded with the login email here and stays editable.
  Future<void> _saveContact(OnboardingData data) async {
    final phone = data.phone?.trim() ?? '';
    final email = userEmail()?.trim() ?? '';

    final contact = <String, dynamic>{
      if (phone.isNotEmpty) 'phone': phone,
      if (email.isNotEmpty) 'email': email,
    };
    if (contact.isEmpty) return;

    try {
      await _dio.patch('/me/profile', data: {'contact': contact});
    } on DioException catch (e) {
      if (kDebugMode) {
        debugPrint('[ONBOARD] contact not saved status=${e.response?.statusCode} '
            'body=${e.response?.data}');
      }
    }
  }
}