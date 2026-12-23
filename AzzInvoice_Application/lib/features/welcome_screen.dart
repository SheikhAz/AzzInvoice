import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/nav.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/ui.dart';
import '../state/store.dart';

const _slides = [
  (
    'GST fills itself in',
    'Type a distributor’s GSTIN. The state, the tax split and the place of supply are worked out for you.',
    ['GSTIN', '22AAKFS1234A1Z5'],
    ['Works out', 'State 22, Chhattisgarh', 'CGST + SGST, same state'],
  ),
  (
    'Simple bills too',
    'Sell to a shop without GST? Switch to a plain bill. Same steps, no tax lines.',
    ['Tax invoice', 'Taxable 1,000.00', 'CGST 90.00', 'SGST 90.00'],
    ['Bill', 'Total 1,000.00'],
  ),
  (
    'Ready without signal',
    'Every bill saves on your phone first, so a weak connection at the godown never stops you.',
    ['Invoice saved', 'On this phone'],
    ['No signal needed'],
  ),
];

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});
  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeState();
}

class _WelcomeState extends ConsumerState<WelcomeScreen> {
  int i = 0;

  void _done() {
    final nav = ref.read(navProvider);
    ref.read(storeProvider.notifier).update((s) => s.setOnboarded());
    nav.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (title, text, a, b) = _slides[i];
    final last = i == _slides.length - 1;
    Widget card(List<String> lines) => StockSurface(
      padding: const EdgeInsets.all(Space.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final l in lines)
            Text(l, style: AppText.body(c.print, size: FontSizes.sm)),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: c.paper,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 544),
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('AzzInvoice', style: AppText.wordmark(c.ink)),
                      if (!last) LinkButton('Skip', onPressed: _done),
                    ],
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: card(a),
                            ),
                            const SizedBox(height: Space.sm),
                            Align(
                              alignment: Alignment.centerRight,
                              child: card(b),
                            ),
                            const SizedBox(height: Space.lg),
                            Text(title, style: AppText.h1(c.ink)),
                            const SizedBox(height: Space.x2s),
                            Text(text, style: AppText.body(c.muted)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (var n = 0; n < _slides.length; n++)
                        Semantics(
                          button: true,
                          label: 'Slide ${n + 1} of ${_slides.length}',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => i = n),
                            child: Padding(
                              padding: const EdgeInsets.all(Space.xs),
                              child: CircleAvatar(
                                radius: 4,
                                backgroundColor: n == i ? c.ink : c.rule,
                              ),
                            ),
                          ),
                        ),
                      const Spacer(),
                      AppButton(
                        label: last ? 'Get started' : 'Next',
                        variant: last ? ButtonVariant.ink : ButtonVariant.card,
                        onPressed: last ? _done : () => setState(() => i++),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
