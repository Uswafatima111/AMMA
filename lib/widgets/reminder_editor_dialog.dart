import 'package:flutter/material.dart';

import '../core/utils/date_text.dart';
import '../core/utils/save_status.dart';
import '../models/medicine_reminder_model.dart';
import '../services/reminder_service.dart';

/// Adds a reminder, or edits [reminder]. ASHAs and mothers share this form.
Future<void> showReminderEditor(
  BuildContext context, {
  required ReminderService service,
  required String motherId,
  MedicineReminderModel? reminder,
  bool forMother = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final sent = await showDialog<bool>(
    context: context,
    builder: (_) => _ReminderEditorDialog(
      service: service,
      motherId: motherId,
      reminder: reminder,
      forMother: forMother,
    ),
  );
  if (sent == null) return;
  messenger.showSnackBar(
    SnackBar(content: Text(sent ? 'Reminder saved' : notConfirmedYet)),
  );
}

class _ReminderEditorDialog extends StatefulWidget {
  const _ReminderEditorDialog({
    required this.service,
    required this.motherId,
    required this.reminder,
    required this.forMother,
  });

  final ReminderService service;
  final String motherId;
  final MedicineReminderModel? reminder;
  final bool forMother;

  @override
  State<_ReminderEditorDialog> createState() => _ReminderEditorDialogState();
}

class _ReminderEditorDialogState extends State<_ReminderEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.reminder?.medicineName);
  late final _instructions =
      TextEditingController(text: widget.reminder?.instructions);
  late bool _isMedicine = widget.reminder?.isMedicine ?? true;
  late DateTime _start = widget.reminder?.firstDay ?? _today;
  late DateTime? _end = widget.reminder?.lastDay;
  late TimeOfDay _time = _parse(widget.reminder?.reminderTime ?? '08:00');
  bool _saving = false;
  String? _error;

  static DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static TimeOfDay _parse(String time) {
    final parts = time.split(':').map(int.parse).toList();
    return TimeOfDay(hour: parts[0], minute: parts[1]);
  }

  String get _timeValue =>
      '${_time.hour.toString().padLeft(2, '0')}:'
      '${_time.minute.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _name.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDay(DateTime initial, DateTime first, String help) =>
      showDatePicker(
        context: context,
        helpText: help,
        initialDate: initial.isBefore(first) ? first : initial,
        firstDate: first,
        lastDate: DateTime(first.year + 2, first.month, first.day),
      );

  Future<void> _pickStart() async {
    final day = await _pickDay(
      _start,
      _start.isBefore(_today) ? _start : _today,
      'First day',
    );
    if (day == null || !mounted) return;
    setState(() {
      _start = day;
      if (_end?.isBefore(day) ?? false) _end = null;
    });
  }

  Future<void> _pickEnd() async {
    final day = await _pickDay(
      _end ?? _start.add(const Duration(days: 30)),
      _start,
      'Last day',
    );
    if (day != null && mounted) setState(() => _end = day);
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(context: context, initialTime: _time);
    if (time != null && mounted) setState(() => _time = time);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final end = _end;
    if (end == null) {
      setState(() => _error = 'Choose the last day.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final reminder = widget.reminder;
    try {
      final sent = await confirmedInTime(
        reminder == null
            ? widget.service.createReminder(
                motherId: widget.motherId,
                medicineName: _name.text,
                instructions: _instructions.text,
                startDate: _start,
                endDate: end,
                reminderTime: _timeValue,
                isMedicine: _isMedicine,
              )
            : widget.service.updateReminder(
                reminderId: reminder.id,
                medicineName: _name.text,
                instructions: _instructions.text,
                startDate: _start,
                endDate: end,
                reminderTime: _timeValue,
                isMedicine: _isMedicine,
              ),
      );
      if (mounted) Navigator.pop(context, sent);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save. Check your internet and try again.';
      });
    }
  }

  String? _check(String? value, int maxLength, {bool optional = false}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return optional ? null : 'Please fill this in.';
    return text.length > maxLength ? 'This is too long.' : null;
  }

  Widget _picker(String key, IconData icon, String label, VoidCallback pick) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton.icon(
          key: ValueKey('reminder.form.$key'),
          onPressed: _saving ? null : pick,
          icon: Icon(icon),
          label: Text(label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final end = _end;
    return AlertDialog(
      title: Text(widget.reminder == null ? 'Add reminder' : 'Edit reminder'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.medication),
                      label: Text('Medicine'),
                    ),
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.notifications_active),
                      label: Text('Other'),
                    ),
                  ],
                  selected: {_isMedicine},
                  onSelectionChanged: _saving
                      ? null
                      : (value) => setState(() => _isMedicine = value.single),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  key: const ValueKey('reminder.form.medicine'),
                  controller: _name,
                  decoration: InputDecoration(
                    labelText:
                        _isMedicine ? 'Medicine name' : 'What to remember',
                    hintText: _isMedicine ? null : 'For example, drink water',
                  ),
                  validator: (value) => _check(value, 120),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const ValueKey('reminder.form.instructions'),
                  controller: _instructions,
                  decoration: InputDecoration(
                    labelText: !_isMedicine
                        ? 'Note (optional)'
                        : widget.forMother
                            ? 'What your doctor told you'
                            : 'Care-team instructions',
                  ),
                  maxLines: 2,
                  validator: (value) =>
                      _check(value, 1000, optional: !_isMedicine),
                ),
                if (_isMedicine && widget.forMother)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Only add medicines your doctor or ASHA gave you.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                _picker(
                  'time',
                  Icons.schedule,
                  'Every day at ${reminderTimeText(_timeValue)}',
                  _pickTime,
                ),
                _picker(
                  'start',
                  Icons.calendar_today,
                  'First day: ${dateText(_start)}',
                  _pickStart,
                ),
                _picker(
                  'end',
                  Icons.event,
                  end == null ? 'Choose last day' : 'Last day: ${dateText(end)}',
                  _pickEnd,
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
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
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('reminder.form.save'),
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Saving…' : 'Save reminder'),
        ),
      ],
    );
  }
}
