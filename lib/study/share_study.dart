import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../data/bible_repository.dart';
import '../data/study_share.dart';
import '../data/user_data.dart';
import '../settings.dart';
import '../device/device.dart';
import 'study_pdf.dart';

/// Ways to send a study, and to save it for later.
Future<void> showShareStudy(
  BuildContext context, {
  required BibleRepository repository,
  required Study study,
  Future<Directory> Function() folder = getTemporaryDirectory,
  Future<PdfFonts> Function() fonts = PdfFonts.load,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final device = DeviceScope.of(context);
  final paper = pageFormatFor(
    WidgetsBinding.instance.platformDispatcher.locale.countryCode,
  );
  void say(String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));
  final name = studyFileName(study.title);

  Future<void> guard(Future<void> Function() act, String failed) async {
    try {
      await act();
    } on PlatformException {
      say(failed);
    } on FileSystemException {
      say(failed);
    }
  }

  Future<void> sendPdf({required bool booklet}) => guard(() async {
    say('Making the PDF…');
    final bytes = await studyPdfBytes(
      repository,
      study,
      fonts: await fonts(),
      format: paper,
      booklet: booklet,
    );
    final file = booklet ? '$name-booklet' : name;
    final directory = Directory('${(await folder()).path}/share');
    await directory.create(recursive: true);
    await File('${directory.path}/$file.pdf').writeAsBytes(bytes);
    messenger.hideCurrentSnackBar();
    await device!.shareFile('$file.pdf', 'application/pdf');
  }, 'The phone could not make the PDF.');

  final ways = <(IconData, String, String, Future<void> Function())>[
    if (device != null)
      (
        Icons.notes,
        'Send as text',
        'The verses and your notes, for anyone to read',
        () => guard(
          () => device.share(studyText(repository, study)),
          'The phone could not send that.',
        ),
      ),
    if (device != null)
      (
        Icons.attach_file,
        'Send as a study file',
        'Another Branded 4 Life Study Bible can open it and add it',
        () => guard(() async {
          final directory = Directory('${(await folder()).path}/share');
          await directory.create(recursive: true);
          await File(
            '${directory.path}/$name.json',
          ).writeAsString(studyFile(repository, study));
          await device.shareFile('$name.json', 'application/json');
        }, 'The phone could not send the file.'),
      ),
    if (device != null && study.kind != StudyKind.plan)
      (
        Icons.picture_as_pdf,
        'Send as a PDF',
        'To print, or to read on any phone or computer',
        () => sendPdf(booklet: false),
      ),
    if (device != null && study.kind != StudyKind.plan)
      (
        Icons.menu_book,
        'Send as a booklet',
        'Small pages: print two to a sheet, double-sided, and fold',
        () => sendPdf(booklet: true),
      ),
    if (device != null)
      (
        Icons.save_alt,
        'Save a study file',
        'Keep it on this phone or in your files',
        () => guard(() async {
          if (await device.saveFile(
            '$name.json',
            studyFile(repository, study),
          )) {
            say('Study saved.');
          }
        }, 'The phone could not save the file.'),
      ),
    (
      Icons.copy,
      'Copy a study code',
      'One line to paste into a message',
      () async {
        await Clipboard.setData(
          ClipboardData(text: studyCode(repository, study)),
        );
        say('Study code copied. Paste it into a message.');
      },
    ),
  ];

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
            child: Text(
              'Share "${study.title}"',
              style: Theme.of(sheet).textTheme.titleMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(switch (study.kind) {
              StudyKind.plan =>
                '${study.entries.length} chapters over ${study.days} days',
              _ => switch (study.entries.length) {
                1 => '1 place',
                final count => '$count places',
              },
            }, style: TextStyle(color: Theme.of(sheet).colorScheme.outline)),
          ),
          for (final (icon, title, about, act) in ways)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(about),
              onTap: () {
                Navigator.of(sheet).pop();
                act();
              },
            ),
        ],
      ),
    ),
  );
}

/// Opens a study someone sent, from a file or a pasted code, and asks before
/// adding it.
Future<void> showOpenStudy(
  BuildContext context, {
  required BibleRepository repository,
  required UserData userData,
  required Settings settings,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final device = DeviceScope.of(context);
  void say(String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));

  Future<void> read(Future<String?> Function() fetch) async {
    final String? text;
    try {
      text = await fetch();
    } on PlatformException {
      say('The phone could not use that file.');
      return;
    }
    if (text == null || !context.mounted) return;
    final ({Study study, int skipped}) found;
    try {
      found = readStudy(repository, text);
    } on FormatException {
      say('That is not a Branded 4 Life study.');
      return;
    }
    if (!context.mounted) return;
    final study = found.study;
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Add "${study.title}"?'),
        content: Text(_about(userData, study, found.skipped)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    final added = study.kind == StudyKind.plan
        ? addPlan(settings, study)
        : addStudy(userData, study);
    say(_done(study, added));
  }

  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            'Open a study or plan someone sent',
            style: Theme.of(sheet).textTheme.titleMedium,
          ),
        ),
        if (device != null)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const Icon(Icons.folder_open),
            title: const Text('Open a study file'),
            onTap: () {
              Navigator.of(sheet).pop();
              read(device.openFile);
            },
          ),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          leading: const Icon(Icons.paste),
          title: const Text('Paste a study code'),
          subtitle: const Text('Copy the message that holds it first'),
          onTap: () {
            Navigator.of(sheet).pop();
            read(
              () async => (await Clipboard.getData(Clipboard.kTextPlain))?.text,
            );
          },
        ),
        const SizedBox(height: 16),
      ],
    ),
  );
}

String _about(UserData userData, Study study, int skipped) {
  final count = study.entries.length;
  final places = count == 1 ? '1 place' : '$count places';
  final lines = <String>[];
  switch (study.kind) {
    case StudyKind.list:
      final exists = userData.lists().any((each) => each.name == study.title);
      lines.add(
        exists
            ? '$places for the reading list you already have with this name. '
                  'Only places it lacks are added.'
            : '$places, as a new reading list.',
      );
    case StudyKind.notes:
      lines.add(
        '$places with notes or highlights, in a folder called '
        '"${study.title}". Verses where you already wrote a note keep your '
        'note.',
      );
    case StudyKind.plan:
      lines.add(
        'A reading plan of ${study.entries.length} chapters over ${study.days} '
        'days. It is added to your plans and shown on Today.',
      );
  }
  if (skipped > 0) {
    lines.add(
      '${skipped == 1 ? '1 place is' : '$skipped places are'} in a book this '
      'version does not have, and will be left out.',
    );
  }
  return lines.join('\n\n');
}

String _done(Study study, StudyAdded added) {
  final many = added.added == 1 ? '1 place' : '${added.added} places';
  return switch (study.kind) {
    StudyKind.list =>
      added.added == 0
          ? 'Nothing new: "${added.where}" had all of it.'
          : 'Added $many to "${added.where}".',
    StudyKind.notes =>
      added.kept > 0
          ? 'Added $many to the folder "${added.where}". '
                '${added.kept} kept your own notes.'
          : 'Added $many to the folder "${added.where}".',
    StudyKind.plan =>
      added.added == 0
          ? 'You already have "${added.where}". It is on Today.'
          : '"${added.where}" is added and shown on Today.',
  };
}
