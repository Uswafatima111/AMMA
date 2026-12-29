import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/utils/date_text.dart';
import '../../models/medicine_reminder_model.dart';
import '../../services/reminder_service.dart';
import '../../widgets/reminder_editor_dialog.dart';

class AshaMedicineRemindersSection extends StatelessWidget {
  const AshaMedicineRemindersSection({
    required this.motherId,
    required this.reminderService,
    this.patientUid,
    super.key,
  });

  final String motherId;
  final ReminderService reminderService;

  /// The mother's login, to mark the reminders she added herself.
  final String? patientUid;

  Future<void> _editReminder(
    BuildContext context, {
    MedicineReminderModel? reminder,
  }) => showReminderEditor(
    context,
    service: reminderService,
    motherId: motherId,
    reminder: reminder,
  );

  Future<void> _setActive(
    BuildContext context,
    MedicineReminderModel reminder,
    bool active,
  ) async {
    try {
      await reminderService.setActive(reminderId: reminder.id, active: active);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update this reminder.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Expanded(
            child: Text(
              'Reminders',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ),
          FilledButton.icon(
            key: const ValueKey('reminder.create'),
            onPressed: () => _editReminder(context),
            icon: const Icon(Icons.add),
            label: const Text('Add reminder'),
          ),
        ],
      ),
      const SizedBox(height: 12),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: reminderService.watchForMother(motherId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          if (snapshot.hasError) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Unable to load reminders.'),
              ),
            );
          }
          final reminders = snapshot.data?.docs ?? [];
          if (reminders.isEmpty) {
            return const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No reminders for this mother.'),
              ),
            );
          }
          return Column(
            children: reminders.map((document) {
              final reminder = MedicineReminderModel.fromMap(
                document.id,
                document.data(),
              );
              return Card(
                child: ListTile(
                  key: ValueKey('reminder.tile.${reminder.id}'),
                  leading: Icon(
                    !reminder.active
                        ? Icons.pause_circle
                        : reminder.isMedicine
                        ? Icons.medication
                        : Icons.notifications_active,
                  ),
                  title: Text(reminder.medicineName),
                  subtitle: Text(
                    [
                      if (reminder.instructions.isNotEmpty)
                        reminder.instructions,
                      '${reminderTimeText(reminder.reminderTime)}, '
                          '${dateText(reminder.firstDay)} to '
                          '${dateText(reminder.lastDay)}',
                      if (patientUid != null &&
                          reminder.createdBy == patientUid)
                        'Added by the mother',
                    ].join('\n'),
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: ValueKey('reminder.edit.${reminder.id}'),
                        tooltip: 'Edit reminder',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () =>
                            _editReminder(context, reminder: reminder),
                      ),
                      Switch(
                        key: ValueKey('reminder.active.${reminder.id}'),
                        value: reminder.active,
                        onChanged: (value) =>
                            _setActive(context, reminder, value),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text(
          'Enter only the instructions provided by the care team. '
          'This screen does not recommend medicines or doses.',
          style: TextStyle(fontSize: 12),
        ),
      ),
    ],
  );
}
