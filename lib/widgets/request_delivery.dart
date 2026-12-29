import 'dart:async';

import 'package:flutter/material.dart';

import '../core/utils/contact_launcher.dart';
import '../services/asha_service.dart';

enum DeliveryStatus { idle, sending, waiting, delivered, failed }

/// Follows one request to the server. Without internet Firestore keeps a write
/// pending instead of failing, so after [patience] the status becomes
/// [DeliveryStatus.waiting] and the user can be told that nothing has arrived.
class RequestDelivery extends ChangeNotifier {
  final Duration patience;
  DeliveryStatus _status = DeliveryStatus.idle;
  bool _disposed = false;

  RequestDelivery({this.patience = const Duration(seconds: 8)});

  DeliveryStatus get status => _status;

  /// True while a request is on its way, so it must not be sent twice.
  bool get isBusy =>
      _status == DeliveryStatus.sending || _status == DeliveryStatus.waiting;

  Future<void> send(Future<void> Function() request) async {
    if (isBusy) return;
    _set(DeliveryStatus.sending);
    final timer = Timer(patience, () => _set(DeliveryStatus.waiting));
    try {
      await request();
      _set(DeliveryStatus.delivered);
    } catch (_) {
      _set(DeliveryStatus.failed);
    } finally {
      timer.cancel();
    }
  }

  void _set(DeliveryStatus status) {
    if (_disposed) return;
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The assigned ASHA's phone number, or null when there is none to show.
Future<String?> loadAssignedAshaPhone() async {
  try {
    final contact = await AshaService().getAshaContact();
    final phone = contact?['phone']?.toString().trim() ?? '';
    return phone.isEmpty ? null : phone;
  } catch (_) {
    return null;
  }
}

/// Tells the patient what happened to a request, and offers SMS while it has
/// not arrived. Shows nothing before a request is sent.
class RequestDeliveryNotice extends StatelessWidget {
  final RequestDelivery delivery;
  final Future<String?> ashaPhone;
  final String smsText;
  final String deliveredText;
  final bool emergency;

  const RequestDeliveryNotice({
    super.key,
    required this.delivery,
    required this.ashaPhone,
    required this.smsText,
    required this.deliveredText,
    this.emergency = false,
  });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: delivery,
        builder: (context, _) => switch (delivery.status) {
          DeliveryStatus.idle ||
          DeliveryStatus.sending =>
            const SizedBox.shrink(),
          DeliveryStatus.delivered => _box(
              context,
              color: Colors.green,
              children: [Text(deliveredText)],
            ),
          DeliveryStatus.waiting => _notDelivered(
              context,
              title: 'Not sent yet',
              detail: 'The internet may be off or slow. Your request has not '
                  'reached your ASHA. AMMA is still trying, so keep the app '
                  'open.',
            ),
          DeliveryStatus.failed => _notDelivered(
              context,
              title: 'Not sent',
              detail: 'Your request did not reach your ASHA. Check your '
                  'internet and try again.',
            ),
        },
      );

  Widget _notDelivered(
    BuildContext context, {
    required String title,
    required String detail,
  }) =>
      _box(
        context,
        color: Colors.red,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(detail),
          if (emergency) ...[
            const SizedBox(height: 8),
            const Text(
              'Call 108 now. Do not wait for a reply.',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
          const SizedBox(height: 8),
          FutureBuilder<String?>(
            future: ashaPhone,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const SizedBox.shrink();
              }
              final phone = snapshot.data;
              if (phone == null) {
                return const Text("Your ASHA's phone number is not in AMMA.");
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'You can send an SMS without internet. Your messages app '
                    'will open. Press send there.',
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => writeSms(context, phone, smsText),
                    icon: const Icon(Icons.sms),
                    label: const Text('Send SMS to ASHA'),
                  ),
                ],
              );
            },
          ),
        ],
      );

  Widget _box(
    BuildContext context, {
    required MaterialColor color,
    required List<Widget> children,
  }) =>
      Semantics(
        liveRegion: true,
        child: Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.shade50,
            border: Border.all(color: color.shade700),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.black87),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      );
}
