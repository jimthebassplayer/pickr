import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'league/league_repository.dart';
import 'league/supabase_league_repository.dart';

import 'persistence/favorite_store.dart';
import 'persistence/pick_store.dart';
import 'screens/auth_gate.dart';
import 'screens/sheet_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.background,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  LeagueRepository? leagues;
  if (AppConfig.hasSupabase) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.publishableKey,
    );
    leagues = SupabaseLeagueRepository(Supabase.instance.client);
  }
  runApp(PickrApp(leagues: leagues));
}

class PickrApp extends StatelessWidget {
  const PickrApp({super.key, this.store, this.favorites, this.leagues});

  final PickStore? store;
  final FavoriteStore? favorites;

  /// Sign-in and leagues. Null (no Supabase config) opens the personal sheet
  /// directly, as before.
  final LeagueRepository? leagues;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pickr',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: leagues == null
          ? _sheet()
          : AuthGate(
              repository: leagues!,
              onOpenSheet: (context, league) {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (routeContext) => _sheet(
                      onBack: () => Navigator.of(routeContext).pop(),
                      subtitle: league?.name ?? 'Personal',
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _sheet({VoidCallback? onBack, String? subtitle}) {
    return SheetScreen(
      store: store ?? SharedPreferencesPickStore(),
      favorites: favorites ?? SharedPreferencesFavoriteStore(),
      onBack: onBack,
      subtitle: subtitle,
    );
  }
}
