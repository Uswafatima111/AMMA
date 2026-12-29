import 'dart:async';

/// Whether the server confirmed a save within [wait].
///
/// Without internet Firestore keeps the save on the phone and sends it later,
/// and its future does not finish until then. Refused saves still throw.
Future<bool> confirmedInTime(
  Future<Object?> save, {
  Duration wait = const Duration(seconds: 10),
}) async {
  try {
    await save.timeout(wait);
    return true;
  } on TimeoutException {
    return false;
  }
}

const notConfirmedYet = 'Not sent yet. It is waiting on this phone and will be '
    'sent when the internet is back. Keep AMMA open.';
