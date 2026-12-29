import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/patient_palette.dart';
import '../models/medicine_reminder_model.dart';
import '../services/reminder_service.dart';
import '../services/tts_service.dart';
import 'listen_button.dart';

class _Dose {
  final String id;
  final String time; // HH:mm
  final String name;
  final String instructions;
  final bool isMedicine;
  const _Dose(this.id, this.time, this.name, this.instructions,
      {this.isMedicine = true});

  /// A reminder moved to another time is due again.
  String get key => '$id@$time';
}

/// Shows today's reminders from the ASHA and from the mother herself. It never
/// suggests a medicine or dose.
/// demo = true shows SAMPLE doses (for the presentation, no login needed).
class MyMedicinesSection extends StatefulWidget {
  final String motherId;
  final String patientName;
  final bool demo;
  const MyMedicinesSection({
    super.key,
    this.motherId = '',
    this.patientName = '',
    this.demo = false,
  });

  @override
  State<MyMedicinesSection> createState() => _MyMedicinesSectionState();
}

class _MyMedicinesSectionState extends State<MyMedicinesSection> {
  Timer? _timer;
  List<_Dose> _latest = [];
  final Set<String> _taken = {};
  final Set<String> _shown = {};
  final Map<String, DateTime> _snoozed = {};
  bool _dialogOpen = false;

  static String _hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    if (widget.demo) {
      final now = DateTime.now();
      _latest = [
        _Dose('demo1', _hm(now.add(const Duration(minutes: 1))),
            'Sample tablet A', 'Sample instruction entered by ASHA'),
        _Dose('demo2', _hm(now.add(const Duration(minutes: 3))),
            'Sample tablet B', 'Sample instruction entered by ASHA'),
      ];
    }
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  DateTime _scheduled(_Dose d) {
    final n = DateTime.now();
    final p = d.time.split(':');
    return DateTime(n.year, n.month, n.day, int.parse(p[0]), int.parse(p[1]));
  }

  void _check() {
    if (!mounted || _dialogOpen) return;
    final now = DateTime.now();
    for (final d in _latest) {
      if (_taken.contains(d.id)) continue;
      final s = _scheduled(d);
      final snooze = _snoozed[d.id];
      final due = snooze != null
          ? !now.isBefore(snooze)
          : (!_shown.contains(d.key) &&
              !now.isBefore(s) &&
              now.isBefore(s.add(const Duration(minutes: 30))));
      if (due) {
        _show(d);
        return;
      }
    }
  }

  Future<void> _show(_Dose d) async {
    _dialogOpen = true;
    _shown.add(d.key);
    _snoozed.remove(d.id);
    final who = widget.patientName.isEmpty ? '' : '${widget.patientName}, ';
    final line = d.isMedicine
        ? '${who}time for your medicine.'
        : '${who}here is your reminder.';
    try {
      TtsService.instance.speak('$line ${d.name}.');
    } catch (_) {}
    final taken = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: PatientPalette.cream,
        title: Text(line,
            style: GoogleFonts.lora(
                fontWeight: FontWeight.w700, color: PatientPalette.ink)),
        content: Text('${d.name}\n${d.instructions}',
            style: GoogleFonts.inter(fontSize: 16, color: PatientPalette.ink)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Remind me later'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: PatientPalette.navy),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(d.isMedicine ? 'Taken' : 'Done'),
          ),
        ],
      ),
    );
    _dialogOpen = false;
    if (!mounted) return;
    setState(() {
      if (taken == true) {
        _taken.add(d.id);
      } else {
        _snoozed[d.id] = DateTime.now().add(const Duration(minutes: 10));
      }
    });
  }

  List<_Dose> _fromSnapshot(QuerySnapshot<Map<String, dynamic>>? snap) {
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    final out = <_Dose>[];
    for (final d in snap?.docs ?? const []) {
      try {
        final m = MedicineReminderModel.fromMap(d.id, d.data());
        final s = m.startDate.toUtc();
        final e = m.endDate.toUtc();
        final start = DateTime(s.year, s.month, s.day);
        final end = DateTime(e.year, e.month, e.day);
        if (m.active && !day.isBefore(start) && !day.isAfter(end)) {
          out.add(_Dose(m.id, m.reminderTime, m.medicineName, m.instructions,
              isMedicine: m.isMedicine));
        }
      } catch (_) {}
    }
    out.sort((a, b) => a.time.compareTo(b.time));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.demo) return _cards(_latest);
    if (widget.motherId.isEmpty) {
      return _note('No reminders to show');
    }
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: ReminderService().watchForMother(widget.motherId),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _note('Could not load reminders');
        _latest = _fromSnapshot(snapshot.data);
        return _cards(_latest);
      },
    );
  }

  Widget _note(String t) => Text(t,
      style: GoogleFonts.inter(color: PatientPalette.inkMuted, fontSize: 15));

  Widget _cards(List<_Dose> items) {
    if (items.isEmpty) return _note('Nothing to remember today');
    return Column(
      children: items.map((m) {
        final done = _taken.contains(m.id);
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PatientPalette.border),
          ),
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: PatientPalette.goldSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(m.time,
                    style: GoogleFonts.lora(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: PatientPalette.navy)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(m.name,
                        style: GoogleFonts.lora(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: PatientPalette.ink)),
                    if (m.instructions.isNotEmpty)
                      Text(m.instructions,
                        style: GoogleFonts.inter(
                            fontSize: 14, color: PatientPalette.inkMuted)),
                  ],
                ),
              ),
              ListenButton(
                  text: 'At ${m.time}: ${m.name}. ${m.instructions}'),
              IconButton(
                tooltip: m.isMedicine ? 'Taken' : 'Done',
                icon: Icon(
                    done ? Icons.check_circle : Icons.check_circle_outline,
                    color: PatientPalette.navy,
                    size: 30),
                onPressed: () => setState(() {
                  done ? _taken.remove(m.id) : _taken.add(m.id);
                }),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}