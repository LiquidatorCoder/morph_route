import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data.dart';
import '../widgets.dart';

void _close(BuildContext context) => context.canPop() ? context.pop() : context.go('/');

/// One activity, opened through go_router at `/activity/:id`.
class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key, required this.activity});

  final Activity activity;

  String get _reference => 'MR-${activity.id.toUpperCase()}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageBody(
        title: activity.title,
        onClose: () => _close(context),
        children: [
          Label(activity.detail),
          BigAmount(money(activity.cents, signed: true), size: 56),
          const SizedBox(height: 24),
          CardBox(
            child: Column(
              children: [
                const Field('Status', 'Completed'),
                Field('Date', activity.date),
                Field('Method', activity.method),
                Field('Reference', _reference),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _reference));
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(const SnackBar(content: Text('Reference copied')));
            },
            child: const Text('Copy reference', textAlign: TextAlign.center),
          ),
          if (activity.slides) ...[
            const SizedBox(height: 16),
            const Label(
              'Slide back: on iPhone and Mac, swipe from the left edge and this page slides away. '
              'On Android, back shrinks it into its row.',
            ),
          ],
        ],
      ),
    );
  }
}

class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageBody(
        title: 'Not found',
        onClose: () => _close(context),
        children: [
          const Text('There is no activity at this address.'),
          const SizedBox(height: 24),
          FilledButton(onPressed: () => context.go('/'), child: const Text('Back to home')),
        ],
      ),
    );
  }
}
