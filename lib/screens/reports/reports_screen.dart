import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:excel/excel.dart' hide Border;
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../../providers/products_provider.dart';
import '../../providers/movements_provider.dart';
import '../../providers/auth_provider.dart';
import '../../models/movement.dart';
import '../../models/product.dart';
import '../predictions/predictions_screen.dart';


enum DateRange { today, week, month }

final dateRangeProvider = StateProvider<DateRange>((ref) => DateRange.week);

class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Reportes'),
          bottom: const TabBar(
            indicatorColor: Color(0xFF4FC3F7),
            labelColor: Color(0xFF4FC3F7),
            unselectedLabelColor: Colors.grey,
            tabs: [
              Tab(icon: Icon(Icons.inventory_2_outlined), text: 'Inventario'),
              Tab(icon: Icon(Icons.swap_horiz), text: 'Movimientos'),
              Tab(icon: Icon(Icons.auto_graph), text: 'Predicciones'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _InventoryReportTab(),
            _MovementsReportTab(),
            _PredictionsReportTab(),
          ],
        ),
      ),
    );
  }
}

// ── Tab Inventario ─────────────────────────────────────────
class _InventoryReportTab extends ConsumerWidget {
  const _InventoryReportTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products  = ref.watch(productsStreamProvider).value ?? [];
    final userAsync = ref.watch(currentUserProvider);
    final user      = userAsync.value;

    if (products.isEmpty) {
      return const _EmptyState(
        icon: Icons.inventory_2_outlined,
        message: 'No hay productos en el inventario',
      );
    }

    final totalValue = products.fold(0.0, (sum, p) => sum + p.stockValue);
    final lowStock   = products.where((p) => p.isLowStock).length;
    final byCategory = <String, List<Product>>{};
    for (final p in products) {
      byCategory.putIfAbsent(p.category, () => []).add(p);
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SummaryRow(items: [
                  _SummaryItem(
                    label: 'Total productos',
                    value: '${products.length}',
                    color: const Color(0xFF4FC3F7),
                  ),
                  _SummaryItem(
                    label: 'Stock crítico',
                    value: '$lowStock',
                    color: const Color(0xFFFFB74D),
                  ),
                  _SummaryItem(
                    label: 'Valor total',
                    value: 'S/ ${totalValue.toStringAsFixed(2)}',
                    color: const Color(0xFF81C784),
                  ),
                ]),
                const SizedBox(height: 20),
                ...byCategory.entries.map((entry) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CategoryHeader(
                        name: entry.key, count: entry.value.length),
                    const SizedBox(height: 8),
                    ...entry.value.map((p) => _ProductRow(product: p)),
                    const SizedBox(height: 16),
                  ],
                )),
              ],
            ),
          ),
        ),
        _ExportButtons(
          onPdf: () => _exportInventoryPdf(
              context, products, user?.empresa ?? 'SICOR'),
          onExcel: () => _exportInventoryExcel(
              context, products, user?.empresa ?? 'SICOR'),
        ),
      ],
    );
  }

  Future<void> _exportInventoryPdf(
      BuildContext context, List<Product> products, String empresa) async {
    final pdf = pw.Document();
    final now = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('SICOR — Reporte de Inventario',
                    style: pw.TextStyle(
                        fontSize: 16, fontWeight: pw.FontWeight.bold)),
                pw.Text(now, style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ),
          pw.Text(empresa, style: const pw.TextStyle(fontSize: 12)),
          pw.SizedBox(height: 16),
          pw.Table.fromTextArray(
            headers: ['Producto', 'SKU', 'Categoría', 'Stock', 'Unidad', 'P.Venta', 'Valor'],
            data: products.map((p) => [
              p.name, p.sku, p.category,
              p.stock.toString(), p.unitLabel,
              'S/ ${p.salePrice.toStringAsFixed(2)}',
              'S/ ${p.stockValue.toStringAsFixed(2)}',
            ]).toList(),
            headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerDecoration: const pw.BoxDecoration(
                color: PdfColors.blueGrey800),
          ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Valor total: S/ ${products.fold(0.0, (s, p) => s + p.stockValue).toStringAsFixed(2)}',
              style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold, fontSize: 11),
            ),
          ),
        ],
      ),
    );
    await _sharePdf(context, pdf, 'inventario_sicor');
  }

  Future<void> _exportInventoryExcel(
      BuildContext context, List<Product> products, String empresa) async {
    final excel = Excel.createExcel();
    final sheet = excel['Inventario'];

    // Header de empresa
    sheet.cell(CellIndex.indexByString('A1')).value =
        TextCellValue('SICOR — Reporte de Inventario — $empresa');
    sheet.cell(CellIndex.indexByString('A2')).value =
        TextCellValue('Generado: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}');

    // Encabezados
    final headers = ['Producto', 'SKU', 'Categoría', 'Stock', 'Unidad', 'Precio Costo', 'Precio Venta', 'Valor Total'];
    for (int i = 0; i < headers.length; i++) {
      final cell = sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 3));
      cell.value = TextCellValue(headers[i]);
    }

    // Datos
    for (int i = 0; i < products.length; i++) {
      final p = products[i];
      final row = i + 4;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = TextCellValue(p.name);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = TextCellValue(p.sku);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = TextCellValue(p.category);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = DoubleCellValue(p.stock);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value = TextCellValue(p.unitLabel);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value = DoubleCellValue(p.costPrice);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value = DoubleCellValue(p.salePrice);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: row)).value = DoubleCellValue(p.stockValue);
    }

    // Total
    final totalRow = products.length + 5;
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: totalRow)).value =
        TextCellValue('VALOR TOTAL:');
    sheet.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: totalRow)).value =
        DoubleCellValue(products.fold(0.0, (s, p) => s + p.stockValue));

    await _shareExcel(context, excel, 'inventario_sicor');
  }
}

