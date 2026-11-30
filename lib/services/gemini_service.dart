import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart';
import 'package:http/http.dart' as http;
import '../screens/predictions/predictions_screen.dart';
import '../models/product.dart';

// ─── Modelo de adjunto ────────────────────────────────────────────────────────
class GeminiAttachment {
  final String name;
  final String mimeType;
  final Uint8List bytes;

  const GeminiAttachment({
    required this.name,
    required this.mimeType,
    required this.bytes,
  });

  bool get isImage => mimeType.startsWith('image/');
  bool get isPdf   => mimeType == 'application/pdf';
  bool get isExcel =>
      mimeType.contains('spreadsheet') ||
      name.toLowerCase().endsWith('.xlsx') ||
      name.toLowerCase().endsWith('.xls');
  bool get isWord =>
      mimeType.contains('wordprocessingml') ||
      name.toLowerCase().endsWith('.docx') ||
      name.toLowerCase().endsWith('.doc');

  bool get supportsInline => isImage || isPdf;

  String get typeLabel {
    if (isImage) return 'imagen';
    if (isPdf)   return 'PDF';
    if (isExcel) return 'Excel';
    if (isWord)  return 'Word';
    return 'archivo';
  }

  static String mimeFromExtension(String ext) {
    switch (ext.toLowerCase()) {
      case 'jpg':
      case 'jpeg': return 'image/jpeg';
      case 'png':  return 'image/png';
      case 'gif':  return 'image/gif';
      case 'webp': return 'image/webp';
      case 'pdf':  return 'application/pdf';
      case 'xlsx': return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'xls':  return 'application/vnd.ms-excel';
      case 'docx': return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'doc':  return 'application/msword';
      default:     return 'application/octet-stream';
    }
  }
}

// ─── Servicio Gemini con Streaming ───────────────────────────────────────────
class GeminiService {
  static const _apiKey = String.fromEnvironment('GEMINI_KEY');

  static const _primaryModel  = 'gemini-flash-latest';
  static const _fallbackModel = 'gemini-flash-lite-latest';

  static bool get isConfigured => _apiKey.isNotEmpty;

  static String _streamUrlFor(String model) =>
      'https://generativelanguage.googleapis.com/v1beta/models/$model:streamGenerateContent?alt=sse&key=$_apiKey';

  static String _urlFor(String model) =>
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$_apiKey';

  // ─── Método principal con streaming ──────────────────────────────────────
  /// Devuelve un Stream<String> donde cada evento es un chunk de texto.
  /// La UI puede mostrar el texto a medida que llega, igual que ChatGPT/Claude.
  static Stream<String> askStream({
    required String question,
    required List<PredictionResult> predictions,
    required List<Product> products,
    List<Map<String, String>> chatHistory = const [],
    GeminiAttachment? attachment,
  }) async* {
    if (!isConfigured) {
      throw Exception(
        'API Key no configurada.\n'
        'Ejecuta con:\nflutter run --dart-define=GEMINI_KEY=TU_KEY',
      );
    }

    final payload = _buildPayload(question, predictions, products, chatHistory, attachment);

    // Intentar primero con el modelo principal, luego fallback
    final models = [_primaryModel, _fallbackModel];

    for (int mi = 0; mi < models.length; mi++) {
      final model = models[mi];

      try {
        final request = http.Request(
          'POST',
          Uri.parse(_streamUrlFor(model)),
        );
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(payload);

        final httpClient = http.Client();
        final response = await httpClient.send(request).timeout(
          const Duration(seconds: 30),
        );

        if (response.statusCode == 200) {
          await for (final chunk in response.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
            // SSE format: líneas que empiezan con "data: "
            if (!chunk.startsWith('data: ')) continue;
            final data = chunk.substring(6).trim();
            if (data == '[DONE]') break;

            try {
              final json = jsonDecode(data);
              final text = json['candidates']?[0]?['content']?['parts']?[0]?['text'] as String?;
              if (text != null && text.isNotEmpty) {
                yield text;
              }
            } catch (_) {
              // chunk malformado, ignorar
            }
          }

          httpClient.close();
          return; // stream completado exitosamente

        } else if (response.statusCode == 429) {
          // Rate limit → intentar con el siguiente modelo
          await response.stream.drain();
          if (mi < models.length - 1) continue;
          throw Exception(
            '⏳ Cuota agotada. El plan gratuito se renueva cada minuto/hora/día.\n'
            'Espera unos minutos e inténtalo de nuevo.',
          );

        } else if (response.statusCode == 400) {
          final body = await response.stream.bytesToString();
          final err = jsonDecode(body);
          final msg = err['error']?['message'] as String? ?? 'Solicitud inválida';
          throw Exception('❌ $msg');

        } else if (response.statusCode == 401 || response.statusCode == 403) {
          await response.stream.drain();
          throw Exception('🔑 API Key inválida o sin permisos. Verifica tu key en aistudio.google.com');

        } else {
          final body = await response.stream.bytesToString();
          if (mi < models.length - 1) continue;
          throw Exception('Error ${response.statusCode}: $body');
        }

      } on TimeoutException {
        if (mi < models.length - 1) continue;
        throw Exception('⏱️ La IA tardó demasiado. Verifica tu conexión e inténtalo de nuevo.');

      } on SocketException {
        if (mi < models.length - 1) continue;
        throw Exception('📡 Sin conexión a internet. Verifica WiFi o datos móviles.');
      }
    }
  }

