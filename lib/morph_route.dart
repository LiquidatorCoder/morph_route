/// `morph_route` — iOS 26-inspired container morph for Flutter.
///
/// Single import surface for the package:
///
/// ```dart
/// import 'package:morph_route/morph_route.dart';
/// ```
///
/// ## What's in here
///
/// - [OpenContainer] — the morph route. Use directly when you need finer
///   control than [MorphTile] gives. Exposes [OpenContainer.activeProgress]
///   for cross-tree reactions to the morph (used internally by [MorphRecede]).
/// - [MorphTile] — a pressable tile that morphs into a route. Wraps
///   [OpenContainer] with idiomatic press feedback (scale + tint overlay).
///   95% of callers want this.
/// - [MorphRecede] — wraps a scaffold body so it scales down as a morph route
///   opens. Pair with [MorphTile] / [OpenContainer] for the iOS app-open feel.
/// - [MorphPage] and [MorphSource] — the same morph for `Page`-based routers
///   such as go_router. A [MorphSource] marks the widget a [MorphPage] with the
///   same tag grows out of; with no matching source the page opens with the
///   platform transition.
/// - [MorphSwipeBack] — what the back gesture does. Every morph route closes
///   interactively: an edge swipe on iOS and macOS, predictive back on Android.
/// - [ContainerTransitionType] — `fade` vs `fadeThrough` for the cross-fade.
/// - Builder typedefs — [OpenContainerBuilder], [CloseContainerBuilder],
///   [CloseContainerActionCallback], [ClosedCallback].
///
/// ## Architecture notes
///
/// - Several morph routes can be open at once. Each publishes its own progress;
///   [OpenContainer.activeProgress] is the max over them, and each
///   [MorphRecede] follows only the routes opened after it was built.
///
/// - The published progress is *raw* (linear, uncurved). Consumers apply their
///   own curve. This keeps the recede decoupled from the morph's own curve so
///   they can settle differently.
library;

export 'src/morph_recede.dart';
export 'src/morph_tile.dart';
export 'src/open_container.dart';