// ── Tab Movimientos ────────────────────────────────────────
class _MovementsReportTab extends ConsumerWidget {
  const _MovementsReportTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allMovements = ref.watch(movementsStreamProvider).value ?? [];
    final range        = ref.watch(dateRangeProvider);
    final userAsync    = ref.watch(currentUserProvider);
    final user         = userAsync.value;

    final now = DateTime.now();
    DateTime from;
    switch (range) {
      case DateRange.today:
        from = DateTime(now.year, now.month, now.day);
        break;
      case DateRange.week:
        from = now.subtract(const Duration(days: 7));
        break;
      case DateRange.month:
        from = now.subtract(const Duration(days: 30));
        break;
    }

    final movements = allMovements.where((m) => m.date.isAfter(from)).toList();
    final entradas  = movements.where((m) => m.type == MovementType.entrada);
    final salidas   = movements.where((m) =>
        m.type == MovementType.salida || m.type == MovementType.cierreDia);

    return Column(
      children: [
        // Selector rango
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: DateRange.values.map((r) {
              final isSelected = range == r;
              final label = r == DateRange.today
                  ? 'Hoy'
                  : r == DateRange.week
                      ? '7 días'
                      : '30 días';
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: GestureDetector(
                    onTap: () =>
                        ref.read(dateRangeProvider.notifier).state = r,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? const Color(0xFF4FC3F7)
                            : const Color(0xFF2A2A3E),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: isSelected
                              ? const Color(0xFF12121E)
                              : Colors.grey,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        Expanded(
          child: movements.isEmpty
              ? const _EmptyState(
                  icon: Icons.swap_horiz,
                  message: 'Sin movimientos en este período',
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SummaryRow(items: [
                        _SummaryItem(
                          label: 'Total',
                          value: '${movements.length}',
                          color: const Color(0xFF4FC3F7),
                        ),
                        _SummaryItem(
                          label: 'Entradas',
                          value: '${entradas.length}',
                          color: const Color(0xFF81C784),
                        ),
                        _SummaryItem(
                          label: 'Salidas',
                          value: '${salidas.length}',
                          color: const Color(0xFFCF6679),
                        ),
                      ]),
                      const SizedBox(height: 20),
                      const Text('Detalle',
                        style: TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      ...movements.map((m) => _MovementRow(movement: m)),
                    ],
                  ),
                ),
        ),

        _ExportButtons(
          onPdf: movements.isEmpty
              ? null
              : () => _exportMovementsPdf(
                  context, movements, user?.empresa ?? 'SICOR', range),
          onExcel: movements.isEmpty
              ? null
              : () => _exportMovementsExcel(
                  context, movements, user?.empresa ?? 'SICOR', range),
        ),
      ],
    );
  }

  Future<void> _exportMovementsPdf(
      BuildContext context,
      List<StockMovement> movements,
      String empresa,
      DateRange range) async {
    final pdf = pw.Document();
    final now = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());
    final rangeLabel = range == DateRange.today
        ? 'Hoy'
        : range == DateRange.week
            ? 'Últimos 7 días'
            : 'Últimos 30 días';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('SICOR — Movimientos',
                    style: pw.TextStyle(
                        fontSize: 16, fontWeight: pw.FontWeight.bold)),
                pw.Text(now, style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ),
          pw.Text('$empresa · $rangeLabel',
              style: const pw.TextStyle(fontSize: 12)),
          pw.SizedBox(height: 16),
          pw.Table.fromTextArray(
            headers: ['Fecha', 'Hora', 'Producto', 'Tipo', 'Cantidad', 'Unidad'],
            data: movements.map((m) => [
              DateFormat('dd/MM/yyyy').format(m.date),
              DateFormat('HH:mm').format(m.date),
              m.productName,
              m.typeLabel,
              m.quantity.toString(),
              m.unit,
            ]).toList(),
            headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerDecoration: const pw.BoxDecoration(
                color: PdfColors.blueGrey800),
          ),
          pw.SizedBox(height: 12),
          pw.Text('Total: ${movements.length} movimientos',
              style: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold, fontSize: 11)),
        ],
      ),
    );
    await _sharePdf(context, pdf, 'movimientos_sicor');
  }

  Future<void> _exportMovementsExcel(
      BuildContext context,
      List<StockMovement> movements,
      String empresa,
      DateRange range) async {
    final excel = Excel.createExcel();
    final sheet = excel['Movimientos'];
    final rangeLabel = range == DateRange.today
        ? 'Hoy'
        : range == DateRange.week
            ? 'Últimos 7 días'
            : 'Últimos 30 días';

    sheet.cell(CellIndex.indexByString('A1')).value =
        TextCellValue('SICOR — Movimientos — $empresa — $rangeLabel');
    sheet.cell(CellIndex.indexByString('A2')).value =
        TextCellValue('Generado: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}');

    final headers = ['Fecha', 'Hora', 'Producto', 'Tipo', 'Cantidad', 'Unidad'];
    for (int i = 0; i < headers.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 3)).value =
          TextCellValue(headers[i]);
    }

    for (int i = 0; i < movements.length; i++) {
      final m   = movements[i];
      final row = i + 4;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value =
          TextCellValue(DateFormat('dd/MM/yyyy').format(m.date));
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value =
          TextCellValue(DateFormat('HH:mm').format(m.date));
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value =
          TextCellValue(m.productName);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value =
          TextCellValue(m.typeLabel);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value =
          DoubleCellValue(m.quantity);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value =
          TextCellValue(m.unit);
    }

    await _shareExcel(context, excel, 'movimientos_sicor');
  }
}

