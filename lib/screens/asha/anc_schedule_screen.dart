import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/utils/date_text.dart';
import '../../services/appointment_service.dart';
import '../../services/firestore_service.dart';
import 'mother_details_screen.dart';

/// Open check-ups of all the ASHA's mothers, soonest first.
class AncScheduleScreen extends StatefulWidget {
  const AncScheduleScreen({this.checkUps, super.key});

  /// Replaced in tests.
  final Stream<List<Map<String, dynamic>>>? checkUps;

  @override
  State<AncScheduleScreen> createState() => _AncScheduleScreenState();
}

class _AncScheduleScreenState extends State<AncScheduleScreen> {
  late final _checkUps =
      widget.checkUps ?? AppointmentService().watchOpenCheckUpsForAsha();

  Future<void> _open(String motherId) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final mother = await FirestoreService().getMotherById(motherId);
      if (mother == null) throw StateError('Mother not found.');
      navigator.push(
        MaterialPageRoute(builder: (_) => MotherDetailsScreen(mother: mother)),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not load the record')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ANC schedule')),
        body: StreamBuilder<List<Map<String, dynamic>>>(
          stream: _checkUps,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('Unable to load check-ups.'));
            }
            final rows = snapshot.data;
            if (rows == null) {
              return const Center(child: CircularProgressIndicator());
            }
            if (rows.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'No check-ups planned. Open a mother and tap Next ANC to '
                    'add one.',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [for (final row in rows) _tile(row)],
            );
          },
        ),
      );

  Widget _tile(Map<String, dynamic> row) {
    final date = (row['date'] as Timestamp).toDate();
    final place = '${row['facilityName'] ?? ''}'.trim();
    final note = !date.isAfter(DateTime.now())
        ? 'Date has passed. Was it done?'
        : row['status'] == 'pending'
            ? 'Waiting for you to confirm'
            : '';
    return Card(
      child: ListTile(
        leading: const Icon(Icons.calendar_month),
        title: Text('${row['motherName'] ?? 'Unknown'}'),
        subtitle: Text([
          '${dateText(date)}, ${clockText(date)}',
          if (place.isNotEmpty) place,
          if (note.isNotEmpty) note,
        ].join('\n')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(row['motherId'] as String),
      ),
    );
  }
}
