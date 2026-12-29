import 'dart:async';

import 'package:amma/core/utils/contact_launcher.dart';
import 'package:amma/screens/emergency/emergency_screen.dart';
import 'package:amma/screens/patient/patient_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

class _FakeLauncher extends UrlLauncherPlatform
    with MockPlatformInterfaceMixin {
  final opened = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened.add(url);
    return true;
  }
}

void main() {
  late _FakeLauncher launcher;
  setUp(() => UrlLauncherPlatform.instance = launcher = _FakeLauncher());

  Future<void> openEmergency(
    WidgetTester tester,
    Future<void> Function() send, {
    String? phone = '9876500000',
  }) async {
    await tester.pumpWidget(MaterialApp(
      home: EmergencyScreen(
        patientName: 'Lakshmi',
        sendRequest: send,
        loadAshaPhone: () async => phone,
      ),
    ));
    await tester.tap(find.text('Record request for ASHA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SUBMIT REQUEST'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  test('SMS text keeps its spaces, symbols and Indian scripts', () {
    const text = 'I need help & rest + food? ಸಹಾಯ मदद';
    final uri = smsUri('9876500000', text);
    expect(uri.toString(), startsWith('sms:9876500000?body=I%20need%20help'));
    expect(uri.toString(), isNot(contains('+')));
    expect(Uri.decodeComponent(uri.query.substring('body='.length)), text);
  });

  testWidgets('without internet the patient is told and can send an SMS',
      (tester) async {
    final server = Completer<void>();
    var sent = 0;
    await openEmergency(tester, () {
      sent++;
      return server.future;
    });
    expect(find.text('Not sent yet'), findsNothing);

    await tester.pump(const Duration(seconds: 8));
    expect(find.text('Not sent yet'), findsOneWidget);
    expect(find.textContaining('Call 108 now'), findsOneWidget);

    // Still pending, so a second request cannot be made.
    await tester.tap(find.text('Sending...'), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('SUBMIT REQUEST'), findsNothing);
    expect(sent, 1);

    await tester.ensureVisible(find.text('Send SMS to ASHA'));
    await tester.tap(find.text('Send SMS to ASHA'));
    await tester.pump();
    expect(Uri.decodeComponent(launcher.opened.single),
        'sms:9876500000?body=AMMA EMERGENCY: This is Lakshmi. '
        'I need help now. Please call me.');

    // The internet comes back.
    server.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('Not sent yet'), findsNothing);
    expect(find.textContaining('recorded in AMMA'), findsOneWidget);
  });

  testWidgets('a request that fails can be tried again', (tester) async {
    await openEmergency(tester, () async => throw StateError('offline'));
    expect(find.text('Not sent'), findsOneWidget);
    expect(find.text('Record request for ASHA'), findsOneWidget);
  });

  testWidgets('a request that arrives shows no warning', (tester) async {
    await openEmergency(tester, () async {});
    await tester.pump(const Duration(seconds: 10));
    expect(find.textContaining('recorded in AMMA'), findsOneWidget);
    expect(find.text('Not sent yet'), findsNothing);
    expect(find.text('Send SMS to ASHA'), findsNothing);
  });

  testWidgets('no SMS button without an ASHA number, and 108 always works',
      (tester) async {
    await openEmergency(tester, () => Completer<void>().future, phone: null);
    await tester.pump(const Duration(seconds: 8));
    await tester.pump();
    expect(find.text('Send SMS to ASHA'), findsNothing);
    expect(find.textContaining('phone number is not in AMMA'), findsOneWidget);
    await tester.tap(find.text('Call 108'));
    await tester.pump();
    expect(launcher.opened, ['tel:108']);

    // Leaving while it is still pending must not cause an error.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('the help request card offers the typed message by SMS',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PatientHelpRequestCard(
            patientName: 'Lakshmi',
            sendRequest: (_, _) => Completer<void>().future,
            loadAshaPhone: () async => '9876500000',
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Appointment request'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Tuesday please');
    await tester.tap(find.text('Submit'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Sending...'), findsOneWidget);

    await tester.pump(const Duration(seconds: 8));
    await tester.pump();
    await tester.ensureVisible(find.text('Send SMS to ASHA'));
    await tester.tap(find.text('Send SMS to ASHA'));
    await tester.pump();
    expect(find.textContaining('Call 108 now'), findsNothing);
    expect(Uri.decodeComponent(launcher.opened.single),
        'sms:9876500000?body=AMMA: This is Lakshmi. '
        'I need an appointment: Tuesday please');
  });
}
