import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/theme/patient_palette.dart';
import '../../core/utils/date_text.dart';
import '../../core/utils/save_status.dart';
import '../../models/medicine_reminder_model.dart';
import '../../services/reminder_service.dart';
import '../../widgets/listen_button.dart';
import '../../widgets/reminder_editor_dialog.dart';

/// All reminders of the signed-in mother. She fully controls the ones she
/// added. For her ASHA's reminders she can change the time or pause them.
class PatientRemindersScreen extends StatefulWidget {
  const PatientRemindersScreen({
    required this.motherId,
    required this.patientUid,
    this.service,
    super.key,
  });

  final String motherId;
  final String patientUid;

  /// Replaced in tests.
  final ReminderService? service;

  @override
  State<PatientRemindersScreen> createState() => _PatientRemindersScreenState();
}

class _PatientRemindersScreenState extends State<PatientRemindersScreen> {
  late final _service = widget.service ?? ReminderService();
  late final _reminders = _service.watchForMother(widget.motherId);

  Future<void> _edit([MedicineReminderModel? reminder]) => showReminderEditor(
    context,
    service: _service,
    motherId: widget.motherId,
    reminder: reminder,
    forMother: true,
  );

  Future<void> _run(Future<void> Function() change) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (await confirmedInTime(change())) return;
      messenger.showSnackBar(const SnackBar(content: Text(notConfirmedYet)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Could not change this. Please try again.'),
        ),
      );
    }
  }

  Future<void> _changeTime(MedicineReminderModel reminder) async {
    final parts = reminder.reminderTime.split(':').map(int.parse).toList();
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: parts[0], minute: parts[1]),
    );
    if (time == null) return;
    await _run(
      () => _service.setTime(
        reminderId: reminder.id,
        reminderTime:
            '${time.hour.toString().padLeft(2, '0')}:'
            '${time.minute.toString().padLeft(2, '0')}',
      ),
    );
  }

  Future<void> _delete(MedicineReminderModel reminder) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this reminder?'),
        content: Text(reminder.medicineName),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes == true) await _run(() => _service.deleteReminder(reminder.id));
  }

  List<MedicineReminderModel> _sorted(QuerySnapshot<Map<String, dynamic>> all) {
    final reminders = <MedicineReminderModel>[];
    for (final doc in all.docs) {
      try {
        reminders.add(MedicineReminderModel.fromMap(doc.id, doc.data()));
      } on FormatException {
        // One damaged record must not hide the others.
      }
    }
    final now = DateTime.now();
    int order(MedicineReminderModel r) =>
        r.isFinished(now) ? 2 : (r.active ? 0 : 1);
    return reminders..sort((a, b) {
      final byState = order(a).compareTo(order(b));
      return byState != 0 ? byState : a.reminderTime.compareTo(b.reminderTime);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PatientPalette.cream,
    appBar: AppBar(
      backgroundColor: PatientPalette.cream,
      title: const Text('My reminders'),
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _edit,
      backgroundColor: PatientPalette.gold,
      foregroundColor: PatientPalette.navyDeep,
      icon: const Icon(Icons.add_alarm),
      label: const Text('Add reminder'),
    ),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _reminders,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load reminders.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final reminders = _sorted(snapshot.data!);
        if (reminders.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No reminders yet. Tap "Add reminder" to make one.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [for (final reminder in reminders) _card(reminder)],
        );
      },
    ),
  );

  Widget _card(MedicineReminderModel reminder) {
    final own = reminder.createdBy == widget.patientUid;
    final finished = reminder.isFinished(DateTime.now());
    final time = reminderTimeText(reminder.reminderTime);
    return Card(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  reminder.isMedicine
                      ? Icons.medication
                      : Icons.notifications_active,
                  color: PatientPalette.navy,
                  size: 30,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reminder.medicineName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: PatientPalette.ink,
                        ),
                      ),
                      Text(
                        [
                          'Every day at $time',
                          finished
                              ? 'Finished on ${dateText(reminder.lastDay)}'
                              : 'Until ${dateText(reminder.lastDay)}',
                          if (reminder.instructions.isNotEmpty)
                            reminder.instructions,
                          own ? 'Added by you' : 'From your ASHA',
                        ].join('\n'),
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: PatientPalette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                ListenButton(
                  text:
                      'Every day at $time: ${reminder.medicineName}. '
                      '${reminder.instructions}',
                ),
                if (!finished)
                  Switch(
                    key: ValueKey('reminder.active.${reminder.id}'),
                    value: reminder.active,
                    activeTrackColor: PatientPalette.navy,
                    onChanged: (value) => _run(
                      () => _service.setActive(
                        reminderId: reminder.id,
                        active: value,
                      ),
                    ),
                  ),
              ],
            ),
            Wrap(
              children: [
                if (own) ...[
                  _action(Icons.edit, 'Edit', () => _edit(reminder)),
                  _action(
                    Icons.delete_outline,
                    'Delete',
                    () => _delete(reminder),
                  ),
                ] else if (!finished)
                  _action(
                    Icons.schedule,
                    'Change time',
                    () => _changeTime(reminder),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback onPressed) =>
      TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(foregroundColor: PatientPalette.navy),
        icon: Icon(icon, size: 20),
        label: Text(label),
      );
}
