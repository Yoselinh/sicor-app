import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/products_provider.dart';
import '../../providers/movements_provider.dart';
import '../../models/product.dart';
import '../../models/movement.dart';

// Modelo de resultado de predicción
class PredictionResult {
  final Product product;
  final double avgDailySales;
  final int daysUntilEmpty;
  final double suggestedReorder;
  final String urgency; // 'critico', 'pronto', 'ok'

  const PredictionResult({
    required this.product,
    required this.avgDailySales,
    required this.daysUntilEmpty,
    required this.suggestedReorder,
    required this.urgency,
  });
}

// Provider de predicciones
final predictionsProvider = Provider<List<PredictionResult>>((ref) {
  final products  = ref.watch(productsStreamProvider).value  ?? [];
  final movements = ref.watch(movementsStreamProvider).value ?? [];

  return _calculatePredictions(products, movements);
});

List<PredictionResult> _calculatePredictions(
    List<Product> products, List<StockMovement> movements) {
  final results = <PredictionResult>[];
  final now     = DateTime.now();

  for (final product in products) {
    // Salidas de los últimos 30 días
    final recentSales = movements.where((m) =>
      m.productId == product.id &&
      (m.type == MovementType.salida || m.type == MovementType.cierreDia) &&
      now.difference(m.date).inDays <= 30,
    ).toList();

    double totalSold = recentSales.fold(0.0, (sum, m) => sum + m.quantity);

    // Días con actividad real
    final activeDays = recentSales
        .map((m) => DateUtils.dateOnly(m.date))
        .toSet()
        .length;

    // Promedio diario de ventas
    final avgDailySales = activeDays > 0
        ? totalSold / activeDays
        : 0.0;

    // Días hasta quedarse sin stock (según ventas)
    final int daysUntilEmpty;
    if (avgDailySales > 0) {
      daysUntilEmpty = (product.stock / avgDailySales).floor();
    } else if (product.isLowStock) {
      daysUntilEmpty = 0;
    } else {
      daysUntilEmpty = 999;
    }

    // Cantidad sugerida a reponer (15 días de stock)
    final suggestedReorder = avgDailySales > 0
        ? (avgDailySales * 15 - product.stock).clamp(0.0, double.infinity)
        : product.isLowStock
            ? (product.minStock * 2 - product.stock).clamp(0.0, double.infinity)
            : 0.0;

    // Urgencia: combina predicción por ventas + stock mínimo (misma regla que dashboard)
    String urgencyFromSales;
    if (daysUntilEmpty <= 3)      urgencyFromSales = 'critico';
    else if (daysUntilEmpty <= 7) urgencyFromSales = 'pronto';
    else                          urgencyFromSales = 'ok';

    final urgency = product.isLowStock ? 'critico' : urgencyFromSales;

    results.add(PredictionResult(
      product:         product,
      avgDailySales:   avgDailySales,
      daysUntilEmpty:  daysUntilEmpty,
      suggestedReorder: suggestedReorder,
      urgency:         urgency,
    ));
  }

  // Ordenar por urgencia
  results.sort((a, b) {
    const order = {'critico': 0, 'pronto': 1, 'ok': 2};
    return (order[a.urgency] ?? 2).compareTo(order[b.urgency] ?? 2);
  });

  return results;
}

class PredictionsScreen extends ConsumerWidget {
  const PredictionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final predictions = ref.watch(predictionsProvider);
    final products    = ref.watch(productsStreamProvider).value ?? [];

    final criticos = predictions.where((p) => p.urgency == 'critico').length;
    final prontos  = predictions.where((p) => p.urgency == 'pronto').length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Predicciones'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/ai-chat'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        label: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF6C63FF), Color(0xFF4FC3F7)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(32),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text('Preguntar a IA',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14)),
              ],
            ),
          ),
        ),
      ),
      body: products.isEmpty
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.auto_graph, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Sin productos en el inventario',
                      style: TextStyle(color: Colors.grey)),
                  SizedBox(height: 4),
                  Text('Agrega productos para ver predicciones',
                      style: TextStyle(color: Colors.grey, fontSize: 12)),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // Resumen de alertas
                  if (criticos > 0 || prontos > 0) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: criticos > 0
                            ? const Color(0xFFCF6679).withValues(alpha: 0.1)
                            : const Color(0xFFFFB74D).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: criticos > 0
                              ? const Color(0xFFCF6679).withValues(alpha: 0.3)
                              : const Color(0xFFFFB74D).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            criticos > 0
                                ? Icons.warning_rounded
                                : Icons.info_outline,
                            color: criticos > 0
                                ? const Color(0xFFCF6679)
                                : const Color(0xFFFFB74D),
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  criticos > 0
                                      ? '$criticos producto${criticos != 1 ? 's' : ''} en estado crítico'
                                      : '$prontos producto${prontos != 1 ? 's' : ''} necesitan reposición pronto',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: criticos > 0
                                        ? const Color(0xFFCF6679)
                                        : const Color(0xFFFFB74D),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  criticos > 0
                                      ? 'Se acabarán en 3 días o menos'
                                      : 'Se acabarán en menos de 7 días',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Info si no hay historial
                  if (predictions.every((p) => p.avgDailySales == 0)) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4FC3F7).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFF4FC3F7)
                                .withValues(alpha: 0.3)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.lightbulb_outline,
                              color: Color(0xFF4FC3F7), size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Las predicciones mejoran con el tiempo. Registra ventas diarias para obtener estimaciones más precisas.',
                              style: TextStyle(
                                  fontSize: 12, color: Color(0xFF4FC3F7)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  const Text('Estado de productos',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),

                  // Lista de predicciones
                  ...predictions.map((p) => _PredictionCard(prediction: p)),
                ],
              ),
            ),
    );
  }
}

