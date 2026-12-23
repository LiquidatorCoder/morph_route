import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morph_route/morph_route.dart';

import 'data.dart';
import 'home.dart';
import 'pages/activity.dart';
import 'theme.dart';
import 'tuning.dart';

/// A small fictional wallet that shows what `morph_route` can do.
class WalletApp extends StatefulWidget {
  const WalletApp({super.key});

  @override
  State<WalletApp> createState() => _WalletAppState();
}

class _WalletAppState extends State<WalletApp> {
  final Tuning _tuning = Tuning();

  late final GoRouter _router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const HomePage(),
        routes: [GoRoute(path: 'activity/:id', pageBuilder: _activityPage)],
      ),
    ],
    errorBuilder: (context, state) => const NotFoundPage(),
  );

  // Grows out of the activity row with the same tag. With no such row on screen
  // (a deep link, an unknown id) it opens with the platform transition.
  Page<void> _activityPage(BuildContext context, GoRouterState state) {
    final id = state.pathParameters['id']!;
    final activity = activityById(id);
    return MorphPage<void>(
      key: state.pageKey,
      tag: activityTag(id),
      openColor: Palette.of(context).ground,
      openShadows: Palette.of(context).openShadows,
      scrimColor: Palette.of(context).scrim,
      transitionDuration: _tuning.openDuration,
      reverseTransitionDuration: _tuning.closeDuration,
      openBlurSigma: _tuning.blur,
      peakTiltY: _tuning.tilt,
      peakCornerRadius: _tuning.cornerRadius,
      swipeBack: activity?.slides ?? false ? MorphSwipeBack.slide : MorphSwipeBack.morph,
      child: activity == null ? const NotFoundPage() : ActivityPage(activity: activity),
    );
  }

  @override
  void dispose() {
    _router.dispose();
    _tuning.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TuningScope(
      tuning: _tuning,
      child: MaterialApp.router(
        title: 'morph_route example',
        debugShowCheckedModeBanner: false,
        theme: walletTheme(Brightness.light),
        darkTheme: walletTheme(Brightness.dark),
        routerConfig: _router,
        // Most screens have no app bar, so the status bar follows the theme here.
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: Theme.of(context).brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: child!,
        ),
      ),
    );
  }
}
