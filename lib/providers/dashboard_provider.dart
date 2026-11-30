import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/product.dart';
import 'products_provider.dart';
import 'movements_provider.dart';

class DashboardStats {
  final int    totalProducts;
  final int    lowStockCount;
  final double totalStockValue;
  final int    todayMovements;
  final List<Product> lowStockProducts;

  DashboardStats({
    required this.totalProducts,
    required this.lowStockCount,
    required this.totalStockValue,
    required this.todayMovements,
    required this.lowStockProducts,
  });
}

final dashboardStatsProvider = Provider<DashboardStats>((ref) {
  final products  = ref.watch(productsStreamProvider).value  ?? [];
  final movements = ref.watch(movementsStreamProvider).value ?? [];

  final today = DateTime.now();
  final todayMov = movements.where((m) =>
    m.date.year  == today.year  &&
    m.date.month == today.month &&
    m.date.day   == today.day
  ).length;

  final lowStock = products.where((p) => p.isLowStock).toList();

  return DashboardStats(
    totalProducts:   products.length,
    lowStockCount:   lowStock.length,
    totalStockValue: products.fold(0.0, (sum, p) => sum + p.stockValue),
    todayMovements:  todayMov,
    lowStockProducts: lowStock,
  );
});