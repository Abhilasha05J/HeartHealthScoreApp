import 'package:equatable/equatable.dart';

import 'package:heart_health_score/core/utils/app_dates.dart';
import 'package:heart_health_score/features/onboarding/domain/onboarding_data.dart';

/// JSON keys of `/me/profile` (PUT body, PATCH body, GET response).
abstract class ProfileKeys {
  ProfileKeys._();

  static const name = 'name';
  static const biologicalSex = 'biological_sex';
  static const dateOfBirth = 'date_of_birth';
  static const weightKg = 'weight_kg';
  static const heightCm = 'height_cm';
  static const sleepOption = 'sleep_option';
  static const activityOption = 'activity_option';
  static const sbp = 'sbp';
  static const dbp = 'dbp';
  static const restingHr = 'resting_hr';
  static const notificationPreferences = 'notification_preferences';
  static const emergencyContact = 'emergency_contact';
}

/// Maps UI enums <-> the backend's string enums.
abstract class ProfileWire {
  ProfileWire._();

  static String? sex(BiologicalSex? value) => switch (value) {
    BiologicalSex.female => 'Female',
    BiologicalSex.male => 'Male',
    null => null,
  };

  /// ASSUMPTION: the backend also allows 'Intersex / other' and 'Unknown',
  /// but the UI only has Female/Male, so those read back as null.
  static BiologicalSex? sexFrom(String? wire) => switch (wire) {
    'Female' => BiologicalSex.female,
    'Male' => BiologicalSex.male,
    _ => null,
  };

  static String? sleep(SleepBand? band) => switch (band) {
    SleepBand.lessThan6 => 'under_6',
    SleepBand.sixToEight => '6_to_8',
    SleepBand.eightToTen => '8_to_10',
    SleepBand.moreThan10 => 'over_10',
    _ => null, // custom must be bucketed first, see [bucketSleep]
  };

  static SleepBand? sleepFrom(String? wire) => switch (wire) {
    'under_6' => SleepBand.lessThan6,
    '6_to_8' => SleepBand.sixToEight,
    '8_to_10' => SleepBand.eightToTen,
    'over_10' => SleepBand.moreThan10,
    _ => null,
  };

  static String? activity(ActivityBand? band) => switch (band) {
    ActivityBand.mostlySitting => 'mostly_sitting',
    ActivityBand.oftenStanding => 'often_standing',
    ActivityBand.regularlyWalking => 'regularly_walking',
    ActivityBand.physicallyIntense => 'physically_intense',
  // custom hours has no equivalent: the API only takes lifestyle types
    _ => null,
  };

  static ActivityBand? activityFrom(String? wire) => switch (wire) {
    'mostly_sitting' => ActivityBand.mostlySitting,
    'often_standing' => ActivityBand.oftenStanding,
    'regularly_walking' => ActivityBand.regularlyWalking,
    'physically_intense' => ActivityBand.physicallyIntense,
    _ => null,
  };
}

/// The API only accepts four sleep buckets, so typed-in hours are bucketed.
/// ASSUMPTION: the chips ("6 - 8 hours" / "8 - 10 hours") both contain 8;
/// exactly 8h is put in 8_to_10.
SleepBand? bucketSleep(SleepBand? band, double? customHours) {
  if (customHours != null) {
    if (customHours < 6) return SleepBand.lessThan6;
    if (customHours < 8) return SleepBand.sixToEight;
    if (customHours <= 10) return SleepBand.eightToTen;
    return SleepBand.moreThan10;
  }
  return band == SleepBand.custom ? null : band;
}

class EmergencyContact extends Equatable {
  const EmergencyContact({
    this.name = '',
    this.relation = '',
    this.phone = '',
    this.email = '',
  });

  final String name;
  final String relation;
  final String phone;
  final String email;

  bool get isEmpty =>
      name.isEmpty && relation.isEmpty && phone.isEmpty && email.isEmpty;

