import 'package:flutter/material.dart';

import '../compare/compare_screen.dart';
import '../data/bible_repository.dart';
import '../tour/tour_target.dart';
import '../ui/backdrop.dart';
import '../ui/urgent_help.dart';
import 'guide_content.dart';

/// Finds passages for a feeling and offers study paths.
/// Nothing the reader types here is saved or sent anywhere.
class GuideScreen extends StatefulWidget {
  const GuideScreen({
    super.key,
    required this.repository,
    required this.onGo,
    this.onUrgent,
  });

  final BibleRepository repository;
  final ValueChanged<Passage> onGo;

  /// Called when urgent help appears, so that nothing is left covering it.
  final VoidCallback? onUrgent;

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  var chosen = <Feeling>[];
  var urgent = false;
  var unmatched = false;

  bool get _showsHelp => urgent || chosen.any((f) => f.name == 'Hopeless');

  void _describe(String text) {
    setState(() {
      chosen = matchFeelings(text);
      urgent = needsUrgentHelp(text);
      if (urgent && chosen.isEmpty) {
        chosen = [feelings.firstWhere((f) => f.name == 'Hopeless')];
      }
      unmatched = chosen.isEmpty && text.trim().isNotEmpty;
    });
    if (_showsHelp) widget.onUrgent?.call();
  }

  void _choose(Feeling feeling) {
    setState(() {
      chosen = [feeling];
      urgent = false;
      unmatched = false;
    });
    if (_showsHelp) widget.onUrgent?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Backdrop(
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.paddingOf(context).bottom + 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'How are you feeling?',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFamily: 'Spectral',
                ),
              ),
              const SizedBox(height: 12),
              TourTarget(
                id: 'feelings',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      textInputAction: TextInputAction.search,
                      onSubmitted: _describe,
                      decoration: InputDecoration(
                        hintText: 'I feel anxious about…',
                        helperText: 'Stays on your phone. Not saved.',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final feeling in feelings)
                          ChoiceChip(
                            label: Text(feeling.name),
                            selected: chosen.contains(feeling),
                            onSelected: (_) => _choose(feeling),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_showsHelp) const UrgentHelpCard(),
              if (unmatched)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Text('Choose the closest feeling above.'),
                ),
              for (final feeling in chosen) ...[
                const SizedBox(height: 20),
                Text(
                  'When you feel ${feeling.name.toLowerCase()}',
                  style: theme.textTheme.titleMedium,
                ),
                for (final reference in feeling.references) _verse(reference),
              ],
              const SizedBox(height: 28),
              Text('Study paths', style: theme.textTheme.titleMedium),
              for (final path in studyPaths)
                Card(
                  margin: const EdgeInsets.only(top: 10),
                  child: ListTile(
                    title: Text(path.question),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final picked = await Navigator.of(context).push<Passage>(
                        MaterialPageRoute(
                          builder: (_) => _PathScreen(
                            repository: widget.repository,
                            path: path,
                          ),
                        ),
                      );
                      if (picked != null && mounted) {
                        widget.onGo(picked);
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _verse(String reference) {
    final passage = widget.repository.reference(reference)!;
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => widget.onGo(passage),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reference,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.repository.verseText(passage),
                style: const TextStyle(
                  fontFamily: 'Spectral',
                  fontSize: 18,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PathScreen extends StatelessWidget {
  const _PathScreen({required this.repository, required this.path});

  final BibleRepository repository;
  final StudyPath path;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              path.question,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontFamily: 'Spectral',
              ),
            ),
            const SizedBox(height: 8),
            Text(path.opening),
            if (path == studyPaths.first)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: FilledButton.icon(
                  icon: const Icon(Icons.splitscreen),
                  label: const Text('Compare Jude and 1 Enoch'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => CompareScreen(
                        repository: repository,
                        first: repository.reference(comparisons.first.$2)!,
                        second: repository.reference(comparisons.first.$3)!,
                      ),
                    ),
                  ),
                ),
              ),
            for (final (index, step) in path.steps.indexed)
              Card(
                margin: const EdgeInsets.only(top: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${index + 1} · ${step.title}',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(step.body),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final reference in step.references)
                            ActionChip(
                              label: Text('Read $reference'),
                              onPressed: () => Navigator.of(
                                context,
                              ).pop(repository.reference(reference)),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
