import 'package:barcode_widget/barcode_widget.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:uuid/uuid.dart';
import '../../providers/products_provider.dart';
import '../../models/product.dart';

class ProductFormScreen extends ConsumerStatefulWidget {
  final String? productId;
  final String? barcodeFromScanner;
  final String? nameFromApi;
  final String? categoryFromApi;

  const ProductFormScreen({
    super.key,
    this.productId,
    this.barcodeFromScanner,
    this.nameFromApi,
    this.categoryFromApi,
  });

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _nameCtrl          = TextEditingController();
  final _skuCtrl           = TextEditingController();
  final _barcodeCtrl       = TextEditingController();
  final _providerNameCtrl  = TextEditingController();
  final _providerPhoneCtrl = TextEditingController();
  final _providerRucCtrl   = TextEditingController();
  final _stockCtrl         = TextEditingController();
  final _minStockCtrl      = TextEditingController();
  final _costPriceCtrl     = TextEditingController();
  final _salePriceCtrl     = TextEditingController();

  ProductUnit _unit     = ProductUnit.und;
  String      _category = '';
  bool        _isBulk   = false;
  bool        _isLoading = false;
  bool        _isEdit   = false;
  Product?    _original;

  @override
  void initState() {
    super.initState();

    if (widget.barcodeFromScanner != null) {
      _barcodeCtrl.text = widget.barcodeFromScanner!;
      _skuCtrl.text     = widget.barcodeFromScanner!;
    }

    // Precargar datos de Open Food Facts
    if (widget.nameFromApi != null && widget.nameFromApi!.isNotEmpty) {
      _nameCtrl.text = widget.nameFromApi!;
    }
    if (widget.categoryFromApi != null &&
        widget.categoryFromApi!.isNotEmpty) {
      _category = widget.categoryFromApi!;
    }

    if (widget.productId != null) {
      _isEdit = true;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _loadProduct());
    } else {
      _skuCtrl.text =
          'SICOR-${const Uuid().v4().substring(0, 6).toUpperCase()}';
    }
  }

  void _loadProduct() {
    final products = ref.read(productsStreamProvider).value ?? [];
    final product =
        products.firstWhere((p) => p.id == widget.productId);
    _original = product;
    _nameCtrl.text          = product.name;
    _skuCtrl.text           = product.sku;
    _barcodeCtrl.text       = product.barcode;
    _providerNameCtrl.text  = product.providerName;
    _providerPhoneCtrl.text = product.providerPhone;
    _providerRucCtrl.text   = product.providerRuc;
    _stockCtrl.text         = product.stock.toString();
    _minStockCtrl.text      = product.minStock.toString();
    _costPriceCtrl.text     = product.costPrice.toString();
    _salePriceCtrl.text     = product.salePrice.toString();
    setState(() {
      _unit     = product.unit;
      _category = product.category;
      _isBulk   = product.isBulk;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _providerNameCtrl.dispose();
    _providerPhoneCtrl.dispose();
    _providerRucCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    _costPriceCtrl.dispose();
    _salePriceCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      _showError('El nombre del producto es obligatorio');
      return;
    }
    if (_skuCtrl.text.trim().isEmpty) {
      _showError('El SKU / Código interno es obligatorio');
      return;
    }
    if (_barcodeCtrl.text.trim().isEmpty) {
      _showError('El código de barras es obligatorio');
      return;
    }
    if (_category.trim().isEmpty) {
      _showError('La categoría es obligatoria');
      return;
    }
    
    final stockStr = _stockCtrl.text.trim();
    if (stockStr.isEmpty) {
      _showError('El stock inicial es obligatorio');
      return;
    }
    final stock = double.tryParse(stockStr);
    if (stock == null || stock < 0) {
      _showError('El stock inicial debe ser un número válido (mayor o igual a 0)');
      return;
    }

    final minStockStr = _minStockCtrl.text.trim();
    if (minStockStr.isEmpty) {
      _showError('El stock mínimo es obligatorio');
      return;
    }
    final minStock = double.tryParse(minStockStr);
    if (minStock == null || minStock < 0) {
      _showError('El stock mínimo debe ser un número válido (mayor o igual a 0)');
      return;
    }

    final costStr = _costPriceCtrl.text.trim();
    if (costStr.isEmpty) {
      _showError('El precio de costo es obligatorio');
      return;
    }
    final costPrice = double.tryParse(costStr);
    if (costPrice == null || costPrice < 0) {
      _showError('El precio de costo debe ser un número válido (mayor o igual a 0)');
      return;
    }

    final saleStr = _salePriceCtrl.text.trim();
    if (saleStr.isEmpty) {
      _showError('El precio de venta es obligatorio');
      return;
    }
    final salePrice = double.tryParse(saleStr);
    if (salePrice == null || salePrice < 0) {
      _showError('El precio de venta debe ser un número válido (mayor o igual a 0)');
      return;
    }

    if (_providerNameCtrl.text.trim().isEmpty) {
      _showError('El nombre del proveedor es obligatorio');
      return;
    }
    if (_providerRucCtrl.text.trim().isEmpty) {
      _showError('El RUC del proveedor es obligatorio');
      return;
    }
    if (_providerPhoneCtrl.text.trim().isEmpty) {
      _showError('El teléfono del proveedor es obligatorio');
      return;
    }

    setState(() => _isLoading = true);

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    final product = Product(
      id:            _original?.id ?? '',
      userId:        _original?.userId ?? uid,
      name:          _nameCtrl.text.trim(),
      sku:           _skuCtrl.text.trim(),
      barcode:       _barcodeCtrl.text.trim(),
      category:      _category,
      providerName:  _providerNameCtrl.text.trim(),
      providerPhone: _providerPhoneCtrl.text.trim(),
      providerRuc:   _providerRucCtrl.text.trim(),
      stock:         double.tryParse(_stockCtrl.text)     ?? 0,
      minStock:      double.tryParse(_minStockCtrl.text)  ?? 5,
      unit:          _unit,
      costPrice:     double.tryParse(_costPriceCtrl.text) ?? 0,
      salePrice:     double.tryParse(_salePriceCtrl.text) ?? 0,
      isBulk:        _isBulk,
      createdAt:     _original?.createdAt ?? DateTime.now(),
      updatedAt:     DateTime.now(),
    );

    if (_isEdit) {
      await ref
          .read(productsNotifierProvider.notifier)
          .updateProduct(product);
    } else {
      await ref
          .read(productsNotifierProvider.notifier)
          .addProduct(product);
    }

    setState(() => _isLoading = false);
    if (mounted) context.go('/inventory');
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Eliminar producto'),
        content: Text(
            '¿Eliminar "${_nameCtrl.text}"? Esta acción no se puede deshacer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFCF6679)),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm == true && _original != null) {
      await ref
          .read(productsNotifierProvider.notifier)
          .deleteProduct(_original!.id);
      if (mounted) context.go('/inventory');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.red),
    );
  }

  Future<void> _printBarcode(BuildContext context) async {
    final cantCtrl = TextEditingController(text: '1');
    final cantidad = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: const Text('Imprimir etiquetas'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '¿Cuántas etiquetas de "${_nameCtrl.text}" deseas imprimir?',
              style:
                  const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: cantCtrl,
              keyboardType: TextInputType.number,
              autofocus: true,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                labelText: 'Cantidad de etiquetas',
                prefixIcon: Icon(Icons.print_outlined),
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
            onPressed: () {
              final n = int.tryParse(cantCtrl.text) ?? 1;
              Navigator.pop(ctx, n.clamp(1, 500));
            },
            child: const Text('Imprimir'),
          ),
        ],
      ),
    );

    if (cantidad == null || !context.mounted) return;

    await Printing.layoutPdf(
      onLayout: (format) async {
        final pdf   = pw.Document();
        final sku   = _skuCtrl.text;
        final name  = _nameCtrl.text;
        final price =
            'S/ ${double.tryParse(_salePriceCtrl.text)?.toStringAsFixed(2) ?? '0.00'}';

        const perPage = 12;
        const columns = 3;
        final pages   = (cantidad / perPage).ceil();

        pw.Widget buildLabel() => pw.Container(
          width:   170,
          padding: const pw.EdgeInsets.symmetric(
              horizontal: 6, vertical: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(width: 0.5),
            borderRadius: const pw.BorderRadius.all(
                pw.Radius.circular(3)),
          ),
          child: pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              pw.Text(
                name,
                style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold),
                textAlign: pw.TextAlign.center,
                maxLines: 1,
              ),
              pw.SizedBox(height: 4),
              pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: sku,
                width: 155,
                height: 40,
                drawText: false,
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                sku,
                style: const pw.TextStyle(fontSize: 7),
                textAlign: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                price,
                style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold),
                textAlign: pw.TextAlign.center,
              ),
            ],
          ),
        );

        for (int page = 0; page < pages; page++) {
          final startIdx = page * perPage;
          final endIdx   = (startIdx + perPage).clamp(0, cantidad);
          final count    = endIdx - startIdx;

          final rows = <pw.Widget>[];
          for (int i = 0; i < count; i += columns) {
            final rowCount =
                (i + columns <= count) ? columns : count - i;
            rows.add(
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.start,
                children: [
                  ...List.generate(
                    rowCount,
                    (_) => pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: buildLabel(),
                    ),
                  ),
                ],
              ),
            );
            rows.add(pw.SizedBox(height: 4));
          }

          pdf.addPage(
            pw.Page(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(16),
              build: (ctx) => pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: rows,
              ),
            ),
          );
        }

        return pdf.save();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final categorias = ref.watch(userCategoriasProvider);
    if (_category.isEmpty && categorias.isNotEmpty) {
      _category = categorias.first;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Editar producto' : 'Nuevo producto'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/inventory'),
        ),
        actions: [
          if (_isEdit)
            IconButton(
              icon: const Icon(Icons.delete_outline,
                  color: Color(0xFFCF6679)),
              onPressed: _delete,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            _SectionTitle(title: 'Información básica'),
            const SizedBox(height: 12),

            _Field(
                controller: _nameCtrl,
                label: 'Nombre del producto *',
                icon: Icons.inventory_2_outlined),
            const SizedBox(height: 12),
            _Field(
                controller: _skuCtrl,
                label: 'SKU / Código interno *',
                icon: Icons.tag),
            const SizedBox(height: 12),
            _Field(
                controller: _barcodeCtrl,
                label: 'Código de barras *',
                icon: Icons.barcode_reader,
                keyboardType: TextInputType.number),
            const SizedBox(height: 16),

            // Categoría
            DropdownButtonFormField<String>(
              value: _category.isEmpty ? null : _category,
              decoration: const InputDecoration(
                labelText: 'Categoría *',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              dropdownColor: const Color(0xFF2A2A3E),
              items: categorias
                  .map((cat) => DropdownMenuItem(
                      value: cat, child: Text(cat)))
                  .toList(),
              onChanged: (v) => setState(() => _category = v!),
            ),
            const SizedBox(height: 16),

            // Producto a granel
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A3E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF3A3A4E)),
              ),
              child: SwitchListTile(
                value: _isBulk,
                onChanged: (v) => setState(() {
                  _isBulk = v;
                }),
                title: const Text('Producto a granel'),
                subtitle: const Text('Arroz, azúcar, harina, etc.',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey)),
                activeColor: const Color(0xFF4FC3F7),
              ),
            ),
            const SizedBox(height: 12),

            // Unidad de medida
            DropdownButtonFormField<ProductUnit>(
              value: _unit,
              decoration: const InputDecoration(
                labelText: 'Unidad de medida',
                prefixIcon: Icon(Icons.straighten),
              ),
              dropdownColor: const Color(0xFF2A2A3E),
              items: ProductUnit.values
                  .map((u) => DropdownMenuItem(
                      value: u, child: Text(u.name)))
                  .toList(),
              onChanged: (v) => setState(() => _unit = v!),
            ),

            const SizedBox(height: 24),
            _SectionTitle(title: 'Stock'),
            const SizedBox(height: 12),

            Row(children: [
              Expanded(
                  child: _Field(
                      controller: _stockCtrl,
                      label: 'Stock inicial *',
                      icon: Icons.inventory,
                      keyboardType: TextInputType.number)),
              const SizedBox(width: 12),
              Expanded(
                  child: _Field(
                      controller: _minStockCtrl,
                      label: 'Stock mínimo *',
                      icon: Icons.warning_amber_outlined,
                      keyboardType: TextInputType.number)),
            ]),

            const SizedBox(height: 24),
            _SectionTitle(title: 'Precios (S/)'),
            const SizedBox(height: 12),

            Row(children: [
              Expanded(
                  child: _Field(
                      controller: _costPriceCtrl,
                      label: 'Precio costo *',
                      icon: Icons.arrow_downward,
                      keyboardType: TextInputType.number)),
              const SizedBox(width: 12),
              Expanded(
                  child: _Field(
                      controller: _salePriceCtrl,
                      label: 'Precio venta *',
                      icon: Icons.arrow_upward,
                      keyboardType: TextInputType.number)),
            ]),

            const SizedBox(height: 24),
            _SectionTitle(title: 'Proveedor'),
            const SizedBox(height: 12),

            _Field(
                controller: _providerNameCtrl,
                label: 'Nombre del proveedor *',
                icon: Icons.business_outlined),
            const SizedBox(height: 12),
            _Field(
                controller: _providerRucCtrl,
                label: 'RUC *',
                icon: Icons.badge_outlined,
                keyboardType: TextInputType.number),
            const SizedBox(height: 12),
            _Field(
                controller: _providerPhoneCtrl,
                label: 'Teléfono *',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone),

            const SizedBox(height: 32),

            // Botón guardar
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _isLoading ? null : _save,
                icon: _isLoading
                    ? const SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.black))
                    : const Icon(Icons.save_outlined),
                label: Text(
                    _isEdit ? 'Guardar cambios' : 'Agregar producto',
                    style: const TextStyle(fontSize: 16)),
              ),
            ),

            const SizedBox(height: 24),

            // ── Código de barras ──
            if (_skuCtrl.text.isNotEmpty) ...[
              _SectionTitle(title: 'Código de barras'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    BarcodeWidget(
                      barcode: Barcode.code128(),
                      data: _skuCtrl.text,
                      width: double.infinity,
                      height: 80,
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _nameCtrl.text.isNotEmpty
                          ? _nameCtrl.text
                          : 'Producto',
                      style: const TextStyle(
                        color: Colors.black,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _printBarcode(context),
                  icon: const Icon(Icons.print_outlined),
                  label: const Text('Imprimir etiqueta'),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  const _SectionTitle({required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3, height: 18,
          decoration: BoxDecoration(
            color: const Color(0xFF4FC3F7),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(title,
            style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: Color(0xFF4FC3F7))),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType keyboardType;

  const _Field({
    required this.controller,
    required this.label,
    required this.icon,
    this.keyboardType = TextInputType.text,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
      ),
    );
  }
}