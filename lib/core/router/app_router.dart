import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/wallet/screens/wallet_screen.dart';
import '../../features/wallet/screens/deposit_screen.dart';
import '../../features/lobby/screens/lobby_screen.dart';
import '../../features/game/screens/game_screen.dart';
import '../../features/leaderboard/screens/leaderboard_screen.dart';
import '../../features/profile/screens/profile_screen.dart';

class AuthRouterNotifier extends ChangeNotifier {
  final Ref _ref;

  AuthRouterNotifier(this._ref) {
    _ref.listen<AuthState>(authProvider, (_, __) {
      notifyListeners();
    });
  }
}

final authRouterNotifierProvider = Provider<AuthRouterNotifier>((ref) {
  return AuthRouterNotifier(ref);
});

final appRouterProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(authRouterNotifierProvider);

  return GoRouter(
    initialLocation: '/login',
    refreshListenable: notifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);

      if (!authState.isInitialized) {
        return null;
      }

      final isAuthRoute = state.matchedLocation == '/login' ||
          state.matchedLocation == '/register';

      if (!authState.isAuthenticated) {
        return isAuthRoute ? null : '/login';
      }

      if (isAuthRoute) {
        return '/lobby';
      }

      return null;
    },
    routes: [
      GoRoute(
        path:    '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path:    '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path:    '/lobby',
        builder: (context, state) => const LobbyScreen(),
      ),
      GoRoute(
        path:    '/wallet',
        builder: (context, state) => const WalletScreen(),
      ),
      GoRoute(
        path:    '/wallet/deposit',
        builder: (context, state) => const DepositScreen(),
      ),
      GoRoute(
        path:    '/game/:roomId',
        builder: (context, state) {
          final roomId = state.pathParameters['roomId']!;
          return GameScreen(roomId: roomId);
        },
      ),
      GoRoute(
        path:    '/leaderboard',
        builder: (context, state) => const LeaderboardScreen(),
      ),
      GoRoute(
        path:    '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
    ],
  );
});