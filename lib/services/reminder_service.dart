import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Stores reminders that an ASHA, or the mother herself, entered.
class ReminderService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  ReminderService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  static final _time = RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$');

  static void validateReminder({
    required String motherId,
    required String medicineName,
    required String instructions,
    required DateTime startDate,
    required DateTime endDate,
    required String reminderTime,
    bool isMedicine = true,
  }) {
    if (motherId.trim().isEmpty ||
        motherId.length > 200 ||
        medicineName.trim().isEmpty ||
        (isMedicine && instructions.trim().isEmpty)) {
      throw ArgumentError(
        'Mother, medicine name, and supplied instructions are required.',
      );
    }
    if (medicineName.length > 120 || instructions.length > 1000) {
      throw ArgumentError('Reminder text exceeds the supported length.');
    }
    if (_dateOnly(startDate).isAfter(_dateOnly(endDate))) {
      throw ArgumentError('Reminder end date must not precede its start date.');
    }
    if (!_time.hasMatch(reminderTime)) {
      throw ArgumentError('Reminder time must use 24-hour HH:mm format.');
    }
  }

  static String reminderDocumentId({
    required String motherId,
    required String medicineName,
    required DateTime startDate,
    required DateTime endDate,
    required String reminderTime,
  }) {
    final identity = [
      motherId.trim(),
      medicineName.trim().toLowerCase(),
      _dateOnly(startDate).toIso8601String(),
      _dateOnly(endDate).toIso8601String(),
      reminderTime,
    ].join('|');
    return 'rem_${base64Url.encode(utf8.encode(identity)).replaceAll('=', '')}';
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  static bool isAssignedAsha({
    required String uid,
    required String role,
    required String? assignedAshaId,
  }) => uid.isNotEmpty && role == 'asha' && assignedAshaId == uid;

  String _uid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('Authentication required.');
    }
    return uid;
  }

  /// Checks that this user is the mother's ASHA or the mother herself, and
  /// returns whether it is the ASHA.
  Future<bool> _requireAccess(String uid, Object? motherId) async {
    if (motherId is! String || motherId.isEmpty) {
      throw StateError('Reminder mother is missing.');
    }
    final user = await _firestore.collection('users').doc(uid).get();
    final snapshot = await _firestore.collection('mothers').doc(motherId).get();
    final mother = snapshot.data();
    final role = user.data()?['role']?.toString() ?? '';
    if (mother != null) {
      if (isAssignedAsha(
        uid: uid,
        role: role,
        assignedAshaId: mother['assignedAshaId'] as String?,
      )) {
        return true;
      }
      final patientUid = mother['patientUid'];
      if (role == 'patient' &&
          (patientUid == uid || (patientUid == null && motherId == uid))) {
        return false;
      }
    }
    throw StateError('This mother is not linked to your login.');
  }

  /// Creates one stored reminder. The ASHA or the mother supplies the text;
  /// no medicine, dose, or frequency is recommended by this service.
  Future<String> createReminder({
    required String motherId,
    required String medicineName,
    required String instructions,
    required DateTime startDate,
    required DateTime endDate,
    required String reminderTime,
    bool isMedicine = true,
  }) async {
    validateReminder(
      motherId: motherId,
      medicineName: medicineName,
      instructions: instructions,
      startDate: startDate,
      endDate: endDate,
      reminderTime: reminderTime,
      isMedicine: isMedicine,
    );
    final uid = _uid();
    final byAsha = await _requireAccess(uid, motherId);
    final reminders = _firestore.collection('medicine_reminders');
    // An ASHA's repeated save must not create a second copy. A mother may
    // delete hers, so those need no fixed ID.
    final ref = byAsha
        ? reminders.doc(
            reminderDocumentId(
              motherId: motherId,
              medicineName: medicineName,
              startDate: startDate,
              endDate: endDate,
              reminderTime: reminderTime,
            ),
          )
        : reminders.doc();
    await ref.set({
      'motherId': motherId,
      'medicineName': medicineName.trim(),
      'instructions': instructions.trim(),
      'startDate': Timestamp.fromDate(_dateOnly(startDate)),
      'endDate': Timestamp.fromDate(_dateOnly(endDate)),
      'reminderTime': reminderTime,
      'active': true,
      'createdBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
      if (!isMedicine) 'kind': 'other',
    });
    return ref.id;
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchForMother(String motherId) {
    if (motherId.trim().isEmpty) {
      throw ArgumentError('motherId cannot be empty.');
    }
    return _firestore
        .collection('medicine_reminders')
        .where('motherId', isEqualTo: motherId)
        .snapshots();
  }

  /// Writes [changes] when this user may make them. [details] marks changes a
  /// mother may only make to a reminder she added herself.
  Future<void> _change(
    String reminderId,
    Map<String, Object> changes, {
    bool details = false,
  }) async {
    final uid = _uid();
    final ref = _firestore.collection('medicine_reminders').doc(reminderId);
    final data = (await ref.get()).data();
    if (data == null) throw StateError('Reminder not found.');
    final byAsha = await _requireAccess(uid, data['motherId']);
    if (details && !byAsha && data['createdBy'] != uid) {
      throw StateError('Only your ASHA can change these details.');
    }
    // Not a transaction, so it is kept and sent later without internet.
    await ref.update({
      ...changes,
      'updatedAt': FieldValue.serverTimestamp(),
    }..removeWhere(
        (key, value) =>
            key == 'kind' && value == (data['kind'] ?? 'medicine'),
      ));
  }

  Future<void> setActive({required String reminderId, required bool active}) =>
      _change(reminderId, {'active': active});

  Future<void> setTime({
    required String reminderId,
    required String reminderTime,
  }) async {
    if (!_time.hasMatch(reminderTime)) {
      throw ArgumentError('Reminder time must use 24-hour HH:mm format.');
    }
    await _change(reminderId, {'reminderTime': reminderTime});
  }

  /// Edits the supplied reminder details while preserving its identity,
  /// ownership, creator, creation time, and active state.
  Future<void> updateReminder({
    required String reminderId,
    required String medicineName,
    required String instructions,
    required DateTime startDate,
    required DateTime endDate,
    required String reminderTime,
    bool isMedicine = true,
  }) async {
    validateReminder(
      motherId: 'unchanged',
      medicineName: medicineName,
      instructions: instructions,
      startDate: startDate,
      endDate: endDate,
      reminderTime: reminderTime,
      isMedicine: isMedicine,
    );
    await _change(reminderId, details: true, {
      'medicineName': medicineName.trim(),
      'instructions': instructions.trim(),
      'startDate': Timestamp.fromDate(_dateOnly(startDate)),
      'endDate': Timestamp.fromDate(_dateOnly(endDate)),
      'reminderTime': reminderTime,
      'kind': isMedicine ? 'medicine' : 'other',
    });
  }

  /// Removes a reminder the signed-in mother added herself.
  Future<void> deleteReminder(String reminderId) async {
    final uid = _uid();
    final ref = _firestore.collection('medicine_reminders').doc(reminderId);
    if ((await ref.get()).data()?['createdBy'] != uid) {
      throw StateError('Only your own reminders can be deleted.');
    }
    await ref.delete();
  }
}
