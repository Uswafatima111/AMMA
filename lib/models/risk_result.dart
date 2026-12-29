import '../core/constants/app_enums.dart';

class RiskResult {
  final RiskLevel riskLevel;

  /// 0 to 100. Orders mothers who share a risk level.
  final int score;
  final List<String> matchedRules;
  final String explanation;
  final String recommendation;
  final String ruleVersion;
  final DateTime timestamp;

  const RiskResult({
    required this.riskLevel,
    required this.score,
    required this.matchedRules,
    required this.explanation,
    required this.recommendation,
    required this.ruleVersion,
    required this.timestamp,
  });
}