import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'predictions_screen.dart';
import '../../providers/products_provider.dart';
import '../../services/gemini_service.dart';

// ─── Modelo de mensaje ────────────────────────────────────────────────────────
class ChatMessage {
  final String text;
  final bool isUser;
  final bool isError;
  final DateTime time;

  final String?   attachmentName;
  final String?   attachmentType;
  final Uint8List? imagePreview;

  ChatMessage({
    required this.text,
    required this.isUser,
    this.isError = false,
    this.attachmentName,
    this.attachmentType,
    this.imagePreview,
  }) : time = DateTime.now();

  ChatMessage copyWith({String? text}) => ChatMessage(
        text:           text ?? this.text,
        isUser:         isUser,
        isError:        isError,
        attachmentName: attachmentName,
        attachmentType: attachmentType,
        imagePreview:   imagePreview,
      );
}

// ─── Providers ────────────────────────────────────────────────────────────────
final chatMessagesProvider =
    StateNotifierProvider.autoDispose<_ChatNotifier, List<ChatMessage>>(
  (ref) => _ChatNotifier(),
);

final chatLoadingProvider    = StateProvider.autoDispose<bool>((ref) => false);
// true cuando la IA está "escribiendo" (streaming activo)
final chatStreamingProvider  = StateProvider.autoDispose<bool>((ref) => false);

class _ChatNotifier extends StateNotifier<List<ChatMessage>> {
  _ChatNotifier() : super([]);

  void add(ChatMessage msg) => state = [...state, msg];

  /// Agrega un mensaje vacío de la IA y devuelve su índice
  int addAiPlaceholder() {
    state = [...state, ChatMessage(text: '', isUser: false)];
    return state.length - 1;
  }

  /// Actualiza el texto del mensaje en [index] haciendo append del chunk
  void appendChunk(int index, String chunk) {
    final updated = List<ChatMessage>.from(state);
    updated[index] = updated[index].copyWith(
      text: updated[index].text + chunk,
    );
    state = updated;
  }

  /// Marca el mensaje en [index] como error
  void markError(int index, String errorText) {
    final updated = List<ChatMessage>.from(state);
    updated[index] = ChatMessage(
      text:    errorText,
      isUser:  false,
      isError: true,
    );
    state = updated;
  }

  void addWelcome() {
    if (state.isEmpty) {
      state = [
        ChatMessage(
          text:
              '¡Hola! Soy **SICOR AI** 🤖\n\n'
              'Tengo acceso completo a tu inventario en tiempo real. '
              'Puedo ayudarte con:\n\n'
              '• ¿Qué productos debo reponer?\n'
              '• ¿Cuáles están en estado crítico?\n'
              '• ¿Cuánto vale mi inventario?\n'
              '• Analizar una imagen, PDF, Excel o Word 📎\n\n'
              '¿En qué te puedo ayudar hoy?',
          isUser: false,
        ),
      ];
    }
  }

  void clearMessages() => state = [];
}

// ─── Pantalla principal ───────────────────────────────────────────────────────
class AiChatScreen extends ConsumerStatefulWidget {
  const AiChatScreen({super.key});

