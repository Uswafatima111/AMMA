import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// Follows [collection] for every mother assigned to [ashaUid]. Each row also
/// carries 'motherName' and 'motherPhone'.
///
/// It opens one query per mother, because the security rules can only prove
/// access for a single motherId. That also avoids the 30-value query limit.
Stream<List<Map<String, dynamic>>> watchRowsForAssignedMothers({
  required FirebaseFirestore firestore,
  required String ashaUid,
  required String collection,
}) {
  late final StreamController<List<Map<String, dynamic>>> controller;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? mothersSub;
  final subs =
      <String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>{};
  final rows = <String, List<Map<String, dynamic>>>{};
  var mothers = <String, Map<String, dynamic>>{};

  void emit() {
    if (!mothers.keys.every(rows.containsKey)) return;
    controller.add([
      for (final MapEntry(:key, :value) in mothers.entries)
        for (final row in rows[key]!)
          {...row, 'motherName': value['name'], 'motherPhone': value['phone']},
    ]);
  }

  void follow(QuerySnapshot<Map<String, dynamic>> snapshot) {
    mothers = {for (final doc in snapshot.docs) doc.id: doc.data()};
    for (final id in subs.keys.toList()) {
      if (mothers.containsKey(id)) continue;
      subs.remove(id)!.cancel();
      rows.remove(id);
    }
    for (final id in mothers.keys) {
      subs[id] ??= firestore
          .collection(collection)
          .where('motherId', isEqualTo: id)
          .snapshots()
          .listen((result) {
            rows[id] = [
              for (final doc in result.docs) {...doc.data(), 'id': doc.id},
            ];
            emit();
          }, onError: controller.addError);
    }
    emit();
  }

  controller = StreamController(
    onListen: () => mothersSub = firestore
        .collection('mothers')
        .where('assignedAshaId', isEqualTo: ashaUid)
        .snapshots()
        .listen(follow, onError: controller.addError),
    onCancel: () async {
      await mothersSub?.cancel();
      for (final sub in subs.values) {
        await sub.cancel();
      }
    },
  );
  return controller.stream;
}
