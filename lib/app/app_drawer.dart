import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/auth_provider.dart';
import '../models/app_user.dart';

class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);

    return Drawer(
      backgroundColor: const Color(0xFF1E1E2E),
      child: userAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (user) {
          if (user == null) return const SizedBox();
          final iniciales = _getIniciales(user.nombre);

          return Column(
            children: [
              // Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
                decoration: const BoxDecoration(
                  color: Color(0xFF12121E),
                  border: Border(
                    bottom: BorderSide(color: Color(0xFF2A2A3E)),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: const Color(0xFF4FC3F7),
                      child: Text(
                        iniciales,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF12121E),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(user.nombre,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(user.email,
                      style: const TextStyle(
                          fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4FC3F7)
                            .withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: const Color(0xFF4FC3F7)
                                .withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        '${user.rubro.icon} ${user.empresa}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF4FC3F7),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Menú
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [

                    _DrawerSection(title: 'MI EMPRESA'),
                    _DrawerItem(
                      icon: Icons.storefront_outlined,
                      label: user.empresa,
                      subtitle: user.rubro.label,
                      onTap: () {},
                    ),
                    _DrawerItem(
                      icon: Icons.category_outlined,
                      label: 'Mis categorías',
                      subtitle:
                          '${user.categoriasActivas.length} categorías activas',
                      onTap: () {
                        Navigator.pop(context);
                        _showCategoriasSheet(context, ref, user);
                      },
                    ),

                    const Divider(color: Color(0xFF2A2A3E), height: 24),
                    _DrawerSection(title: 'NAVEGACIÓN'),

                    _DrawerItem(
                      icon: Icons.dashboard_outlined,
                      label: 'Inicio',
                      onTap: () {
                        Navigator.pop(context);
                        context.go('/dashboard');
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.inventory_2_outlined,
                      label: 'Inventario',
                      onTap: () {
                        Navigator.pop(context);
                        context.go('/inventory');
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.swap_horiz_outlined,
                      label: 'Movimientos',
                      onTap: () {
                        Navigator.pop(context);
                        context.go('/movements');
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.auto_graph_outlined,
                      label: 'Predicciones',
                      onTap: () {
                        Navigator.pop(context);
                        context.go('/predictions');
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.picture_as_pdf_outlined,
                      label: 'Reportes',
                      onTap: () {
                        Navigator.pop(context);
                        context.go('/reports');
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.workspace_premium_rounded,
                      label: 'Planes y Precios',
                      subtitle: 'Actualiza a Básico o Premium',
                      iconColor: const Color(0xFFFFB300),
                      onTap: () {
                        Navigator.pop(context);
                        context.go('/plans');
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.support_agent_rounded,
                      label: 'Soporte WhatsApp',
                      subtitle: '¿Necesitas ayuda? Escríbenos',
                      iconColor: const Color(0xFF25D366),
                      onTap: () {
                        Navigator.pop(context);
                        _launchWhatsApp(context);
                      },
                    ),

                    const Divider(color: Color(0xFF2A2A3E), height: 24),
                    _DrawerSection(title: 'ACERCA DE'),
                    _DrawerItem(
                      icon: Icons.info_outline,
                      label: 'SICOR v1.0.0',
                      subtitle: 'Sistema de Control de Recursos',
                      onTap: () {},
                    ),

                    const Divider(color: Color(0xFF2A2A3E), height: 24),

                    // Cerrar sesión
                    ListTile(
                      leading: const Icon(Icons.logout,
                          color: Color(0xFFCF6679)),
                      title: const Text('Cerrar sesión',
                          style: TextStyle(
                              color: Color(0xFFCF6679),
                              fontWeight: FontWeight.w500)),
                      onTap: () async {
                        Navigator.pop(context);
                        await ref
                            .read(authNotifierProvider.notifier)
                            .logout();
                      },
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _getIniciales(String nombre) {
    final partes = nombre.trim().split(' ');
    if (partes.length >= 2) {
      return '${partes[0][0]}${partes[1][0]}'.toUpperCase();
    }
    return nombre.isNotEmpty ? nombre[0].toUpperCase() : 'U';
  }

  Future<void> _launchWhatsApp(BuildContext context) async {
    const phone = '51966564006';
    const message = 'Hola, necesito soporte con la aplicación SICOR.';
    final url = Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(message)}');
    
    try {
      final success = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!success && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir WhatsApp. Intenta de nuevo.'),
            backgroundColor: Color(0xFFCF6679),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo abrir WhatsApp. Intenta de nuevo.'),
            backgroundColor: Color(0xFFCF6679),
          ),
        );
      }
    }
  }

  void _showCategoriasSheet(
    BuildContext context, WidgetRef ref, AppUser user) {
  Map<String, bool> categorias = Map.from(user.categorias);
  final categoriasPorRubro = kCategoriasPorRubro[user.rubro] ?? [];
  final nuevaCatCtrl = TextEditingController();

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF1E1E2E),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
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
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Mis categorías',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
                  FilledButton(
                    onPressed: () async {
                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(user.uid)
                          .update({'categorias': categorias});
                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Categorías actualizadas'),
                            backgroundColor: Color(0xFF81C784),
                          ),
                        );
                      }
                    },
                    child: const Text('Guardar'),
                  ),
                ],
              ),
            ),
            const Divider(color: Color(0xFF2A2A3E), height: 1),

            Expanded(
              child: ListView(
                controller: scrollCtrl,
                children: [
                  // Categorías del rubro
                  if (categoriasPorRubro.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text(
                        'CATEGORÍAS DE ${user.rubroLabel.toUpperCase()}',
                        style: const TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8),
                      ),
                    ),
                    ...categoriasPorRubro.map((cat) {
                      final isActive = categorias[cat] ?? false;
                      return SwitchListTile(
                        value: isActive,
                        onChanged: (v) =>
                            setModalState(() => categorias[cat] = v),
                        title: Text(cat),
                        activeColor: const Color(0xFF4FC3F7),
                        subtitle: Text(
                          isActive ? 'Activa' : 'Desactivada',
                          style: TextStyle(
                            fontSize: 11,
                            color: isActive
                                ? const Color(0xFF4FC3F7)
                                : Colors.grey,
                          ),
                        ),
                      );
                    }),
                  ],

                  // Categorías personalizadas
                  if (categorias.keys
                      .where((c) => !categoriasPorRubro.contains(c))
                      .isNotEmpty) ...[
                    const Divider(color: Color(0xFF2A2A3E)),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        'MIS CATEGORÍAS PERSONALIZADAS',
                        style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8),
                      ),
                    ),
                    ...categorias.keys
                        .where((c) => !categoriasPorRubro.contains(c))
                        .map((cat) {
                      final isActive = categorias[cat] ?? false;
                      return SwitchListTile(
                        value: isActive,
                        onChanged: (v) =>
                            setModalState(() => categorias[cat] = v),
                        title: Text(cat),
                        activeColor: const Color(0xFF81C784),
                        subtitle: Text(
                          isActive ? 'Activa' : 'Desactivada',
                          style: TextStyle(
                            fontSize: 11,
                            color: isActive
                                ? const Color(0xFF81C784)
                                : Colors.grey,
                          ),
                        ),
                      );
                    }),
                  ],

                  const Divider(color: Color(0xFF2A2A3E)),

                  // Agregar nueva categoría
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('AGREGAR NUEVA CATEGORÍA',
                          style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: nuevaCatCtrl,
                                decoration: const InputDecoration(
                                  hintText: 'Ej: Lubricantes, Repuestos...',
                                  prefixIcon: Icon(Icons.add),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            FilledButton(
                              onPressed: () {
                                final nueva = nuevaCatCtrl.text.trim();
                                if (nueva.isNotEmpty &&
                                    !categorias.containsKey(nueva)) {
                                  setModalState(() {
                                    categorias[nueva] = true;
                                    nuevaCatCtrl.clear();
                                  });
                                }
                              },
                              child: const Text('Agregar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
}
class _DrawerSection extends StatelessWidget {
  final String title;
  const _DrawerSection({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(title,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? iconColor;

  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: iconColor ?? const Color(0xFF4FC3F7), size: 22),
      title: Text(label,
        style: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w500)),
      subtitle: subtitle != null
          ? Text(subtitle!,
              style: const TextStyle(fontSize: 11, color: Colors.grey))
          : null,
      onTap: onTap,
    );
  }
}