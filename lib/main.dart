import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/missing_config_screen.dart';
import 'services/supabase_service.dart';
import 'state/session_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pt_BR');

  if (!AppConfig.isConfigured) {
    runApp(const _UnconfiguredApp());
    return;
  }

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseAnonKey,
  );

  runApp(const DeliveryMvpApp());
}

class _UnconfiguredApp extends StatelessWidget {
  const _UnconfiguredApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Balcão & Cozinha',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const MissingConfigScreen(),
    );
  }
}

class DeliveryMvpApp extends StatefulWidget {
  const DeliveryMvpApp({super.key});

  @override
  State<DeliveryMvpApp> createState() => _DeliveryMvpAppState();
}

class _DeliveryMvpAppState extends State<DeliveryMvpApp> {
  late final SupabaseClient _client = Supabase.instance.client;
  late final SupabaseService _service = SupabaseService(_client);
  late final SessionController _session = SessionController(_client, _service);

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Balcão & Cozinha',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: ListenableBuilder(
        listenable: _session,
        builder: (context, _) {
          final estab = _session.estabelecimento;
          if (_session.isAuthenticated && estab != null) {
            return HomeShell(
              key: ValueKey(estab.id),
              estabelecimento: estab,
              session: _session,
              service: _service,
            );
          }
          return LoginScreen(session: _session);
        },
      ),
    );
  }
}
