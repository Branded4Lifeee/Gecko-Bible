import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings.dart';
import 'home_widgets.dart';
import 'widget_look.dart';
import '../ui/gallery.dart';

const _howToAdd =
    'You can also press and hold an empty spot on your home screen, choose '
    'Widgets, then Branded 4 Life.';

/// Chooses how each home screen widget looks, and adds one.
class WidgetLooksScreen extends StatefulWidget {
  const WidgetLooksScreen({
    super.key,
    required this.settings,
    required this.homeWidgets,
  });

  final Settings settings;
  final HomeWidgets homeWidgets;

  @override
  State<WidgetLooksScreen> createState() => _WidgetLooksScreenState();
}

class _WidgetLooksScreenState extends State<WidgetLooksScreen> {
  var kind = WidgetKind.verse;

  Future<void> _add() async {
    final messenger = ScaffoldMessenger.of(context);
    if (await widget.homeWidgets.pin(kind)) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text('This home screen cannot be asked. $_howToAdd'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GalleryScaffold(
      title: 'Home screen widgets',
      body: ListenableBuilder(
        listenable: widget.settings,
        builder: (context, _) => ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            SegmentedButton<WidgetKind>(
              showSelectedIcon: false,
              segments: [
                for (final (each, label) in const [
                  (WidgetKind.verse, 'Verse'),
                  (WidgetKind.resume, 'Continue'),
                  (WidgetKind.plan, 'Plan'),
                  (WidgetKind.memory, 'Learn'),
                ])
                  ButtonSegment(value: each, label: Text(label)),
              ],
              selected: {kind},
              onSelectionChanged: (chosen) =>
                  setState(() => kind = chosen.single),
            ),
            const SizedBox(height: 16),
            Text(kind.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            const Text('Tap the look you want. $_howToAdd'),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: const Icon(Icons.add),
              label: const Text('Add to home screen'),
              onPressed: _add,
            ),
            for (final look in WidgetLook.values) _choice(look),
            const SizedBox(height: 12),
            Text(
              "Widgets follow the app's light, sepia or dark setting.",
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _choice(WidgetLook look) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = widget.settings.widgetLook(kind) == look;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Semantics(
        button: true,
        selected: chosen,
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: () {
            HapticFeedback.selectionClick();
            widget.settings.setWidgetLook(kind, look);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    width: 2,
                    color: chosen ? scheme.primary : Colors.transparent,
                  ),
                ),
                child: Image.asset(
                  'assets/widget_looks/${kind.id}_${look.name}.webp',
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    chosen ? Icons.check_circle : Icons.circle_outlined,
                    size: 20,
                    color: chosen ? scheme.primary : scheme.outline,
                  ),
                  const SizedBox(width: 8),
                  Text(look.title),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
