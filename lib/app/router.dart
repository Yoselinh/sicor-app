import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../screens/inventory/inventory_screen.dart';
import '../screens/inventory/product_form_screen.dart';
import '../screens/inventory/scanner_screen.dart';
import '../screens/movements/movements_screen.dart';
import '../screens/predictions/predictions_screen.dart';
import '../screens/predictions/ai_chat_screen.dart';
import '../screens/reports/reports_screen.dart';
import '../screens/plans/plans_screen.dart';
import 'shell_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);

  return GoRouter(
    initialLocation: '/dashboard',
    redirect: (context, state) {
      final isLoggedIn = authState.value != null;
      final isAuthRoute = state.matchedLocation == '/login' ||
          state.matchedLocation == '/register';

      if (!isLoggedIn && !isAuthRoute) return '/login';
      if (isLoggedIn && isAuthRoute) return '/dashboard';
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, __) => const RegisterScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => ShellScreen(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, __) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/inventory',
            builder: (_, __) => const InventoryScreen(),
          ),
          GoRoute(
            path: '/inventory/add',
            builder: (_, state) => ProductFormScreen(
              barcodeFromScanner: state.uri.queryParameters['barcode'],
            ),
          ),
          GoRoute(
            path: '/inventory/edit/:id',
            builder: (_, state) => ProductFormScreen(
              productId: state.pathParameters['id'],
            ),
          ),
          GoRoute(
            path: '/scanner',
            builder: (_, __) => const ScannerScreen(),
          ),
          GoRoute(
            path: '/movements',
            builder: (_, __) => const MovementsScreen(),
          ),
          GoRoute(
            path: '/predictions',
            builder: (_, __) => const PredictionsScreen(),
          ),
          GoRoute(
            path: '/ai-chat',
            builder: (_, __) => const AiChatScreen(),
          ),
          GoRoute(
            path: '/reports',
            builder: (_, __) => const ReportsScreen(),
          ),
          GoRoute(
            path: '/plans',
            builder: (_, __) => const PlansScreen(),
          ),
        ],
      ),
    ],
  );
});