import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/bible_repository.dart';
import 'bible_map.dart';

/// One person or place and every verse naming it. Pops with a [Passage].
class NameScreen extends StatelessWidget {
  const NameScreen({super.key, required this.repository, required this.name});

  final BibleRepository repository;
  final Name name;

  List<Widget> _map(Place place) => [
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: BibleMap(name: name.name, place: place),
    ),
    const Padding(
      padding: EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Text(
        'Pinch to zoom. Many ancient sites are identified with some doubt. '
        'Coastlines and rivers are as they are today.',
      ),
    ),
    TextButton.icon(
      icon: const Icon(Icons.open_in_new),
      label: const Text('Open in a map app (online)'),
      onPressed: () => launchUrl(
        Uri.https('www.google.com', '/maps/search/', {
          'api': '1',
          'query': '${place.latitude},${place.longitude}',
        }),
        mode: LaunchMode.externalApplication,
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final verses = repository.mentions(name);
    return Scaffold(
      appBar: AppBar(title: Text(name.name)),
      body: ListView.builder(
        itemCount: verses.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ListTile(
                  title: Text('${name.kind} · ${verses.length} verses'),
                  subtitle: Text(name.summary),
                ),
                if (name.place case final place?) ..._map(place),
              ],
            );
          }
          final verse = verses[index - 1];
          return ListTile(
            title: Text(verse.label),
            subtitle: Text(
              verse.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => Navigator.of(context).pop(verse.target),
          );
        },
      ),
    );
  }
}
