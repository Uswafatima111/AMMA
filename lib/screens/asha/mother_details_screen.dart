import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_text.dart';
import '../../data/mother_mapper.dart';
import '../../services/appointment_service.dart';
import '../../services/alert_service.dart';
import '../../services/health_record_service.dart';
import '../../services/reminder_service.dart';
import 'asha_check_ups_section.dart';
import 'asha_medicine_reminders_section.dart';
import 'asha_help_requests_section.dart';

class MotherDetailsScreen extends StatelessWidget {
  final Map<String, dynamic> mother;

  const MotherDetailsScreen({super.key, required this.mother});

  @override
  Widget build(BuildContext context) {
    final motherId = mother['id'] as String;
    final patientUid = mother['patientUid'] as String? ??
        mother['userId'] as String?;

    return Scaffold(
      appBar: AppBar(title: const Text('Mother Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.pregnant_woman, size: 80),

            Text(
              '${mother['name']}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 30),

            Card(
              child: ListTile(
                leading: const Icon(Icons.pregnant_woman),
                title: const Text('Pregnancy Week'),
                subtitle: Text(
                  'Week ${mother['pregnancyWeek'] ?? mother['gestationalWeeks'] ?? 'Not recorded'}',
                ),
              ),
            ),

            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('Risk level'),
                subtitle: Text(MotherMapper.riskFrom(mother['riskLevel']).label),
              ),
            ),

            const SizedBox(height: 24),

            const Text(
              'Patient Help Requests',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            AshaHelpRequestsSection(
              motherId: mother['id'] as String,
              alertService: AlertService(),
            ),

            const SizedBox(height: 24),

            const Text(
              'Health Records',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 12),

            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: HealthRecordService().getHealthRecords(motherId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Unable to load health records.'),
                    ),
                  );
                }

                final records = HealthRecordService.newestFirst(
                  (snapshot.data?.docs ?? []).map((doc) => doc.data()),
                );

                if (records.isEmpty) {
                  return const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No health records found.'),
                    ),
                  );
                }

                return Column(
                  children: records.map((data) {
                    final date = data['recordedAt'] ?? data['date'];
                    final symptoms = data['symptoms'];
                    final notes = '${data['notes'] ?? ''}'.trim();

                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.health_and_safety),
                        title: Text('Blood Pressure: ${data['bloodPressure']}'),
                        subtitle: Text(
                          [
                            if (date is Timestamp) dateText(date.toDate()),
                            if (data['riskLevel'] != null)
                              MotherMapper.riskFrom(data['riskLevel']).label,
                            'Weight: ${data['weight']} kg',
                            'Hemoglobin: ${data['hemoglobin']} g/dL',
                            if (symptoms is List && symptoms.isNotEmpty)
                              'Symptoms: ${symptoms.join(', ')}',
                            if (notes.isNotEmpty) 'Notes: $notes',
                          ].join('\n'),
                        ),
                        isThreeLine: true,
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            const SizedBox(height: 28),

            AshaCheckUpsSection(
              motherId: motherId,
              appointmentService: AppointmentService(),
            ),

            const SizedBox(height: 28),

            AshaMedicineRemindersSection(
              motherId: mother['id'] as String,
              reminderService: ReminderService(),
              patientUid: patientUid,
            ),

            const SizedBox(height: 20),

            Text(
              'Patient ID: ${patientUid ?? 'Not linked'}',
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
