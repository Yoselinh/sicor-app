import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:go_router/go_router.dart';
import '../../providers/products_provider.dart';
import '../../providers/movements_provider.dart';
import '../../models/product.dart';
import '../../models/movement.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  MobileScannerController controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _isProcessing = false;
  bool _torchOn = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _onBarcodeDetected(BarcodeCapture capture) async {
    if (_isProcessing) return;
    final barcode = capture.barcodes.firstOrNull;
    if (barcode?.rawValue == null) return;

    setState(() => _isProcessing = true);
    await controller.stop();

    final code = barcode!.rawValue!;
    final products = ref.read(productsStreamProvider).value ?? [];

    // Buscar producto por barcode o SKU
    final found = products.where(
      (p) => p.barcode == code || p.sku == code,
    ).toList();

    if (!mounted) return;

    if (found.isNotEmpty) {
      // Producto encontrado → mostrar opciones
      await _showProductOptions(found.first);
    } else {
      // Producto no encontrado → ofrecer crear o buscar
      await _showNotFoundDialog(code);
    }

    setState(() => _isProcessing = false);
    await controller.start();
  }

  Future<void> _showProductOptions(Product product) async {
    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.inventory_2, color: Color(0xFF4FC3F7)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.name,
                        style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold)),
                      Text('SKU: ${product.sku} · Stock: ${product.stock} ${product.unitLabel}',
                        style: const TextStyle(color: Colors.grey, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Indicador de stock
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: product.isLowStock
                    ? const Color(0xFFFFB74D).withValues(alpha: 0.15)
                    : const Color(0xFF81C784).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                product.isLowStock ? '⚠️ Stock crítico' : '✅ Stock normal',
                style: TextStyle(
                  color: product.isLowStock
                      ? const Color(0xFFFFB74D)
                      : const Color(0xFF81C784),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Precio
            Row(
              children: [
                _PriceChip(label: 'Costo', value: 'S/ ${product.costPrice.toStringAsFixed(2)}'),
                const SizedBox(width: 12),
                _PriceChip(label: 'Venta', value: 'S/ ${product.salePrice.toStringAsFixed(2)}'),
              ],
            ),
            const SizedBox(height: 24),
            // Botones de acción
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showMovementDialog(product, isEntrada: true);
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Entrada'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF81C784),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _showMovementDialog(product, isEntrada: false);
                    },
                    icon: const Icon(Icons.remove),
                    label: const Text('Salida'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFCF6679),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/inventory/edit/${product.id}');
                },
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Editar producto'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMovementDialog(Product product,
      {required bool isEntrada}) async {
    final cantCtrl = TextEditingController();
    final color =
        isEntrada ? const Color(0xFF81C784) : const Color(0xFFCF6679);
    final label = isEntrada ? 'Entrada' : 'Salida';

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: Text('$label — ${product.name}',
          style: TextStyle(color: color, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Stock actual: ${product.stock} ${product.unitLabel}',
              style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            TextField(
              controller: cantCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Cantidad (${product.unitLabel})',
                prefixIcon: Icon(
                  isEntrada ? Icons.add : Icons.remove,
                  color: color,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              final qty = double.tryParse(cantCtrl.text);
              if (qty == null || qty <= 0) return;

              if (!isEntrada && qty > product.stock) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Stock insuficiente'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              final newStock = isEntrada
                  ? product.stock + qty
                  : product.stock - qty;

              await ref
                  .read(movementsNotifierProvider.notifier)
                  .addMovement(
                    StockMovement(
                      id:          '',
                      userId:      FirebaseAuth.instance.currentUser?.uid ?? '',  // ← agregar
                      productId:   product.id,
                      productName: product.name,
                      type: isEntrada ? MovementType.entrada : MovementType.salida,
                      quantity:    qty,
                      unit:        product.unitLabel,
                      date:        DateTime.now(),
                    ),
                    newStock,
                  );

              if (ctx.mounted) Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        '$label registrada: $qty ${product.unitLabel}'),
                    backgroundColor: color,
                  ),
                );
              }
            },
            style: FilledButton.styleFrom(backgroundColor: color),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
  }

  Future<void> _showNotFoundDialog(String code) async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Producto no encontrado'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Código: $code',
              style: const TextStyle(
                fontFamily: 'monospace', color: Colors.grey)),
            const SizedBox(height: 12),
            const Text('¿Qué deseas hacer?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _showSearchProduct();
            },
            icon: const Icon(Icons.search),
            label: const Text('Buscar producto'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              // Navega al formulario con el código prellenado
              context.go('/inventory/add?barcode=$code');
            },
            icon: const Icon(Icons.add),
            label: const Text('Crear nuevo'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSearchProduct() async {
    final products = ref.read(productsStreamProvider).value ?? [];
    final searchCtrl = TextEditingController();
    List<Product> filtered = products;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          builder: (_, scrollCtrl) => Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: searchCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Buscar producto',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (val) {
                    setModalState(() {
                      filtered = products.where((p) =>
                        p.name.toLowerCase().contains(val.toLowerCase()) ||
                        p.sku.toLowerCase().contains(val.toLowerCase())
                      ).toList();
                    });
                  },
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  controller: scrollCtrl,
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final p = filtered[i];
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            const Color(0xFF4FC3F7).withValues(alpha: 0.15),
                        child: const Icon(Icons.inventory_2,
                            color: Color(0xFF4FC3F7), size: 20),
                      ),
                      title: Text(p.name),
                      subtitle: Text(
                          'Stock: ${p.stock} ${p.unitLabel}',
                          style: const TextStyle(color: Colors.grey)),
                      trailing: Text('S/ ${p.salePrice.toStringAsFixed(2)}',
                          style: const TextStyle(color: Color(0xFF81C784))),
                      onTap: () {
                        Navigator.pop(ctx);
                        _showProductOptions(p);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Cámara
          MobileScanner(
            controller: controller,
            onDetect: _onBarcodeDetected,
          ),

          // Overlay con ventana de escaneo
          CustomPaint(
            size: MediaQuery.of(context).size,
            painter: _ScannerOverlayPainter(),
          ),

          // Barra superior
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => context.go('/dashboard'),
                    icon: const Icon(Icons.arrow_back,
                        color: Colors.white, size: 28),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black45,
                    ),
                  ),
                  const Text('Escanear producto',
                    style: TextStyle(
                      color: Colors.white, fontSize: 16,
                      fontWeight: FontWeight.bold)),
                  IconButton(
                    onPressed: () {
                      setState(() => _torchOn = !_torchOn);
                      controller.toggleTorch();
                    },
                    icon: Icon(
                      _torchOn ? Icons.flash_on : Icons.flash_off,
                      color: _torchOn
                          ? const Color(0xFFFFB74D)
                          : Colors.white,
                      size: 28,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black45,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Texto guía
          Align(
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 220),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Apunta al código de barras o QR',
                    style: TextStyle(color: Colors.white, fontSize: 13),
                  ),
                ),
              ],
            ),
          ),

          // Botón buscar manual
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 32),
                child: OutlinedButton.icon(
                  onPressed: _showSearchProduct,
                  icon: const Icon(Icons.search, color: Colors.white),
                  label: const Text('Buscar sin escanear',
                      style: TextStyle(color: Colors.white)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white54),
                    backgroundColor: Colors.black45,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                  ),
                ),
              ),
            ),
          ),

          // Indicador de procesamiento
          if (_isProcessing)
            const Center(
              child: CircularProgressIndicator(
                  color: Color(0xFF4FC3F7)),
            ),
        ],
      ),
    );
  }
}

