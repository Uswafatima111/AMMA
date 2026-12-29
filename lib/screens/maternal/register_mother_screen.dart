import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/save_status.dart';
import '../../core/utils/vitals_validators.dart';
import '../../models/mother_model.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/health_service.dart';

class RegisterMotherScreen extends StatefulWidget {
  /// With a mother, this screen changes her details instead of adding one.
  final MotherModel? mother;

  const RegisterMotherScreen({super.key, this.mother});

  @override
  State<RegisterMotherScreen> createState() => _RegisterMotherScreenState();
}

class _RegisterMotherScreenState extends State<RegisterMotherScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _ageController = TextEditingController();
  final _weeksController = TextEditingController();
  final _bpController = TextEditingController();
  final _weightController = TextEditingController();
  final _hemoglobinController = TextEditingController();
  final _emergencyController = TextEditingController();

  final Set<String> _selectedSymptoms = {};
  MotherModel? get _editing => widget.mother;

  @override
  void initState() {
    super.initState();
    final mother = _editing;
    if (mother == null) return;
    _nameController.text = mother.name;
    _phoneController.text = mother.phone;
    _ageController.text = mother.age == 0 ? '' : '${mother.age}';
    _weeksController.text = '${mother.gestationalWeeks}';
    _emergencyController.text = mother.emergencyContact;
  }

  bool _isSaving = false;

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) {
      _snack('Please correct the fields marked in red');
      return;
    }
    if (_editing != null) return _saveChanges(_editing!);

    final ashaUid = AuthService().currentUser?.uid;
    if (ashaUid == null) {
      _snack('Please log in again');
      return;
    }

    setState(() => _isSaving = true);

    try {
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();
      final age = int.parse(_ageController.text.trim());
      final weeks = int.parse(_weeksController.text.trim());
      final bp = _bpController.text.trim();
      final weight = double.parse(_weightController.text.trim());
      final hb = double.parse(_hemoglobinController.text.trim());
      final emergency = _emergencyController.text.trim();
      final symptoms = _selectedSymptoms.toList();

      // The rule-based risk engine decides the starting risk level.
      final risk = HealthService().assess(
        pregnancyWeek: weeks,
        bloodPressure: bp,
        hemoglobin: hb,
        weight: weight,
        symptoms: symptoms,
      );

      // Her first health record is saved in the same write.
      var motherId = '';
      final sent = await confirmedInTime(FirestoreService()
          .createMotherProfile(
        name: name,
        age: age,
        phone: phone,
        gestationalWeeks: weeks,
        bloodPressure: bp,
        weight: weight,
        hemoglobin: hb,
        symptoms: symptoms,
        emergencyContact: emergency,
        assignedAshaId: ashaUid,
        risk: risk,
      )
          .then((id) => motherId = id));

      if (!mounted) return;
      if (!sent) {
        _snack(notConfirmedYet);
        Navigator.pop(context);
        return;
      }
      _snack('$name registered');
      Navigator.pushReplacementNamed(
        context,
        '/mother-profile',
        arguments: MotherModel(
          id: motherId,
          name: name,
          age: age,
          phone: phone,
          gestationalWeeks: weeks,
          bloodPressure: bp,
          weight: weight,
          hemoglobin: hb,
          symptoms: symptoms,
          emergencyContact: emergency,
          riskLevel: risk.riskLevel,
          riskScore: risk.score,
          assignedAshaId: ashaUid,
          createdAt: DateTime.now(),
        ),
      );
    } on ArgumentError catch (e) {
      _snack('${e.message}');
    } catch (e) {
      _snack(_failure(e));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _failure(Object error) => switch (error) {
        StateError(:final message) => message,
        FirebaseException(code: 'permission-denied') =>
          'AMMA did not allow this. Log out, log in again as an ASHA and retry.',
        _ => 'Could not save. Check your connection and try again.',
      };

  Future<void> _saveChanges(MotherModel mother) async {
    setState(() => _isSaving = true);
    try {
      final sent = await confirmedInTime(FirestoreService().updateMotherDetails(
        motherId: mother.id,
        name: _nameController.text,
        age: int.parse(_ageController.text.trim()),
        phone: _phoneController.text,
        gestationalWeeks: int.parse(_weeksController.text.trim()),
        emergencyContact: _emergencyController.text,
      ));
      if (!mounted) return;
      _snack(sent ? 'Details saved' : notConfirmedYet);
      Navigator.pop(context);
    } catch (e) {
      _snack(_failure(e));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _ageController.dispose();
    _weeksController.dispose();
    _bpController.dispose();
    _weightController.dispose();
    _hemoglobinController.dispose();
    _emergencyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppTheme.ashaTheme,
      child: Scaffold(
        backgroundColor: AshaColors.background,
        appBar: AppBar(
          backgroundColor: AshaColors.background,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Text(
            _editing == null ? 'Register mother' : 'Edit details',
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w700, color: AshaColors.ink),
          ),
          iconTheme: const IconThemeData(color: AshaColors.ink),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            // Not a ListView: that drops fields scrolled far away, and
            // dropped fields are not checked before saving.
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SectionLabel('Basic details'),
                _AppTextField(
                  controller: _nameController,
                  label: 'Full name',
                  icon: Icons.person_outline,
                  validator: Validators.required,
                ),
                _AppTextField(
                  controller: _phoneController,
                  label: 'Phone number',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: Validators.required,
                ),
                Row(
                  children: [
                    Expanded(
                      child: _AppTextField(
                        controller: _ageController,
                        label: 'Age',
                        icon: Icons.cake_outlined,
                        keyboardType: TextInputType.number,
                        validator: (v) => Validators.wholeNumber(v, 1, 120),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _AppTextField(
                        controller: _weeksController,
                        label: 'Weeks pregnant',
                        icon: Icons.pregnant_woman_outlined,
                        keyboardType: TextInputType.number,
                        validator: (v) => Validators.wholeNumber(v, 1, 42),
                      ),
                    ),
                  ],
                ),
                if (_editing == null) ...[
                const SizedBox(height: 8),
                const _SectionLabel('Vitals'),
                _AppTextField(
                  controller: _bpController,
                  label: 'Blood pressure (e.g. 118/76)',
                  icon: Icons.favorite_outline,
                  validator: Validators.bloodPressure,
                ),
                Row(
                  children: [
                    Expanded(
                      child: _AppTextField(
                        controller: _weightController,
                        label: 'Weight (kg)',
                        icon: Icons.monitor_weight_outlined,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: Validators.weight,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _AppTextField(
                        controller: _hemoglobinController,
                        label: 'Hemoglobin (g/dL)',
                        icon: Icons.water_drop_outlined,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        validator: Validators.hemoglobin,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const _SectionLabel('Symptoms'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: symptomOptions.map((symptom) {
                    final selected = _selectedSymptoms.contains(symptom);
                    return FilterChip(
                      label: Text(symptom),
                      selected: selected,
                      onSelected: (val) {
                        setState(() {
                          if (val) {
                            _selectedSymptoms.add(symptom);
                          } else {
                            _selectedSymptoms.remove(symptom);
                          }
                        });
                      },
                      selectedColor:
                          AshaColors.primary.withValues(alpha: 0.15),
                      checkmarkColor: AshaColors.primaryDark,
                      labelStyle: GoogleFonts.inter(
                        color: selected
                            ? AshaColors.primaryDark
                            : AshaColors.inkMuted,
                        fontWeight: FontWeight.w500,
                      ),
                      backgroundColor: AshaColors.surface,
                      side: BorderSide(
                        color:
                            selected ? AshaColors.primary : AshaColors.border,
                      ),
                    );
                  }).toList(),
                ),
                ],
                const SizedBox(height: 20),
                const _SectionLabel('Emergency contact'),
                _AppTextField(
                  controller: _emergencyController,
                  label: 'Emergency contact number',
                  icon: Icons.contact_phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: Validators.required,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _isSaving ? null : _handleSave,
                  child: _isSaving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : Text(_editing == null ? 'Save mother' : 'Save changes'),
                ),
              ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 10),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AshaColors.inkMuted,
        ),
      ),
    );
  }
}

class _AppTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  const _AppTextField({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        validator: validator,
        style: GoogleFonts.inter(color: AshaColors.ink),
        decoration: InputDecoration(
          labelText: label,
          labelStyle:
              GoogleFonts.inter(color: AshaColors.inkMuted, fontSize: 14),
          prefixIcon: Icon(icon, size: 20, color: AshaColors.inkMuted),
        ),
      ),
    );
  }
}