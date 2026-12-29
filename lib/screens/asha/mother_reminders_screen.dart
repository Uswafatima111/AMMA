import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/mother_model.dart';
import '../../services/reminder_service.dart';
import 'asha_medicine_reminders_section.dart';

/// Reminders of one mother. What the ASHA adds shows on the mother's dashboard.
class MotherRemindersScreen extends StatefulWidget {
  const MotherRemindersScreen({required this.mother, super.key});

  final MotherModel mother;

  @override
  State<MotherRemindersScreen> createState() => _MotherRemindersScreenState();
}

class _MotherRemindersScreenState extends State<MotherRemindersScreen> {
  final _service = ReminderService();

  @override
  Widget build(BuildContext context) {
    final mother = widget.mother;
    return Theme(
      data: AppTheme.ashaTheme,
      child: Scaffold(
        appBar: AppBar(title: Text(mother.name)),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              mother.hasLogin
                  ? 'Reminders you add here show on ${mother.name}\'s '
                      'dashboard.'
                  : '${mother.name} has no login yet. She will see these '
                      'reminders after she signs up with her code.',
            ),
            const SizedBox(height: 16),
            AshaMedicineRemindersSection(
              motherId: mother.id,
              reminderService: _service,
              patientUid: mother.patientUid,
            ),
          ],
        ),
      ),
    );
  }
}
