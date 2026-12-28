import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/utils/contact_launcher.dart';
import '../../services/emergency_service.dart';
import '../../widgets/request_delivery.dart';

class EmergencyScreen extends StatefulWidget {
  final String patientName;

  /// Replaced in tests.
  final Future<void> Function()? sendRequest;
  final Future<String?> Function()? loadAshaPhone;

  const EmergencyScreen({
    super.key,
    this.patientName = '',
    this.sendRequest,
    this.loadAshaPhone,
  });

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  final RequestDelivery _delivery = RequestDelivery();
  // Read early, while the number may still come from the internet.
  late final Future<String?> _ashaPhone =
      (widget.loadAshaPhone ?? loadAssignedAshaPhone)();

  @override
  void initState() {
    super.initState();
    _ashaPhone;
  }

  @override
  void dispose() {
    _delivery.dispose();
    super.dispose();
  }

  Future<void> _createEmergency() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('No authenticated user found.');
    await EmergencyService().createEmergency(
      userId: user.uid,
      message: 'Emergency SOS activated by the patient.',
    );
  }

  String get _smsText {
    final name = widget.patientName.trim();
    return 'AMMA EMERGENCY: ${name.isEmpty ? '' : 'This is $name. '}'
        'I need help now. Please call me.';
  }

  Future<void> _confirmEmergency() async {
    final shouldSend = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Emergency SOS'),
          content: const Text(
            'Submit an in-app emergency request? '
            'This does not contact an ambulance or emergency services.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text('SUBMIT REQUEST'),
            ),
          ],
        );
      },
    );

    if (shouldSend == true) {
      await _delivery.send(widget.sendRequest ?? _createEmergency);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Emergency SOS'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.emergency,
                size: 100,
              ),

              const SizedBox(height: 24),

              const Text(
                'Emergency Assistance',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              const Text(
                'In an emergency, call 108 first. AMMA does not call an '
                'ambulance for you.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                ),
              ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 60,
                child: FilledButton.icon(
                  onPressed: () => dialNumber(context, emergencyNumber),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.call),
                  label: const Text(
                    'Call 108',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              ListenableBuilder(
                listenable: _delivery,
                builder: (context, _) => SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: OutlinedButton.icon(
                    onPressed: _delivery.isBusy ? null : _confirmEmergency,
                    icon: _delivery.isBusy
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(),
                          )
                        : const Icon(Icons.warning),
                    label: Text(
                      _delivery.isBusy
                          ? 'Sending...'
                          : 'Record request for ASHA',
                    ),
                  ),
                ),
              ),

              RequestDeliveryNotice(
                delivery: _delivery,
                ashaPhone: _ashaPhone,
                smsText: _smsText,
                deliveredText: 'Emergency request recorded in AMMA. It does '
                    'not contact emergency services. Call 108 for help now.',
                emergency: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
