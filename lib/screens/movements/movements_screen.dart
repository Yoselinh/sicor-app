import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../providers/movements_provider.dart';
import '../../providers/products_provider.dart';
import '../../models/movement.dart';
import '../../models/product.dart';

class MovementsScreen extends ConsumerStatefulWidget {
  const MovementsScreen({super.key});

  @override
  ConsumerState<MovementsScreen> createState() => _MovementsScreenState();
}

class _MovementsScreenState extends ConsumerState<MovementsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Movimientos'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF4FC3F7),
          labelColor: const Color(0xFF4FC3F7),
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(icon: Icon(Icons.history), text: 'Historial'),
            Tab(icon: Icon(Icons.nights_stay_outlined), text: 'Cierre del día'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _HistorialTab(),
          _CierreDiaTab(),
        ],
      ),
    );
  }
}

// ── Tab Historial ──────────────────────────────────────────
class _HistorialTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movementsAsync = ref.watch(movementsStreamProvider);

    return movementsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (movements) {
        if (movements.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.history, size: 64, color: Colors.grey),
                SizedBox(height: 12),
                Text('Sin movimientos registrados',
                    style: TextStyle(color: Colors.grey)),
                SizedBox(height: 4),
                Text(
                  'Escanea un producto para registrar\nentradas o salidas',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          );
        }

        final grouped = <String, List<StockMovement>>{};
        for (final m in movements) {
          final key = DateFormat('dd/MM/yyyy').format(m.date);
          grouped.putIfAbsent(key, () => []).add(m);
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          itemCount: grouped.length,
          itemBuilder: (_, i) {
            final date    = grouped.keys.elementAt(i);
            final items   = grouped[date]!;
            final isToday = date ==
                DateFormat('dd/MM/yyyy').format(DateTime.now());

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isToday
                              ? const Color(0xFF4FC3F7)
                                  .withValues(alpha: 0.15)
                              : const Color(0xFF2A2A3E),
                          borderRadius: BorderRadius.circular(8),
                          border: isToday
                              ? Border.all(
                                  color: const Color(0xFF4FC3F7)
                                      .withValues(alpha: 0.3))
                              : null,
                        ),
                        child: Text(
                          isToday ? 'Hoy · $date' : date,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isToday
                                ? const Color(0xFF4FC3F7)
                                : Colors.grey,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${items.length} movimiento${items.length != 1 ? 's' : ''}',
                        style: const TextStyle(
                            fontSize: 11, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                ...items.map((m) => _MovementCard(movement: m)),
                const SizedBox(height: 4),
              ],
            );
          },
        );
      },
    );
  }
}

// ── Tarjeta de movimiento ──────────────────────────────────
class _MovementCard extends StatelessWidget {
  final StockMovement movement;
  const _MovementCard({required this.movement});

  @override
  Widget build(BuildContext context) {
    final isEntrada = movement.type == MovementType.entrada;
    final isCierre  = movement.type == MovementType.cierreDia;
    final color = isEntrada
        ? const Color(0xFF81C784)
        : isCierre
            ? const Color(0xFFBA68C8)
            : const Color(0xFFCF6679);
    final icon = isEntrada
        ? Icons.add_circle_outline
        : isCierre
            ? Icons.nights_stay_outlined
            : Icons.remove_circle_outline;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(movement.productName,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(movement.typeLabel,
                    style: TextStyle(fontSize: 12, color: color)),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${isEntrada ? '+' : '-'}${movement.quantity} ${movement.unit}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: color,
                  ),
                ),
                Text(
                  DateFormat('HH:mm').format(movement.date),
                  style: const TextStyle(
                      fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Tab Cierre del día ─────────────────────────────────────
class _CierreDiaTab extends ConsumerStatefulWidget {
  @override
  ConsumerState<_CierreDiaTab> createState() => _CierreDiaTabState();
}

class _CierreDiaTabState extends ConsumerState<_CierreDiaTab> {
  final Map<String, TextEditingController> _controllers = {};
  bool _isLoading = false;

  @override
  void dispose() {
    for (final ctrl in _controllers.values) ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsStreamProvider).value ?? [];

    if (products.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined,
                size: 64, color: Colors.grey),
            SizedBox(height: 12),
            Text('No hay productos en el inventario',
                style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFBA68C8).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: const Color(0xFFBA68C8).withValues(alpha: 0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline,
                  color: Color(0xFFBA68C8), size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Al finalizar el día ingresa cuánto vendiste de cada producto. Solo llena los que tuvieron ventas.',
                  style: TextStyle(
                      fontSize: 12, color: Color(0xFFBA68C8)),
                ),
              ),
            ],
          ),
        ),

        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: products.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final product = products[i];
              _controllers.putIfAbsent(
                  product.id, () => TextEditingController());

              return Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 36, height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF4FC3F7)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.inventory_2,
                            color: Color(0xFF4FC3F7), size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(product.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Disponible: ${product.stock} ${product.unitLabel}',
                              style: TextStyle(
                                fontSize: 11,
                                color: product.isLowStock
                                    ? const Color(0xFFFFB74D)
                                    : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: _controllers[product.id],
                          keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                          textAlign: TextAlign.center,
                          decoration: InputDecoration(
                            hintText: '0',
                            suffixText: product.unitLabel,
                            contentPadding:
                                const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed:
                  _isLoading ? null : () => _confirmCierre(products),
              icon: _isLoading
                  ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check_circle_outline),
              label: const Text('Registrar ventas del día',
                  style: TextStyle(fontSize: 15)),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFBA68C8),
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmCierre(List<Product> products) async {
    final movimientos = <Map<String, dynamic>>[];
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    for (final product in products) {
      final ctrl = _controllers[product.id];
      final qty  = double.tryParse(ctrl?.text ?? '');
      if (qty == null || qty <= 0) continue;

      if (qty > product.stock) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '${product.name}: cantidad mayor al stock disponible'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      movimientos.add({
        'movement': StockMovement(
          id:          '',
          userId:      uid,
          productId:   product.id,
          productName: product.name,
          type:        MovementType.cierreDia,
          quantity:    qty,
          unit:        product.unitLabel,
          date:        DateTime.now(),
        ),
        'newStock': product.stock - qty,
      });
    }

    if (movimientos.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ingresa al menos una cantidad vendida'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Registrar ventas del día'),
        content: Text(
          'Se registrarán ${movimientos.length} producto${movimientos.length != 1 ? 's' : ''} con salida de stock. ¿Confirmar?',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFBA68C8)),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);
    await ref
        .read(movementsNotifierProvider.notifier)
        .closeDayMovements(movimientos);
    setState(() => _isLoading = false);

    for (final ctrl in _controllers.values) ctrl.clear();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Ventas del día registradas correctamente'),
          backgroundColor: Color(0xFF81C784),
        ),
      );
    }
  }
}