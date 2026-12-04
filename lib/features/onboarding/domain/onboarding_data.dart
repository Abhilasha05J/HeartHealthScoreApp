import 'package:equatable/equatable.dart';
import 'package:heart_health_score/core/utils/app_dates.dart';
enum BiologicalSex { female, male }

enum SleepBand { lessThan6, sixToEight, eightToTen, moreThan10, custom }


enum ActivityBand { mostlySitting, oftenStanding, regularlyWalking, physicallyIntense, custom }


class OnboardingData extends Equatable {
  const OnboardingData({
    this.fullName,
    this.phone,
    this.sex,
    this.dateOfBirth,
    this.weightKg,
    this.heightCm,
    this.sleepBand,
    this.customSleepHours,
    this.activityBand,
    this.customActivityHours,
    this.systolic = 120,
    this.diastolic = 80,
    this.restingHeartRate = 72,
  });

  final String? fullName;
  final String? phone;
  final BiologicalSex? sex;
  final DateTime? dateOfBirth;
  int? get age => dateOfBirth == null ? null : ageFromDob(dateOfBirth!);
  final double? weightKg;
  final double? heightCm;

  final SleepBand? sleepBand;
  final double? customSleepHours;

  final ActivityBand? activityBand;
  final double? customActivityHours;

  final int systolic;
  final int diastolic;
  final int restingHeartRate;

  bool get isProfileComplete => fullName != null && fullName!.isNotEmpty && sex != null && dateOfBirth != null;
  double? get bmi {
    if (weightKg == null || heightCm == null || heightCm == 0) return null;
    final heightM = heightCm! / 100;
    final value = double.parse((weightKg! / (heightM * heightM)).toStringAsFixed(1));
    return (value < 10 || value > 60) ? null : value;
  }

  OnboardingData copyWith({
    String? fullName,
    String? phone,
    BiologicalSex? sex,
    DateTime? dateOfBirth,
    double? weightKg,
    double? heightCm,
    SleepBand? sleepBand,
    double? customSleepHours,
    ActivityBand? activityBand,
    double? customActivityHours,
    int? systolic,
    int? diastolic,
    int? restingHeartRate,
  }) {
    return OnboardingData(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      sex: sex ?? this.sex,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      weightKg: weightKg ?? this.weightKg,
      heightCm: heightCm ?? this.heightCm,
      sleepBand: sleepBand ?? this.sleepBand,
      customSleepHours: customSleepHours ?? this.customSleepHours,
      activityBand: activityBand ?? this.activityBand,
      customActivityHours: customActivityHours ?? this.customActivityHours,
      systolic: systolic ?? this.systolic,
      diastolic: diastolic ?? this.diastolic,
      restingHeartRate: restingHeartRate ?? this.restingHeartRate,
    );
  }

  @override
  List<Object?> get props => [
    fullName,
    phone,
    sex,
    age,
    weightKg,
    heightCm,
    sleepBand,
    customSleepHours,
    activityBand,
    customActivityHours,
    systolic,
    diastolic,
    restingHeartRate,
  ];
}