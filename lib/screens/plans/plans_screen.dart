import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

// ─── Modelo de Plan ───────────────────────────────────────────────────────────
class _Plan {
  final String id;
  final String name;
  final String emoji;
  final String tagline;
  final double priceMonthly;
  final double priceYearly; // precio mensual si se paga anual
  final Color primaryColor;
  final Color secondaryColor;
  final List<_Feature> features;
  final bool isPopular;
  final bool isCurrent;

  const _Plan({
    required this.id,
    required this.name,
    required this.emoji,
    required this.tagline,
    required this.priceMonthly,
    required this.priceYearly,
    required this.primaryColor,
    required this.secondaryColor,
    required this.features,
    this.isPopular = false,
    this.isCurrent = false,
  });
}

class _Feature {
  final String text;
  final bool included;
  const _Feature(this.text, {this.included = true});
}

// ─── Datos de los planes ──────────────────────────────────────────────────────
const _plans = [
  _Plan(
    id: 'free',
    name: 'Gratis',
    emoji: '🆓',
    tagline: 'Para empezar sin riesgo',
    priceMonthly: 0,
    priceYearly: 0,
    primaryColor: Color(0xFF4FC3F7),
    secondaryColor: Color(0xFF0288D1),
    isCurrent: true,
    features: [
      _Feature('Hasta 50 productos'),
      _Feature('1 usuario'),
      _Feature('Movimientos básicos'),
      _Feature('Dashboard de inventario'),
      _Feature('Reportes PDF básicos'),
      _Feature('SICOR AI (limitado)', included: false),
      _Feature('Soporte prioritario', included: false),
      _Feature('Múltiples sucursales', included: false),
      _Feature('Exportar a Excel', included: false),
    ],
  ),
  _Plan(
    id: 'basic',
    name: 'Básico',
    emoji: '⭐',
    tagline: 'Ideal para negocios en crecimiento',
    priceMonthly: 29,
    priceYearly: 313.20,
    primaryColor: Color(0xFF6C63FF),
    secondaryColor: Color(0xFF4527A0),
    isPopular: false,
    features: [
      _Feature('Hasta 500 productos'),
      _Feature('Movimientos ilimitados'),
      _Feature('Dashboard avanzado'),
      _Feature('Reportes PDF completos'),
      _Feature('SICOR AI (50 consultas/mes)'),
      _Feature('Soporte por email'),
      _Feature('Exportar a Excel'),
    ],
  ),
  _Plan(
    id: 'premium',
    name: 'Premium',
    emoji: '👑',
    tagline: 'Para empresas que necesitan más',
    priceMonthly: 49.99,
    priceYearly: 539.89,
    primaryColor: Color(0xFFFFB300),
    secondaryColor: Color(0xFFE65100),
    isPopular: true,
    features: [
      _Feature('Productos ilimitados'),
      _Feature('Movimientos ilimitados'),
      _Feature('Dashboard con BI avanzado'),
      _Feature('Reportes personalizados'),
      _Feature('SICOR AI ilimitado'),
      _Feature('Soporte prioritario 24/7'),
      _Feature('Exportar a Excel / Google Sheets'),
    ],
  ),
];

