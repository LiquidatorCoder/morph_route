import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:morph_route/morph_route.dart';

import '../data.dart';
import '../theme.dart';
import '../tuning.dart';
import '../widgets.dart';

/// Pick an amount, then a person. Each person is a morph inside this morph.
class SendPage extends StatefulWidget {
  const SendPage({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  State<SendPage> createState() => _SendPageState();
}

class _SendPageState extends State<SendPage> {
  int _cents = 5000;

  @override
  Widget build(BuildContext context) {
    return RecedingScreen(
      child: PageBody(
        title: 'Send',
        onClose: widget.onClose,
        children: [
          const Label('Amount'),
          BigAmount(money(_cents), size: 56),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cents in const [2000, 5000, 10000])
                ChoiceChip(
                  label: Text(money(cents)),
                  selected: _cents == cents,
                  onSelected: (_) => setState(() => _cents = cents),
                ),
            ],
          ),
          const SectionTitle('Recipients'),
          for (final recipient in recipients) ...[
            _RecipientTile(recipient: recipient, cents: _cents),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _RecipientTile extends StatelessWidget {
  const _RecipientTile({required this.recipient, required this.cents});

  final Recipient recipient;
  final int cents;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final tuning = TuningScope.of(context);
    return MorphTile<bool>(
      key: ValueKey('recipient-${recipient.id}'),
      transitionDuration: tuning.openDuration,
      reverseTransitionDuration: tuning.closeDuration,
      closedColor: p.card,
      openColor: p.ground,
      openShadows: p.openShadows,
      scrimColor: p.scrim,
      closedShape: p.cardShape(),
      openBlurSigma: tuning.blur,
      peakTiltY: tuning.tilt,
      peakCornerRadius: tuning.cornerRadius,
      pressedOverlayColor: p.pressed,
      onTap: HapticFeedback.lightImpact,
      onClosed: (sent) {
        if (sent != true || !context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('Sent ${money(cents)} to ${recipient.name}')));
      },
      closedBuilder: (context) => ListRow(
        leading: Text(recipient.initials, style: const TextStyle(fontWeight: FontWeight.w700)),
        title: recipient.name,
        subtitle: recipient.handle,
        chevron: true,
      ),
      openBuilder: (context, close) =>
          _RecipientPage(recipient: recipient, cents: cents, onClose: close, onSend: () => close(returnValue: true)),
    );
  }
}

class _RecipientPage extends StatelessWidget {
  const _RecipientPage({required this.recipient, required this.cents, required this.onClose, required this.onSend});

  final Recipient recipient;
  final int cents;
  final VoidCallback onClose;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageBody(
        title: recipient.name,
        onClose: onClose,
        children: [
          const Label('You send'),
          BigAmount(money(cents), size: 56),
          const SizedBox(height: 24),
          CardBox(
            child: Column(
              children: [
                Field('Handle', recipient.handle),
                Field('Last sent', recipient.lastSent),
                const Field('Arrives', 'Within a minute'),
                const Field('Fee', r'$0.00'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: onSend,
            child: Text('Send ${money(cents)}', textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}
