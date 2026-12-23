import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morph_route/morph_route.dart';

import 'data.dart';
import 'pages/borrow.dart';
import 'pages/receive.dart';
import 'pages/send.dart';
import 'pages/swap.dart';
import 'theme.dart';
import 'tuning.dart';
import 'widgets.dart';

const _tileHeight = 112.0;
const _tileRadius = 24.0;

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _tuningShown = false;

  @override
  Widget build(BuildContext context) {
    return RecedingScreen(
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Expanded(
              child: SafeArea(
                bottom: false,
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.paddingOf(context).bottom),
                  child: MaxWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Header(onTune: () => setState(() => _tuningShown = !_tuningShown)),
                        const SizedBox(height: 16),
                        const _Balance(),
                        const SizedBox(height: 24),
                        const _Actions(),
                        const SectionTitle('Activity'),
                        for (final activity in activities) ...[
                          _ActivityRow(activity: activity),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_tuningShown)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.5),
                child: TuningPanel(onHide: () => setState(() => _tuningShown = false)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onTune});

  final VoidCallback onTune;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('morph_route', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
        ),
        IconButton(tooltip: 'Tuning', onPressed: onTune, icon: const Icon(Icons.tune)),
      ],
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Label('Total balance'),
        const SizedBox(height: 4),
        const BigAmount(r'$12,480.56', size: 56),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: const ShapeDecoration(color: Palette.lime, shape: StadiumBorder()),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              r'+$214.30 this week',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Palette.onLime,
                fontFeatures: tabularFigures,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The four actions: one row when there is room, otherwise two by two.
class _Actions extends StatelessWidget {
  const _Actions();

  @override
  Widget build(BuildContext context) {
    const tiles = <Widget>[_SendTile(), _ReceiveTile(), _SwapTile(), _BorrowTile()];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 480 ? 4 : 2;
        final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final tile in tiles) SizedBox(width: width, height: _tileHeight, child: tile)],
        );
      },
    );
  }
}

class _TileLabel extends StatelessWidget {
  const _TileLabel({required this.icon, required this.label, required this.iconColor, this.color});

  final IconData icon;
  final String label;
  final Color iconColor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Align(
        alignment: Alignment.bottomLeft,
        // Large accessibility text sizes scale the label down instead of overflowing the tile.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.bottomLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 28, color: iconColor),
              const SizedBox(height: 16),
              Text(
                label,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color ?? Palette.of(context).ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The signature look: fade, backdrop blur, accent scrim and 3D tilt.
class _SendTile extends StatelessWidget {
  const _SendTile();

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tuning = TuningScope.of(context);
    return MorphTile(
      key: const ValueKey('tile-send'),
      transitionDuration: tuning.openDuration,
      reverseTransitionDuration: tuning.closeDuration,
      closedColor: p.card,
      openColor: p.ground,
      openShadows: p.openShadows,
      scrimColor: p.scrim,
      closedShape: p.cardShape(_tileRadius),
      openBlurSigma: tuning.blur,
      peakTiltY: tuning.tilt,
      peakTiltX: tuning.tilt / 3,
      peakCornerRadius: tuning.cornerRadius,
      pressedOverlayColor: p.pressed,
      onTap: HapticFeedback.lightImpact,
      closedBuilder: (context) => _TileLabel(icon: Icons.north_east, label: 'Send', iconColor: p.accentText),
      openBuilder: (context, close) => SendPage(onClose: close),
    );
  }
}

/// `fadeThrough` from a coloured tile.
class _ReceiveTile extends StatelessWidget {
  const _ReceiveTile();

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tuning = TuningScope.of(context);
    return MorphTile(
      key: const ValueKey('tile-receive'),
      transitionDuration: tuning.openDuration,
      reverseTransitionDuration: tuning.closeDuration,
      transitionType: ContainerTransitionType.fadeThrough,
      closedColor: Palette.accent,
      middleColor: p.ground,
      openColor: p.ground,
      openShadows: p.openShadows,
      scrimColor: p.scrim,
      closedShape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(_tileRadius))),
      openBlurSigma: tuning.blur,
      peakTiltY: tuning.tilt,
      peakCornerRadius: tuning.cornerRadius,
      pressedOverlayColor: Colors.black.withValues(alpha: 0.14),
      onTap: HapticFeedback.lightImpact,
      closedBuilder: (context) =>
          const _TileLabel(icon: Icons.south_west, label: 'Receive', iconColor: Colors.white, color: Colors.white),
      openBuilder: (context, close) => ReceivePage(onClose: close),
    );
  }
}

/// [OpenContainer] used directly: the route returns a value to `onClosed`.
class _SwapTile extends StatelessWidget {
  const _SwapTile();

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tuning = TuningScope.of(context);
    return OpenContainer<String>(
      key: const ValueKey('tile-swap'),
      tappable: false,
      useRootNavigator: true,
      transitionDuration: tuning.openDuration,
      reverseTransitionDuration: tuning.closeDuration,
      closedColor: p.card,
      openColor: p.ground,
      openShadows: p.openShadows,
      scrimColor: p.scrim,
      closedShape: p.cardShape(_tileRadius),
      openBlurSigma: tuning.blur,
      peakTiltY: tuning.tilt,
      peakCornerRadius: tuning.cornerRadius,
      onClosed: (result) {
        if (result == null || !context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Swap $result')));
      },
      closedBuilder: (context, open) => Pressable(
        onTap: open,
        child: SizedBox.expand(
          child: _TileLabel(icon: Icons.swap_horiz, label: 'Swap', iconColor: p.accentText),
        ),
      ),
      openBuilder: (context, close) => SwapPage(
        onClose: close,
        onConfirm: () => close(returnValue: 'confirmed'),
      ),
    );
  }
}

/// A morph route that pushes a regular page on top of itself.
class _BorrowTile extends StatelessWidget {
  const _BorrowTile();

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tuning = TuningScope.of(context);
    return MorphTile(
      key: const ValueKey('tile-borrow'),
      transitionDuration: tuning.openDuration,
      reverseTransitionDuration: tuning.closeDuration,
      closedColor: p.card,
      openColor: p.ground,
      openShadows: p.openShadows,
      scrimColor: p.scrim,
      closedShape: p.cardShape(_tileRadius),
      openBlurSigma: tuning.blur,
      peakTiltY: tuning.tilt,
      peakCornerRadius: tuning.cornerRadius,
      pressedOverlayColor: p.pressed,
      onTap: HapticFeedback.lightImpact,
      closedBuilder: (context) =>
          _TileLabel(icon: Icons.account_balance_outlined, label: 'Borrow', iconColor: p.accentText),
      openBuilder: (context, close) => BorrowPage(onClose: close),
    );
  }
}

/// A row the matching `MorphPage` grows out of.
class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.activity});

  final Activity activity;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final shape = p.cardShape();
    // The card stays in the list; only its content flies, so the page never
    // grows out of a card inside a card.
    return Material(
      key: ValueKey('activity-${activity.id}'),
      color: p.card,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: MorphSource(
        tag: activityTag(activity.id),
        closedColor: p.card,
        closedShape: shape,
        child: Pressable(
          onTap: () => context.go('/activity/${activity.id}'),
          child: ListRow(
            leading: Text(activity.title[0], style: const TextStyle(fontWeight: FontWeight.w700)),
            title: activity.title,
            subtitle: activity.detail,
            trailing: money(activity.cents, signed: true),
            tag: activity.slides ? 'Slide back' : null,
          ),
        ),
      ),
    );
  }
}