// ─── Pantalla de Planes ───────────────────────────────────────────────────────
class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});

  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen>
    with TickerProviderStateMixin {
  bool _isYearly = false;
  late final List<AnimationController> _cardControllers;
  late final List<Animation<double>> _cardAnimations;

  @override
  void initState() {
    super.initState();
    _cardControllers = List.generate(
      _plans.length,
      (i) => AnimationController(
        vsync: this,
        duration: Duration(milliseconds: 400 + i * 100),
      ),
    );
    _cardAnimations = _cardControllers.map((ctrl) {
      return CurvedAnimation(parent: ctrl, curve: Curves.easeOutBack);
    }).toList();

    // Animar las cards en cascada al abrir la pantalla
    for (int i = 0; i < _cardControllers.length; i++) {
      Future.delayed(Duration(milliseconds: i * 120), () {
        if (mounted) _cardControllers[i].forward();
      });
    }
  }

  @override
  void dispose() {
    for (final c in _cardControllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF12121E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF12121E),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Colors.white, size: 20),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/dashboard');
            }
          },
        ),
        title: const Text(
          'Planes SICOR',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildHeader()),
          SliverToBoxAdapter(child: _buildBillingToggle()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) => ScaleTransition(
                  scale: _cardAnimations[i],
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: _PlanCard(
                      plan: _plans[i],
                      isYearly: _isYearly,
                    ),
                  ),
                ),
                childCount: _plans.length,
              ),
            ),
          ),
          SliverToBoxAdapter(child: _buildFaqSection()),
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
      child: Column(
        children: [
          // Ícono animado
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6C63FF), Color(0xFFFFB300)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF6C63FF).withValues(alpha: 0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(Icons.workspace_premium_rounded,
                color: Colors.white, size: 36),
          ),
          const SizedBox(height: 16),
          const Text(
            'Elige tu plan',
            style: TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Potencia tu negocio con las herramientas\nque necesitas para crecer',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 14,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildBillingToggle() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E2E),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0xFF2A2A3E)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ToggleOption(
                label: 'Mensual',
                isSelected: !_isYearly,
                onTap: () => setState(() => _isYearly = false),
              ),
              _ToggleOption(
                label: 'Anual',
                badge: '10% OFF',
                isSelected: _isYearly,
                onTap: () => setState(() => _isYearly = true),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFaqSection() {
    const faqs = [
      (
        '¿Puedo cambiar de plan en cualquier momento?',
        'Sí, puedes actualizar o bajar de plan cuando quieras. Los cambios se aplican al siguiente período de facturación.'
      ),
      (
        '¿Mis datos están seguros?',
        'Totalmente. con cifrado de extremo a extremo. Tus datos nunca son compartidos con terceros.'
      ),
      (
        '¿Qué pasa si supero el límite de productos?',
        'Te notificamos cuando te acercas al límite y te ofrecemos actualizar tu plan sin perder ningún dato.'
      ),
      (
        '¿Ofrecen prueba gratuita del plan Premium?',
        '¡Sí! Puedes probar el plan Premium gratis durante 3 meses sin necesidad de tarjeta de crédito.'
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              'Preguntas frecuentes',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ...faqs.map((faq) => _FaqTile(question: faq.$1, answer: faq.$2)),
        ],
      ),
    );
  }
}

// ─── Toggle Mensual / Anual ───────────────────────────────────────────────────
class _ToggleOption extends StatelessWidget {
  final String label;
  final String? badge;
  final bool isSelected;
  final VoidCallback onTap;

  const _ToggleOption({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [Color(0xFF6C63FF), Color(0xFF4FC3F7)],
                )
              : null,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey,
                fontWeight:
                    isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 14,
              ),
            ),
            if (badge != null) ...[
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF81C784),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── Card de Plan ─────────────────────────────────────────────────────────────
class _PlanCard extends StatefulWidget {
  final _Plan plan;
  final bool isYearly;

  const _PlanCard({required this.plan, required this.isYearly});

  @override
  State<_PlanCard> createState() => _PlanCardState();
}

