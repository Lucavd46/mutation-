import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'core/session.dart';
import 'core/theme.dart';
import 'features/auth/auth_screens.dart';
import 'features/auth/welcome_screen.dart';
import 'features/builder/builder_screen.dart';
import 'features/feed/feed_screen.dart';
import 'features/lineage/lineage_screen.dart';
import 'features/profile/profile_screen.dart';

/// Messager global : les SnackBar sont retirées à chaque changement d'écran. Elles portent un Hero
/// (tag = contenu) ; visibles sur deux routes pendant une transition, elles déclenchaient une assertion.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

class _SnackCleaner extends NavigatorObserver {
  void _clear() => messengerKey.currentState?.removeCurrentSnackBar();
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _clear();
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // la SnackBar affichée juste avant un push (« Tenue publiée ») reste visible sur le nouvel écran
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  ref.listen(sessionProvider, (_, _) => refresh.value++);
  return GoRouter(
    refreshListenable: refresh,
    observers: [_SnackCleaner()],
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      if (session.isLoading) return state.matchedLocation == '/splash' ? null : '/splash';
      final loggedIn = session.value != null;
      final loc = state.matchedLocation;
      const authPages = {'/welcome', '/login', '/register'};
      // D-022 : le fil et l'arbre sont ouverts aux invités ; le compte n'est demandé qu'au moment de créer ou muter.
      if (loc == '/splash') return loggedIn ? '/' : '/welcome';
      if (!loggedIn && loc.startsWith('/mutate/')) return '/register';
      if (loggedIn && authPages.contains(loc)) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const Scaffold(body: Center(child: Text('MUTATION', style: MuText.d1)))),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/', builder: (_, _) => const HomeShell()),
      GoRoute(path: '/mutate/:id', builder: (_, s) => BuilderScreen(parentId: s.pathParameters['id'])),
      GoRoute(path: '/lineage/:id', builder: (_, s) => LineageScreen(outfitId: s.pathParameters['id']!)),
    ],
  );
});

class MutationApp extends ConsumerWidget {
  const MutationApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
        title: 'MUTATION',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        scaffoldMessengerKey: messengerKey,
        routerConfig: ref.watch(routerProvider),
      );
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});
  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [const FeedScreen(), const BuilderScreen(), const ProfileScreen()];
    return Scaffold(
      body: SafeArea(bottom: false, child: IndexedStack(index: _tab, children: pages)),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: MuColors.bg, border: Border(top: BorderSide(color: MuColors.line))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(children: [
              for (final (i, (label, icon)) in [('FIL', Icons.view_day_outlined), ('CRÉER', Icons.add_box_outlined), ('PROFIL', Icons.person_outline)].indexed)
                Expanded(
                  child: InkWell(
                    key: Key('nav.$i'),
                    onTap: () {
                      if (i > 0 && ref.read(sessionProvider).value == null) {
                        context.push('/register'); // invité : inscription différée (D-022)
                        return;
                      }
                      setState(() => _tab = i);
                      if (i == 2) ref.invalidate(myOutfitsProvider);
                    },
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(icon, color: _tab == i ? MuColors.acc : MuColors.tx3),
                      const SizedBox(height: 2),
                      Text(label, style: MuText.monoSm.copyWith(color: _tab == i ? MuColors.tx : MuColors.tx3)),
                    ]),
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
