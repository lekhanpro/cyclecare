import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_transitions.dart';
import 'domain/together_card.dart';
import 'presentation/cards_screen.dart';
import 'presentation/deck_screen.dart';
import 'presentation/guess_screen.dart';
import 'presentation/hands_screen.dart';
import 'presentation/kept_screen.dart';
import 'presentation/listen_screen.dart';
import 'presentation/plans_screen.dart';
import 'presentation/time_for_two_screen.dart';
import 'presentation/together_paths.dart';
import 'presentation/together_section.dart';
import 'presentation/tonight_screen.dart';
import 'presentation/warmth_screen.dart';

export 'presentation/together_paths.dart';

GoRoute _page(String path, Widget Function(GoRouterState state) build) =>
    GoRoute(
      path: path,
      pageBuilder: (_, state) =>
          pushPage(child: TogetherGate(child: build(state))),
    );

/// Routes of Together, spread into the app's routes in
/// `core/router/app_router.dart`. The other person's name may be passed to
/// `/together` as `extra`, never in the address.
final List<RouteBase> togetherRoutes = [
  _page(
    TogetherPaths.home,
    (state) => TogetherScreen(
      name: state.extra is String ? state.extra! as String : '',
    ),
  ),
  _page(TogetherPaths.time, (_) => const TimeForTwoScreen()),
  _page(TogetherPaths.cards, (_) => const CardsScreen()),
  _page(
    '${TogetherPaths.cards}/:deck',
    (state) => switch (CardDeck.byId(state.pathParameters['deck'])) {
      final deck? => DeckScreen(deck: deck),
      null => const CardsScreen(),
    },
  ),
  _page(TogetherPaths.guess, (_) => const GuessScreen()),
  _page(TogetherPaths.tonight, (_) => const TonightScreen()),
  _page(TogetherPaths.plans, (_) => const PlansScreen()),
  _page(TogetherPaths.hands, (_) => const HandsScreen()),
  _page(TogetherPaths.warmth, (_) => const WarmthScreen()),
  _page(TogetherPaths.listen, (_) => const ListenScreen()),
  _page(TogetherPaths.kept, (_) => const KeptScreen()),
];