// ── Tab Predicciones ───────────────────────────────────────
class _PredictionsReportTab extends ConsumerWidget {
  const _PredictionsReportTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final predictions = ref.watch(predictionsProvider);
    final userAsync   = ref.watch(currentUserProvider);
    final user        = userAsync.value;

    final criticos = predictions.where((p) => p.urgency == 'critico').toList();
    final prontos  = predictions.where((p) => p.urgency == 'pronto').toList();
    final ok       = predictions.where((p) => p.urgency == 'ok').toList();

    if (predictions.isEmpty) {
      return const _EmptyState(
        icon: Icons.auto_graph,
        message: 'Sin datos para generar predicciones',
      );
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SummaryRow(items: [
                  _SummaryItem(
                    label: 'Críticos',
                    value: '${criticos.length}',
                    color: const Color(0xFFCF6679),
                  ),
                  _SummaryItem(
                    label: 'Pronto',
                    value: '${prontos.length}',
                    color: const Color(0xFFFFB74D),
                  ),
                  _SummaryItem(
                    label: 'OK',
                    value: '${ok.length}',
                    color: const Color(0xFF81C784),
                  ),
                ]),
                const SizedBox(height: 20),
                if (criticos.isNotEmpty) ...[
                  _PredictionGroup(
                    title: '🔴 Críticos — reponer urgente',
                    predictions: criticos,
                    color: const Color(0xFFCF6679),
                  ),
                  const SizedBox(height: 16),
                ],
                if (prontos.isNotEmpty) ...[
                  _PredictionGroup(
                    title: '🟡 Pronto — reponer esta semana',
                    predictions: prontos,
                    color: const Color(0xFFFFB74D),
                  ),
                  const SizedBox(height: 16),
                ],
                if (ok.isNotEmpty) ...[
                  _PredictionGroup(
                    title: '🟢 Stock suficiente',
                    predictions: ok,
                    color: const Color(0xFF81C784),
                  ),
                ],
              ],
            ),
          ),
        ),
        _ExportButtons(
          onPdf: () => _exportPredictionsPdf(
              context, predictions, user?.empresa ?? 'SICOR'),
          onExcel: () => _exportPredictionsExcel(
              context, predictions, user?.empresa ?? 'SICOR'),
        ),
      ],
    );
  }

  Future<void> _exportPredictionsPdf(BuildContext context,
      List<PredictionResult> predictions, String empresa) async {
    final pdf = pw.Document();
    final now = DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now());

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('SICOR — Predicciones',
                    style: pw.TextStyle(
                        fontSize: 16, fontWeight: pw.FontWeight.bold)),
                pw.Text(now, style: const pw.TextStyle(fontSize: 10)),
              ],
            ),
          ),
          pw.Text(empresa, style: const pw.TextStyle(fontSize: 12)),
          pw.SizedBox(height: 16),
          pw.Table.fromTextArray(
            headers: ['Producto', 'Stock', 'Venta/día', 'Se acaba en', 'Reponer', 'Estado'],
            data: predictions.map((p) => [
              p.product.name,
              '${p.product.stock} ${p.product.unitLabel}',
              p.avgDailySales > 0
                  ? '${p.avgDailySales.toStringAsFixed(1)} ${p.product.unitLabel}'
                  : 'Sin datos',
              p.daysUntilEmpty == 999 ? 'Sin datos' : '${p.daysUntilEmpty} días',
              p.suggestedReorder > 0
                  ? '${p.suggestedReorder.toStringAsFixed(1)} ${p.product.unitLabel}'
                  : 'No necesario',
              p.urgency == 'critico' ? 'CRÍTICO' : p.urgency == 'pronto' ? 'PRONTO' : 'OK',
            ]).toList(),
            headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 8),
            headerDecoration: const pw.BoxDecoration(
                color: PdfColors.blueGrey800),
          ),
        ],
      ),
    );
    await _sharePdf(context, pdf, 'predicciones_sicor');
  }

  Future<void> _exportPredictionsExcel(BuildContext context,
      List<PredictionResult> predictions, String empresa) async {
    final excel = Excel.createExcel();
    final sheet = excel['Predicciones'];

    sheet.cell(CellIndex.indexByString('A1')).value =
        TextCellValue('SICOR — Predicciones — $empresa');
    sheet.cell(CellIndex.indexByString('A2')).value =
        TextCellValue('Generado: ${DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now())}');

    final headers = ['Producto', 'Categoría', 'Stock actual', 'Unidad', 'Venta diaria', 'Se acaba en (días)', 'Cantidad a reponer', 'Estado'];
    for (int i = 0; i < headers.length; i++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 3)).value =
          TextCellValue(headers[i]);
    }

    for (int i = 0; i < predictions.length; i++) {
      final p   = predictions[i];
      final row = i + 4;
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value =
          TextCellValue(p.product.name);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value =
          TextCellValue(p.product.category);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value =
          DoubleCellValue(p.product.stock);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value =
          TextCellValue(p.product.unitLabel);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value =
          p.avgDailySales > 0
              ? DoubleCellValue(p.avgDailySales)
              : TextCellValue('Sin datos');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value =
          p.daysUntilEmpty == 999
              ? TextCellValue('Sin datos')
              : IntCellValue(p.daysUntilEmpty);
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value =
          p.suggestedReorder > 0
              ? DoubleCellValue(p.suggestedReorder)
              : TextCellValue('No necesario');
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: row)).value =
          TextCellValue(
            p.urgency == 'critico'
                ? 'CRÍTICO'
                : p.urgency == 'pronto'
                    ? 'PRONTO'
                    : 'OK',
          );
    }

    await _shareExcel(context, excel, 'predicciones_sicor');
  }
}

