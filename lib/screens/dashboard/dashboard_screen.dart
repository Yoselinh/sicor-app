import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/products_provider.dart';
import '../../providers/movements_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/movement.dart';
import '../../app/shell_screen.dart';


class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _getIniciales(String nombre) {
    final partes = nombre.trim().split(' ');
    if (partes.length >= 2) {
      return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
    }
    return nombre.isNotEmpty ? nombre[0].toUpperCase() : 'U';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats      = ref.watch(dashboardStatsProvider);
    final products   = ref.watch(productsStreamProvider).value ?? [];
    final movements  = ref.watch(movementsStreamProvider).value ?? [];
    final userAsync  = ref.watch(currentUserProvider);
    final user       = userAsync.value;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 650;
    final crossAxisCount = isDesktop ? 4 : 2;
    final childAspectRatio = isDesktop ? 1.6 : 1.4;

    return Scaffold(
      appBar: AppBar(
        title: const Text('SICOR'),
        leading: InkWell(
          onTap: () => scaffoldKey.currentState?.openDrawer(),
          borderRadius: BorderRadius.circular(20),
          child: Center(
            child: CircleAvatar(
              radius: 18,
              backgroundColor: const Color(0xFF4FC3F7),
              child: Text(
                user?.nombre != null
                    ? _getIniciales(user!.nombre)
                    : 'U',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF12121E),
                ),
              ),
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => context.go('/scanner'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(productsStreamProvider);
          ref.invalidate(movementsStreamProvider);
        },
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

              // Saludo
              if (user != null) ...[
                Text(
                  'Hola, ${user.nombre.split(' ').first} 👋',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Text(
                  user.empresa,
                  style: const TextStyle(
                      color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 16),
              ],

              // KPIs
              GridView.count(
                crossAxisCount: crossAxisCount,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: childAspectRatio,
                children: [
                  _KpiCard(
                    label: 'Productos',
                    value: '${stats.totalProducts}',
                    icon: Icons.inventory_2,
                    color: const Color(0xFF4FC3F7),
                  ),
                  _KpiCard(
                    label: 'Stock crítico',
                    value: '${stats.lowStockCount}',
                    icon: Icons.warning_amber,
                    color: const Color(0xFFFFB74D),
                  ),
                  _KpiCard(
                    label: 'Valor total',
                    value: 'S/ ${stats.totalStockValue.toStringAsFixed(0)}',
                    icon: Icons.attach_money,
                    color: const Color(0xFF81C784),
                  ),
                  _KpiCard(
                    label: 'Movimientos hoy',
                    value: '${stats.todayMovements}',
                    icon: Icons.swap_horiz,
                    color: const Color(0xFFBA68C8),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Accesos rápidos
              const Text('Accesos rápidos',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.add_box_outlined,
                      label: 'Agregar\nProducto',
                      color: const Color(0xFF4FC3F7),
                      onTap: () => context.go('/inventory/add'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.qr_code_scanner,
                      label: 'Escanear\nProducto',
                      color: const Color(0xFF81C784),
                      onTap: () => context.go('/scanner'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _QuickAction(
                      icon: Icons.nights_stay_outlined,
                      label: 'Cierre\ndel día',
                      color: const Color(0xFFBA68C8),
                      onTap: () => context.go('/movements'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Stock crítico
              if (stats.lowStockProducts.isNotEmpty) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('⚠️ Stock crítico',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                    TextButton(
                      onPressed: () => context.go('/inventory'),
                      child: const Text('Ver todos'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...stats.lowStockProducts.take(3).map((p) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFFFB74D)
                          .withValues(alpha: 0.2),
                      child: const Icon(Icons.warning_amber,
                          color: Color(0xFFFFB74D), size: 20),
                    ),
                    title: Text(p.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w500)),
                    subtitle: Text(p.category,
                      style: const TextStyle(fontSize: 12)),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${p.stock}',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFFFB74D),
                          )),
                        Text(p.unitLabel,
                          style: const TextStyle(
                              fontSize: 10, color: Colors.grey)),
                      ],
                    ),
                  ),
                )),
                const SizedBox(height: 16),
              ],

              // ── Gráfica 1: Top productos más vendidos ──
              if (movements.isNotEmpty) ...[
                _ChartCard(
                  title: '📦 Top productos más vendidos',
                  child: _TopProductsChart(movements: movements),
                ),
                const SizedBox(height: 16),
              ],

              // ── Gráfica 2: Tendencia de movimientos 7 días ──
              if (movements.isNotEmpty) ...[
                _ChartCard(
                  title: '📈 Movimientos últimos 7 días',
                  child: _MovementTrendChart(movements: movements),
                ),
                const SizedBox(height: 16),
              ],

              // ── Gráfica 3: Distribución por categoría ──
              if (products.isNotEmpty) ...[
                _ChartCard(
                  title: '🗂️ Productos por categoría',
                  child: _CategoryPieChart(products: products),
                ),
                const SizedBox(height: 16),
              ],

              // Placeholder si no hay datos
              if (movements.isEmpty && products.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E2E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFF2A2A3E)),
                  ),
                  child: const Center(
                    child: Column(
                      children: [
                        Icon(Icons.bar_chart,
                            size: 48, color: Colors.grey),
                        SizedBox(height: 8),
                        Text('Las gráficas aparecerán\ncuando agregues productos',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  ),
);
  }
}

// ── Contenedor de gráfica ──────────────────────────────────
class _ChartCard extends StatelessWidget {
  final String title;
  final Widget child;
  const _ChartCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2A2A3E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

// ── Gráfica 1: Barras — top productos más vendidos ─────────
class _TopProductsChart extends StatelessWidget {
  final List movements;
  const _TopProductsChart({required this.movements});

  @override
  Widget build(BuildContext context) {
    // Calcular ventas por producto (salidas + cierre del día)
    final Map<String, double> sales = {};
    for (final m in movements) {
      if (m.type == MovementType.salida ||
          m.type == MovementType.cierreDia) {
        sales[m.productName] =
            (sales[m.productName] ?? 0) + m.quantity;
      }
    }

    if (sales.isEmpty) {
      return const SizedBox(
        height: 150,
        child: Center(
          child: Text('Sin ventas registradas',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
        ),
      );
    }

    // Top 5
    final sorted = sales.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.take(5).toList();

    return SizedBox(
      height: 180,
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: top.first.value * 1.3,
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                return BarTooltipItem(
                  '${top[group.x].key}\n${rod.toY.toStringAsFixed(1)}',
                  const TextStyle(color: Colors.white, fontSize: 11),
                );
              },
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx >= top.length) return const SizedBox();
                  final name = top[idx].key;
                  final short = name.length > 8
                      ? '${name.substring(0, 7)}.'
                      : name;
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(short,
                      style: const TextStyle(
                          fontSize: 10, color: Colors.grey)),
                  );
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: false),
          barGroups: top.asMap().entries.map((e) {
            return BarChartGroupData(
              x: e.key,
              barRods: [
                BarChartRodData(
                  toY: e.value.value,
                  color: const Color(0xFF4FC3F7),
                  width: 20,
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6)),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

// ── Gráfica 2: Línea — tendencia 7 días ───────────────────
class _MovementTrendChart extends StatelessWidget {
  final List movements;
  const _MovementTrendChart({required this.movements});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final Map<int, double> entradasPorDia = {};
    final Map<int, double> salidasPorDia  = {};

    for (int i = 0; i < 7; i++) {
      entradasPorDia[i] = 0;
      salidasPorDia[i]  = 0;
    }

    for (final m in movements) {
      final diff = now.difference(m.date).inDays;
      if (diff >= 0 && diff < 7) {
        final dayIdx = 6 - diff;
        if (m.type == MovementType.entrada) {
          entradasPorDia[dayIdx] =
              (entradasPorDia[dayIdx] ?? 0) + m.quantity;
        } else {
          salidasPorDia[dayIdx] =
              (salidasPorDia[dayIdx] ?? 0) + m.quantity;
        }
      }
    }

    final days = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
    final todayIdx = now.weekday - 1;
    final labels = List.generate(
        7, (i) => days[(todayIdx - 6 + i + 7) % 7]);

    return SizedBox(
      height: 180,
      child: LineChart(
        LineChartData(
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(
              color: const Color(0xFF2A2A3E),
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (value, meta) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= labels.length)
                    return const SizedBox();
                  return Text(labels[idx],
                    style: const TextStyle(
                        fontSize: 11, color: Colors.grey));
                },
              ),
            ),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            // Entradas
            LineChartBarData(
              spots: List.generate(
                  7,
                  (i) => FlSpot(
                      i.toDouble(), entradasPorDia[i] ?? 0)),
              isCurved: true,
              color: const Color(0xFF81C784),
              barWidth: 2.5,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: const Color(0xFF81C784).withValues(alpha: 0.1),
              ),
            ),
            // Salidas
            LineChartBarData(
              spots: List.generate(
                  7,
                  (i) =>
                      FlSpot(i.toDouble(), salidasPorDia[i] ?? 0)),
              isCurved: true,
              color: const Color(0xFFCF6679),
              barWidth: 2.5,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: const Color(0xFFCF6679).withValues(alpha: 0.1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Gráfica 3: Pie — productos por categoría ──────────────
class _CategoryPieChart extends StatefulWidget {
  final List products;
  const _CategoryPieChart({required this.products});

  @override
  State<_CategoryPieChart> createState() => _CategoryPieChartState();
}

class _CategoryPieChartState extends State<_CategoryPieChart> {
  int _touched = -1;

  @override
  Widget build(BuildContext context) {
    final Map<String, int> categoryCounts = {};
    for (final p in widget.products) {
      categoryCounts[p.category] =
          (categoryCounts[p.category] ?? 0) + 1;
    }

    final colors = [
      const Color(0xFF4FC3F7),
      const Color(0xFF81C784),
      const Color(0xFFFFB74D),
      const Color(0xFFCF6679),
      const Color(0xFFBA68C8),
      const Color(0xFF4DB6AC),
      const Color(0xFFFF8A65),
    ];

    final entries = categoryCounts.entries.toList();

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 160,
            child: PieChart(
              PieChartData(
                pieTouchData: PieTouchData(
                  touchCallback: (event, response) {
                    setState(() {
                      if (response?.touchedSection != null) {
                        _touched = response!
                            .touchedSection!.touchedSectionIndex;
                      } else {
                        _touched = -1;
                      }
                    });
                  },
                ),
                sections: entries.asMap().entries.map((e) {
                  final isTouched = e.key == _touched;
                  final color = colors[e.key % colors.length];
                  final pct = (e.value.value /
                          widget.products.length *
                          100)
                      .toStringAsFixed(0);
                  return PieChartSectionData(
                    color: color,
                    value: e.value.value.toDouble(),
                    title: isTouched ? '$pct%' : '',
                    radius: isTouched ? 60 : 50,
                    titleStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.white),
                  );
                }).toList(),
                centerSpaceRadius: 30,
                sectionsSpace: 2,
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        // Leyenda
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: entries.asMap().entries.map((e) {
              final color = colors[e.key % colors.length];
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      width: 10, height: 10,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${e.value.key} (${e.value.value})',
                        style: const TextStyle(
                            fontSize: 11, color: Colors.grey),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

// ── KPI Card ───────────────────────────────────────────────
class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _KpiCard({
    required this.label, required this.value,
    required this.icon,  required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 28),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: color,
                  )),
                Text(label,
                  style: const TextStyle(
                      fontSize: 12, color: Colors.grey)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Quick Action ───────────────────────────────────────────
class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon, required this.label,
    required this.color, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: color,
                fontWeight: FontWeight.w500,
              )),
          ],
        ),
      ),
    );
  }
}