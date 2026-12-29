import 'package:amma/screens/patient/patient_local_reminder_controls.dart';
import 'package:amma/services/patient_local_reminder_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePhone implements LocalReminderGateway {
  bool allowed = true;
  int asked = 0;
  final saved = <List<LocalReminderSchedule>>[];

  List<String> get keys => saved.last.map((s) => s.key).toList();

  @override
  Future<bool> hasPermission() async => allowed;
  @override
  Future<bool> requestPermission() async {
    asked++;
    return allowed;
  }

  @override
  Future<void> replace(List<LocalReminderSchedule> schedules) async =>
      saved.add(schedules);
}

Map<String, dynamic> _medicine(DateTime start, int days, String time) => {
      'motherId': 'm1',
      'active': true,
      'startDate': Timestamp.fromDate(
        DateTime.utc(start.year, start.month, start.day),
      ),
      'endDate': Timestamp.fromDate(
        DateTime.utc(start.year, start.month, start.day + days - 1),
      ),
      'reminderTime': time,
    };

void main() {
  final tomorrow = DateTime.now().add(const Duration(days: 1));
  late FakeFirebaseFirestore store;
  late _FakePhone phone;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    phone = _FakePhone();
    store = FakeFirebaseFirestore();
    await store.doc('users/p1').set({
      'role': 'patient',
      'assignedMotherId': 'm1',
    });
    await store.doc('mothers/m1').set({'patientUid': 'p1'});
    await store
        .doc('medicine_reminders/iron')
        .set(_medicine(tomorrow, 2, '09:00'));
  });

  PatientLocalReminderService service({String uid = 'p1'}) =>
      PatientLocalReminderService(
        firestore: store,
        gateway: phone,
        currentUid: () => uid,
      );
  Future<void> settle() => Future<void>.delayed(
        const Duration(milliseconds: 50),
      );

  group('check-up reminders', () {
    final now = DateTime(2030, 4, 2, 7);
    List<LocalReminderSchedule> plan(DateTime date) =>
        PatientLocalReminderService.plan(
          now: now,
          reminders: const [],
          appointments: [
            {'id': 'a', 'date': date, 'reminderEnabled': true},
          ],
        );

    test('come the evening before and on the morning itself', () {
      final result = plan(DateTime(2030, 5, 1, 14, 5));
      expect(result.map((s) => s.when), [
        DateTime(2030, 4, 30, 18),
        DateTime(2030, 5, 1, 8),
      ]);
      expect(result.first.body, 'Your check-up is tomorrow at 2:05 pm.');
      expect(result.last.body, 'Your check-up is today at 2:05 pm.');
    });

    test('come an hour ahead of an early check-up', () {
      expect(plan(DateTime(2030, 4, 5, 8, 30)).last.when,
          DateTime(2030, 4, 5, 7, 30));
    });

    test('leave out a reminder whose time has passed', () {
      expect(plan(DateTime(2030, 4, 2, 11)).map((s) => s.key),
          ['appointment:a:today']);
    });

    test('are kept when daily medicines fill the phone\'s limit', () {
      final result = PatientLocalReminderService.plan(
        now: now,
        limit: 10,
        reminders: [
          {'id': 'x', ..._medicine(DateTime(2030, 4, 3), 60, '08:00')},
        ],
        appointments: [
          {
            'id': 'a',
            'date': DateTime(2030, 5, 20, 10),
            'reminderEnabled': true,
          },
        ],
      );
      expect(result, hasLength(10));
      expect(result.last.key, 'appointment:a:today');
    });
  });

  test('iPhones get fewer reminders than their limit of 64', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(PatientLocalReminderService.maxSchedules, lessThanOrEqualTo(64));
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(PatientLocalReminderService.maxSchedules, greaterThan(100));
    debugDefaultTargetPlatformOverride = null;
  });

  test('once turned on, reminders follow changes and later openings',
      () async {
    final first = service();
    expect(await first.resume(patientUid: 'p1', motherId: 'm1'),
        LocalReminderState.notAsked);
    expect(await first.turnOn(patientUid: 'p1', motherId: 'm1'),
        LocalReminderState.on);
    await settle();
    expect(phone.keys, hasLength(2));

    await store.doc('appointments/scan').set({
      'motherId': 'm1',
      'date': Timestamp.fromDate(DateTime.now().add(const Duration(days: 9))),
      'status': 'scheduled',
      'reminderEnabled': true,
    });
    await settle();
    expect(phone.keys, hasLength(4));

    // Closing the app must not remove anything.
    final before = phone.saved.length;
    first.close();
    expect(phone.saved, hasLength(before));

    // The ASHA stops the medicine while the app is closed.
    await store.doc('medicine_reminders/iron').update({'active': false});
    final second = service();
    expect(await second.resume(patientUid: 'p1', motherId: 'm1'),
        LocalReminderState.on);
    await settle();
    expect(phone.keys, ['appointment:scan:before', 'appointment:scan:today']);
    expect(phone.asked, 1);
    second.close();
  });

  test('turning off removes them and is remembered', () async {
    final s = service();
    await s.turnOn(patientUid: 'p1', motherId: 'm1');
    await settle();
    await s.turnOff('p1');
    await settle();
    expect(phone.keys, isEmpty);
    expect(await service().resume(patientUid: 'p1', motherId: 'm1'),
        LocalReminderState.declined);
  });

  test('another patient on the same phone is asked again', () async {
    final s = service();
    await s.turnOn(patientUid: 'p1', motherId: 'm1');
    await settle();
    s.close();
    expect(
        await service(uid: 'p2').resume(patientUid: 'p2', motherId: 'm2'),
        LocalReminderState.notAsked);
    expect(phone.keys, isEmpty);
  });

  test('a phone that blocks notifications is reported', () async {
    phone.allowed = false;
    expect(await service().turnOn(patientUid: 'p1', motherId: 'm1'),
        LocalReminderState.blocked);
    expect(phone.saved, isEmpty);
  });

  test('only the signed-in patient can turn them on', () {
    expect(service(uid: 'p2').turnOn(patientUid: 'p1', motherId: 'm1'),
        throwsStateError);
  });

  testWidgets('the dashboard asks once, then shows that they are on',
      (tester) async {
    Widget card(PatientLocalReminderService s) => MaterialApp(
          home: Scaffold(
            body: PatientLocalReminderControls(
              key: ValueKey(s),
              patientUid: 'p1',
              motherId: 'm1',
              service: s,
            ),
          ),
        );
    await tester.pumpWidget(card(service()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, remind me'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Reminders are on'), findsOneWidget);

    await tester.pumpWidget(card(service()));
    await tester.pumpAndSettle();
    expect(find.text('Yes, remind me'), findsNothing);
    await tester.tap(find.text('Turn off'));
    await tester.pumpAndSettle();
    expect(find.text('Reminders are off.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
