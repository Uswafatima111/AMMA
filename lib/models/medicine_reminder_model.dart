import 'package:cloud_firestore/cloud_firestore.dart';

class MedicineReminderModel {
  final String id;
  final String motherId;
  final String medicineName;
  final String instructions;
  final DateTime startDate;
  final DateTime endDate;
  final String reminderTime;
  final bool active;
  final DateTime? createdAt;
  final String createdBy;

  /// False for things like drinking water or walking.
  final bool isMedicine;

  const MedicineReminderModel({
    required this.id,
    required this.motherId,
    required this.medicineName,
    required this.instructions,
    required this.startDate,
    required this.endDate,
    required this.reminderTime,
    required this.active,
    this.createdAt,
    this.createdBy = '',
    this.isMedicine = true,
  });

  /// Dates are stored as UTC midnight, so only their UTC parts are the day.
  static DateTime _day(DateTime value) {
    final utc = value.toUtc();
    return DateTime(utc.year, utc.month, utc.day);
  }

  DateTime get firstDay => _day(startDate);
  DateTime get lastDay => _day(endDate);

  bool isFinished(DateTime now) =>
      lastDay.isBefore(DateTime(now.year, now.month, now.day));

  factory MedicineReminderModel.fromMap(String id, Map<String, dynamic> data) {
    DateTime? date(Object? value) => value is Timestamp
        ? value.toDate()
        : value is DateTime
        ? value
        : null;
    final start = date(data['startDate']);
    final end = date(data['endDate']);
    final created = date(data['createdAt']);
    final motherId = data['motherId'];
    final medicineName = data['medicineName'];
    final instructions = data['instructions'];
    final reminderTime = data['reminderTime'];
    final active = data['active'];
    final isMedicine = data['kind'] != 'other';
    if (id.isEmpty ||
        motherId is! String ||
        motherId.isEmpty ||
        medicineName is! String ||
        medicineName.trim().isEmpty ||
        instructions is! String ||
        (isMedicine && instructions.trim().isEmpty) ||
        start == null ||
        end == null ||
        // Null until the server confirms a new reminder, so only its absence
        // means the record is damaged.
        !data.containsKey('createdAt') ||
        reminderTime is! String ||
        !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(reminderTime) ||
        active is! bool) {
      throw FormatException(
        'Medicine reminder record is missing valid required fields.',
      );
    }
    if (DateTime.utc(
      start.year,
      start.month,
      start.day,
    ).isAfter(DateTime.utc(end.year, end.month, end.day))) {
      throw FormatException('Medicine reminder end date precedes start date.');
    }
    return MedicineReminderModel(
      id: id,
      motherId: motherId,
      medicineName: medicineName,
      instructions: instructions,
      startDate: start,
      endDate: end,
      reminderTime: reminderTime,
      active: active,
      createdAt: created,
      createdBy: '${data['createdBy'] ?? ''}',
      isMedicine: isMedicine,
    );
  }
}
