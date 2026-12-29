import 'package:amma/core/constants/app_enums.dart';
import 'package:amma/core/utils/vitals_validators.dart';
import 'package:amma/data/mother_mapper.dart';
import 'package:amma/models/mother_model.dart';
import 'package:amma/models/risk_result.dart';
import 'package:amma/screens/ai/risk_engine.dart';
import 'package:amma/services/appointment_service.dart';
import 'package:amma/services/emergency_service.dart';
import 'package:amma/services/firestore_service.dart';
import 'package:amma/services/health_record_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class _User implements User {
  _User(this.uid);
  @override
  final String uid;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements FirebaseAuth {
  _Auth(String uid) : currentUser = _User(uid);
  @override
  final User currentUser;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeFirebaseFirestore db;
  final asha = _Auth('asha');

  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.doc('users/asha').set({'id': 'asha', 'role': 'asha'});
    await db.doc('users/patient').set({'id': 'patient', 'role': 'patient'});
  });

  RiskResult assess(String bp, double hb, [List<String> symptoms = const []]) =>
      RiskEngine().assess(
        pregnancyWeek: 24,
        bloodPressure: bp,
        hemoglobin: hb,
        weight: 60,
        symptoms: symptoms,
      );

  Future<String> register(String name, RiskResult risk) =>
      FirestoreService(firestore: db, auth: asha).createMotherProfile(
        name: name,
        age: 25,
        phone: '1',
        gestationalWeeks: 24,
        bloodPressure: '118/76',
        weight: 60,
        hemoglobin: 12,
        symptoms: const [],
        emergencyContact: '2',
        assignedAshaId: 'asha',
        risk: risk,
      );

  Future<MotherModel> read(String id) async =>
      MotherMapper.fromMap((await db.doc('mothers/$id').get()).data()!, id: id);

  test('registration saves the mother, her first record and a code', () async {
    final id = await register('Amina', assess('140/90', 12));

    final mother = await read(id);
    expect(mother.riskLevel, RiskLevel.moderate);
    expect(mother.riskScore, 35);
    expect(mother.linkCode, hasLength(8));
    final record = (await db.collection('health_records').get()).docs.single;
    expect(record.data()['motherId'], id);
    expect(record.data()['riskLevel'], 'moderate');
    expect((await db.doc('link_codes/${mother.linkCode}').get()).data()!['motherId'], id);
  });

  test('a later health check changes the risk level and readings', () async {
    final id = await register('Amina', assess('118/76', 12));
    expect((await read(id)).riskLevel, RiskLevel.low);

    await HealthRecordService(firestore: db, auth: asha).addHealthRecord(
      motherId: id,
      bloodPressure: '165/112',
      weight: 63,
      hemoglobin: 9.5,
      symptoms: const ['Severe headache'],
      risk: assess('165/112', 9.5, const ['Severe headache']),
    );

    final mother = await read(id);
    expect(mother.riskLevel, RiskLevel.high);
    expect(mother.bloodPressure, '165/112');
    expect(mother.symptoms, ['Severe headache']);
    expect((await db.collection('health_records').get()).docs, hasLength(2));
  });

  test('mothers are ranked by level, then score, then name', () async {
    final ids = [
      await register('Low', assess('118/76', 12)),
      await register('Worst', assess('165/112', 6, const ['Bleeding'])),
      await register('Moderate', assess('140/90', 12)),
      await register('High', assess('165/112', 12)),
    ];
    final mothers = [for (final id in ids) await read(id)]
      ..sort(MotherModel.byUrgency);
    expect(mothers.map((m) => m.name), ['Worst', 'High', 'Moderate', 'Low']);
  });

  test('a patient links herself with the code, however it is typed', () async {
    final id = await register('Amina', assess('118/76', 12));
    final code = (await read(id)).linkCode!;
    final patient = FirestoreService(firestore: db, auth: _Auth('patient'));

    await expectLater(patient.linkPatientWithCode('nope'), throwsArgumentError);
    await expectLater(patient.linkPatientWithCode('ZZZZZZZZ'), throwsArgumentError);
    await patient.linkPatientWithCode(
        ' ${code.substring(0, 4).toLowerCase()} ${code.substring(4)}');

    expect((await patient.watchMotherForPatient('patient').first)!['id'], id);
    expect((await read(id)).hasLogin, isTrue);
  });

  test('emergencies and check-ups are gathered from all assigned mothers',
      () async {
    final first = await register('Amina', assess('118/76', 12));
    final second = await register('Priya', assess('118/76', 12));
    Timestamp days(int n) =>
        Timestamp.fromDate(DateTime.now().add(Duration(days: n)));
    for (final (motherId, status, at) in [
      (first, 'active', -2),
      (second, 'responded', -1),
      (first, 'resolved', 0),
      ('someone-else', 'active', 0),
    ]) {
      await db.collection('emergency_requests').add(
          {'motherId': motherId, 'status': status, 'createdAt': days(at)});
    }
    for (final (motherId, status, at) in [
      (first, 'scheduled', 9),
      (second, 'scheduled', 3),
      (second, 'cancelled', 1),
    ]) {
      await db
          .collection('appointments')
          .add({'motherId': motherId, 'status': status, 'date': days(at)});
    }

    final open =
        await EmergencyService(firestore: db, auth: asha).watchOpenEmergencies().first;
    expect(open.map((row) => row['motherName']), ['Priya', 'Amina']);
    final checkUps = await AppointmentService(firestore: db, auth: asha)
        .watchOpenCheckUpsForAsha()
        .first;
    expect(checkUps.map((row) => row['motherName']), ['Priya', 'Amina']);
  });

  test('form checks reject the invalid readings listed in the paper', () {
    for (final bp in ['', '120', '120-80', '-10/80', '80/120', '500/90']) {
      expect(Validators.bloodPressure(bp), isNotNull, reason: bp);
    }
    expect(Validators.bloodPressure('120/80'), isNull);
    for (final hb in ['', 'abc', '0', '25', 'NaN']) {
      expect(Validators.hemoglobin(hb), isNotNull, reason: hb);
    }
    expect(Validators.hemoglobin('10.9'), isNull);
  });
}