class _PredictionCard extends StatelessWidget {
  final PredictionResult prediction;
  const _PredictionCard({required this.prediction});

  @override
  Widget build(BuildContext context) {
    final p = prediction;
    Color urgencyColor;
    IconData urgencyIcon;
    String urgencyLabel;

    switch (p.urgency) {
      case 'critico':
        urgencyColor = const Color(0xFFCF6679);
        urgencyIcon  = Icons.warning_rounded;
        urgencyLabel = 'CRÍTICO';
        break;
      case 'pronto':
        urgencyColor = const Color(0xFFFFB74D);
        urgencyIcon  = Icons.schedule;
        urgencyLabel = 'PRONTO';
        break;
      default:
        urgencyColor = const Color(0xFF81C784);
        urgencyIcon  = Icons.check_circle_outline;
        urgencyLabel = 'OK';
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.product.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(p.product.category,
                        style: const TextStyle(
                            color: Colors.grey, fontSize: 12)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: urgencyColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                        color: urgencyColor.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(urgencyIcon, color: urgencyColor, size: 14),
                      const SizedBox(width: 4),
                      Text(urgencyLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: urgencyColor,
                        )),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            const Divider(color: Color(0xFF2A2A3E), height: 1),
            const SizedBox(height: 12),

            // Métricas
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: 'Stock actual',
                    value: '${p.product.stock} ${p.product.unitLabel}',
                    color: p.product.isLowStock
                        ? const Color(0xFFFFB74D)
                        : const Color(0xFF4FC3F7),
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Venta diaria',
                    value: p.avgDailySales > 0
                        ? '${p.avgDailySales.toStringAsFixed(1)} ${p.product.unitLabel}/día'
                        : 'Sin historial',
                    color: const Color(0xFF81C784),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: 'Se acaba en',
                    value: p.daysUntilEmpty == 999
                        ? 'Sin datos'
                        : p.daysUntilEmpty == 0
                            ? '¡Hoy!'
                            : '${p.daysUntilEmpty} días',
                    color: urgencyColor,
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Reponer',
                    value: p.suggestedReorder > 0
                        ? '${p.suggestedReorder.toStringAsFixed(1)} ${p.product.unitLabel}'
                        : 'No necesario',
                    color: const Color(0xFFBA68C8),
                  ),
                ),
              ],
            ),

            // Barra de progreso de stock
            if (p.avgDailySales > 0) ...[
              const SizedBox(height: 12),
              _StockProgressBar(prediction: p),
            ],
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _Metric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
          style: const TextStyle(fontSize: 11, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: color,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _StockProgressBar extends StatelessWidget {
  final PredictionResult prediction;
  const _StockProgressBar({required this.prediction});

  @override
  Widget build(BuildContext context) {
    final p = prediction;
    // Progreso = días restantes / 15 días (objetivo)
    final progress = (p.daysUntilEmpty / 15).clamp(0.0, 1.0);
    Color barColor;
    if (p.urgency == 'critico')     barColor = const Color(0xFFCF6679);
    else if (p.urgency == 'pronto') barColor = const Color(0xFFFFB74D);
    else                            barColor = const Color(0xFF81C784);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Duración estimada del stock',
              style: TextStyle(fontSize: 11, color: Colors.grey)),
            Text(
              p.daysUntilEmpty >= 15
                  ? '15+ días'
                  : '${p.daysUntilEmpty} días',
              style: TextStyle(fontSize: 11, color: barColor),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: const Color(0xFF2A2A3E),
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
            minHeight: 6,
          ),
        ),
      ],
    );
  }
}