  // ─── Método sin streaming (fallback para adjuntos grandes) ───────────────
  /// Usar solo cuando el adjunto es muy grande y el streaming falla.
  static Future<String> ask({
    required String question,
    required List<PredictionResult> predictions,
    required List<Product> products,
    List<Map<String, String>> chatHistory = const [],
    GeminiAttachment? attachment,
  }) async {
    if (!isConfigured) {
      throw Exception('API Key no configurada.');
    }

    final payload = _buildPayload(question, predictions, products, chatHistory, attachment);
    final models  = [_primaryModel, _fallbackModel];

    for (int mi = 0; mi < models.length; mi++) {
      final model = models[mi];
      try {
        final response = await http.post(
          Uri.parse(_urlFor(model)),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        ).timeout(const Duration(seconds: 30));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'] as String?;
          return text ?? 'Sin respuesta de la IA.';
        } else if (response.statusCode == 429) {
          if (mi < models.length - 1) continue;
          throw Exception('⏳ Cuota agotada. Espera unos minutos e inténtalo de nuevo.');
        } else {
          if (mi < models.length - 1) continue;
          final err = jsonDecode(response.body);
          throw Exception('Error ${response.statusCode}: ${err['error']?['message'] ?? ''}');
        }
      } on TimeoutException {
        if (mi < models.length - 1) continue;
        throw Exception('⏱️ La IA tardó demasiado. Inténtalo de nuevo.');
      } on SocketException {
        if (mi < models.length - 1) continue;
        throw Exception('📡 Sin conexión a internet.');
      }
    }

