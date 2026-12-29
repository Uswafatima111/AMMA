import 'package:amma/core/constants/app_enums.dart';
import 'package:amma/models/mother_model.dart';
import 'package:amma/screens/asha/asha_summary_header.dart';
import 'package:amma/screens/patient/patient_reminders_screen.dart';
import 'package:amma/services/reminder_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _User implements User {
  @override
  final String uid = 'patient';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements FirebaseAuth {
  @override
  final User currentUser = _User();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

MotherModel _mother(RiskLevel risk, {int weeks = 24, int checkedDaysAgo = 1}) =>
    MotherModel(
      id: 'm',
      name: 'Asma',
      age: 25,
      phone: '',
      gestationalWeeks: weeks,
      bloodPressure: '',
      weight: 60,
      hemoglobin: 12,
      symptoms: const [],
      emergencyContact: '',
      riskLevel: risk,
      assignedAshaId: 'asha',
      createdAt: DateTime.now(),
      lastCheckAt: DateTime.now().subtract(Duration(days: checkedDaysAgo)),
    );

void main() {
  Future<void> showHeader(
    WidgetTester tester,
    List<MotherModel>? mothers,
    List<Map<String, dynamic>> checkUps, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: Scaffold(
            body: SingleChildScrollView(
              child: AshaSummaryHeader(
                mothers: mothers,
                checkUps: Stream.value(checkUps),
                onOpenSchedule: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  }

  Map<String, dynamic> checkUp(String name, int days) => {
    'motherName': name,
    'facilityName': 'Health centre',
    'date': Timestamp.fromDate(DateTime.now().add(Duration(days: days))),
  };

  testWidgets('ASHA summary counts mothers, checks and check-ups', (
    tester,
  ) async {
    await showHeader(
      tester,
      [
        _mother(RiskLevel.high, weeks: 37),
        _mother(RiskLevel.moderate, checkedDaysAgo: 40),
        _mother(RiskLevel.low),
      ],
      [checkUp('Past', -2), checkUp('Priya', 3), checkUp('Later', 20)],
    );

    expect(find.text('2 mothers need attention'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);
    expect(find.text('Priya'), findsOneWidget);
    expect(find.text('Later'), findsNothing);
    expect(find.text('MOTHERS'), findsOneWidget);
  });

  testWidgets('ASHA summary fits when empty, loading or with large text', (
    tester,
  ) async {
    await showHeader(tester, null, const []);
    await showHeader(tester, const [], const []);
    expect(find.text('No mothers yet'), findsOneWidget);
    expect(find.text('None planned'), findsOneWidget);
    await showHeader(
      tester,
      [_mother(RiskLevel.high)],
      [checkUp('Asma', 1)],
      textScale: 1.6,
    );
  });

  testWidgets('a mother adds, pauses and deletes a reminder', (tester) async {
    final db = FakeFirebaseFirestore();
    await db.doc('users/patient').set({'role': 'patient'});
    await db.doc('mothers/m').set({'patientUid': 'patient'});
    await db.doc('medicine_reminders/asha').set({
      'motherId': 'm',
      'medicineName': 'Tablet',
      'instructions': 'As told',
      'startDate': Timestamp.fromDate(DateTime.utc(2020)),
      'endDate': Timestamp.fromDate(DateTime.utc(2099)),
      'reminderTime': '08:00',
      'active': true,
      'createdBy': 'asha',
      'createdAt': Timestamp.now(),
    });
    await tester.pumpWidget(
      MaterialApp(
        home: PatientRemindersScreen(
          motherId: 'm',
          patientUid: 'patient',
          service: ReminderService(firestore: db, auth: _Auth()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Change time'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    await tester.tap(find.text('Add reminder'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('reminder.form.medicine')),
      'Drink water',
    );
    await tester.tap(find.byKey(const ValueKey('reminder.form.end')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reminder.form.save')));
    await tester.pumpAndSettle();
    expect(find.text('Drink water'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('reminder.active.asha')));
    await tester.pumpAndSettle();
    expect((await db.doc('medicine_reminders/asha').get())['active'], isFalse);

    // Wait for the "saved" message to leave the bottom of the screen.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Drink water'), findsNothing);
    expect(
      (await db.collection('medicine_reminders').get()).docs,
      hasLength(1),
    );
  });
}
