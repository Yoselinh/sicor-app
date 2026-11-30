import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import '../models/app_user.dart';
import 'auth_provider.dart';

final productsStreamProvider = StreamProvider<List<Product>>((ref) {
  final authState = ref.watch(authStateProvider);
  final uid = authState.value?.uid;
  if (uid == null) return Stream.value([]);

  return FirebaseFirestore.instance
      .collection('products')
      .where('userId', isEqualTo: uid)
      .orderBy('name')
      .snapshots()
      .map((snap) => snap.docs
          .map((doc) => Product.fromMap(doc.data(), doc.id))
          .toList());
});

final searchQueryProvider    = StateProvider<String>((ref) => '');
final categoryFilterProvider = StateProvider<String>((ref) => '');

final filteredProductsProvider = Provider<List<Product>>((ref) {
  final products = ref.watch(productsStreamProvider).value ?? [];
  final query    = ref.watch(searchQueryProvider).toLowerCase();
  final category = ref.watch(categoryFilterProvider);

  return products.where((p) {
    final matchQuery    = query.isEmpty ||
        p.name.toLowerCase().contains(query) ||
        p.sku.toLowerCase().contains(query);
    final matchCategory = category.isEmpty || p.category == category;
    return matchQuery && matchCategory;
  }).toList();
});

final userCategoriasProvider = Provider<List<String>>((ref) {
  final userAsync = ref.watch(currentUserProvider);
  return userAsync.value?.categoriasActivas ?? [];
});

class ProductsNotifier extends StateNotifier<AsyncValue<void>> {
  ProductsNotifier() : super(const AsyncValue.data(null));

  final _db = FirebaseFirestore.instance;

  Future<void> addProduct(Product product) async {
  state = const AsyncValue.loading();
  try {
    await _db.collection('products').add(product.toMap());
    state = const AsyncValue.data(null);
  } catch (e, st) {
    state = AsyncValue.error(e, st);
  }
}

  Future<void> updateProduct(Product product) async {
    state = const AsyncValue.loading();
    try {
      await _db.collection('products').doc(product.id).update(product.toMap());
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> deleteProduct(String id) async {
    state = const AsyncValue.loading();
    try {
      await _db.collection('products').doc(id).delete();
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> updateStock(String productId, double newStock) async {
    await _db.collection('products').doc(productId).update({
      'stock':     newStock,
      'updatedAt': DateTime.now(),
    });
  }
}

final productsNotifierProvider =
    StateNotifierProvider<ProductsNotifier, AsyncValue<void>>(
  (ref) => ProductsNotifier(),
);