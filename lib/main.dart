import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'cloud.dart';
import 'screens/account_switch.dart';
import 'screens/home.dart';
import 'screens/ranking.dart';
import 'screens/sessions.dart';
import 'screens/stats_screen.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('fr_FR');
  final store = AppStore();
  await store.load();
  await Cloud.init();
  runApp(PadelApp(store: store, cloud: Cloud(store)));
}

class PadelApp extends StatelessWidget {
  const PadelApp({super.key, required this.store, required this.cloud});

  final AppStore store;
  final Cloud cloud;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PadelScore',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    locale: const Locale('fr'),
    supportedLocales: const [Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: ListenableBuilder(
      listenable: Listenable.merge([store, cloud]),
      builder: (context, _) => cloud.switchPending != null
          ? Scaffold(
              body: SafeArea(
                child: AccountSwitchPrompt(
                  pending: cloud.switchPending!,
                  email: cloud.user?.email,
                  onKeep: cloud.cancelSwitch,
                  onSwitch: cloud.acceptSwitch,
                ),
              ),
            )
          : store.me == null
          ? _Welcome(store: store)
          : _Shell(store: store, cloud: cloud),
    ),
  );
}

/// Premier lancement : on demande le prénom de l'utilisateur.
class _Welcome extends StatefulWidget {
  const _Welcome({required this.store});

  final AppStore store;

  @override
  State<_Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<_Welcome> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    final store = widget.store;
    // Si des joueurs existent déjà sans « moi », on ne crée pas de doublon.
    final existing = store.players.where((p) => p.name == name).firstOrNull;
    existing == null ? store.addPlayer(name) : store.setMe(existing);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PADELSCORE',
              style: TextStyle(
                fontSize: 13,
                letterSpacing: 2,
                fontWeight: FontWeight.w600,
                color: kAccent,
              ),
            ),
            const SizedBox(height: 8),
            const Num('Comment tu t\'appelles ?', size: 34),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Ton prénom'),
              onSubmitted: (_) => _start(),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _start, child: const Text('Commencer')),
          ],
        ),
      ),
    ),
  );
}

class _Shell extends StatefulWidget {
  const _Shell({required this.store, required this.cloud});

  final AppStore store;
  final Cloud cloud;

  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return Scaffold(
      body: switch (_tab) {
        0 => HomeScreen(
          store: store,
          cloud: widget.cloud,
          onSeeAll: () => setState(() => _tab = 1),
        ),
        1 => SessionsScreen(store: store, cloud: widget.cloud),
        2 => StatsScreen(store: store),
        _ => RankingScreen(store: store, cloud: widget.cloud),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Accueil',
          ),
          NavigationDestination(
            icon: Icon(Icons.format_list_bulleted),
            label: 'Sessions',
          ),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Stats'),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            label: 'Classement',
          ),
        ],
      ),
    );
  }
}
