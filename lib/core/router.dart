import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'providers.dart';
import '../features/auth/login_screen.dart';
import '../features/customer/catalog_screen.dart';
import '../services/seed_service.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, __) => refresh.value++);
  ref.listen(appUserProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final appUser = ref.read(appUserProvider);
      final loc = state.matchedLocation;

      if (auth.isLoading) return '/splash';
      if (auth.value == null) return loc == '/login' ? null : '/login';

      // Logged in: wait for the Firestore profile
      final u = appUser.value;
      if (appUser.isLoading || u == null) return '/splash';

      final target = switch (u.role) {
        'admin' => '/admin',
        'dealer' => u.isApprovedDealer ? '/dealer' : '/pending',
        _ => '/home',
      };
      return loc.startsWith(target) ? null : target;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const _Splash()),
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/home', builder: (_, __) => const CatalogScreen()),
      GoRoute(path: '/dealer', builder: (_, __) => const CatalogScreen()),
      GoRoute(
        path: '/pending',
        builder: (_, __) => const _Placeholder('Dealer approval pending'),
      ),
      GoRoute(path: '/admin', builder: (_, __) => const AdminScreen()),
    ],
  );
});

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class AdminScreen extends ConsumerWidget {
  const AdminScreen();
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Admin (temporary)'),
      actions: [
        IconButton(
          icon: const Icon(Icons.logout),
          onPressed: () => ref.read(authServiceProvider).logout(),
        ),
      ],
    ),
    body: Center(
      child: FilledButton(
        onPressed: () async {
          final n = await SeedService().seed();
          if (context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Seeded $n products')));
          }
        },
        child: const Text('Seed products (run once)'),
      ),
    ),
  );
}

class _Placeholder extends ConsumerWidget {
  final String title;
  const _Placeholder(this.title);
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      actions: [
        IconButton(
          icon: const Icon(Icons.logout),
          onPressed: () => ref.read(authServiceProvider).logout(),
        ),
      ],
    ),
    body: Center(child: Text(title)),
  );
}
