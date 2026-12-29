import 'dart:async';

import '../../widgets/my_medicines_section.dart';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_theme.dart' show RiskColors;
import '../../core/theme/patient_palette.dart';
import '../../core/utils/contact_launcher.dart';
import '../../core/utils/date_text.dart';
import '../../core/utils/pregnancy_utils.dart';
import '../../models/education_video.dart';
import '../../widgets/video_slot.dart';
import '../../widgets/dev_switch_button.dart';
import '../../widgets/listen_button.dart'; // NEW
import '../../widgets/reminder_editor_dialog.dart';
import '../../services/appointment_service.dart';
import '../../services/asha_service.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/reminder_service.dart';
import '../emergency/emergency_screen.dart';
import 'patient_dashboard.dart';
import 'patient_local_reminder_controls.dart';
import 'patient_reminders_screen.dart';

class _CheckUp {
  final DateTime date;
  final String doctor;
  final String place;
  const _CheckUp({required this.date, this.doctor = '', this.place = ''});

  String get details =>
      [doctor, place].where((part) => part.isNotEmpty).join(' • ');

  String get spoken => [
        'Your next check-up is ${daysAwayText(date)}, at ${clockText(date)}',
        if (doctor.isNotEmpty) 'with $doctor',
        if (place.isNotEmpty) 'at $place',
      ].join(', ');
}

/// What the dashboard shows. Null fields are hidden or reported as missing.
class _PatientData {
  final int? weeks;
  final String? uid;
  final String? motherId;
  final String name;
  final String? ashaPhone;
  final _CheckUp? checkUp;
  const _PatientData(
      {this.weeks, this.uid, this.motherId, this.name = '', this.ashaPhone, this.checkUp});
}

class PatientDashboardScreen extends StatefulWidget {
  const PatientDashboardScreen({super.key});

  @override
  State<PatientDashboardScreen> createState() => _PatientDashboardScreenState();
}

class _PatientDashboardScreenState extends State<PatientDashboardScreen> {
  // Sample values, used ONLY for the signed-out preview in debug builds.
  static const int _sampleWeeks = 24;
  static const String _samplePhone = '9876500000';
  static const String _sampleDoctor = 'Dr. Lakshmi';
  static const String _sampleClinic = 'Government health centre';
  static const int _sampleAppointmentInDays = 9;

  late final bool _preview;
  _PatientData? _data;
  bool _loadFailed = false;
  Map<String, dynamic>? _mother;
  _CheckUp? _checkUp;
  String? _ashaPhone;
  StreamSubscription<Map<String, dynamic>?>? _motherSub;
  StreamSubscription<List<Map<String, dynamic>>>? _checkUpSub;

  @override
  void initState() {
    super.initState();
    final uid = AuthService().currentUser?.uid;
    _preview = uid == null;
    if (uid == null) {
      _data = _PatientData(
        weeks: _sampleWeeks,
        name: 'Lakshmi',
        ashaPhone: _samplePhone,
        checkUp: _CheckUp(
          date: DateTime.now()
              .add(const Duration(days: _sampleAppointmentInDays)),
          doctor: _sampleDoctor,
          place: _sampleClinic,
        ),
      );
    } else {
      _follow(uid);
    }
  }

  @override
  void dispose() {
    _motherSub?.cancel();
    _checkUpSub?.cancel();
    super.dispose();
  }

  /// Follows her record and check-ups, so whatever her ASHA saves appears here
  /// without reopening the app.
  void _follow(String uid) {
    _motherSub?.cancel();
    _motherSub = FirestoreService().watchMotherForPatient(uid).listen((mother) {
      final motherId = mother?['id'] as String?;
      if (motherId != _mother?['id']) {
        _checkUp = null;
        _checkUpSub?.cancel();
        _checkUpSub = motherId == null ? null : _followCheckUps(uid, motherId);
        if (motherId != null) _loadAshaPhone(uid);
      }
      _mother = mother;
      _loadFailed = false;
      _show(uid);
    }, onError: (Object _) {
      // The emergency strip and chat must still be usable.
      _loadFailed = _mother == null;
      _show(uid);
    });
  }

