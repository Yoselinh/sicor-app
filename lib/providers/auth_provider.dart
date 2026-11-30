import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/app_user.dart';

final authStateProvider = StreamProvider<User?>((ref) {
  return FirebaseAuth.instance.authStateChanges();
});

final currentUserProvider = StreamProvider<AppUser?>((ref) {
  // Se reinicia automáticamente cuando cambia el auth state
  final authState = ref.watch(authStateProvider);
  final user = authState.value;
  if (user == null) return Stream.value(null);

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .snapshots()
      .map((doc) => doc.exists
          ? AppUser.fromMap(doc.data()!, user.uid)
          : null);
});

class AuthNotifier extends StateNotifier<AsyncValue<void>> {
  AuthNotifier(this._ref) : super(const AsyncValue.data(null));

  final Ref _ref;

  Future<void> register({
    required String email,
    required String password,
    required String nombre,
    required String empresa,
    required EmpresaRubro rubro,
    required String rubroPersonalizado,
  }) async {
    state = const AsyncValue.loading();
    try {
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
              email: email, password: password);

      // Categorías iniciales según rubro
      final catsList = kCategoriasPorRubro[rubro] ?? [];
      final Map<String, bool> categorias = {
        for (final cat in catsList) cat: true,
      };

      await FirebaseFirestore.instance
          .collection('users')
          .doc(cred.user!.uid)
          .set(AppUser(
            uid:                cred.user!.uid,
            email:              email,
            nombre:             nombre,
            empresa:            empresa,
            rubro:              rubro,
            rubroPersonalizado: rubroPersonalizado,
            categorias:         categorias,
            createdAt:          DateTime.now(),
          ).toMap());

      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    state = const AsyncValue.loading();
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email, password: password);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> logout() async {
    // Invalida todos los providers para limpiar el estado
    _ref.invalidate(currentUserProvider);
    await FirebaseAuth.instance.signOut();
    state = const AsyncValue.data(null);
  }

  Future<void> updateCategorias(
      String uid, Map<String, bool> categorias) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .update({'categorias': categorias});
  }
}

final authNotifierProvider =
    StateNotifierProvider<AuthNotifier, AsyncValue<void>>(
  (ref) => AuthNotifier(ref),
);