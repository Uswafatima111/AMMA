import 'package:flutter/material.dart';

import '../../core/theme/patient_palette.dart';
import '../../services/patient_local_reminder_service.dart';
import '../../widgets/listen_button.dart';

/// Asks once whether to remind the patient on this phone, then keeps the saved
/// reminders up to date whenever the dashboard is open.
class PatientLocalReminderControls extends StatefulWidget {
  const PatientLocalReminderControls({
    required this.patientUid,
    required this.motherId,
    this.service,
    super.key,
  });

  final String patientUid;
  final String motherId;

  /// Replaced in tests.
  final PatientLocalReminderService? service;

  @override
  State<PatientLocalReminderControls> createState() =>
      _PatientLocalReminderControlsState();
}

class _PatientLocalReminderControlsState
    extends State<PatientLocalReminderControls> {
  static const _question =
      'Shall this phone remind you about medicines and check-ups? '
      'Reminders work without internet.';

  late final PatientLocalReminderService _service =
      widget.service ?? PatientLocalReminderService();
  LocalReminderState? _state;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _run(
      () => _service.resume(
        patientUid: widget.patientUid,
        motherId: widget.motherId,
      ),
    );
  }

  @override
  void dispose() {
    _service.close();
    super.dispose();
  }

  Future<void> _run(Future<LocalReminderState> Function() change) async {
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final state = await change();
      if (mounted) setState(() => _state = state);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _turnOn() => _run(
        () => _service.turnOn(
          patientUid: widget.patientUid,
          motherId: widget.motherId,
        ),
      );

  void _turnOff() => _run(() => _service.turnOff(widget.patientUid));

  @override
  Widget build(BuildContext context) {
    final state = _state;
    // Nothing to show until the earlier answer is known.
    if (state == null && !_failed) return const SizedBox.shrink();
    return Card(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...switch (state) {
              LocalReminderState.on => [
                  _row(
                    Icons.notifications_active,
                    'Reminders are on for this phone. '
                    'They work without internet.',
                  ),
                  _button('Turn off', _turnOff),
                ],
              LocalReminderState.declined => [
                  _row(Icons.notifications_off, 'Reminders are off.'),
                  _button('Turn on', _turnOn),
                ],
              LocalReminderState.blocked => [
                  _row(
                    Icons.notifications_off,
                    'Your phone is blocking AMMA reminders. Open the phone '
                    'settings, allow notifications for AMMA, then try again.',
                  ),
                  _button('Try again', _turnOn),
                ],
              LocalReminderState.notAsked || null => [
                  _row(Icons.notifications_active, _question, listen: true),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: _busy ? null : _turnOn,
                        style: FilledButton.styleFrom(
                          backgroundColor: PatientPalette.navy,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Yes, remind me'),
                      ),
                      _button('Not now', _turnOff),
                    ],
                  ),
                ],
            },
            if (_failed)
              const Text('Could not change reminders. Please try again.'),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData icon, String text, {bool listen = false}) => Row(
        children: [
          Icon(icon, color: PatientPalette.navy),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
          if (listen) ListenButton(text: text),
        ],
      );

  Widget _button(String label, VoidCallback onPressed) => TextButton(
        onPressed: _busy ? null : onPressed,
        style: TextButton.styleFrom(foregroundColor: PatientPalette.navy),
        child: Text(label),
      );
}