class _PlanCardState extends State<_PlanCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final price =
        widget.isYearly ? plan.priceYearly : plan.priceMonthly;
    final isFree = plan.priceMonthly == 0;

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: Container(
          decoration: BoxDecoration(
            gradient: plan.isCurrent
                ? null
                : LinearGradient(
                    colors: [
                      plan.primaryColor.withValues(alpha: 0.08),
                      const Color(0xFF1E1E2E),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            color: plan.isCurrent ? const Color(0xFF1E1E2E) : null,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: plan.isPopular
                  ? plan.primaryColor.withValues(alpha: 0.6)
                  : plan.isCurrent
                      ? const Color(0xFF2A2A3E)
                      : plan.primaryColor.withValues(alpha: 0.25),
              width: plan.isPopular ? 2 : 1,
            ),
            boxShadow: plan.isPopular
                ? [
                    BoxShadow(
                      color: plan.primaryColor.withValues(alpha: 0.2),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cabecera del plan
              _buildHeader(plan, price, isFree),

              // Divisor
              Divider(
                  color: plan.primaryColor.withValues(alpha: 0.15),
                  height: 1),

              // Lista de características
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: plan.features
                      .map((f) => _FeatureRow(
                            feature: f,
                            activeColor: plan.primaryColor,
                          ))
                      .toList(),
                ),
              ),

              // Botón CTA
              Padding(
                padding: const EdgeInsets.all(20),
                child: _buildCTA(context, plan, isFree),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(_Plan plan, double price, bool isFree) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Badge popular
              if (plan.isPopular)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [plan.primaryColor, plan.secondaryColor],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.star_rounded,
                          color: Colors.white, size: 12),
                      SizedBox(width: 4),
                      Text(
                        'MÁS POPULAR',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              if (plan.isCurrent && !plan.isPopular)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A3E),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'PLAN ACTUAL',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(plan.emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      style: TextStyle(
                        color: plan.isCurrent
                            ? Colors.white
                            : plan.primaryColor,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      plan.tagline,
                      style: TextStyle(
                          color: Colors.grey[400], fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Precio
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isFree)
                Text(
                  'S/ ',
                  style: TextStyle(
                    color: plan.primaryColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              Text(
                isFree ? 'Gratis' : price.toStringAsFixed(2),
                style: TextStyle(
                  color: isFree ? Colors.grey[300] : plan.primaryColor,
                  fontSize: isFree ? 28 : 36,
                  fontWeight: FontWeight.bold,
                  height: 1,
                ),
              ),
              if (!isFree) ...[
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '/mes',
                    style: TextStyle(color: Colors.grey[500], fontSize: 14),
                  ),
                ),
              ],
            ],
          ),

        ],
      ),
    );
  }

  Widget _buildCTA(BuildContext context, _Plan plan, bool isFree) {
    if (plan.isCurrent) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A3E),
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: const Text(
          'Tu plan actual',
          style: TextStyle(color: Colors.grey, fontWeight: FontWeight.w600),
        ),
      );
    }

    return GestureDetector(
      onTap: () => _showComingSoonSheet(context, plan),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [plan.primaryColor, plan.secondaryColor],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: plan.primaryColor.withValues(alpha: 0.35),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          isFree
              ? 'Comenzar gratis'
              : plan.isPopular
                  ? '👑 Obtener Premium'
                  : '⭐ Obtener Básico',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
      ),
    );
  }

  void _showComingSoonSheet(BuildContext context, _Plan plan) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey[600],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text(plan.emoji, style: const TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            Text(
              'Plan ${plan.name}',
              style: TextStyle(
                color: plan.primaryColor,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '🚀 ¡Próximamente!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Estamos preparando el sistema de pagos para ofrecerte la mejor experiencia.\n\n'
              '¡Muy pronto podrás actualizar tu plan directamente desde la app!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[400], height: 1.5),
            ),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [plan.primaryColor, plan.secondaryColor],
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Entendido',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Fila de característica ───────────────────────────────────────────────────
class _FeatureRow extends StatelessWidget {
  final _Feature feature;
  final Color activeColor;

  const _FeatureRow({required this.feature, required this.activeColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: feature.included
                  ? activeColor.withValues(alpha: 0.15)
                  : Colors.grey.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              feature.included ? Icons.check_rounded : Icons.close_rounded,
              size: 13,
              color: feature.included ? activeColor : Colors.grey[600],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            feature.text,
            style: TextStyle(
              color: feature.included ? Colors.white70 : Colors.grey[600],
              fontSize: 13,
              decoration: feature.included ? null : TextDecoration.lineThrough,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── FAQ Tile ─────────────────────────────────────────────────────────────────
class _FaqTile extends StatefulWidget {
  final String question;
  final String answer;
  const _FaqTile({required this.question, required this.answer});

  @override
  State<_FaqTile> createState() => _FaqTileState();
}

class _FaqTileState extends State<_FaqTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2A2A3E)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          onExpansionChanged: (v) => setState(() => _expanded = v),
          tilePadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding:
              const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Icon(
            _expanded
                ? Icons.help_rounded
                : Icons.help_outline_rounded,
            color: const Color(0xFF6C63FF),
            size: 20,
          ),
          title: Text(
            widget.question,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          trailing: Icon(
            _expanded ? Icons.expand_less : Icons.expand_more,
            color: Colors.grey,
          ),
          children: [
            Text(
              widget.answer,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
