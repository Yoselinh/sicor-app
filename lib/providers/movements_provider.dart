import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/movement.dart';
import 'auth_provider.dart';

final movementsStreamProvider = StreamProvider<List<StockMovement>>((ref) {
  final authState = ref.watch(authStateProvider);
  final uid = authState.value?.uid;
  if (uid == null) return Stream.value([]);

  return FirebaseFirestore.instance
      .collection('movements')
      .where('userId', isEqualTo: uid)
      .orderBy('date', descending: true)
      .snapshots()
      .map((snap) => snap.docs
          .map((doc) => StockMovement.fromMap(doc.data(), doc.id))
          .toList());
});

class MovementsNotifier extends StateNotifier<AsyncValue<void>> {
  MovementsNotifier() : super(const AsyncValue.data(null));

  final _db = FirebaseFirestore.instance;

  Future<void> addMovement(StockMovement movement, double newStock) async {
    state = const AsyncValue.loading();
    try {
      final batch   = _db.batch();
      final movRef  = _db.collection('movements').doc();
      batch.set(movRef, movement.toMap());
      final prodRef = _db.collection('products').doc(movement.productId);
      batch.update(prodRef, {
        'stock':     newStock,
        'updatedAt': DateTime.now(),
      });
      await batch.commit();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> closeDayMovements(
      List<Map<String, dynamic>> movements) async {
    state = const AsyncValue.loading();
    try {
      final batch = _db.batch();
      for (final m in movements) {
        final movement = m['movement'] as StockMovement;
        final newStock = m['newStock'] as double;
        final movRef  = _db.collection('movements').doc();
        batch.set(movRef, movement.toMap());
        final prodRef =
            _db.collection('products').doc(movement.productId);
        batch.update(prodRef, {
          'stock':     newStock,
          'updatedAt': DateTime.now(),
        });
      }
      await batch.commit();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }
}

final movementsNotifierProvider =
    StateNotifierProvider<MovementsNotifier, AsyncValue<void>>(
  (ref) => MovementsNotifier(),
);