    throw Exception('No se pudo conectar con la IA.');
  }

  // ─── Construcción del payload ─────────────────────────────────────────────
  static Map<String, dynamic> _buildPayload(
    String question,
    List<PredictionResult> predictions,
    List<Product> products,
    List<Map<String, String>> chatHistory,
    GeminiAttachment? attachment,
  ) {
    // System instruction
    final systemInstruction = {
      'parts': [
        {'text': _buildSystemPrompt(predictions, products)},
      ],
    };

    // Historial
    final contents = <Map<String, dynamic>>[];
    for (final msg in chatHistory) {
      contents.add({
        'role': msg['role'] == 'assistant' ? 'model' : 'user',
        'parts': [{'text': msg['text'] ?? ''}],
      });
    }

    // Mensaje actual
    final currentParts = <Map<String, dynamic>>[];

    if (attachment != null) {
      if (attachment.supportsInline) {
        currentParts.add({
          'inline_data': {
            'mime_type': attachment.mimeType,
            'data': base64Encode(attachment.bytes),
          },
        });
      } else if (attachment.isExcel) {
        currentParts.add({'text': _extractExcelText(attachment.bytes, attachment.name)});
      } else if (attachment.isWord) {
        currentParts.add({'text': _extractDocxText(attachment.bytes, attachment.name)});
      }
    }

    final questionText = question.trim().isEmpty
        ? 'Analiza este archivo adjunto con el contexto de mi inventario.'
        : question.trim();
    currentParts.add({'text': questionText});

    contents.add({'role': 'user', 'parts': currentParts});

    return {
      'system_instruction': systemInstruction,
      'contents': contents,
      'generationConfig': {
        'temperature': 0.6,
        'maxOutputTokens': 1024,
        'topP': 0.85,
      },
    };
  }

  // ─── Extracción de texto de Excel ─────────────────────────────────────────
  static String _extractExcelText(Uint8List bytes, String fileName) {
    try {
      final excel = Excel.decodeBytes(bytes);
      final sb = StringBuffer();
      sb.writeln('📊 Excel: $fileName\n');
      for (final sheetName in excel.tables.keys) {
        final sheet = excel.tables[sheetName]!;
        if (sheet.rows.isEmpty) continue;
        sb.writeln('=== $sheetName ===');
        for (final row in sheet.rows) {
          final cells = row
              .map((cell) => cell?.value?.toString().trim() ?? '')
              .where((v) => v.isNotEmpty)
              .join(' | ');
          if (cells.isNotEmpty) sb.writeln(cells);
        }
        sb.writeln('');
      }
      return sb.toString();
    } catch (e) {
      return '⚠️ No se pudo leer el Excel ($fileName): $e';
    }
  }

  // ─── Extracción de texto de Word ──────────────────────────────────────────
  static String _extractDocxText(Uint8List bytes, String fileName) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final sb = StringBuffer();
      sb.writeln('📝 Word: $fileName\n');
      for (final file in archive) {
        if (file.name == 'word/document.xml' && file.isFile) {
          final xml = utf8.decode(file.content as List<int>);
          final text = xml
              .replaceAll(RegExp(r'<w:br[^/]*/?>'), '\n')
              .replaceAll(RegExp(r'</w:p>'), '\n')
              .replaceAll(RegExp(r'<[^>]+>'), '')
              .replaceAll(RegExp(r'[ \t]+'), ' ')
              .replaceAll(RegExp(r'\n{3,}'), '\n\n')
              .trim();
          sb.writeln(text);
          break;
        }
      }
      return sb.isEmpty
          ? '⚠️ No se encontró contenido en el Word ($fileName).'
          : sb.toString();
    } catch (e) {
      return '⚠️ No se pudo leer el Word ($fileName): $e';
    }
  }

  // ─── System prompt comprimido ─────────────────────────────────────────────
  static String _buildSystemPrompt(
    List<PredictionResult> predictions,
    List<Product> products,
  ) {
    final now      = DateTime.now();
    final dayNames = ['lun','mar','mié','jue','vie','sáb','dom'];
    final monNames = ['ene','feb','mar','abr','may','jun','jul','ago','sep','oct','nov','dic'];
    final fecha    = '${dayNames[now.weekday-1]} ${now.day}/${monNames[now.month-1]}/${now.year} '
        '${now.hour.toString().padLeft(2,'0')}:${now.minute.toString().padLeft(2,'0')}';

    final sb = StringBuffer();
    sb.write(
      'Eres SICOR AI, asistente de inventario. '
      'Fecha: $fecha. '
      'Responde en español, directo, con datos reales. '
      'No pidas más info. Usa emojis y listas cortas.\n',
    );

    if (products.isEmpty) {
      sb.write('Inventario vacío.');
      return sb.toString();
    }

    final total    = products.fold<double>(0, (s, p) => s + p.stockValue);
    final criticos = predictions.where((p) => p.urgency == 'critico').length;
    final prontos  = predictions.where((p) => p.urgency == 'pronto').length;
    sb.write(
      'INV: ${products.length} prods|S/${total.toStringAsFixed(0)}|'
      'Crit:$criticos|Pronto:$prontos\n',
    );

    sb.write('nom|cat|stk|min|ud|costo|venta|prov|estado|vd|dias|rep\n');
    for (final pred in predictions) {
      final p   = pred.product;
      final vd  = pred.avgDailySales > 0 ? pred.avgDailySales.toStringAsFixed(1) : '-';
      final dias = pred.daysUntilEmpty == 999 ? '-' : '${pred.daysUntilEmpty}';
      final rep  = pred.suggestedReorder > 0 ? pred.suggestedReorder.toStringAsFixed(0) : '0';
      sb.writeln(
        '${p.name}|${p.category}|${p.stock}|${p.minStock}|${p.unitLabel}'
        '|${p.costPrice.toStringAsFixed(0)}|${p.salePrice.toStringAsFixed(0)}'
        '|${p.providerName.isEmpty ? "-" : p.providerName}'
        '|${pred.urgency}|$vd|$dias|$rep',
      );
    }

    return sb.toString();
  }
}