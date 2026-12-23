import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morph_route/morph_route.dart';

import 'theme.dart';
import 'tuning.dart';

/// Keeps content readable on wide screens.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}

/// A screen that shrinks and rounds off while a morph route opens above it.
class RecedingScreen extends StatelessWidget {
  const RecedingScreen({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tuning = TuningScope.of(context);
    return Scaffold(
      backgroundColor: p.backdrop,
      body: MorphRecede(
        scaleFloor: tuning.recedeScale,
        peakCornerRadius: tuning.cornerRadius,
        child: Material(color: p.ground, child: child),
      ),
    );
  }
}

/// The content of an opened page: a close button, a title and scrolling content.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.title, required this.onClose, required this.children});

  final String title;
  final VoidCallback onClose;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          MaxWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(tooltip: 'Close', onPressed: onClose, icon: const Icon(Icons.close)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.paddingOf(context).bottom),
              child: MaxWidth(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A page's primary button, pinned above the bottom safe area. Used as a
/// `Scaffold.bottomNavigationBar`, so snack bars sit above it.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    );
  }
}

/// A large, tight figure that shrinks instead of wrapping.
class BigAmount extends StatelessWidget {
  const BigAmount(this.text, {super.key, this.size = 48});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        maxLines: 1,
        style: TextStyle(
          fontSize: size,
          height: 1.1,
          fontWeight: FontWeight.w700,
          letterSpacing: -size * 0.045,
          color: Palette.of(context).ink,
          fontFeatures: tabularFigures,
        ),
      ),
    );
  }
}

class Label extends StatelessWidget {
  const Label(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: TextStyle(fontSize: 14, color: Palette.of(context).muted));
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 32, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
    );
  }
}

class CardBox extends StatelessWidget {
  const CardBox({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(color: p.card, shape: p.cardShape(24)),
      child: Padding(padding: padding, child: child),
    );
  }
}

/// A label and its value, stacking when they do not fit on one line.
class Field extends StatelessWidget {
  const Field(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 16,
          runSpacing: 4,
          children: [
            Label(label),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
            ),
          ],
        ),
      ),
    );
  }
}

/// Avatar, two lines and an optional figure on the right.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.tag,
    this.chevron = false,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final String? trailing;
  final String? tag;

  /// Marks a row that opens something.
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.avatar, shape: BoxShape.circle),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: FittedBox(child: leading),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            // The figure moves to its own line when there is no room beside the text.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Label(subtitle),
                    if (tag case final tag?) ...[
                      const SizedBox(height: 8),
                      DecoratedBox(
                        decoration: ShapeDecoration(
                          shape: StadiumBorder(side: BorderSide(color: p.hairline)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          child: Text(tag, style: TextStyle(fontSize: 12, color: p.accentText)),
                        ),
                      ),
                    ],
                  ],
                ),
                if (trailing case final trailing?)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      trailing,
                      maxLines: 1,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, fontFeatures: tabularFigures),
                    ),
                  ),
              ],
            ),
          ),
          if (chevron) ...[const SizedBox(width: 12), Icon(Icons.chevron_right, size: 20, color: p.muted)],
        ],
      ),
    );
  }
}

/// Press tint, a light haptic and keyboard activation, for openers that are not
/// a [MorphTile].
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _highlighted = false;

  void _activate() {
    HapticFeedback.lightImpact();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final pressed = Palette.of(context).pressed;
    return FocusableActionDetector(
      mouseCursor: SystemMouseCursors.click,
      onShowFocusHighlight: (value) => setState(() => _highlighted = value),
      actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _activate())},
      child: Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _down = true),
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          onTap: _activate,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            color: _down || _highlighted ? pressed : pressed.withValues(alpha: 0),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}
