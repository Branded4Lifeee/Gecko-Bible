import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../ui/gallery.dart';
import 'atlas_screen.dart';
import 'name_screen.dart';

/// Every place that can be shown on a map. Pops with a [Passage].
class MapsScreen extends StatefulWidget {
  const MapsScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  late final _places = widget.repository.places();
  var _typed = '';

  Future<void> _open(Name name) async {
    final navigator = Navigator.of(context);
    final picked = await navigator.push<Passage>(
      MaterialPageRoute(
        builder: (_) => NameScreen(repository: widget.repository, name: name),
      ),
    );
    if (picked != null && mounted) navigator.pop(picked);
  }

  Future<void> _atlas() async {
    final navigator = Navigator.of(context);
    final picked = await navigator.push<Passage>(
      MaterialPageRoute(
        builder: (_) => AtlasScreen(repository: widget.repository),
      ),
    );
    if (picked != null && mounted) navigator.pop(picked);
  }

  @override
  Widget build(BuildContext context) {
    final typed = _typed.trim().toLowerCase();
    final shown = typed.isEmpty
        ? _places
        : [
            for (final each in _places)
              if (each.$1.name.toLowerCase().contains(typed)) each,
          ];
    return GalleryScaffold(
      title: 'Maps',
      art: heroArt(59),
      body: ListView.builder(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        itemCount: shown.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _atlas,
                    icon: const Icon(Icons.public),
                    label: const Text('Atlas in motion'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    textInputAction: TextInputAction.search,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Find a place',
                    ),
                    onChanged: (text) => setState(() => _typed = text),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    shown.isEmpty
                        ? 'No place by that name.'
                        : typed.isEmpty
                        ? '${shown.length} places, the most often named first. '
                              'All work offline.'
                        : '${shown.length} found',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
          }
          final (name, uses) = shown[index - 1];
          return GalleryRow(
            leading: const Icon(Icons.place_outlined),
            title: name.name,
            under: uses == 1 ? 'Named in 1 verse' : 'Named in $uses verses',
            onTap: () => _open(name),
          );
        },
      ),
    );
  }
}