  @override
  ConsumerState<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends ConsumerState<AiChatScreen>
    with TickerProviderStateMixin {
  final _controller       = TextEditingController();
  final _scrollController = ScrollController();
  late AnimationController _typingAnimCtrl;

  GeminiAttachment? _pendingAttachment;

  @override
  void initState() {
    super.initState();
    _typingAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(chatMessagesProvider.notifier).addWelcome();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _typingAnimCtrl.dispose();
    super.dispose();
  }

  // ─── Scroll ───────────────────────────────────────────────────────────────
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ─── Envío con streaming ──────────────────────────────────────────────────
  Future<void> _send(String text) async {
    final trimmed    = text.trim();
    final attachment = _pendingAttachment;

    if (trimmed.isEmpty && attachment == null) return;
    if (ref.read(chatLoadingProvider)) return; // evita doble envío

    _controller.clear();
    setState(() => _pendingAttachment = null);

    // 1. Agregar mensaje del usuario
    ref.read(chatMessagesProvider.notifier).add(
      ChatMessage(
        text: trimmed.isEmpty ? '📎 ${attachment!.name}' : trimmed,
        isUser: true,
        attachmentName: attachment?.name,
        attachmentType: attachment?.typeLabel,
        imagePreview:   attachment?.isImage == true ? attachment!.bytes : null,
      ),
    );

    ref.read(chatLoadingProvider.notifier).state   = true;
    ref.read(chatStreamingProvider.notifier).state = false;
    _scrollToBottom();

    // 2. Historial (últimos 6 mensajes = 3 intercambios)
    final msgs = ref.read(chatMessagesProvider);
    final history = msgs
        .take(msgs.length - 1)
        .toList()
        .reversed
        .take(6)
        .toList()
        .reversed
        .map((m) => {'role': m.isUser ? 'user' : 'model', 'text': m.text})
        .toList();

    final predictions = ref.read(predictionsProvider);
    final products    = ref.read(productsStreamProvider).value ?? [];

    // 3. Agregar placeholder de la IA (se irá llenando con chunks)
    final aiIndex = ref.read(chatMessagesProvider.notifier).addAiPlaceholder();
    _scrollToBottom();

    try {
      final stream = GeminiService.askStream(
        question:    trimmed,
        predictions: predictions,
        products:    products,
        chatHistory: history,
        attachment:  attachment,
      );

      await for (final chunk in stream) {
        // Primer chunk → activar modo streaming (oculta el typing indicator)
        if (!ref.read(chatStreamingProvider)) {
          ref.read(chatStreamingProvider.notifier).state = true;
        }

        ref.read(chatMessagesProvider.notifier).appendChunk(aiIndex, chunk);
        _scrollToBottom();
      }

    } catch (e) {
      final raw      = e.toString();
      final friendly = raw.startsWith('Exception: ')
          ? raw.substring('Exception: '.length)
          : raw;
      ref.read(chatMessagesProvider.notifier).markError(aiIndex, friendly);
    } finally {
      ref.read(chatLoadingProvider.notifier).state   = false;
      ref.read(chatStreamingProvider.notifier).state = false;
      _scrollToBottom();
    }
  }

  // ─── Selector de adjuntos ─────────────────────────────────────────────────
  void _showAttachmentPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AttachmentPickerSheet(
        onPickCamera:   () => _pickImage(ImageSource.camera),
        onPickGallery:  () => _pickImage(ImageSource.gallery),
        onPickDocument: _pickDocument,
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    Navigator.of(context).pop();
    try {
      final picker = ImagePicker();
      final file   = await picker.pickImage(
        source:       source,
        imageQuality: 85,
        maxWidth:     1920,
      );
      if (file == null) return;
      final bytes    = await file.readAsBytes();
      final ext      = file.name.split('.').last;
      final mimeType = GeminiAttachment.mimeFromExtension(ext);
      setState(() {
        _pendingAttachment = GeminiAttachment(name: file.name, mimeType: mimeType, bytes: bytes);
      });
    } catch (e) {
      _showError('No se pudo cargar la imagen: $e');
    }
  }

  Future<void> _pickDocument() async {
    Navigator.of(context).pop();
    try {
      final result = await FilePicker.platform.pickFiles(
        type:              FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'doc', 'xlsx', 'xls'],
        withData:          true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.bytes == null) {
        _showError('No se pudieron leer los datos del archivo.');
        return;
      }
      final mimeType = GeminiAttachment.mimeFromExtension(file.extension ?? '');
      setState(() {
        _pendingAttachment = GeminiAttachment(name: file.name, mimeType: mimeType, bytes: file.bytes!);
      });
    } catch (e) {
      _showError('No se pudo cargar el archivo: $e');
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(0xFFCF6679),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ─── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final messages   = ref.watch(chatMessagesProvider);
    final isLoading  = ref.watch(chatLoadingProvider);
    final isStreaming = ref.watch(chatStreamingProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF12121E),
      appBar: _buildAppBar(context),
      body: Column(
        children: [
          // Lista de mensajes
          Expanded(
            child: messages.isEmpty
                ? const _EmptyState()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    // +1 para el typing indicator (solo si cargando Y aún no hay streaming)
                    itemCount: messages.length + (isLoading && !isStreaming ? 1 : 0),
                    itemBuilder: (ctx, i) {
                      if (i == messages.length) {
                        return _TypingIndicator(anim: _typingAnimCtrl);
                      }
                      return _MessageBubble(
                        message:    messages[i],
                        isStreaming: isStreaming && i == messages.length - 1,
                        onCopy: () {
                          Clipboard.setData(ClipboardData(text: messages[i].text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copiado al portapapeles'),
                              behavior: SnackBarBehavior.floating,
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),

          // Sugerencias (solo al inicio)
          if (messages.length <= 1 && !isLoading)
            _SuggestionsRow(onTap: _send),

          // Barra de entrada
          _InputBar(
            controller:         _controller,
            isLoading:          isLoading,
            pendingAttachment:  _pendingAttachment,
            onSend:             () => _send(_controller.text),
            onAttach:           _showAttachmentPicker,
            onRemoveAttachment: () => setState(() => _pendingAttachment = null),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: const Color(0xFF1E1E2E),
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6C63FF), Color(0xFF4FC3F7)],
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.auto_awesome, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('SICOR AI',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              Text('Asistente de inventario',
                  style: TextStyle(color: Colors.grey, fontSize: 11)),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: Colors.grey, size: 20),
          tooltip: 'Nueva conversación',
          onPressed: () {
            ref.read(chatMessagesProvider.notifier).clearMessages();
            ref.read(chatMessagesProvider.notifier).addWelcome();
          },
        ),
      ],
    );
  }
}

// ─── Bottom sheet adjunto ─────────────────────────────────────────────────────
class _AttachmentPickerSheet extends StatelessWidget {
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onPickDocument;

  const _AttachmentPickerSheet({
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onPickDocument,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade700,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Adjuntar archivo',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('La IA analizará el archivo con tu inventario',
                style: TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: _PickerOption(icon: Icons.camera_alt_rounded,    label: 'Cámara',                   color: const Color(0xFF4FC3F7), onTap: onPickCamera)),
                const SizedBox(width: 12),
                Expanded(child: _PickerOption(icon: Icons.photo_library_rounded, label: 'Galería',                  color: const Color(0xFF81C784), onTap: onPickGallery)),
                const SizedBox(width: 12),
                Expanded(child: _PickerOption(icon: Icons.description_rounded,   label: 'Documento\nPDF·Word·Excel', color: const Color(0xFFFFB74D), onTap: onPickDocument)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PickerOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _PickerOption({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// ─── Burbuja de mensaje ───────────────────────────────────────────────────────
class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool        isStreaming; // true = mensaje que se está escribiendo ahora
  final VoidCallback onCopy;

  const _MessageBubble({
    required this.message,
    required this.onCopy,
    this.isStreaming = false,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onCopy,
        child: Container(
          margin: EdgeInsets.only(
            bottom: 12,
            left:  isUser ? 48 : 0,
            right: isUser ? 0  : 48,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: isUser
                ? const LinearGradient(
                    colors: [Color(0xFF6C63FF), Color(0xFF4FC3F7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isUser
                ? null
                : message.isError
                    ? const Color(0xFFCF6679).withValues(alpha: 0.12)
                    : const Color(0xFF1E1E2E),
            borderRadius: BorderRadius.only(
              topLeft:     const Radius.circular(16),
              topRight:    const Radius.circular(16),
              bottomLeft:  Radius.circular(isUser ? 16 : 4),
              bottomRight: Radius.circular(isUser ? 4  : 16),
            ),
            border: isUser
                ? null
                : Border.all(
                    color: message.isError
                        ? const Color(0xFFCF6679).withValues(alpha: 0.4)
                        : const Color(0xFF2A2A3E),
                  ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header IA
              if (!isUser) ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 18, height: 18,
                      decoration: BoxDecoration(
                        gradient: message.isError ? null : const LinearGradient(
                          colors: [Color(0xFF6C63FF), Color(0xFF4FC3F7)],
                        ),
                        color: message.isError ? const Color(0xFFCF6679).withValues(alpha: 0.2) : null,
                        borderRadius: BorderRadius.circular(5),
                        border: message.isError
                            ? Border.all(color: const Color(0xFFCF6679).withValues(alpha: 0.5))
                            : null,
                      ),
                      child: Icon(
                        message.isError ? Icons.warning_amber_rounded : Icons.auto_awesome,
                        color: message.isError ? const Color(0xFFCF6679) : Colors.white,
                        size: 11,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      message.isError ? 'SICOR AI — Aviso' : 'SICOR AI',
                      style: TextStyle(
                        color: message.isError ? const Color(0xFFCF6679) : const Color(0xFF4FC3F7),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],

              // Preview imagen
              if (message.imagePreview != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(message.imagePreview!, width: 200, fit: BoxFit.cover),
                ),
                const SizedBox(height: 8),
              ],

              // Chip adjunto no-imagen
              if (message.attachmentName != null && message.imagePreview == null) ...[
                _AttachmentChip(
                  name:   message.attachmentName!,
                  type:   message.attachmentType ?? 'archivo',
                  isUser: isUser,
                ),
                const SizedBox(height: 8),
              ],

              // Texto del mensaje
              if (message.text.isNotEmpty && message.text != '📎 ${message.attachmentName}')
                _buildTextWithBold(message.text, isUser),

              // Cursor parpadeante durante streaming
              if (isStreaming && !isUser)
                const _BlinkingCursor(),

              const SizedBox(height: 4),
              Text(
                _formatTime(message.time),
                style: TextStyle(
                  fontSize: 10,
                  color: isUser ? Colors.white.withValues(alpha: 0.6) : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextWithBold(String text, bool isUser) {
    final spans = <TextSpan>[];
    final parts = text.split('**');
    for (int i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      spans.add(TextSpan(
        text: parts[i],
        style: TextStyle(
          fontWeight: i.isOdd ? FontWeight.bold : FontWeight.normal,
          color: isUser ? Colors.white : const Color(0xFFE0E0E0),
          fontSize: 14,
          height: 1.5,
        ),
      ));
    }
    return RichText(text: TextSpan(children: spans));
  }

  String _formatTime(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

// ─── Cursor parpadeante (indica streaming activo) ─────────────────────────────
class _BlinkingCursor extends StatefulWidget {
  const _BlinkingCursor();

  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Opacity(
        opacity: _ctrl.value,
        child: const Text(
          '▍',
          style: TextStyle(color: Color(0xFF6C63FF), fontSize: 14),
        ),
      ),
    );
  }
}

// ─── Chip adjunto ─────────────────────────────────────────────────────────────
class _AttachmentChip extends StatelessWidget {
  final String name;
  final String type;
  final bool isUser;

  const _AttachmentChip({required this.name, required this.type, required this.isUser});

  IconData _icon() {
    switch (type) {
      case 'PDF':   return Icons.picture_as_pdf_rounded;
      case 'Excel': return Icons.table_chart_rounded;
      case 'Word':  return Icons.description_rounded;
      default:      return Icons.attach_file_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isUser ? Colors.white.withValues(alpha: 0.15) : const Color(0xFF2A2A3E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isUser ? Colors.white.withValues(alpha: 0.3) : const Color(0xFF3A3A4E),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon(), size: 16, color: isUser ? Colors.white : const Color(0xFF4FC3F7)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              name,
              style: TextStyle(
                color: isUser ? Colors.white : const Color(0xFF4FC3F7),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Typing indicator (solo mientras espera el primer chunk) ──────────────────
class _TypingIndicator extends StatelessWidget {
  final AnimationController anim;
  const _TypingIndicator({required this.anim});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12, right: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E2E),
          borderRadius: const BorderRadius.only(
            topLeft:    Radius.circular(16),
            topRight:   Radius.circular(16),
            bottomRight: Radius.circular(16),
            bottomLeft: Radius.circular(4),
          ),
          border: Border.all(color: const Color(0xFF2A2A3E)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_awesome, color: Color(0xFF6C63FF), size: 14),
            const SizedBox(width: 8),
            const Text('SICOR AI está pensando',
                style: TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(width: 8),
            AnimatedBuilder(
              animation: anim,
              builder: (_, __) => Row(
                children: List.generate(3, (i) {
                  final val = ((anim.value + i * 0.2) % 1.0);
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    width: 6, height: 6,
                    decoration: BoxDecoration(
                      color: Color.lerp(
                        const Color(0xFF6C63FF).withValues(alpha: 0.3),
                        const Color(0xFF4FC3F7),
                        val,
                      ),
                      shape: BoxShape.circle,
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Sugerencias rápidas ──────────────────────────────────────────────────────
class _SuggestionsRow extends StatelessWidget {
  final void Function(String) onTap;
  const _SuggestionsRow({required this.onTap});

  static const _suggestions = [
    '¿Qué productos debo reponer?',
    '¿Cuáles están en estado crítico?',
    '¿Cuánto vale mi inventario?',
    '¿Qué comprar esta semana?',
    'Resumen de mi inventario',
    '¿Qué producto vende más?',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF12121E),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 6),
            child: Text('Sugerencias rápidas',
                style: TextStyle(color: Colors.grey, fontSize: 11)),
          ),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _suggestions.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => onTap(_suggestions[i]),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6C63FF).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF6C63FF).withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    _suggestions[i],
                    style: const TextStyle(
                      color: Color(0xFF9D96FF), fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Barra de entrada ─────────────────────────────────────────────────────────
class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isLoading;
  final GeminiAttachment? pendingAttachment;
  final VoidCallback onSend;
  final VoidCallback onAttach;
  final VoidCallback onRemoveAttachment;

  const _InputBar({
    required this.controller,
    required this.isLoading,
    required this.pendingAttachment,
    required this.onSend,
    required this.onAttach,
    required this.onRemoveAttachment,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, 12, MediaQuery.of(context).padding.bottom + 12),
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E2E),
        border: Border(top: BorderSide(color: Color(0xFF2A2A3E))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (pendingAttachment != null) ...[
            _PendingAttachmentPreview(attachment: pendingAttachment!, onRemove: onRemoveAttachment),
            const SizedBox(height: 8),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _AttachButton(onTap: !isLoading ? onAttach : null),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: !isLoading,
                  maxLines: 4,
                  minLines: 1,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: pendingAttachment != null
                        ? 'Agrega un mensaje (opcional)...'
                        : 'Pregunta sobre tu inventario...',
                    hintStyle: const TextStyle(color: Colors.grey, fontSize: 14),
                    filled: true,
                    fillColor: const Color(0xFF12121E),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: Color(0xFF2A2A3E)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: Color(0xFF2A2A3E)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: const BorderSide(color: Color(0xFF6C63FF)),
                    ),
                  ),
                  onSubmitted: (_) => isLoading ? null : onSend(),
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 46, height: 46,
                decoration: BoxDecoration(
                  gradient: !isLoading
                      ? const LinearGradient(
                          colors: [Color(0xFF6C63FF), Color(0xFF4FC3F7)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  color: !isLoading ? null : const Color(0xFF2A2A3E),
                  borderRadius: BorderRadius.circular(23),
                ),
                child: IconButton(
                  icon: isLoading
                      ? const SizedBox(
                          width: 18, height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                          ),
                        )
                      : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                  onPressed: isLoading ? null : onSend,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ─── Botón adjuntar ───────────────────────────────────────────────────────────
class _AttachButton extends StatelessWidget {
  final VoidCallback? onTap;
  const _AttachButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 42, height: 42,
        decoration: BoxDecoration(
          color: onTap == null
              ? const Color(0xFF2A2A3E)
              : const Color(0xFF6C63FF).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(21),
          border: Border.all(
            color: onTap == null
                ? const Color(0xFF3A3A4E)
                : const Color(0xFF6C63FF).withValues(alpha: 0.4),
          ),
        ),
        child: Icon(
          Icons.attach_file_rounded,
          color: onTap == null ? Colors.grey : const Color(0xFF9D96FF),
          size: 20,
        ),
      ),
    );
  }
}

// ─── Preview adjunto pendiente ────────────────────────────────────────────────
class _PendingAttachmentPreview extends StatelessWidget {
  final GeminiAttachment attachment;
  final VoidCallback onRemove;

  const _PendingAttachmentPreview({required this.attachment, required this.onRemove});

  IconData _docIcon() {
    if (attachment.isPdf)   return Icons.picture_as_pdf_rounded;
    if (attachment.isExcel) return Icons.table_chart_rounded;
    if (attachment.isWord)  return Icons.description_rounded;
    return Icons.attach_file_rounded;
  }

  Color _docColor() {
    if (attachment.isPdf)   return const Color(0xFFCF6679);
    if (attachment.isExcel) return const Color(0xFF81C784);
    if (attachment.isWord)  return const Color(0xFF4FC3F7);
    return const Color(0xFFFFB74D);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF12121E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF3A3A4E)),
      ),
      child: Row(
        children: [
          if (attachment.isImage) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(attachment.bytes, width: 44, height: 44, fit: BoxFit.cover),
            ),
          ] else ...[
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: _docColor().withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _docColor().withValues(alpha: 0.3)),
              ),
              child: Icon(_docIcon(), color: _docColor(), size: 22),
            ),
          ],
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(attachment.name,
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  '${attachment.typeLabel.toUpperCase()} · ${(attachment.bytes.length / 1024).toStringAsFixed(0)} KB',
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.grey, size: 18),
            onPressed: onRemove,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }
}

// ─── Estado vacío ─────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80, height: 80,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF6C63FF), Color(0xFF4FC3F7)]),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(Icons.auto_awesome, color: Colors.white, size: 40),
          ),
          const SizedBox(height: 16),
          const Text('SICOR AI',
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('Tu asistente de inventario',
              style: TextStyle(color: Colors.grey, fontSize: 14)),
        ],
      ),
    );
  }
}