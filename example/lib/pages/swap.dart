import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../theme.dart';
import '../widgets.dart';

// Euros for one dollar, a made-up rate.
const _rate = 0.92;

class SwapPage extends StatefulWidget {
  const SwapPage({super.key, required this.onClose, required this.onConfirm});

  final VoidCallback onClose;
  final VoidCallback onConfirm;

  @override
  State<SwapPage> createState() => _SwapPageState();
}

class _SwapPageState extends State<SwapPage> {
  int _cents = 25000;
  bool _fromDollars = true;

  @override
  Widget build(BuildContext context) {
    final from = _fromDollars ? r'$' : '€';
    final to = _fromDollars ? '€' : r'$';
    final received = (_cents * (_fromDollars ? _rate : 1 / _rate)).round();
    final p = Palette.of(context);
    return Scaffold(
      bottomNavigationBar: BottomAction(
        child: FilledButton(
          key: const ValueKey('swap-confirm'),
          onPressed: widget.onConfirm,
          child: const Text('Confirm swap', textAlign: TextAlign.center),
        ),
      ),
      body: PageBody(
        title: 'Swap',
        onClose: widget.onClose,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              // Both cards take the taller height, so the centre is the seam.
              IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Side(
                        label: 'You pay',
                        currency: _fromDollars ? 'US dollars' : 'Euros',
                        amount: money(_cents, symbol: from),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: _Side(
                        label: 'You get',
                        currency: _fromDollars ? 'Euros' : 'US dollars',
                        amount: money(received, symbol: to),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Reverse direction',
                style: IconButton.styleFrom(
                  backgroundColor: p.card,
                  side: BorderSide(color: p.hairline),
                  fixedSize: const Size.square(40),
                  minimumSize: const Size.square(40),
                  padding: EdgeInsets.zero,
                  tapTargetSize: MaterialTapTargetSize.padded,
                  visualDensity: VisualDensity.standard,
                ),
                onPressed: () => setState(() => _fromDollars = !_fromDollars),
                icon: const Icon(Icons.swap_vert, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cents in const [10000, 25000, 50000])
                ChoiceChip(
                  label: Text(money(cents, symbol: from)),
                  selected: _cents == cents,
                  onSelected: (_) => setState(() => _cents = cents),
                ),
            ],
          ),
          const SizedBox(height: 24),
          CardBox(
            child: Column(
              children: [
                Field('Rate', _fromDollars ? r'$1.00 = €0.92' : r'€1.00 = $1.09'),
                Field('Fee', money(0, symbol: from)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.label, required this.currency, required this.amount});

  final String label;
  final String currency;
  final String amount;

  @override
  Widget build(BuildContext context) {
    return CardBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Label('$label · $currency'), const SizedBox(height: 8), BigAmount(amount, size: 40)],
      ),
    );
  }
}
