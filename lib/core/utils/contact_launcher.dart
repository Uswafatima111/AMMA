import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const String emergencyNumber = '108';

/// Opens the phone app with [number] filled in. The user starts the call.
Future<void> dialNumber(BuildContext context, String number) => _open(
      context,
      Uri(scheme: 'tel', path: number),
      'Could not open the phone',
    );

/// Opens the messages app with [message] filled in. The user presses send, so
/// AMMA never knows whether the SMS was sent.
Future<void> writeSms(BuildContext context, String number, String message) =>
    _open(context, smsUri(number, message), 'Could not open your messages app');

/// Spaces must be %20: messages apps show the '+' that queryParameters writes.
Uri smsUri(String number, String message) => Uri(
      scheme: 'sms',
      path: number,
      query: 'body=${Uri.encodeComponent(message)}',
    );

Future<void> _open(BuildContext context, Uri uri, String error) async {
  var opened = false;
  try {
    opened = await launchUrl(uri);
  } catch (_) {
    // Reported below, like any other failure to open.
  }
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error)));
  }
}
