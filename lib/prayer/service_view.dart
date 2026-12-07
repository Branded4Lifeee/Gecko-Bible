/// A service of the prayer book as reading: its rubrics, its prayers and the
/// parts that change from day to day.
library;

import 'package:flutter/material.dart';

import '../data/bible_repository.dart';
import '../data/prayerbook.dart';
import 'church_year.dart';
import 'scripture_ref.dart';

const _bodyFont = 'Spectral';

TextStyle _body(BuildContext context, {double size = 17}) => TextStyle(
  fontFamily: _bodyFont,
  fontSize: size,
  height: 1.55,
  color: Theme.of(context).colorScheme.onSurface,
);

/// The sentences of the opening that belong to a season, from the day.
Set<String> sentenceSeasons(ChurchDay day) => {
  switch (day.season) {
    Season.advent => 'advent',
    Season.christmas => 'christmas',
    Season.epiphany => 'epiphany',
    Season.lent => 'lent',
    Season.holyWeek => 'holy week',
    Season.easter || Season.pentecost => 'easter',
    Season.afterPentecost => '',
  },
  if (day.week == 'trinity' && day.day == 'Sunday') 'trinity',
  if (day.holyDay != null) 'all saints',
  'at any time',
};

/// The headings of a service's parts, as they are said in the book.
const _sectionTitles = {
  'opening': 'Opening',
  'confession': 'Confession of sin',
  'invitatory': 'The invitatory and the psalter',
  'psalms': 'The psalms',
  'lessons': 'The lessons',
  'creed': 'The Apostles’ Creed',
  'prayers': 'The prayers',
  'suffrages-a': 'Suffrages A',
  'suffrages-b': 'Suffrages B, and the collects',
  'selection-from-the-psalter': 'A psalm',
  'bible-reading': 'A reading',
  'canticle': 'A canticle',
  'blessing-or-dismissal': 'Blessing and dismissal',
};

/// One service, set for reading. [before] puts a widget at the head of the part
/// with that key; [afterRubric] puts one after the rubric with that text.
class ServiceView extends StatelessWidget {
  const ServiceView({
    super.key,
    required this.service,
    this.seasons,
    this.before = const {},
    this.afterRubric = const {},
  });

  final Service service;

  /// Which seasons' sentences to show first, lowercase; null shows them all.
  final Set<String>? seasons;
  final Map<String, Widget> before;
  final Map<String, Widget> afterRubric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titled = service.sections.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in service.sections) ...[
          if (titled && _sectionTitles[section.key] != null)
            Padding(
              padding: const EdgeInsets.only(top: 22, bottom: 6),
              child: Semantics(
                header: true,
                child: Text(
                  _sectionTitles[section.key]!,
                  style: theme.textTheme.titleLarge,
                ),
              ),
            ),
          if (before[section.key] case final widget?) widget,
          ..._items(context, section),
        ],
      ],
    );
  }

  List<Widget> _items(BuildContext context, ServiceSection section) {
    final items = section.items;
    // Only the opening sentences are kept by season; elsewhere a "season" line
    // is the title of a part of a canticle.
    final marked = section.key == 'opening'
        ? items.indexWhere((item) => item.kind == 'season')
        : -1;
    if (marked < 0 || seasons == null) {
      return [for (final item in items) ..._one(context, item)];
    }
    // Sentences are kept in groups, one for each season.
    final widgets = <Widget>[
      for (final item in items.take(marked)) ..._one(context, item),
    ];
    final shown = <Widget>[];
    final hidden = <Widget>[];
    var show = false;
    for (final item in items.skip(marked)) {
      if (item.kind == 'season') {
        final name = item.text.toLowerCase();
        show = seasons!.any(name.startsWith);
        (show ? shown : hidden).addAll(_one(context, item));
      } else {
        (show ? shown : hidden).addAll(_one(context, item));
      }
    }
    return [
      ...widgets,
      ...shown,
      if (hidden.isNotEmpty)
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Sentences for other seasons'),
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: hidden,
              ),
            ],
          ),
        ),
    ];
  }

  List<Widget> _one(BuildContext context, ServiceItem item) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final widget = switch (item.kind) {
      'rubric' => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 6),
        child: Text(
          item.text,
          style: TextStyle(
            fontFamily: _bodyFont,
            fontSize: 14.5,
            height: 1.45,
            fontStyle: FontStyle.italic,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
      'heading' => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 4),
        child: Semantics(
          header: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.text, style: theme.textTheme.titleMedium),
              if (item.citation != null)
                Text(item.citation!, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
      'question' => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 2),
        child: Text(
          item.text,
          style: _body(context).copyWith(fontWeight: FontWeight.w700),
        ),
      ),
      'answer' => Padding(
        padding: const EdgeInsets.only(left: 14, bottom: 8),
        child: Text(item.text, style: _body(context)),
      ),
      'season' => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 2),
        child: Text(
          item.text,
          style: theme.textTheme.labelLarge?.copyWith(color: scheme.primary),
        ),
      ),
      'option' => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          item.text,
          style: TextStyle(
            fontFamily: _bodyFont,
            fontSize: 15,
            fontStyle: FontStyle.italic,
            color: scheme.primary,
          ),
        ),
      ),
      _ => Padding(
        padding: EdgeInsets.only(
          bottom: 8,
          left: item.speaker == 'people' ? 14 : 0,
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: item.text),
              if (item.citation != null)
                TextSpan(
                  text: '   ${item.citation}',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontStyle: FontStyle.italic,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          style: _body(context).copyWith(
            fontWeight: item.speaker == 'people' || item.speaker == 'all'
                ? FontWeight.w700
                : null,
          ),
        ),
      ),
    };
    return [
      widget,
      if (item.kind == 'rubric' && afterRubric[item.text] != null)
        afterRubric[item.text]!,
    ];
  }
}