  StreamSubscription<List<Map<String, dynamic>>> _followCheckUps(
    String uid,
    String motherId,
  ) =>
      AppointmentService()
          .watchUpcomingAppointmentsForMother(motherId)
          .listen((rows) {
        final row = rows.firstOrNull;
        _checkUp = row == null
            ? null
            : _CheckUp(
                date: (row['date'] as Timestamp).toDate(),
                doctor: '${row['doctorName'] ?? ''}'.trim(),
                place: '${row['facilityName'] ?? row['title'] ?? ''}'.trim(),
              );
        _show(uid);
      }, onError: (Object _) {
        // The card is hidden when check-ups cannot be read.
      });

  Future<void> _loadAshaPhone(String uid) async {
    try {
      final contact = await AshaService().getAshaContact();
      final value = contact?['phone']?.toString().trim() ?? '';
      if (value.isEmpty) return;
      _ashaPhone = value;
      _show(uid);
    } catch (_) {
      // The ASHA button is hidden when the contact cannot be read.
    }
  }

  void _show(String uid) {
    if (!mounted) return;
    final mother = _mother;
    setState(() {
      _data = _PatientData(
        weeks: ((mother?['gestationalWeeks'] ?? mother?['pregnancyWeek'])
                as num?)
            ?.toInt(),
        uid: uid,
        motherId: mother?['id'] as String?,
        name: mother?['name']?.toString() ?? '',
        ashaPhone: _ashaPhone,
        checkUp: _checkUp,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return _content(context, data);
  }

  Widget _content(BuildContext context, _PatientData data) {
    final weeks = data.weeks;
    return Scaffold(
      backgroundColor: PatientPalette.cream,
      // CHANGED: DEV switch button (debug only) above the "Ask AMMA" button
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const DevSwitchButton(
            targetRoute: '/asha-dashboard',
            label: 'DEV: switch to ASHA',
          ),
          FloatingActionButton.extended(
            heroTag: 'askAmma',
            onPressed: () => Navigator.pushNamed(context, '/amma-chat'),
            backgroundColor: PatientPalette.gold,
            foregroundColor: PatientPalette.navyDeep,
            icon: const Icon(Icons.chat_bubble_outline),
            label: Text(
              'Ask AMMA',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          if (weeks != null)
            _HeroHeader(
              weeks: weeks,
              ashaPhone: data.ashaPhone,
              checkUp: data.checkUp,
            )
          else
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: _loadFailed || data.motherId != null
                    ? const Text('Your pregnancy record could not be shown.')
                    : _EnterCodeCard(onLinked: () => _follow(data.uid!)),
              ),
            ),
          if (weeks != null && PregnancyUtils.isNearTerm(weeks))
            const _NearTermBanner(),
          const _EmergencyStrip(),
          if (!_preview)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            EmergencyScreen(patientName: data.name),
                      ),
                    ),
                    icon: const Icon(Icons.emergency),
                    label: const Text('Record emergency request in AMMA'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PatientDashboard(),
                      ),
                    ),
                    icon: const Icon(Icons.folder_open),
                    label: const Text('My records, reminders and requests'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await AuthService().signOut();
                      if (!context.mounted) return;
                      Navigator.pushNamedAndRemoveUntil(
                          context, '/login', (route) => false);
                    },
                    icon: const Icon(Icons.logout),
                    label: const Text('Log out'),
                  ),
                ],
              ),
            ),
          Padding(
            // Bottom padding so the floating buttons don't cover the last card
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionTitle('My medicines and reminders'),
                MyMedicinesSection(
                  motherId: data.motherId ?? '',
                  patientName: data.name,
                  demo: _preview,
                ),
                if (data.uid != null && data.motherId != null) ...[
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => showReminderEditor(
                            context,
                            service: ReminderService(),
                            motherId: data.motherId!,
                            forMother: true,
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: PatientPalette.navy,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 48),
                          ),
                          icon: const Icon(Icons.add_alarm),
                          label: const Text('Add reminder'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PatientRemindersScreen(
                                motherId: data.motherId!,
                                patientUid: data.uid!,
                              ),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: PatientPalette.navy,
                            minimumSize: const Size(0, 48),
                          ),
                          icon: const Icon(Icons.edit),
                          label: const Text('Change'),
                        ),
                      ),
                    ],
                  ),
                  PatientLocalReminderControls(
                    patientUid: data.uid!,
                    motherId: data.motherId!,
                  ),
                ],
                const _SectionTitle('Free food, check-ups and delivery'),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pushNamed(context, '/benefits'),
                    child: Text(
                      'See all schemes  ›',
                      style: GoogleFonts.inter(
                        color: PatientPalette.navy,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
                const _SectionTitle('During pregnancy'),
                for (final video in EducationVideo.all)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: VideoSlot(video: video),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Links a new login to the record her ASHA registered.
class _EnterCodeCard extends StatefulWidget {
  final VoidCallback onLinked;
  const _EnterCodeCard({required this.onLinked});

  @override
  State<_EnterCodeCard> createState() => _EnterCodeCardState();
}

class _EnterCodeCardState extends State<_EnterCodeCard> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await FirestoreService()
          .linkPatientWithCode(_code.text)
          .timeout(const Duration(seconds: 15));
    } on ArgumentError catch (e) {
      error = '${e.message}';
    } catch (_) {
      error = 'Could not check the code. Check your internet and try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) widget.onLinked();
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'See your pregnancy record',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text('Ask your ASHA for your code and type it here.'),
              const SizedBox(height: 12),
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                onSubmitted: (_) => _busy ? null : _link(),
                decoration: InputDecoration(
                  hintText: 'Code from your ASHA',
                  errorText: _error,
                  errorMaxLines: 3,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _busy ? null : _link,
                child: Text(_busy ? 'Please wait' : 'Show my record'),
              ),
            ],
          ),
        ),
      );
}

