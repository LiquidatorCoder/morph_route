import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../widgets.dart';

const _yearlyRate = 0.079;

int _monthlyCents(int dollars, int months) => (dollars * 100 * (1 + _yearlyRate * months / 12) / months).round();

class BorrowPage extends StatefulWidget {
  const BorrowPage({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  State<BorrowPage> createState() => _BorrowPageState();
}

class _BorrowPageState extends State<BorrowPage> {
  int _dollars = 2000;
  int _months = 12;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageBody(
        title: 'Borrow',
        onClose: widget.onClose,
        children: [
          const Label(r'Amount, up to $5,000'),
          BigAmount(money(_dollars * 100), size: 56),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(tickMarkShape: SliderTickMarkShape.noTickMark),
            child: Slider(
              // No side padding: the track lines up with the page margin.
              padding: const EdgeInsets.symmetric(vertical: 16),
              value: _dollars.toDouble(),
              min: 500,
              max: 5000,
              divisions: 9,
              semanticFormatterCallback: (value) => money(value.round() * 100),
              onChanged: (value) => setState(() => _dollars = value.round()),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final months in const [6, 12, 24])
                ChoiceChip(
                  label: Text('$months months'),
                  selected: _months == months,
                  onSelected: (_) => setState(() => _months = months),
                ),
            ],
          ),
          const SizedBox(height: 24),
          CardBox(
            child: Column(
              children: [
                Field('Monthly payment', money(_monthlyCents(_dollars, _months))),
                const Field('Yearly rate', '7.9%'),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            key: const ValueKey('borrow-details'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _LoanDetailsPage(dollars: _dollars, months: _months),
              ),
            ),
            child: const Text('Loan details'),
          ),
        ],
      ),
    );
  }
}

/// A regular page pushed on top of the morph route.
class _LoanDetailsPage extends StatelessWidget {
  const _LoanDetailsPage({required this.dollars, required this.months});

  final int dollars;
  final int months;

  @override
  Widget build(BuildContext context) {
    final monthly = _monthlyCents(dollars, months);
    return Scaffold(
      appBar: AppBar(title: const Text('Loan details')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: MaxWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CardBox(
                  child: Column(
                    children: [
                      Field('You borrow', money(dollars * 100)),
                      Field('Term', '$months months'),
                      Field('Monthly payment', money(monthly)),
                      Field('Total repaid', money(monthly * months)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Label('A regular page on top of the morph.'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
