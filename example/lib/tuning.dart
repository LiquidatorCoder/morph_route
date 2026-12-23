import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The morph values the tuning panel changes. Routes read them when they open.
class Tuning extends ChangeNotifier {
  double _openMs = 460;
  double _blur = 14;
  double _tilt = 0.07;
  double _cornerRadius = 36;
  double _recedeScale = 0.94;

  Duration get openDuration => Duration(milliseconds: _openMs.round());

  /// Closing runs faster than opening.
  Duration get closeDuration => Duration(milliseconds: (_openMs * 0.74).round());
  double get openMs => _openMs;
  double get blur => _blur;
  double get tilt => _tilt;
  double get cornerRadius => _cornerRadius;
  double get recedeScale => _recedeScale;

  set openMs(double value) => _set(() => _openMs = value);
  set blur(double value) => _set(() => _blur = value);
  set tilt(double value) => _set(() => _tilt = value);
  set cornerRadius(double value) => _set(() => _cornerRadius = value);
  set recedeScale(double value) => _set(() => _recedeScale = value);

  void reset() => _set(() {
    _openMs = 460;
    _blur = 14;
    _tilt = 0.07;
    _cornerRadius = 36;
    _recedeScale = 0.94;
  });

  void _set(VoidCallback change) {
    change();
    notifyListeners();
  }
}

class TuningScope extends InheritedNotifier<Tuning> {
  const TuningScope({super.key, required Tuning tuning, required super.child}) : super(notifier: tuning);

  static Tuning of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<TuningScope>()!.notifier!;
}

/// Sits under the home content without covering it, so a new value is one tap
/// on a tile away.
class TuningPanel extends StatefulWidget {
  const TuningPanel({super.key, required this.onHide});

  final VoidCallback onHide;

  @override
  State<TuningPanel> createState() => _TuningPanelState();
}

class _TuningPanelState extends State<TuningPanel> {
  static const _slow = 5.0;

  void _setSlowMotion(bool on) => setState(() => timeDilation = on ? _slow : 1.0);

  @override
  void dispose() {
    timeDilation = 1.0;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tuning = TuningScope.of(context);
    return Material(
      color: p.card,
      shape: Border(top: BorderSide(color: p.hairline)),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The header stays put while the settings scroll.
            _column(
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tuning',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Reset values',
                      onPressed: () {
                        tuning.reset();
                        _setSlowMotion(false);
                      },
                      icon: const Icon(Icons.restart_alt),
                    ),
                    IconButton(tooltip: 'Hide tuning', onPressed: widget.onHide, icon: const Icon(Icons.close)),
                  ],
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: _column(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Setting(
                        id: 'duration',
                        label: 'Open duration',
                        text: '${tuning.openMs.round()} ms',
                        value: tuning.openMs,
                        min: 200,
                        max: 900,
                        onChanged: (v) => tuning.openMs = v,
                      ),
                      _Setting(
                        id: 'blur',
                        label: 'Blur',
                        text: tuning.blur.toStringAsFixed(0),
                        value: tuning.blur,
                        min: 0,
                        max: 24,
                        onChanged: (v) => tuning.blur = v,
                      ),
                      _Setting(
                        id: 'tilt',
                        label: 'Tilt',
                        text: '${tuning.tilt.toStringAsFixed(2)} rad',
                        value: tuning.tilt,
                        min: 0,
                        max: 0.15,
                        onChanged: (v) => tuning.tilt = v,
                      ),
                      _Setting(
                        id: 'radius',
                        label: 'Peak corner radius',
                        text: tuning.cornerRadius.toStringAsFixed(0),
                        value: tuning.cornerRadius,
                        min: 0,
                        max: 60,
                        onChanged: (v) => tuning.cornerRadius = v,
                      ),
                      _Setting(
                        id: 'recede',
                        label: 'Recede scale',
                        text: tuning.recedeScale.toStringAsFixed(2),
                        value: tuning.recedeScale,
                        min: 0.85,
                        max: 1,
                        onChanged: (v) => tuning.recedeScale = v,
                      ),
                      SwitchListTile(
                        key: const ValueKey('tune-slow'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Slow motion'),
                        value: timeDilation != 1.0,
                        onChanged: _setSlowMotion,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _column(Widget child) => Center(
    heightFactor: 1,
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: child),
  );
}

class _Setting extends StatelessWidget {
  const _Setting({
    required this.id,
    required this.label,
    required this.text,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String id;
  final String label;
  final String text;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: Palette.of(context).muted, fontFeatures: tabularFigures);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(label),
              Text(text, key: ValueKey('tune-$id-value'), style: muted),
            ],
          ),
        ),
        Slider(
          key: ValueKey('tune-$id'),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          semanticFormatterCallback: (_) => '$label $text',
          value: value,
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
