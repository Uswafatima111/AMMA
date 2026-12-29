import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/utils/date_text.dart';
import '../../services/appointment_service.dart';

/// Lets the assigned ASHA add check-ups for a mother and record what happened.
class AshaCheckUpsSection extends StatefulWidget {
  const AshaCheckUpsSection({
    required this.motherId,
    required this.appointmentService,
    super.key,
  });

  final String motherId;
  final AppointmentService appointmentService;

  @override
  State<AshaCheckUpsSection> createState() => _AshaCheckUpsSectionState();
}

class _AshaCheckUpsSectionState extends State<AshaCheckUpsSection> {
  late final Stream<List<Map<String, dynamic>>> _checkUps = widget
      .appointmentService
      .watchAppointmentsForMother(widget.motherId);

  static DateTime? _dateOf(Map<String, dynamic> row) {
    final value = row['date'];
    return value is Timestamp ? value.toDate() : null;
  }

  Future<void> _add(List<Map<String, dynamic>> rows) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _CheckUpDialog(
          onSave: (date, type, place, doctor) {
            // Check-ups are never deleted, so booking a cancelled time again
            // needs a new identity.
            final cancelled = rows
                .where((row) =>
                    row['status'] == 'cancelled' &&
                    (_dateOf(row)?.isAtSameMomentAs(date) ?? false))
                .length;
            return widget.appointmentService.createAppointmentForMother(
              motherId: widget.motherId,
              date: date,
              type: type,
              doctorName: doctor,
              facilityName: place,
              appointmentKey: cancelled == 0 ? '' : 'again-$cancelled',
            );
          },
        ),
      );

  Future<void> _setStatus(Map<String, dynamic> row, String status) async {
    if (status == 'cancelled' && !await _confirmCancel()) return;
    var error = '';
    try {
      await widget.appointmentService
          .updateAppointmentStatus(
            appointmentId: row['id'] as String,
            status: status,
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      error = 'Could not update this check-up. Check your internet and try '
          'again.';
    }
    if (error.isEmpty || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }

  Future<bool> _confirmCancel() async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Cancel this check-up?'),
          content: const Text(
            'This cannot be undone. To change the date, cancel it and add a '
            'new check-up.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep it'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Cancel check-up'),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<List<Map<String, dynamic>>>(
        stream: _checkUps,
        builder: (context, snapshot) {
          final rows = snapshot.data ?? const [];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Check-ups',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _add(rows),
                    icon: const Icon(Icons.add),
                    label: const Text('Add check-up'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (snapshot.hasError)
                _note('Unable to load check-ups.')
              else if (!snapshot.hasData)
                const Center(child: CircularProgressIndicator())
              else if (rows.isEmpty)
                _note('No check-ups for this mother.')
              else
                ...rows.map(_tile),
            ],
          );
        },
      );

  Widget _note(String text) => Card(
        child: Padding(padding: const EdgeInsets.all(16), child: Text(text)),
      );

  Widget _tile(Map<String, dynamic> row) {
    final date = _dateOf(row);
    final status = '${row['status'] ?? 'scheduled'}';
    final isOver = date != null && !date.isAfter(DateTime.now());
    final place = '${row['facilityName'] ?? row['title'] ?? ''}'.trim();
    final doctor = '${row['doctorName'] ?? ''}'.trim();
    final label = switch (status) {
      'completed' => 'Done',
      'cancelled' => 'Cancelled',
      'pending' => 'Waiting for you to confirm',
      _ => isOver ? 'Date has passed. Was it done?' : 'Planned',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              date == null
                  ? 'Date not available'
                  : '${dateText(date)}, ${clockText(date)}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            if (place.isNotEmpty) Text(place),
            if (doctor.isNotEmpty) Text('Doctor: $doctor'),
            Text(label),
            if (status == 'scheduled' || status == 'pending')
              Wrap(
                spacing: 8,
                children: [
                  if (status == 'pending')
                    TextButton(
                      onPressed: () => _setStatus(row, 'scheduled'),
                      child: const Text('Confirm'),
                    )
                  else if (isOver)
                    TextButton(
                      onPressed: () => _setStatus(row, 'completed'),
                      child: const Text('Mark as done'),
                    ),
                  TextButton(
                    onPressed: () => _setStatus(row, 'cancelled'),
                    child: const Text('Cancel check-up'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _CheckUpDialog extends StatefulWidget {
  const _CheckUpDialog({required this.onSave});

  final Future<void> Function(
    DateTime date,
    String type,
    String place,
    String doctor,
  ) onSave;

  @override
  State<_CheckUpDialog> createState() => _CheckUpDialogState();
}

class _CheckUpDialogState extends State<_CheckUpDialog> {
  final _formKey = GlobalKey<FormState>();
  final _place = TextEditingController();
  final _doctor = TextEditingController();
  late DateTime _day;
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  String _type = 'routine';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day + 1);
  }

  @override
  void dispose() {
    _place.dispose();
    _doctor.dispose();
    super.dispose();
  }

  DateTime get _date =>
      DateTime(_day.year, _day.month, _day.day, _time.hour, _time.minute);

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (day != null && mounted) setState(() => _day = day);
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: _time);
    if (time != null && mounted) setState(() => _time = time);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_date.isAfter(DateTime.now())) {
      setState(() => _error = 'Choose a time that has not passed.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    String error;
    try {
      await widget
          .onSave(_date, _type, _place.text.trim(), _doctor.text.trim())
          .timeout(const Duration(seconds: 10));
      if (mounted) Navigator.pop(context);
      return;
    } on TimeoutException {
      error = 'Not confirmed yet. The internet may be off or slow. Close this '
          'and look at the list before adding it again.';
    } on StateError catch (e) {
      error = e.message.startsWith('Duplicate')
          ? 'This check-up has already been added.'
          : 'Unable to save. This mother may not be assigned to you.';
    } catch (_) {
      error = 'Unable to save. Check your internet and try again.';
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Add check-up'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _pickDay,
                    icon: const Icon(Icons.calendar_month),
                    label: Text(dateText(_day)),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _pickTime,
                    icon: const Icon(Icons.schedule),
                    label: Text(clockText(_date)),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(
                        value: 'routine',
                        child: Text('Routine check-up'),
                      ),
                      DropdownMenuItem(
                        value: 'followUp',
                        child: Text('Follow-up'),
                      ),
                    ],
                    onChanged: _saving ? null : (value) => _type = value!,
                  ),
                  TextFormField(
                    controller: _place,
                    decoration: const InputDecoration(
                      labelText: 'Hospital or health centre',
                    ),
                    maxLength: 200,
                    validator: (value) => (value ?? '').trim().isEmpty
                        ? 'Enter where the check-up is.'
                        : null,
                  ),
                  TextFormField(
                    controller: _doctor,
                    decoration: const InputDecoration(
                      labelText: 'Doctor (optional)',
                    ),
                    maxLength: 200,
                  ),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save check-up'),
          ),
        ],
      );
}