class _HeroHeader extends StatelessWidget {
  final int weeks;
  final String? ashaPhone;
  final _CheckUp? checkUp;

  const _HeroHeader({
    required this.weeks,
    this.ashaPhone,
    this.checkUp,
  });

  @override
  Widget build(BuildContext context) {
    final due = PregnancyUtils.estimatedDueDate(weeks);
    final left = PregnancyUtils.weeksLeft(weeks);
    final trimester = PregnancyUtils.trimesterOf(weeks);
    final ordinal = const ['1st', '2nd', '3rd'][trimester - 1];
    final phone = ashaPhone;
    final next = checkUp;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [PatientPalette.navyDeep, PatientPalette.navy],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: Column(
            children: [
              // Top row: name + Contact ASHA (top right)
              Row(
                children: [
                  Text(
                    'AMMA',
                    style: GoogleFonts.lora(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                    ),
                  ),
                  const Spacer(),
                  if (phone != null)
                  InkWell(
                    onTap: () => dialNumber(context, phone),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: PatientPalette.gold,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.call, color: Colors.white, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'Contact ASHA',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Baby progress: ring + weeks to go
              Row(
                children: [
                  SizedBox(
                    width: 120,
                    height: 120,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: weeks / PregnancyUtils.fullTermWeeks,
                            strokeWidth: 10,
                            strokeCap: StrokeCap.round,
                            backgroundColor: Colors.white24,
                            valueColor: const AlwaysStoppedAnimation(
                                PatientPalette.gold),
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$weeks',
                              style: GoogleFonts.lora(
                                color: Colors.white,
                                fontSize: 40,
                                fontWeight: FontWeight.w700,
                                height: 1,
                              ),
                            ),
                            Text(
                              'WEEKS',
                              style: GoogleFonts.inter(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$left weeks to go',
                          style: GoogleFonts.lora(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Baby due about\n${due.day} ${PregnancyUtils.monthName(due)} ${due.year}',
                          style: GoogleFonts.inter(
                            color: Colors.white70,
                            fontSize: 15,
                            height: 1.4,
                          ),
                        ),
                        // NEW: reads out weeks, weeks to go and due date
                        ListenButton(
                          color: Colors.white,
                          text:
                              'You are $weeks weeks pregnant. $left weeks to go. Your baby is due about ${due.day} ${PregnancyUtils.monthName(due)} ${due.year}.',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              _TrimesterBar(weeks: weeks, currentLabel: ordinal),
              const SizedBox(height: 20),

              // Next appointment
              if (next != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 68,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: PatientPalette.goldSoft,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '${next.date.day}',
                            style: GoogleFonts.lora(
                              color: PatientPalette.navy,
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              height: 1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            PregnancyUtils.monthName(next.date)
                                .toUpperCase(),
                            style: GoogleFonts.inter(
                              color: PatientPalette.navy,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Next check-up',
                            style: GoogleFonts.inter(
                              color: PatientPalette.inkMuted,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            '${daysAwayText(next.date)}, ${clockText(next.date)}',
                            style: GoogleFonts.lora(
                              color: PatientPalette.ink,
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            next.details,
                            style: GoogleFonts.inter(
                              color: PatientPalette.inkMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // NEW: reads out the next check-up
                    ListenButton(
                      text: next.spoken,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Three segments: 1st, 2nd, 3rd trimester, filling up as weeks pass.
class _TrimesterBar extends StatelessWidget {
  final int weeks;
  final String currentLabel;

  const _TrimesterBar({required this.weeks, required this.currentLabel});

  // (start week, length in weeks) for each trimester
  static const List<List<int>> _segments = [
    [0, 13],
    [13, 14],
    [27, 13],
  ];

  @override
  Widget build(BuildContext context) {
    const labels = ['1st', '2nd', '3rd'];
    final current = PregnancyUtils.trimesterOf(weeks) - 1;

    return Row(
      children: List.generate(3, (i) {
        final start = _segments[i][0];
        final length = _segments[i][1];
        double fraction = (weeks - start) / length;
        if (fraction < 0) fraction = 0;
        if (fraction > 1) fraction = 1;
        final isCurrent = i == current;

        return Expanded(
          flex: length,
          child: Padding(
            padding: EdgeInsets.only(right: i < 2 ? 6 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: fraction,
                    minHeight: 10,
                    backgroundColor: Colors.white24,
                    valueColor:
                        const AlwaysStoppedAnimation(PatientPalette.gold),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isCurrent ? '${labels[i]}  • you are here' : labels[i],
                  style: GoogleFonts.inter(
                    color: isCurrent ? PatientPalette.gold : Colors.white60,
                    fontSize: 12,
                    fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class _NearTermBanner extends StatelessWidget {
  const _NearTermBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PatientPalette.goldSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PatientPalette.gold),
      ),
      child: Row(
        children: [
          const Icon(Icons.local_hospital, color: PatientPalette.navy, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Baby is almost here.\nKeep your hospital bag ready.\nTell your ASHA.',
              style: GoogleFonts.inter(
                color: PatientPalette.ink,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
          // NEW: reads out the near-term message
          const ListenButton(
            text:
                'Baby is almost here. Keep your hospital bag ready. Tell your ASHA.',
          ),
        ],
      ),
    );
  }
}

class _EmergencyStrip extends StatelessWidget {
  const _EmergencyStrip();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RiskColors.high.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Emergency?',
              style: GoogleFonts.lora(
                color: PatientPalette.ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          // NEW: reads out the emergency instruction
          const ListenButton(
            text: 'Emergency? Press the red button to call 108.',
          ),
          InkWell(
            onTap: () => dialNumber(context, emergencyNumber),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: RiskColors.high,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.call, color: Colors.white),
                  const SizedBox(width: 8),
                  Text(
                    'Call 108',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 12),
      child: Row(
        children: [
          Container(width: 4, height: 24, color: PatientPalette.gold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.lora(
                color: PatientPalette.ink,
                fontSize: 21,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          // NEW: reads out each section heading
          ListenButton(text: text),
        ],
      ),
    );
  }
}