import '../core/constants/app_enums.dart';

class MotherModel {
  final String id;
  final String name;
  final int age;
  final String phone;
  final int gestationalWeeks;
  final String bloodPressure;
  final double weight;
  final double hemoglobin;
  final List<String> symptoms;
  final String emergencyContact;
  final RiskLevel riskLevel;
  final String assignedAshaId;
  final DateTime createdAt;

  /// Score of her latest check, 0 to 100. 0 when it was never stored.
  final int riskScore;

  /// Code she links her own login with, and whether she has used it.
  final String? linkCode;
  bool get hasLogin => patientUid != null;
  final String? patientUid;

  /// Her latest readings. Registration counts as the first check.
  final DateTime? lastCheckAt;

  const MotherModel({
    required this.id,
    required this.name,
    required this.age,
    required this.phone,
    required this.gestationalWeeks,
    required this.bloodPressure,
    required this.weight,
    required this.hemoglobin,
    required this.symptoms,
    required this.emergencyContact,
    required this.riskLevel,
    required this.assignedAshaId,
    required this.createdAt,
    this.riskScore = 0,
    this.linkCode,
    this.patientUid,
    this.lastCheckAt,
  });

  /// Most urgent first: risk level, then score, then name.
  static int byUrgency(MotherModel a, MotherModel b) {
    final level = b.riskLevel.index.compareTo(a.riskLevel.index);
    if (level != 0) return level;
    final score = b.riskScore.compareTo(a.riskScore);
    if (score != 0) return score;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }
}