// Overlay del escáner con ventana recortada
class _ScannerOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black54;
    final scanSize = size.width * 0.7;
    final left   = (size.width  - scanSize) / 2;
    final top    = (size.height - scanSize) / 2 - 40;
    final rect   = Rect.fromLTWH(left, top, scanSize, scanSize);

    // Fondo oscuro con hueco
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(12)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, paint);

    // Borde del área de escaneo
    final borderPaint = Paint()
      ..color = const Color(0xFF4FC3F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(12)),
        borderPaint);

    // Esquinas decorativas
    final cornerPaint = Paint()
      ..color = const Color(0xFF4FC3F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const cornerLen = 24.0;

    // Top-left
    canvas.drawLine(Offset(left, top + cornerLen), Offset(left, top), cornerPaint);
    canvas.drawLine(Offset(left, top), Offset(left + cornerLen, top), cornerPaint);
    // Top-right
    canvas.drawLine(Offset(left + scanSize - cornerLen, top), Offset(left + scanSize, top), cornerPaint);
    canvas.drawLine(Offset(left + scanSize, top), Offset(left + scanSize, top + cornerLen), cornerPaint);
    // Bottom-left
    canvas.drawLine(Offset(left, top + scanSize - cornerLen), Offset(left, top + scanSize), cornerPaint);
    canvas.drawLine(Offset(left, top + scanSize), Offset(left + cornerLen, top + scanSize), cornerPaint);
    // Bottom-right
    canvas.drawLine(Offset(left + scanSize - cornerLen, top + scanSize), Offset(left + scanSize, top + scanSize), cornerPaint);
    canvas.drawLine(Offset(left + scanSize, top + scanSize - cornerLen), Offset(left + scanSize, top + scanSize), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PriceChip extends StatelessWidget {
  final String label;
  final String value;

  const _PriceChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF2A2A3E),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF3A3A4E)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
            style: const TextStyle(fontSize: 11, color: Colors.grey)),
          const SizedBox(height: 2),
          Text(value,
            style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.bold,
              color: Color(0xFF4FC3F7))),
        ],
      ),
    );
  }
}