// ── Funciones compartidas de exportación ──────────────────
Future<void> _sharePdf(
    BuildContext context, pw.Document pdf, String filename) async {
  try {
    final bytes = await pdf.save();
    final dir   = await getTemporaryDirectory();
    final file  = File(
        '${dir.path}/${filename}_${DateFormat('ddMMyyyy').format(DateTime.now())}.pdf');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Reporte SICOR — ${DateFormat('dd/MM/yyyy').format(DateTime.now())}',
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al generar PDF: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}

Future<void> _shareExcel(
    BuildContext context, Excel excel, String filename) async {
  try {
    final bytes = excel.save();
    if (bytes == null) throw Exception('Error al generar Excel');
    final dir  = await getTemporaryDirectory();
    final file = File(
        '${dir.path}/${filename}_${DateFormat('ddMMyyyy').format(DateTime.now())}.xlsx');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: 'Reporte SICOR — ${DateFormat('dd/MM/yyyy').format(DateTime.now())}',
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error al generar Excel: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}

// ── Widgets reutilizables ──────────────────────────────────
class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 64, color: Colors.grey),
          const SizedBox(height: 12),
          Text(message, style: const TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final List<_SummaryItem> items;
  const _SummaryRow({required this.items});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: items.asMap().entries.map((entry) {
        final item     = entry.value;
        final isLast   = entry.key == items.length - 1;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: isLast ? 0 : 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: item.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: item.color.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Text(item.value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: item.color,
                  )),
                const SizedBox(height: 2),
                Text(item.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 10, color: Colors.grey)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _SummaryItem {
  final String label;
  final String value;
  final Color color;
  const _SummaryItem({
    required this.label,
    required this.value,
    required this.color,
  });
}

class _CategoryHeader extends StatelessWidget {
  final String name;
  final int count;
  const _CategoryHeader({required this.name, required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3, height: 16,
          decoration: BoxDecoration(
            color: const Color(0xFF4FC3F7),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(name,
          style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.bold)),
        const SizedBox(width: 8),
        Text('($count)',
          style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }
}

class _ProductRow extends StatelessWidget {
  final Product product;
  const _ProductRow({required this.product});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF2A2A3E)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(product.name,
              style: const TextStyle(fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text('${product.stock} ${product.unitLabel}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: product.isLowStock
                  ? const Color(0xFFFFB74D)
                  : const Color(0xFF81C784),
            )),
          const SizedBox(width: 12),
          Text('S/ ${product.salePrice.toStringAsFixed(2)}',
            style: const TextStyle(
                fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }
}

class _MovementRow extends StatelessWidget {
  final StockMovement movement;
  const _MovementRow({required this.movement});

  @override
  Widget build(BuildContext context) {
    final isEntrada = movement.type == MovementType.entrada;
    final color = isEntrada
        ? const Color(0xFF81C784)
        : const Color(0xFFCF6679);

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF2A2A3E)),
      ),
      child: Row(
        children: [
          Icon(
            isEntrada
                ? Icons.add_circle_outline
                : Icons.remove_circle_outline,
            color: color, size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(movement.productName,
              style: const TextStyle(fontSize: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            '${isEntrada ? '+' : '-'}${movement.quantity} ${movement.unit}',
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: color),
          ),
          const SizedBox(width: 8),
          Text(
            DateFormat('dd/MM HH:mm').format(movement.date),
            style: const TextStyle(fontSize: 11, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

class _PredictionGroup extends StatelessWidget {
  final String title;
  final List<PredictionResult> predictions;
  final Color color;

  const _PredictionGroup({
    required this.title,
    required this.predictions,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
          style: const TextStyle(
              fontSize: 14, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...predictions.map((p) => Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.product.name,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Stock: ${p.product.stock} ${p.product.unitLabel}',
                      style: const TextStyle(
                          fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    p.daysUntilEmpty == 999
                        ? 'Sin datos'
                        : 'En ${p.daysUntilEmpty} días',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: color),
                  ),
                  if (p.suggestedReorder > 0)
                    Text(
                      'Reponer: ${p.suggestedReorder.toStringAsFixed(1)} ${p.product.unitLabel}',
                      style: const TextStyle(
                          fontSize: 11, color: Colors.grey),
                    ),
                ],
              ),
            ],
          ),
        )),
      ],
    );
  }
}

// ── Botones de exportación ─────────────────────────────────
class _ExportButtons extends StatelessWidget {
  final VoidCallback? onPdf;
  final VoidCallback? onExcel;

  const _ExportButtons({required this.onPdf, required this.onExcel});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: onPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('PDF'),
              style: FilledButton.styleFrom(
                backgroundColor: onPdf != null
                    ? const Color(0xFFCF6679)
                    : Colors.grey,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              onPressed: onExcel,
              icon: const Icon(Icons.table_chart_outlined),
              label: const Text('Excel'),
              style: FilledButton.styleFrom(
                backgroundColor: onExcel != null
                    ? const Color(0xFF81C784)
                    : Colors.grey,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}