import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/products_provider.dart';
import '../../models/product.dart';

class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsStreamProvider);
    final filtered      = ref.watch(filteredProductsProvider);
    final categorias    = ref.watch(userCategoriasProvider);
    final selectedCat   = ref.watch(categoryFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventario'),
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => context.go('/scanner'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/inventory/add'),
        icon: const Icon(Icons.add),
        label: const Text('Agregar'),
      ),
      body: Column(
        children: [
          // Buscador
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) =>
                  ref.read(searchQueryProvider.notifier).state = v,
              decoration: const InputDecoration(
                hintText: 'Buscar producto, SKU...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),

          // Filtro por categoría
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _FilterChip(
                  label: 'Todos',
                  selected: selectedCat.isEmpty,
                  onTap: () => ref
                      .read(categoryFilterProvider.notifier)
                      .state = '',
                ),
                const SizedBox(width: 8),
                ...categorias.map((cat) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FilterChip(
                    label: cat,
                    selected: selectedCat == cat,
                    onTap: () => ref
                        .read(categoryFilterProvider.notifier)
                        .state = selectedCat == cat ? '' : cat,
                  ),
                )),
              ],
            ),
          ),

          const SizedBox(height: 6),

          // Contador
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  '${filtered.length} producto${filtered.length != 1 ? 's' : ''}',
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                if (selectedCat.isNotEmpty) ...[
                  const Text(' · ',
                      style: TextStyle(color: Colors.grey)),
                  Text(selectedCat,
                      style: const TextStyle(
                          color: Color(0xFF4FC3F7), fontSize: 12)),
                ],
              ],
            ),
          ),

          const SizedBox(height: 4),

          // Lista
          Expanded(
            child: productsAsync.when(
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (_) {
                if (filtered.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.inventory_2_outlined,
                            size: 64, color: Colors.grey),
                        SizedBox(height: 12),
                        Text('No hay productos',
                            style: TextStyle(color: Colors.grey)),
                        SizedBox(height: 4),
                        Text('Toca + para agregar uno',
                            style: TextStyle(
                                color: Colors.grey, fontSize: 12)),
                      ],
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) =>
                      _ProductCard(product: filtered[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFF4FC3F7)
              : const Color(0xFF2A2A3E),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? const Color(0xFF4FC3F7)
                : const Color(0xFF3A3A4E),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: selected ? const Color(0xFF12121E) : Colors.grey,
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends ConsumerWidget {
  final Product product;
  const _ProductCard({required this.product});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLow = product.isLowStock;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.go('/inventory/edit/${product.id}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF4FC3F7).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _categoryIcon(product.category),
                  color: const Color(0xFF4FC3F7), size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(product.category,
                      style: const TextStyle(
                          color: Colors.grey, fontSize: 11)),
                    const SizedBox(height: 4),
                    Text('S/ ${product.salePrice.toStringAsFixed(2)}',
                      style: const TextStyle(
                          color: Color(0xFF81C784),
                          fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isLow
                          ? const Color(0xFFFFB74D).withValues(alpha: 0.15)
                          : const Color(0xFF81C784).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${product.stock} ${product.unitLabel}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: isLow
                            ? const Color(0xFFFFB74D)
                            : const Color(0xFF81C784),
                      ),
                    ),
                  ),
                  if (isLow) ...[
                    const SizedBox(height: 4),
                    const Text('⚠️ Crítico',
                      style: TextStyle(
                          fontSize: 10, color: Color(0xFFFFB74D))),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'Bebidas':
      case 'Lácteos':
      case 'Cereales y granos':
      case 'Aceites y grasas':
      case 'Conservas':
      case 'Snacks y dulces':
      case 'Condimentos':        return Icons.store;
      case 'Herramientas':
      case 'Materiales de construcción':
      case 'Electricidad':
      case 'Plomería':
      case 'Pinturas':           return Icons.hardware;
      case 'Limpieza del hogar':
      case 'Higiene personal':
      case 'Desinfectantes':
      case 'Detergentes':        return Icons.cleaning_services;
      case 'Medicamentos':
      case 'Suplementos':        return Icons.local_pharmacy;
      case 'Ropa hombre':
      case 'Ropa mujer':
      case 'Ropa niños':
      case 'Calzado':            return Icons.checkroom;
      case 'Celulares':
      case 'Cómputo':
      case 'Electrodomésticos':  return Icons.devices;
      default:                   return Icons.category;
    }
  }
}