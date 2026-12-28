import 'dart:async';

import 'package:amma/core/utils/date_text.dart';
import 'package:amma/screens/asha/asha_check_ups_section.dart';
import 'package:amma/services/appointment_service.dart';
import 'package:amma/services/patient_local_reminder_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestUser implements User {
  _TestUser(this.uid);
  @override
  final String uid;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAuth implements FirebaseAuth {
  _TestAuth(String uid) : currentUser = _TestUser(uid);
  @override
  final User currentUser;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Without internet a Firestore write stays pending and never completes.
class _OfflineService extends AppointmentService {
  _OfflineService({super.firestore, super.auth});
  @override
  Future<String> createAppointmentForMother({
    required String motherId,
    required DateTime date,
    required String type,
    required String doctorName,
    required String facilityName,
    bool reminderEnabled = true,
    String status = 'scheduled',
    String? notes,
    String appointmentKey = '',
  }) =>
      Completer<String>().future;
}

void main() {
  late FakeFirebaseFirestore store;

  setUp(() async {
    store = FakeFirebaseFirestore();
    for (final uid in ['asha-1', 'asha-2']) {
      await store.doc('users/$uid').set({'role': 'asha'});
    }
    await store.doc('mothers/m1').set({'assignedAshaId': 'asha-1'});
  });

  AppointmentService service([String uid = 'asha-1']) =>
      AppointmentService(firestore: store, auth: _TestAuth(uid));

  Future<void> open(WidgetTester tester, AppointmentService s) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AshaCheckUpsSection(motherId: 'm1', appointmentService: s),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> add(WidgetTester tester) async {
    await tester.tap(find.text('Add check-up'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Hospital or health centre'),
      'Village health centre',
    );
    await tester.tap(find.text('Save check-up'));
    await tester.pumpAndSettle();
  }

  Future<List<Map<String, dynamic>>> saved() async =>
      (await store.collection('appointments').get())
          .docs
          .map((doc) => doc.data())
          .toList();

  testWidgets('an added check-up is listed and gives the patient reminders',
      (tester) async {
    await open(tester, service());
    expect(find.text('No check-ups for this mother.'), findsOneWidget);

    await tester.tap(find.text('Add check-up'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save check-up'));
    await tester.pumpAndSettle();
    expect(find.text('Enter where the check-up is.'), findsOneWidget);
    expect(await saved(), isEmpty);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await add(tester);
    expect(find.text('Village health centre'), findsOneWidget);
    expect(find.text('Planned'), findsOneWidget);

    final now = DateTime.now();
    final row = (await saved()).single;
    final date = (row['date'] as Timestamp).toDate();
    expect(date, DateTime(now.year, now.month, now.day + 1, 10));
    expect(row['createdBy'], 'asha-1');

    final reminders = PatientLocalReminderService.plan(
      appointments: [row],
      reminders: const [],
      now: DateTime(now.year, now.month, now.day, 0),
    );
    expect(reminders.map((r) => r.title),
        ['Check-up tomorrow', 'Check-up today']);
  });

  testWidgets('a date and time can be picked', (tester) async {
    await open(tester, service());
    await tester.tap(find.text('Add check-up'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.calendar_month));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final picked = DateTime(tomorrow.year, tomorrow.month + 1, 15);
    expect(find.text(dateText(picked)), findsOneWidget);
  });

  testWidgets('cancelling asks first, and the time can be booked again',
      (tester) async {
    await open(tester, service());
    await add(tester);

    await tester.tap(find.text('Cancel check-up'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect((await saved()).single['status'], 'scheduled');

    await tester.tap(find.text('Cancel check-up'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel check-up'));
    await tester.pumpAndSettle();
    expect((await saved()).single['status'], 'cancelled');

    await add(tester);
    expect((await saved()).map((row) => row['status']),
        unorderedEquals(['cancelled', 'scheduled']));
  });

  testWidgets('a past check-up can be marked as done', (tester) async {
    await store.doc('appointments/old').set({
      'id': 'old',
      'motherId': 'm1',
      'date': Timestamp.fromDate(
        DateTime.now().subtract(const Duration(days: 1)),
      ),
      'status': 'scheduled',
    });
    await open(tester, service());
    await tester.tap(find.text('Mark as done'));
    await tester.pumpAndSettle();
    expect((await saved()).single['status'], 'completed');
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('another ASHA cannot add one', (tester) async {
    await open(tester, service('asha-2'));
    await add(tester);
    expect(find.textContaining('may not be assigned to you'), findsOneWidget);
    expect(await saved(), isEmpty);
  });

  testWidgets('without internet the ASHA is told it is not confirmed',
      (tester) async {
    await open(tester,
        _OfflineService(firestore: store, auth: _TestAuth('asha-1')));
    await tester.tap(find.text('Add check-up'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Hospital or health centre'),
      'Clinic',
    );
    await tester.tap(find.text('Save check-up'));
    await tester.pump(const Duration(seconds: 11));
    expect(find.textContaining('Not confirmed yet'), findsOneWidget);
    await tester.ensureVisible(find.text('Close'));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Save check-up'), findsNothing);
  });

  test('dates are worded by calendar day', () {
    final late = DateTime(2030, 1, 31, 23, 50);
    expect(daysAwayText(DateTime(2030, 1, 31, 23, 59), now: late), 'Today');
    expect(daysAwayText(DateTime(2030, 2, 1, 0, 5), now: late), 'Tomorrow');
    expect(daysAwayText(DateTime(2030, 2, 9), now: late), 'in 9 days');
    expect(clockText(DateTime(2030, 1, 1, 0, 5)), '12:05 am');
    expect(clockText(DateTime(2030, 1, 1, 12)), '12:00 pm');
    expect(dateText(DateTime(2030, 12, 3)), '3 Dec 2030');
  });
}
