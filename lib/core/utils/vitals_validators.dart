/// Symptoms the risk engine scores. Registration and health checks share it.
const symptomOptions = [
  'Headache',
  'Swelling',
  'Bleeding',
  'Fever',
  'Severe headache',
  'Blurred vision',
  'Chest pain',
  'Breathing difficulty',
  'Severe abdominal pain',
];

/// Form checks that catch typing mistakes. They are not medical limits.
abstract final class Validators {
  static String? required(String? v) =>
      (v == null || v.trim().isEmpty) ? 'Required' : null;

  static String? wholeNumber(String? v, int min, int max) {
    final n = int.tryParse((v ?? '').trim());
    return n == null || n < min || n > max ? 'Enter $min to $max' : null;
  }

  static String? _between(String? v, double min, double max) {
    final n = double.tryParse((v ?? '').trim());
    return n == null || !n.isFinite || n < min || n > max
        ? 'Enter ${min.toInt()} to ${max.toInt()}'
        : null;
  }

  static String? weight(String? v) => _between(v, 25, 200);

  static String? hemoglobin(String? v) => _between(v, 2, 20);

  static String? bloodPressure(String? v) {
    final match =
        RegExp(r'^(\d{2,3})\s*/\s*(\d{2,3})$').firstMatch((v ?? '').trim());
    if (match == null) return 'Use the form 120/80';
    final top = int.parse(match[1]!);
    final bottom = int.parse(match[2]!);
    return top < 50 || top > 300 || bottom < 30 || bottom > 200 || top <= bottom
        ? 'Check this reading'
        : null;
  }
}
