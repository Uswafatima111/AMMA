import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/risk_result.dart';
import 'health_record_service.dart';

class FirestoreService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  FirestoreService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  static String? resolvePatientMotherId({
    required String patientUid,
    required Iterable<Map<String, dynamic>> mothers,
  }) {
    final matches = mothers
        .where((mother) => mother['patientUid'] == patientUid)
        .toList();
    if (matches.length > 1) {
      throw StateError('More than one mother profile is linked to this patient UID.');
    }
    if (matches.isEmpty) return null;
    final id = matches.single['id'];
    if (id is! String || id.trim().isEmpty) {
      throw StateError('The linked mother profile has no stable document ID.');
    }
    return id;
  }

  static String? resolveAssignedMotherId({
    required String legacyUserId,
    required Iterable<Map<String, dynamic>> mothers,
  }) {
    final matches = mothers.where((mother) =>
        mother['id'] == legacyUserId ||
        mother['userId'] == legacyUserId ||
        mother['patientUid'] == legacyUserId).toList();
    if (matches.length > 1) {
      throw StateError('The legacy patient identifier matches multiple mothers.');
    }
    if (matches.isEmpty) return null;
    final id = matches.single['id'];
    if (id is! String || id.trim().isEmpty) {
      throw StateError('The assigned mother profile has no stable document ID.');
    }
    return id;
  }

  // ------------------------------------------------------------
  // LEGACY COMPATIBILITY
  // Keep these methods while existing screens use userId and
  // pregnancyWeek. Do not remove until the frontend is integrated.
  // ------------------------------------------------------------

  Future<Map<String, dynamic>?> getMother(String userId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) throw StateError('Authentication required.');
    final role = await _role(uid);

    if (role == 'patient') {
      if (userId != uid) {
        throw StateError('Patients may only retrieve their own linked profile.');
      }
      return getMotherForPatient(uid);
    }
    if (role != 'asha') throw StateError('A valid user role is required.');
    return getMotherById(userId);
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getMothers() {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Stream.error(StateError('Authentication required.'));
    }
    return _firestore.collection('users').doc(uid).get().asStream().asyncExpand((profile) {
      final role = profile.data()?['role'];
      if (!profile.exists || (role != 'asha' && role != 'patient')) {
        return Stream<QuerySnapshot<Map<String, dynamic>>>.error(
          StateError('A valid user profile is required.'),
        );
      }
      final query = _firestore.collection('mothers');
      return (role == 'asha'
              ? query.where('assignedAshaId', isEqualTo: uid)
              : query.where('patientUid', isEqualTo: uid))
          .snapshots();
    });
  }

  // Legacy method used by existing screens.
  Future<void> createMother({
    required String userId,
    required String name,
    required int pregnancyWeek,
    required String status,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || await _role(uid) != 'asha') {
      throw StateError('Only an authenticated ASHA can register a mother.');
    }
    final existingLinks = await _firestore
        .collection('mothers')
        .where('assignedAshaId', isEqualTo: uid)
        .get();
    if (existingLinks.docs.any((doc) => doc.data()['patientUid'] == userId)) {
      throw StateError('This patient already has a linked mother profile.');
    }
    final ref = _firestore.collection('mothers').doc();
    final data = <String, dynamic>{
      'id': ref.id,
      'userId': userId,
      'patientUid': userId,
      'assignedAshaId': uid,
      'name': name,
      'pregnancyWeek': pregnancyWeek,
      'gestationalWeeks': pregnancyWeek,
      'status': status,
      'createdAt': FieldValue.serverTimestamp(),
    };
    // A batch, not a transaction: IDs are random, and a batch also waits on
    // the phone when there is no internet.
    final batch = _firestore.batch()
      ..update(_firestore.collection('users').doc(userId), {
        'assignedMotherId': ref.id,
      })
      ..set(ref, data);
    await batch.commit();
  }

  // Legacy update method.
  Future<void> updateMother({
    required String userId,
    String? name,
    int? pregnancyWeek,
    String? status,
  }) async {
    final data = <String, dynamic>{};

    if (name != null) {
      data['name'] = name;
    }

    if (pregnancyWeek != null) {
      data['pregnancyWeek'] = pregnancyWeek;
      data['gestationalWeeks'] = pregnancyWeek;
    }

    if (status != null) {
      data['status'] = status;
    }

    if (data.isNotEmpty) {
      await _firestore.collection('mothers').doc(userId).update(data);
    }
  }

  Future<void> deleteMother(String userId) async {
    await _firestore.collection('mothers').doc(userId).delete();
  }

  // ------------------------------------------------------------
  // NEW SHARED CONTRACT METHODS
  // ------------------------------------------------------------

  /// Creates a complete maternal profile and returns its stable ID.
  ///
  /// patientUid is optional because an ASHA worker may register a
  /// mother before she has an app account.
  ///
  /// expectedDeliveryDate is optional until a clinically confirmed
  /// due date is available.
  ///
  /// With [risk], her first health record is saved in the same write, so a
  /// mother can never be saved without it.
  Future<String> createMotherProfile({
    required String name,
    required int age,
    required String phone,
    required int gestationalWeeks,
    required String bloodPressure,
    required double weight,
    required double hemoglobin,
    required List<String> symptoms,
    required String emergencyContact,
    required String assignedAshaId,
    String riskLevel = 'low',
    RiskResult? risk,
    String? patientUid,
    DateTime? expectedDeliveryDate,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || await _role(uid) != 'asha') {
      throw StateError('Only an authenticated ASHA can register a mother.');
    }
    if (assignedAshaId != uid) {
      throw StateError('A mother must be assigned to the authenticated ASHA.');
    }
    if (name.trim().isEmpty) {
      throw ArgumentError('Mother name cannot be empty.');
    }
    if (age < 1 || age > 120) {
      throw ArgumentError('Enter a valid age.');
    }
    if (gestationalWeeks < 1 || gestationalWeeks > 42) {
      throw ArgumentError('Gestational weeks must be between 1 and 42.');
    }
    if (weight <= 0 || hemoglobin <= 0) {
      throw ArgumentError('Weight and hemoglobin must be positive.');
    }

    const allowedRiskLevels = {'low', 'moderate', 'high'};
    if (!allowedRiskLevels.contains(riskLevel)) {
      throw ArgumentError('Risk level must be low, moderate, or high.');
    }

    final motherRef = _firestore.collection('mothers').doc();

    final data = <String, dynamic>{
      'id': motherRef.id,
      'name': name.trim(),
      'age': age,
      'phone': phone.trim(),
      'gestationalWeeks': gestationalWeeks,
      'bloodPressure': bloodPressure.trim(),
      'weight': weight,
      'hemoglobin': hemoglobin,
      'symptoms': symptoms,
      'emergencyContact': emergencyContact.trim(),
      'riskLevel': risk?.riskLevel.name ?? riskLevel,
      if (risk != null) 'riskScore': risk.score,
      if (risk != null) 'lastCheckAt': FieldValue.serverTimestamp(),
      'assignedAshaId': assignedAshaId,
      'createdAt': FieldValue.serverTimestamp(),
    };

    if (patientUid != null && patientUid.trim().isNotEmpty) {
      final normalizedPatientUid = patientUid.trim();
      final assignedMothers = await _firestore
          .collection('mothers')
          .where('assignedAshaId', isEqualTo: uid)
          .get();
      if (assignedMothers.docs.any(
        (doc) => doc.data()['patientUid'] == normalizedPatientUid,
      )) {
        throw StateError('This patient already has a linked mother profile.');
      }
      data['patientUid'] = normalizedPatientUid;
      // Compatibility alias for older callers. patientUid remains canonical.
      data['userId'] = normalizedPatientUid;
    }

    if (expectedDeliveryDate != null) {
      data['expectedDeliveryDate'] = Timestamp.fromDate(expectedDeliveryDate);
    }

    final batch = _firestore.batch();
    if (data['patientUid'] is String) {
      batch.update(
        _firestore.collection('users').doc(data['patientUid'] as String),
        {'assignedMotherId': motherRef.id},
      );
    } else {
      final code = newLinkCode();
      data['linkCode'] = code;
      _addLinkCode(batch, code: code, motherId: motherRef.id, uid: uid);
    }
    batch.set(motherRef, data);
    if (risk != null) {
      final recordRef = _firestore.collection('health_records').doc();
      batch.set(
        recordRef,
        HealthRecordService.recordData(
          id: recordRef.id,
          motherId: motherRef.id,
          createdBy: uid,
          bloodPressure: bloodPressure.trim(),
          weight: weight,
          hemoglobin: hemoglobin,
          symptoms: symptoms,
          risk: risk,
        ),
      );
    }
    await batch.commit();
    return motherRef.id;
  }

  /// Letters and digits that are not mistaken for each other.
  static const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static String newLinkCode() {
    final random = Random.secure();
    return List.generate(
      8,
      (_) => _codeAlphabet[random.nextInt(_codeAlphabet.length)],
    ).join();
  }

  static String normalizeLinkCode(String typed) =>
      typed.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  void _addLinkCode(
    WriteBatch batch, {
    required String code,
    required String motherId,
    required String uid,
  }) => batch.set(_firestore.collection('link_codes').doc(code), {
    'motherId': motherId,
    'createdBy': uid,
    'createdAt': FieldValue.serverTimestamp(),
  });

  /// Gives a mother registered without a code one she can link her login with.
  Future<void> createLinkCode(String motherId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Authentication required.');
    final code = newLinkCode();
    final batch = _firestore.batch();
    _addLinkCode(batch, code: code, motherId: motherId, uid: uid);
    batch.update(_firestore.collection('mothers').doc(motherId), {
      'linkCode': code,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  /// Links the signed-in patient to the mother her ASHA registered.
  Future<void> linkPatientWithCode(String typedCode) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Authentication required.');
    final code = normalizeLinkCode(typedCode);
    const wrong = 'This code is not right. Please check it with your ASHA.';
    if (code.length != 8) throw ArgumentError(wrong);
    final link = await _firestore.collection('link_codes').doc(code).get();
    final motherId = link.data()?['motherId'];
    if (motherId is! String) throw ArgumentError(wrong);
    final batch = _firestore.batch()
      ..update(_firestore.collection('mothers').doc(motherId), {
        'patientUid': uid,
        'userId': uid,
      })
      ..update(_firestore.collection('users').doc(uid), {
        'assignedMotherId': motherId,
        'linkCode': code,
      });
    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
      throw ArgumentError(
        'This code has already been used. Please ask your ASHA for help.',
      );
    }
  }

  /// Saves changed details of a mother. Readings are saved by a health check.
  Future<void> updateMotherDetails({
    required String motherId,
    required String name,
    required int age,
    required String phone,
    required int gestationalWeeks,
    required String emergencyContact,
  }) => _firestore.collection('mothers').doc(motherId).update({
    'name': name.trim(),
    'age': age,
    'phone': phone.trim(),
    'gestationalWeeks': gestationalWeeks,
    'pregnancyWeek': gestationalWeeks,
    'emergencyContact': emergencyContact.trim(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  /// Follows one mother, so open screens show every change.
  Stream<Map<String, dynamic>?> watchMother(String motherId) => _firestore
      .collection('mothers')
      .doc(motherId)
      .snapshots()
      .map((doc) => doc.exists ? {...doc.data()!, 'id': doc.id} : null);

  /// Follows the signed-in patient's own record; null until she is linked.
  Stream<Map<String, dynamic>?> watchMotherForPatient(String patientUid) =>
      _firestore
          .collection('mothers')
          .where('patientUid', isEqualTo: patientUid)
          .limit(2)
          .snapshots()
          .asyncMap((linked) async {
            if (linked.docs.isEmpty) return getMotherForPatient(patientUid);
            final id = resolvePatientMotherId(
              patientUid: patientUid,
              mothers: linked.docs.map((d) => {...d.data(), 'id': d.id}),
            );
            final doc = linked.docs.firstWhere((d) => d.id == id);
            return {...doc.data(), 'id': doc.id};
          });

  /// Gets a mother using her stable motherId.
  Future<Map<String, dynamic>?> getMotherById(String motherId) async {
    final document = await _firestore.collection('mothers').doc(motherId).get();

    if (!document.exists) {
      return null;
    }

    final data = document.data()!;
    return {
      ...data,
      'id': document.id,
      'userId': data['userId'] ?? data['patientUid'] ?? document.id,
      'pregnancyWeek': data['pregnancyWeek'] ?? data['gestationalWeeks'],
      'gestationalWeeks': data['gestationalWeeks'] ?? data['pregnancyWeek'],
    };
  }

  /// Finds the mother linked to a patient's Firebase Auth UID.
  ///
  /// Falls back to the legacy UID-as-document-ID convention.
  Future<Map<String, dynamic>?> getMotherForPatient(String patientUid) async {
    final authenticatedUid = _auth.currentUser?.uid;
    if (authenticatedUid == null || authenticatedUid.isEmpty) {
      throw StateError('Authentication required.');
    }
    if (patientUid != authenticatedUid || await _role(authenticatedUid) != 'patient') {
      throw StateError('Only the authenticated patient can resolve their mother.');
    }
    final linkedMothers = await _firestore
        .collection('mothers')
        .where('patientUid', isEqualTo: authenticatedUid)
        .limit(2)
        .get();

    final linkedId = resolvePatientMotherId(
      patientUid: authenticatedUid,
      mothers: linkedMothers.docs.map((document) => {
        ...document.data(),
        'id': document.id,
      }),
    );
    if (linkedId != null) {
      final document = linkedMothers.docs.firstWhere((doc) => doc.id == linkedId);
      final data = document.data();
      return {
        ...data,
        'id': document.id,
        'userId': data['userId'] ?? authenticatedUid,
        'pregnancyWeek': data['pregnancyWeek'] ?? data['gestationalWeeks'],
        'gestationalWeeks': data['gestationalWeeks'] ?? data['pregnancyWeek'],
      };
    }

    // Backward compatibility for older profiles.
    final legacy = await _firestore.collection('mothers').doc(authenticatedUid).get();
    if (!legacy.exists) return null;
    final legacyData = legacy.data()!;
    if (legacyData['patientUid'] != null && legacyData['patientUid'] != authenticatedUid) {
      return null;
    }
    return {
      ...legacyData,
      'id': legacy.id,
      'gestationalWeeks': legacyData['gestationalWeeks'] ?? legacyData['pregnancyWeek'],
    };
  }

  /// Streams mothers assigned to the specified ASHA UID.
  Stream<QuerySnapshot<Map<String, dynamic>>> getMothersAssignedToAsha(
    String ashaUid,
  ) {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || ashaUid != uid) {
      return Stream.error(StateError('An ASHA may list only their own assignments.'));
    }
    return _firestore
        .collection('mothers')
        .where('assignedAshaId', isEqualTo: ashaUid)
        // Also reports when saved data reaches the server ("Synced").
        .snapshots(includeMetadataChanges: true);
  }

  Future<String?> findAssignedMotherId(String legacyUserId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || await _role(uid) != 'asha') {
      throw StateError('Only an authenticated ASHA can resolve assigned mothers.');
    }
    final assigned = await _firestore
        .collection('mothers')
        .where('assignedAshaId', isEqualTo: uid)
        .get();
    return resolveAssignedMotherId(
      legacyUserId: legacyUserId,
      mothers: assigned.docs.map((doc) => {...doc.data(), 'id': doc.id}),
    );
  }

  Future<String?> _role(String uid) async {
    final profile = await _firestore.collection('users').doc(uid).get();
    final role = profile.data()?['role'];
    return profile.exists && (role == 'patient' || role == 'asha')
        ? role as String
        : null;
  }
}
