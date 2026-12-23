// Internal (not exported). The progress of every live morph route.

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart' show Route;

/// The one registry shared by the morph routes and `MorphRecede`.
final MorphProgress morphProgress = MorphProgress();

/// Notifies whenever a morph route is added, removed or moves.
class MorphProgress extends ChangeNotifier {
  /// Backs `OpenContainer.activeProgress`: the max over the live routes.
  final ValueNotifier<double> active = ValueNotifier<double>(0.0);

  // Routes compare by identity.
  final Map<Route<Object?>, double> _values = <Route<Object?>, double>{};

  /// The routes that are live now.
  Iterable<Route<Object?>> get live => _values.keys;

  /// Whether [route] is live.
  bool contains(Route<Object?> route) => _values.containsKey(route);

  /// Whether no morph route is live.
  bool get isEmpty => _values.isEmpty;

  /// The max progress over the live routes that [follows] accepts, or 0.
  double maxWhere(bool Function(Route<Object?> route) follows) {
    var result = 0.0;
    _values.forEach((Route<Object?> route, double value) {
      if (value > result && follows(route)) result = value;
    });
    return result;
  }

  /// Adds [route] or moves it to [value].
  void publish(Route<Object?> route, double value) {
    _values[route] = value;
    _announce(defer: SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks);
  }

  /// Forgets [route]. Always announced after the frame: routes are disposed
  /// while the widget tree may be locked.
  void remove(Route<Object?> route) {
    if (_values.remove(route) != null) _announce(defer: true);
  }

  // Listeners call setState, which throws during build, layout or finalizeTree.
  void _announce({required bool defer}) {
    if (!defer) {
      _apply();
      return;
    }
    SchedulerBinding.instance
      ..addPostFrameCallback((_) => _apply())
      ..ensureVisualUpdate();
  }

  void _apply() {
    active.value = maxWhere((_) => true);
    notifyListeners();
  }
}
