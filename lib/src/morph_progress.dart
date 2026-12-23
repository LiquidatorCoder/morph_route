// Internal (not exported). The progress of every live morph route.

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// The one registry shared by the morph routes and `MorphRecede`.
final MorphProgress morphProgress = MorphProgress();

/// Notifies whenever a morph route is added, removed or moves.
class MorphProgress extends ChangeNotifier {
  /// Backs `OpenContainer.activeProgress`: the max over the live routes.
  final ValueNotifier<double> active = ValueNotifier<double>(0.0);

  // Routes compare by identity.
  final Map<Object, double> _values = <Object, double>{};

  /// The routes that are live now.
  Iterable<Object> get live => _values.keys;

  /// Whether no morph route is live.
  bool get isEmpty => _values.isEmpty;

  /// The max progress over the live routes not in [ignored], or 0.
  double maxExcept(Set<Object> ignored) {
    var result = 0.0;
    _values.forEach((Object route, double value) {
      if (value > result && !ignored.contains(route)) result = value;
    });
    return result;
  }

  /// Adds [route] or moves it to [value].
  void publish(Object route, double value) {
    _values[route] = value;
    _announce(defer: SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks);
  }

  /// Forgets [route]. Always announced after the frame: routes are disposed
  /// while the widget tree may be locked.
  void remove(Object route) {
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
    active.value = maxExcept(const <Object>{});
    notifyListeners();
  }
}
