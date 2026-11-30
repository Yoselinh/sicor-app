import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/auth_provider.dart';
import '../../models/app_user.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _nombreCtrl        = TextEditingController();
  final _empresaCtrl       = TextEditingController();
  final _emailCtrl         = TextEditingController();
  final _passwordCtrl      = TextEditingController();
  final _rubroCustomCtrl   = TextEditingController();

  bool _obscure    = true;
  EmpresaRubro? _rubro;
  int _step        = 1;

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _empresaCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _rubroCustomCtrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_rubro == null) return;
    if (_rubro == EmpresaRubro.otra &&
        _rubroCustomCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Escribe el nombre de tu rubro'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    await ref.read(authNotifierProvider.notifier).register(
      email:              _emailCtrl.text.trim(),
      password:           _passwordCtrl.text.trim(),
      nombre:             _nombreCtrl.text.trim(),
      empresa:            _empresaCtrl.text.trim(),
      rubro:              _rubro!,
      rubroPersonalizado: _rubroCustomCtrl.text.trim(),
    );

    final error = ref.read(authNotifierProvider).error;
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(error.toString()),
            backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authNotifierProvider).isLoading;

    return Scaffold(
      backgroundColor: const Color(0xFF12121E),
      appBar: AppBar(
        title: Text(_step == 1 ? 'Crear cuenta' : 'Tipo de empresa'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (_step == 2) setState(() => _step = 1);
            else context.go('/login');
          },
        ),
      ),
      body: SafeArea(
        child: _step == 1
            ? _buildStep1(isLoading)
            : _buildStep2(isLoading),
      ),
    );
  }

  Widget _buildStep1(bool isLoading) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(Icons.inventory_2, size: 56, color: Color(0xFF4FC3F7)),
          const SizedBox(height: 8),
          const Text('SICOR',
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4FC3F7))),
          const SizedBox(height: 4),
          const Text('Sistema de Control de Recursos',
              style: TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 32),

          _StepIndicator(current: 1, total: 2),
          const SizedBox(height: 24),

          TextField(
            controller: _nombreCtrl,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Nombre completo',
              prefixIcon: Icon(Icons.person_outlined),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _empresaCtrl,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Nombre de la empresa',
              prefixIcon: Icon(Icons.business_outlined),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(
              labelText: 'Correo electrónico',
              prefixIcon: Icon(Icons.email_outlined),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _passwordCtrl,
            obscureText: _obscure,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: 'Contraseña',
              prefixIcon: const Icon(Icons.lock_outlined),
              suffixIcon: IconButton(
                icon: Icon(_obscure
                    ? Icons.visibility
                    : Icons.visibility_off),
                onPressed: () =>
                    setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity, height: 52,
            child: FilledButton(
              onPressed: () {
                if (_nombreCtrl.text.isEmpty ||
                    _emailCtrl.text.isEmpty ||
                    _passwordCtrl.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Completa todos los campos'),
                        backgroundColor: Colors.red),
                  );
                  return;
                }
                setState(() => _step = 2);
              },
              child: const Text('Siguiente →',
                  style: TextStyle(fontSize: 16)),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => context.go('/login'),
            child: const Text('¿Ya tienes cuenta? Inicia sesión',
                style: TextStyle(color: Color(0xFF4FC3F7))),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2(bool isLoading) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _StepIndicator(current: 2, total: 2),
          const SizedBox(height: 20),
          const Text('¿A qué se dedica tu empresa?',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            'Selecciona tu rubro para cargar las categorías de productos automáticamente.',
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 20),

          // Grid de rubros
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.5,
            children: EmpresaRubro.values.map((rubro) {
              final isSelected = _rubro == rubro;
              return GestureDetector(
                onTap: () => setState(() {
                  _rubro = rubro;
                  if (rubro != EmpresaRubro.otra) {
                    _rubroCustomCtrl.clear();
                  }
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFF4FC3F7).withValues(alpha: 0.15)
                        : const Color(0xFF1E1E2E),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFF4FC3F7)
                          : const Color(0xFF2A2A3E),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(rubro.icon,
                          style: const TextStyle(fontSize: 28)),
                      const SizedBox(height: 8),
                      Text(rubro.label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: isSelected
                              ? const Color(0xFF4FC3F7)
                              : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),

          // Campo personalizado para "Otra"
          if (_rubro == EmpresaRubro.otra) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _rubroCustomCtrl,
              style: const TextStyle(color: Colors.white),
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '¿Cuál es tu rubro? (ej. Repuestos, Juguetería)',
                prefixIcon: Icon(Icons.edit_outlined),
              ),
            ),
          ],

          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity, height: 52,
            child: FilledButton.icon(
              onPressed: (_rubro == null || isLoading) ? null : _register,
              icon: isLoading
                  ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.check),
              label: const Text('Crear cuenta',
                  style: TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  final int current;
  final int total;
  const _StepIndicator({required this.current, required this.total});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(total, (i) {
        final isActive = i + 1 <= current;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i < total - 1 ? 8 : 0),
            height: 4,
            decoration: BoxDecoration(
              color: isActive
                  ? const Color(0xFF4FC3F7)
                  : const Color(0xFF2A2A3E),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }
}