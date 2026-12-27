import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'core/models.dart';
import 'core/next_route.dart';
import 'core/session.dart';
import 'core/theme.dart';
import 'features/auth/account_screens.dart';
import 'features/auth/auth_screens.dart';
import 'features/auth/confirm_screen.dart';
import 'features/auth/offline_screen.dart';
import 'features/auth/welcome_screen.dart';
import 'features/builder/builder_screen.dart';
import 'features/builder/first_try_screen.dart';
import 'features/demo/sneaker_screen.dart';
import 'features/drop/drop_screen.dart';
import 'features/feed/feed_screen.dart';
import 'features/feed/relays_screen.dart';
import 'features/guess/guess_screen.dart';
import 'features/lineage/lineage_screen.dart';
import 'features/piece/piece_poster.dart';
import 'features/piece/piece_replay.dart';
import 'features/piece/piece_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/progression/progress_screen.dart';
import 'features/social/collections_screen.dart';
import 'features/social/social_screens.dart';
import 'features/wardrobe/wardrobe_screen.dart';
import 'widgets/ui.dart';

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
  final router = GoRouter(
    refreshListenable: refresh,
    observers: [_SnackCleaner()],
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      if (session.isLoading) return state.matchedLocation == '/splash' ? null : '/splash';
      final loc = state.matchedLocation;
      if (session.hasError) return loc == '/offline' ? null : '/offline'; // serveur injoignable, pas déconnecté
      final loggedIn = session.value != null;
      const authPages = {'/welcome', '/login', '/register', '/confirm', '/forgot'};
      // D-022 : le fil et l'arbre sont ouverts aux invités ; le compte n'est demandé qu'au moment de créer ou muter.
      if (loc == '/splash' || loc == '/offline') return loggedIn ? '/' : '/welcome';
      if (!loggedIn && (loc.startsWith('/mutate/') || loc == '/saves' || loc == '/wardrobe' || loc == '/progress' || loc.startsWith('/collections') || loc == '/blocked')) {
        return authRoute('/register', state.uri.toString());
      }
      if (!loggedIn && loc == '/account/delete') return '/welcome';
      if (loggedIn && authPages.contains(loc)) return '/';
      // Écran rouvert sans l'inscription en mémoire (app relancée) : on repart du formulaire.
      if (loc == '/confirm' && state.extra is! PendingSignup) return authRoute('/register', state.uri.queryParameters['next']);
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => Scaffold(body: Center(child: MuMark(height: 72)))),
      GoRoute(path: '/welcome', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/offline', builder: (_, _) => const OfflineScreen()),
      GoRoute(path: '/login', builder: (_, s) => LoginScreen(next: s.uri.queryParameters['next'])),
      GoRoute(path: '/register', builder: (_, s) => RegisterScreen(next: s.uri.queryParameters['next'])),
      GoRoute(path: '/confirm', builder: (_, s) => ConfirmEmailScreen(signup: s.extra! as PendingSignup, next: s.uri.queryParameters['next'])),
      GoRoute(path: '/forgot', builder: (_, s) => ForgotPasswordScreen(next: s.uri.queryParameters['next'], email: s.extra is String ? s.extra! as String : '')),
      GoRoute(path: '/account/delete', builder: (_, _) => const DeleteAccountScreen()),
      // Un état d'accueil par compte : fil, studio, alertes et profil repartent de zéro quand le compte change.
      GoRoute(path: '/', builder: (_, _) => Consumer(builder: (_, ref, _) => HomeShell(key: ValueKey(ref.watch(accountIdProvider))))),
      GoRoute(path: '/demo/sneaker', builder: (_, _) => const SneakerDemoScreen()),
      GoRoute(path: '/drop', builder: (_, _) => const DropScreen()),
      GoRoute(path: '/drop/entries', builder: (_, _) => Scaffold(
        appBar: AppBar(title: Text('Participations', style: MuText.h2)),
        body: const SafeArea(child: FeedScreen(dailyDrop: true)),
      )),
      GoRoute(path: '/progress', builder: (_, _) => const ProgressScreen()),
      GoRoute(path: '/mutate/:id', builder: (_, s) => BuilderScreen(
        parentId: s.pathParameters['id'],
        dailyDropId: s.uri.queryParameters['dailyDropId'],
        imposedId: s.uri.queryParameters['imposedId'],
        draftId: s.uri.queryParameters['draftId'],
        keepId: s.uri.queryParameters['keep'],
        guided: s.uri.queryParameters['guided'] == '1',
        ideas: s.uri.queryParameters['ideas'] == '1',
      )),
      GoRoute(path: '/try/:id', builder: (_, s) => FirstTryScreen(outfitId: s.pathParameters['id']!)),
      GoRoute(path: '/relays', builder: (_, _) => const RelaysScreen()),
      GoRoute(path: '/piece/:id', builder: (_, s) => PieceScreen(pieceId: s.pathParameters['id']!, through: s.uri.queryParameters['through'])),
      GoRoute(path: '/piece/:id/replay', builder: (_, s) => PieceReplayScreen(
        pieceId: s.pathParameters['id']!,
        through: s.uri.queryParameters['through'],
        maxGeneration: int.tryParse(s.uri.queryParameters['max'] ?? ''),
      )),
      GoRoute(path: '/piece/:id/poster', builder: (_, s) => PiecePosterScreen(pieceId: s.pathParameters['id']!, through: s.uri.queryParameters['through'])),
      GoRoute(path: '/guess', builder: (_, s) => GuessScreen(first: s.extra is AncestorQuestion ? s.extra! as AncestorQuestion : null)),
      GoRoute(path: '/lineage/:id', builder: (_, s) => LineageScreen(outfitId: s.pathParameters['id']!)),
      GoRoute(path: '/user/:id', builder: (_, s) => UserProfileScreen(userId: s.pathParameters['id']!)),
      GoRoute(path: '/saves', builder: (_, _) => const SavesScreen()),
      GoRoute(path: '/wardrobe', builder: (_, _) => const WardrobeScreen()),
      GoRoute(path: '/collections', builder: (_, _) => const CollectionsScreen()),
      GoRoute(path: '/collections/:id', builder: (_, s) => CollectionScreen(id: s.pathParameters['id']!)),
      GoRoute(path: '/blocked', builder: (_, _) => const BlockedScreen()),
    ],
  );
  // Session refusée par le serveur : on quitte tous les écrans de l'ancien compte.
  ref.listen(sessionExpiredProvider, (_, expired) { if (expired) router.go('/welcome'); });
  return router;
});