  factory EmergencyContact.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const EmergencyContact();
    final contact = json['contact'];
    final c = contact is Map<String, dynamic> ? contact : const <String, dynamic>{};
    return EmergencyContact(
      name: (json['name'] as String?) ?? '',
      relation: (json['relation'] as String?) ?? '',
      phone: (c['phone'] as String?) ?? '',
      email: (c['email'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'relation': relation,
    'contact': {'email': email, 'phone': phone},
  };

  @override
  List<Object?> get props => [name, relation, phone, email];
}

/// The signed-in patient's profile as stored by the backend.
class UserProfile extends Equatable {
  const UserProfile({
    this.patientId,
    this.biologicalSex,
    this.dateOfBirth,
    this.weightKg,
    this.heightCm,
    this.sleepBand,
    this.activityBand,
    this.sbp,
    this.dbp,
    this.restingHr,
    this.serverAge,
    this.serverBmi,
    this.emailNotifications,
    this.pushNotifications,
    this.emergencyContact = const EmergencyContact(),
  });

  final String? patientId;
  final BiologicalSex? biologicalSex;
  final DateTime? dateOfBirth;
  final double? weightKg;
  final double? heightCm;
  final SleepBand? sleepBand;
  final ActivityBand? activityBand;
  final int? sbp;
  final int? dbp;
  final int? restingHr;

  /// Derived by the server on every read; never sent back.
  final int? serverAge;
  final double? serverBmi;

  final bool? emailNotifications;
  final bool? pushNotifications;
  final EmergencyContact emergencyContact;

  bool get hasRequiredFields =>
      biologicalSex != null &&
          dateOfBirth != null &&
          weightKg != null &&
          heightCm != null;

  /// Computed from the DOB so it never goes stale; falls back to the server's.
  int? get age => dateOfBirth != null ? ageFromDob(dateOfBirth!) : serverAge;

  double? get bmi {
    if (serverBmi != null) return serverBmi;
    final w = weightKg, h = heightCm;
    if (w == null || h == null || h == 0) return null;
    final m = h / 100;
    return double.parse((w / (m * m)).toStringAsFixed(1));
  }

  factory UserProfile.fromJson(Map<String, dynamic> json, {String? patientId}) {
    return UserProfile(
      patientId: patientId,
      biologicalSex: ProfileWire.sexFrom(json[ProfileKeys.biologicalSex] as String?),
      dateOfBirth: DateTime.tryParse(json[ProfileKeys.dateOfBirth] as String? ?? ''),
      weightKg: (json[ProfileKeys.weightKg] as num?)?.toDouble(),
      heightCm: (json[ProfileKeys.heightCm] as num?)?.toDouble(),
      sleepBand: ProfileWire.sleepFrom(json[ProfileKeys.sleepOption] as String?),
      activityBand: ProfileWire.activityFrom(json[ProfileKeys.activityOption] as String?),
      sbp: (json[ProfileKeys.sbp] as num?)?.toInt(),
      dbp: (json[ProfileKeys.dbp] as num?)?.toInt(),
      restingHr: (json[ProfileKeys.restingHr] as num?)?.toInt(),
      // ASSUMPTION: server-derived keys are named `age` and `bmi`
      // (the endpoint docs say "age and bmi are derived on every read").
      serverAge: (json['age'] as num?)?.toInt(),
      serverBmi: (json['bmi'] as num?)?.toDouble(),
      emailNotifications: (json[ProfileKeys.notificationPreferences] is Map<String, dynamic>)
          ? (json[ProfileKeys.notificationPreferences] as Map<String, dynamic>)['email'] as bool?
          : null,
      pushNotifications: (json[ProfileKeys.notificationPreferences] is Map<String, dynamic>)
          ? (json[ProfileKeys.notificationPreferences] as Map<String, dynamic>)['push'] as bool?
          : null,
      emergencyContact: EmergencyContact.fromJson(json[ProfileKeys.emergencyContact]),
    );
  }

  /// Body for `PUT /me/profile`. Omitted keys are stored as null (skipped
  /// answers). Throws if a required field is missing — check
  /// [hasRequiredFields] first.
  Map<String, dynamic> toPutJson({String? name}) {
    assert(hasRequiredFields, 'PUT /me/profile needs sex, DOB, weight, height');
    return {
      if (name != null && name.trim().isNotEmpty) ProfileKeys.name: name.trim(),
      ProfileKeys.biologicalSex: ProfileWire.sex(biologicalSex),
      ProfileKeys.dateOfBirth: toApiDate(dateOfBirth!),
      ProfileKeys.weightKg: weightKg,
      ProfileKeys.heightCm: heightCm,
      if (ProfileWire.sleep(sleepBand) != null)
        ProfileKeys.sleepOption: ProfileWire.sleep(sleepBand),
      if (ProfileWire.activity(activityBand) != null)
        ProfileKeys.activityOption: ProfileWire.activity(activityBand),
      if (sbp != null) ProfileKeys.sbp: sbp,
      if (dbp != null) ProfileKeys.dbp: dbp,
      if (restingHr != null) ProfileKeys.restingHr: restingHr,
      if (emailNotifications != null && pushNotifications != null)
        ProfileKeys.notificationPreferences: {
          'email': emailNotifications,
          'push': pushNotifications,
        },
      if (!emergencyContact.isEmpty) ProfileKeys.emergencyContact: emergencyContact.toJson(),

    };
  }

  @override
  List<Object?> get props => [
    patientId,
    biologicalSex,
    dateOfBirth,
    weightKg,
    heightCm,
    sleepBand,
    activityBand,
    sbp,
    dbp,
    restingHr,
    serverAge,
    serverBmi,
  ];
}