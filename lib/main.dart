import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'firebase_options.dart';
import 'core/router.dart';
import 'core/providers.dart';
import 'core/theme.dart';
import 'services/push_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ProviderScope(child: App()));
}

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Register this device for push once the user's profile has loaded.
    ref.listen(appUserProvider.select((u) => u.value?.uid), (_, uid) {
      if (uid != null) PushService.instance.register(uid);
    });
    return MaterialApp.router(
      scaffoldMessengerKey: scaffoldMessengerKey,
      title: 'AquaNest',
      theme: buildAppTheme(),
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