class MutationApp extends ConsumerWidget {
  const MutationApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MuThemeScope(builder: (_, theme) => MaterialApp.router(
        title: 'MUTATION',
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (_, child) => AnnotatedRegion<SystemUiOverlayStyle>(value: systemBars(MuColors.palette), child: child!),
        scaffoldMessengerKey: messengerKey,
        routerConfig: ref.watch(routerProvider),
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ));
}

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});
  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // B-022 : après une publication, le fil se recharge (hook posé ici : la session ne peut pas lire
    // unreadProvider, qui dépend d'elle → dépendance circulaire Riverpod).
    ref.read(apiProvider).onPublished = () {
      ref.read(feedVersionProvider.notifier).bump();
      ref.read(unreadProvider.notifier).refresh();
    };
    // Notifications internes (pas de push au sprint 3) : relecture du compteur toutes les 45 s et au retour dans l'app.
    _poll = Timer.periodic(const Duration(seconds: 45), (_) => ref.read(unreadProvider.notifier).refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.read(unreadProvider.notifier).refresh();
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [FeedScreen(active: _tab == 0), const BuilderScreen(), ProfileScreen(onCreate: () => setState(() => _tab = 1)), NotificationsScreen(onFeed: () => setState(() => _tab = 0))];
    final unread = ref.watch(unreadProvider);
    // Retour Android : on revient d'abord au fil, puis on quitte l'application.
    return PopScope(canPop: _tab == 0, onPopInvokedWithResult: (didPop, _) { if (!didPop) setState(() => _tab = 0); }, child: Scaffold(
      body: SafeArea(bottom: false, child: IndexedStack(index: _tab, children: pages)),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(color: MuColors.bg, border: Border(top: BorderSide(color: MuColors.line))),
        child: SafeArea(
          top: false,
          child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: SizedBox(
            height: 60,
            child: Row(children: [
              // Ordre visuel : Accueil, Créer, Alertes, Profil (clés nav.<index de page> stables pour les tests).
              for (final (i, label, icon) in [(0, 'Accueil', MuIcons.home), (1, 'Créer', MuIcons.create), (3, 'Alertes', MuIcons.alerts), (2, 'Profil', MuIcons.person)])
                Expanded(
                  child: Semantics(button: true, selected: _tab == i, child: InkWell(
                    key: Key('nav.$i'),
                    onTap: () {
                      if (i > 0 && ref.read(sessionProvider).value == null) {
                        context.push('/register'); // invité : inscription différée (D-022)
                        return;
                      }
                      setState(() => _tab = i);
                      if (i == 2) { ref.invalidate(myOutfitsProvider); ref.invalidate(myProfileProvider); }
                      if (i == 3) ref.read(unreadProvider.notifier).refresh();
                    },
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Semantics(
                        label: i == 3 && unread > 0 ? '$unread non lues' : null,
                        child: Badge(
                          key: Key('nav.badge.$i'),
                          isLabelVisible: i == 3 && unread > 0,
                          backgroundColor: MuColors.ink,
                          textColor: MuColors.onInk,
                          label: Text(unread > 99 ? '99+' : '$unread'),
                          child: Icon(icon, color: _tab == i ? MuColors.ink : MuColors.tx3),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(label, style: MuText.caption.copyWith(fontWeight: _tab == i ? FontWeight.w600 : FontWeight.w500, color: _tab == i ? MuColors.tx : MuColors.tx3)),
                    ]),
                  )),
                ),
            ]),
          )),
        ),
      ),
    ));
  }
}
