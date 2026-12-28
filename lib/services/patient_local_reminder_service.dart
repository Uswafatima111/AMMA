import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class LocalReminderSchedule {
  const LocalReminderSchedule({
    required this.key,
    required this.title,
    required this.when,
    this.body = 'A reminder is due. Open AMMA for details.',
  });

  final String key;
  final String title;
  final DateTime when;
  final String body;
}

/// Whether reminders are on for the signed-in patient on this phone.
enum LocalReminderState { notAsked, declined, on, blocked }

/// Remembers the patient's answer on this phone. The answer belongs to one
/// account, so on a shared phone the next patient is asked again.
class LocalReminderChoice {
  static const _uidKey = 'amma.localReminders.patientUid';
  static const _onKey = 'amma.localReminders.on';

  Future<bool?> read(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_uidKey) == uid ? prefs.getBool(_onKey) : null;
  }

  Future<void> save(String uid, {required bool on}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_uidKey, uid);
    await prefs.setBool(_onKey, on);
  }
}

/// Small seam for testing schedule planning without invoking the OS plugin.
abstract interface class LocalReminderGateway {
  Future<bool> hasPermission();
  Future<bool> requestPermission();
  Future<void> replace(List<LocalReminderSchedule> schedules);
}

class FlutterLocalReminderGateway implements LocalReminderGateway {
  FlutterLocalReminderGateway({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  Future<void> _initialize() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    final timezone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timezone.identifier));
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _initialized = true;
  }

  @override
  Future<bool> hasPermission() async {
    await _initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return (await android.areNotificationsEnabled()) ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return (await ios?.checkPermissions())?.isEnabled ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    await _initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return (await android.requestNotificationsPermission()) ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      return (await ios.requestPermissions(
            alert: true,
            badge: false,
            sound: true,
          )) ??
          false;
    }
    return false;
  }

  static int _notificationId(String key) {
    var hash = 0x811c9dc5;
    for (final byte in key.codeUnits) {
      hash = ((hash ^ byte) * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }

  @override
  Future<void> replace(List<LocalReminderSchedule> schedules) async {
    await _initialize();
    const payloadPrefix = 'amma-local-reminder:';
    // Only outdated reminders are cancelled, so closing the app half-way never
    // leaves the phone without the ones that are still right.
    final wanted = {for (final s in schedules) _notificationId(s.key)};
    for (final request in await _plugin.pendingNotificationRequests()) {
      if ((request.payload?.startsWith(payloadPrefix) ?? false) &&
          !wanted.contains(request.id)) {
        await _plugin.cancel(request.id);
      }
    }
    for (final schedule in schedules) {
      await _plugin.zonedSchedule(
        _notificationId(schedule.key),
        schedule.title,
        schedule.body,
        tz.TZDateTime.from(schedule.when, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'amma_local_reminders',
            'AMMA reminders',
            channelDescription: 'Locally scheduled care reminders',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: '$payloadPrefix${schedule.key}',
      );
    }
  }
}

/// Manages patient-consented, device-local schedules from scoped Firestore
/// streams. No notification is sent to Firebase or another device.
class PatientLocalReminderService {
  PatientLocalReminderService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    LocalReminderGateway? gateway,
    LocalReminderChoice? choice,
    String? Function()? currentUid,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _currentUid =
           currentUid ??
           (() => (auth ?? FirebaseAuth.instance).currentUser?.uid),
       _gateway = gateway ?? FlutterLocalReminderGateway(),
       _choice = choice ?? LocalReminderChoice();

  /// iOS keeps at most 64 pending notifications for an app, Android 500.
  static int get maxSchedules =>
      defaultTargetPlatform == TargetPlatform.iOS ? 60 : 200;

  final FirebaseFirestore _firestore;
  final String? Function() _currentUid;
  final LocalReminderGateway _gateway;
  final LocalReminderChoice _choice;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  // Null until that list has been read. Nothing is planned before all three
  // are known, so a half-loaded screen never removes saved reminders.
  List<Map<String, dynamic>>? _motherAppointments;
  List<Map<String, dynamic>>? _legacyAppointments;
  List<Map<String, dynamic>>? _reminders;
  String? _lastSynced;
  bool _closed = false;
  Future<void> _syncQueue = Future<void>.value();

  static List<LocalReminderSchedule> plan({
    required List<Map<String, dynamic>> appointments,
    required List<Map<String, dynamic>> reminders,
    required DateTime now,
    int? limit,
  }) {
    final checkUps = <LocalReminderSchedule>[];
    final medicines = <LocalReminderSchedule>[];
    for (final row in appointments) {
      if (row['reminderEnabled'] != true ||
          !{'pending', 'scheduled'}.contains(row['status'] ?? 'scheduled')) {
        continue;
      }
      final date = _date(row['date']);
      if (date != null && date.isAfter(now)) {
        checkUps.addAll(
          _checkUp('${row['id'] ?? ''}', date).where(
            (schedule) => schedule.when.isAfter(now),
          ),
        );
      }
    }
    for (final row in reminders) {
      if (row['active'] != true) continue;
      final start = _calendarDate(row['startDate']);
      final end = _calendarDate(row['endDate']);
      final time = row['reminderTime'];
      if (start == null ||
          end == null ||
          time is! String ||
          !RegExp(r'^(?:[01]\d|2[0-3]):[0-5]\d$').hasMatch(time)) {
        continue;
      }
      final startDay = DateTime.utc(start.year, start.month, start.day);
      final endDay = DateTime.utc(end.year, end.month, end.day);
      final today = DateTime.utc(now.year, now.month, now.day);
      var day = startDay.isBefore(today) ? today : startDay;
      final parts = time.split(':').map(int.parse).toList();
      while (!day.isAfter(endDay)) {
        final occurrence = DateTime(
          day.year,
          day.month,
          day.day,
          parts[0],
          parts[1],
        );
        if (occurrence.isAfter(now)) {
          medicines.add(
            LocalReminderSchedule(
              key: 'medicine:${row['id'] ?? ''}:${day.toIso8601String()}',
              title: 'Medicine reminder',
              when: occurrence,
            ),
          );
        }
        day = day.add(const Duration(days: 1));
      }
    }
    int byTime(LocalReminderSchedule a, LocalReminderSchedule b) =>
        a.when.compareTo(b.when);
    // Check-ups are few and easily crowded out by daily medicines, so they get
    // their places first.
    checkUps.sort(byTime);
    medicines.sort(byTime);
    return ([
      ...checkUps,
      ...medicines,
    ].take(limit ?? maxSchedules).toList()..sort(byTime)).toList(
      growable: false,
    );
  }

  /// One reminder at 6 pm the day before, and one on the day itself at 8 am,
  /// or an hour ahead when the check-up is before 9 am.
  static List<LocalReminderSchedule> _checkUp(String id, DateTime date) {
    final at = date.toLocal();
    final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final time =
        '$hour:${at.minute.toString().padLeft(2, '0')} '
        '${at.hour < 12 ? 'am' : 'pm'}';
    final eight = DateTime(at.year, at.month, at.day, 8);
    final hourBefore = at.subtract(const Duration(hours: 1));
    return [
      LocalReminderSchedule(
        key: 'appointment:$id:before',
        title: 'Check-up tomorrow',
        body: 'Your check-up is tomorrow at $time.',
        when: DateTime(at.year, at.month, at.day - 1, 18),
      ),
      LocalReminderSchedule(
        key: 'appointment:$id:today',
        title: 'Check-up today',
        body: 'Your check-up is today at $time.',
        when: hourBefore.isBefore(eight) ? hourBefore : eight,
      ),
    ];
  }

  static DateTime? _date(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  // Reminder date fields are stored as UTC midnight dates, not instants. Keep
  // their UTC calendar components when converting to the device's local time.
  static DateTime? _calendarDate(Object? value) {
    if (value is Timestamp) {
      return DateTime.fromMillisecondsSinceEpoch(
        value.millisecondsSinceEpoch,
        isUtc: true,
      );
    }
    if (value is DateTime) return value.toUtc();
    return null;
  }

  /// Continues with the patient's earlier answer when the dashboard opens.
  Future<LocalReminderState> resume({
    required String patientUid,
    required String motherId,
  }) async {
    final on = await _choice.read(patientUid);
    if (on != true) {
      // Also removes reminders left by another patient on a shared phone.
      await _replace(const []);
      return on == null
          ? LocalReminderState.notAsked
          : LocalReminderState.declined;
    }
    if (!await _gateway.hasPermission()) return LocalReminderState.blocked;
    _listen(patientUid, motherId);
    return LocalReminderState.on;
  }

  /// Asks for the phone's permission and keeps reminders up to date from then
  /// on, every time the dashboard is open.
  Future<LocalReminderState> turnOn({
    required String patientUid,
    required String motherId,
  }) async {
    final uid = _currentUid();
    if (uid == null || uid.isEmpty || uid != patientUid) {
      throw StateError('Only the signed-in patient can enable reminders.');
    }
    final profile = await _firestore.collection('users').doc(uid).get();
    final mother = await _firestore.collection('mothers').doc(motherId).get();
    final data = mother.data();
    final profileMotherId = profile.data()?['assignedMotherId'];
    if (!profile.exists ||
        profile.data()?['role'] != 'patient' ||
        !mother.exists ||
        (profileMotherId is String && profileMotherId != motherId) ||
        (data?['patientUid'] != uid &&
            !(data?['patientUid'] == null && motherId == uid))) {
      throw StateError('The maternal record is not linked to this patient.');
    }
    if (!await _gateway.requestPermission()) return LocalReminderState.blocked;
    await _choice.save(uid, on: true);
    _listen(uid, motherId);
    return LocalReminderState.on;
  }

  /// Turns reminders off and removes the ones saved on this phone.
  Future<LocalReminderState> turnOff(String patientUid) async {
    _stopListening();
    await _choice.save(patientUid, on: false);
    await _replace(const []);
    return LocalReminderState.declined;
  }

  /// Stops following changes. Reminders already on the phone stay there.
  void close() {
    _closed = true;
    _stopListening();
  }

  void _listen(String uid, String motherId) {
    _stopListening();
    if (_closed) return;
    final appointments = _firestore.collection('appointments');
    _follow(
      appointments.where('motherId', isEqualTo: motherId),
      (rows) => _motherAppointments = rows,
    );
    _follow(
      appointments.where('userId', isEqualTo: uid),
      (rows) => _legacyAppointments = rows,
    );
    _follow(
      _firestore
          .collection('medicine_reminders')
          .where('motherId', isEqualTo: motherId),
      (rows) => _reminders = rows,
    );
  }

  void _follow(
    Query<Map<String, dynamic>> query,
    void Function(List<Map<String, dynamic>> rows) store,
  ) {
    // Metadata changes are needed to hear that an empty list is really empty.
    _subscriptions.add(
      query.snapshots(includeMetadataChanges: true).listen((snapshot) {
        // Offline, an empty list can simply mean it was never downloaded.
        if (snapshot.docs.isEmpty && snapshot.metadata.isFromCache) return;
        store(
          snapshot.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList(),
        );
        unawaited(_sync());
      }, onError: (_) {}),
    );
  }

  Future<void> _sync() async {
    final motherAppointments = _motherAppointments;
    final legacyAppointments = _legacyAppointments;
    final reminders = _reminders;
    if (motherAppointments == null ||
        legacyAppointments == null ||
        reminders == null) {
      return;
    }
    final schedules = plan(
      appointments: {
        for (final row in [...motherAppointments, ...legacyAppointments])
          row['id']: row,
      }.values.toList(),
      reminders: reminders,
      now: DateTime.now(),
    );
    final signature = schedules
        .map((s) => '${s.key}@${s.when.toIso8601String()}@${s.body}')
        .join('|');
    if (signature == _lastSynced) return;
    _lastSynced = signature;
    if (!await _replace(schedules)) _lastSynced = null;
  }

  /// Runs one change at a time. Plugin failures do not reach the patient UI.
  Future<bool> _replace(List<LocalReminderSchedule> schedules) {
    final done = _syncQueue.then((_) async {
      try {
        await _gateway.replace(schedules);
        return true;
      } catch (_) {
        return false;
      }
    });
    _syncQueue = done;
    return done;
  }

  void _stopListening() {
    // A cancelled subscription delivers nothing more, so there is no need to
    // wait for it to finish closing.
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _motherAppointments = null;
    _legacyAppointments = null;
    _reminders = null;
    _lastSynced = null;
  }
}
