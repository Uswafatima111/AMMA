import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/theme/app_theme.dart';
import '../../core/constants/app_enums.dart';
import '../../core/utils/contact_launcher.dart';
import '../../core/utils/save_status.dart';
import '../../models/mother_model.dart';
import '../../data/mother_mapper.dart';
import '../../services/firestore_service.dart';
import '../asha/asha_emergency_screen.dart';
import '../asha/mother_details_screen.dart';
import 'register_mother_screen.dart';

class MotherProfileScreen extends StatefulWidget {
  /// Shown at once; the saved record then replaces it and keeps it current.
  /// Without one, a sample is shown (signed-out preview only).
  final MotherModel? mother;

  const MotherProfileScreen({super.key, this.mother});

  @override
  State<MotherProfileScreen> createState() => _MotherProfileScreenState();
}

class _MotherProfileScreenState extends State<MotherProfileScreen> {
  late MotherModel mother = widget.mother ?? _mockMother;
  late final Stream<Map<String, dynamic>?>? _saved = widget.mother == null
      ? null
      : FirestoreService().watchMother(widget.mother!.id);

  Future<void> _createCode() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final sent =
          await confirmedInTime(FirestoreService().createLinkCode(mother.id));
      if (!sent) {
        messenger.showSnackBar(const SnackBar(content: Text(notConfirmedYet)));
      }
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not create a code')),
      );
    }
  }

  void _emergency() => showModalBottomSheet<void>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.local_hospital, color: RiskColors.high),
                title: const Text('Call 108 (ambulance)'),
                onTap: () => dialNumber(context, emergencyNumber),
              ),
              if (mother.phone.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.call),
                  title: Text('Call ${mother.name}'),
                  subtitle: Text(mother.phone),
                  onTap: () => dialNumber(context, mother.phone),
                ),
              if (mother.emergencyContact.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.contact_phone),
                  title: const Text('Call her emergency contact'),
                  subtitle: Text(mother.emergencyContact),
                  onTap: () => dialNumber(context, mother.emergencyContact),
                ),
              ListTile(
                leading: const Icon(Icons.list_alt),
                title: const Text('See emergency requests'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AshaEmergencyScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );

  static final MotherModel _mockMother = MotherModel(
    id: 'mock-amina-01',
    name: 'Amina',
    age: 26,
    phone: '9876543210',
    gestationalWeeks: 24,
    bloodPressure: '118/76',
    weight: 54,
    hemoglobin: 11.2,
    symptoms: const [],
    emergencyContact: '9876500000',
    riskLevel: RiskLevel.low,
    assignedAshaId: 'mock-asha-01',
    createdAt: DateTime.now(),
  );

  Future<void> _openDetails(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final data = await FirestoreService().getMotherById(mother.id);
      if (data == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('No saved record for this mother')),
        );
        return;
      }
      navigator.push(
        MaterialPageRoute(builder: (_) => MotherDetailsScreen(mother: data)),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Could not load the record')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<String, dynamic>?>(
        stream: _saved,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data != null) {
            mother = MotherMapper.fromMap(data, id: mother.id);
          }
          return _page(context);
        },
      );

  Widget _page(BuildContext context) {
    return Theme(
      data: AppTheme.ashaTheme,
      child: Scaffold(
        backgroundColor: AshaColors.background,
        appBar: AppBar(
          backgroundColor: AshaColors.background,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: AshaColors.ink),
          title: Text(
            mother.name,
            style: GoogleFonts.inter(fontWeight: FontWeight.w700, color: AshaColors.ink),
          ),
          actions: [
            if (_saved != null)
              IconButton(
                tooltip: 'Edit details',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RegisterMotherScreen(mother: mother),
                  ),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              OutlinedButton.icon(
                onPressed: () => _openDetails(context),
                icon: const Icon(Icons.folder_open),
                label: const Text('Help requests, reminders and appointments'),
              ),
              const SizedBox(height: 12),
              // Header: avatar + weeks + risk badge
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AshaColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AshaColors.border),
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: AshaColors.primary.withValues(alpha: 0.12),
                      child: Text(
                        mother.name.isNotEmpty ? mother.name[0].toUpperCase() : '?',
                        style: GoogleFonts.inter(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: AshaColors.primaryDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${mother.gestationalWeeks} weeks',
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AshaColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: mother.riskLevel.color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(mother.riskLevel.icon, size: 16, color: mother.riskLevel.color),
                          const SizedBox(width: 6),
                          Text(
                            mother.riskLevel.label,
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: mother.riskLevel.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Text('Latest vitals', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _VitalTile(
                      icon: Icons.favorite_outline,
                      label: 'Blood pressure',
                      value: mother.bloodPressure,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _VitalTile(
                      icon: Icons.monitor_weight_outlined,
                      label: 'Weight',
                      value: '${mother.weight} kg',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _VitalTile(
                      icon: Icons.water_drop_outlined,
                      label: 'Hemoglobin',
                      value: '${mother.hemoglobin}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              if (_saved != null) ...[
                _LoginCodeCard(mother: mother, onCreate: _createCode),
                const SizedBox(height: 16),
              ],

              _ToolRow(
                icon: Icons.favorite_border,
                label: 'Health check',
                onTap: () {
                  Navigator.pushNamed(context, '/health-check', arguments: mother);
                },
              ),
              _ToolRow(
                icon: Icons.calendar_month_outlined,
                label: 'Next ANC',
                onTap: () => _openDetails(context),
              ),
              _ToolRow(
                icon: Icons.emergency_outlined,
                label: 'Emergency',
                onTap: _emergency,
                isUrgent: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The code the mother types into AMMA to see this record on her own phone.
class _LoginCodeCard extends StatelessWidget {
  final MotherModel mother;
  final VoidCallback onCreate;

  const _LoginCodeCard({required this.mother, required this.onCreate});

  @override
  Widget build(BuildContext context) {
    final code = mother.linkCode;
    if (mother.hasLogin) {
      return Text(
        '${mother.name} can see her record in AMMA.',
        style: GoogleFonts.inter(color: AshaColors.inkMuted),
      );
    }
    if (code == null) {
      return OutlinedButton.icon(
        onPressed: onCreate,
        icon: const Icon(Icons.key),
        label: const Text('Create a login code for her'),
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AshaColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AshaColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Login code for ${mother.name}',
              style: GoogleFonts.inter(color: AshaColors.inkMuted)),
          const SizedBox(height: 4),
          SelectableText(
            '${code.substring(0, 4)} ${code.substring(4)}',
            style: GoogleFonts.inter(
                fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 2),
          ),
          const SizedBox(height: 4),
          Text(
            'She taps "New here? Create an account" and enters this code. '
            'Give it only to her.',
            style: GoogleFonts.inter(fontSize: 13, color: AshaColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _VitalTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _VitalTile({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      decoration: BoxDecoration(
        color: AshaColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AshaColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: AshaColors.primary),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 15, color: AshaColors.ink),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 11, color: AshaColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isUrgent;

  const _ToolRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isUrgent = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AshaColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUrgent ? RiskColors.high.withValues(alpha: 0.3) : AshaColors.border,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: isUrgent ? RiskColors.high : AshaColors.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.inter(fontWeight: FontWeight.w500, color: AshaColors.ink),
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AshaColors.inkMuted),
          ],
        ),
      ),
    );
  }
}