/// The psalms an office appoints, read from the Psalter.
class PsalmsBlock extends StatelessWidget {
  const PsalmsBlock({
    super.key,
    required this.repository,
    required this.psalms,
  });

  final BibleRepository repository;

  /// As the lectionary writes them: "119:1–24", "[100]".
  final List<String> psalms;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final text in psalms)
          if (PsalmRef.parse(text) case final ref?)
            PsalmText(repository: repository, ref: ref, heading: true)
          else
            Text(text, style: theme.textTheme.titleMedium),
      ],
    );
  }
}

/// One psalm, a verse to a line, each in two halves as the Psalter prints it.
class PsalmText extends StatelessWidget {
  const PsalmText({
    super.key,
    required this.repository,
    required this.ref,
    this.heading = false,
  });

  final BibleRepository repository;
  final PsalmRef ref;

  /// Whether to head it with its name.
  final bool heading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final verses = repository.prayer.psalm(ref);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (heading)
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 2),
            child: Semantics(
              header: true,
              child: Text(ref.label, style: theme.textTheme.titleMedium),
            ),
          ),
        if (ref.optional)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'This psalm may be left out.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        for (final verse in verses)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 30,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4, right: 6),
                      child: Text(
                        '${verse.number}',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (index, half)
                            in verse.text.split(' * ').indexed)
                          Padding(
                            padding: EdgeInsets.only(left: index == 0 ? 0 : 18),
                            child: Text(
                              half,
                              style: _body(context, size: 16.5).copyWith(
                                color: verse.optional
                                    ? scheme.onSurfaceVariant
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The readings an office appoints, from the Bible's own text, each with a way
/// into the reader.
class ReadingsBlock extends StatelessWidget {
  const ReadingsBlock({
    super.key,
    required this.repository,
    required this.readings,
    required this.onGo,
  });

  final BibleRepository repository;
  final List<OfficeReading> readings;
  final ValueChanged<Passage> onGo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final reading in readings)
          Builder(
            builder: (context) {
              final ranges = parseCitation(reading.citation, repository.books);
              final verses = ranges == null
                  ? const <FoundVerse>[]
                  : versesOf(repository, ranges);
              return Padding(
                padding: const EdgeInsets.only(top: 14, bottom: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reading.label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                    Semantics(
                      header: true,
                      child: Text(
                        reading.citation,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (verses.isNotEmpty) ...[
                      Text.rich(
                        TextSpan(
                          children: [
                            for (final verse in verses) ...[
                              TextSpan(
                                text: '${verse.number} ',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.primary,
                                ),
                              ),
                              TextSpan(text: '${verse.text} '),
                            ],
                          ],
                        ),
                        style: _body(context),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'The Word of the Lord.',
                        style: _body(
                          context,
                        ).copyWith(fontStyle: FontStyle.italic),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 14),
                        child: Text(
                          'Thanks be to God.',
                          style: _body(
                            context,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                    if (verses.isNotEmpty || ranges != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          icon: const Icon(Icons.menu_book_outlined, size: 18),
                          label: const Text('Open in the reader'),
                          onPressed: () => onGo(
                            Passage(
                              ranges!.first.book,
                              ranges.first.chapter,
                              ranges.first.first,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

/// The collect of the day.
class CollectBlock extends StatelessWidget {
  const CollectBlock({super.key, required this.collect});

  final CollectText? collect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final found = collect;
    if (found == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 8, 12, 4),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: theme.colorScheme.primary, width: 2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(found.title, style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(found.text, style: _body(context)),
          if (found.notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(found.notes, style: theme.textTheme.bodySmall),
            ),
        ],
      ),
    );
  }
}
