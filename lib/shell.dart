import 'package:flutter/material.dart';

import 'connect/connect_screen.dart';
import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'guide/guide_screen.dart';
import 'library/library_screen.dart';
import 'reader/reader_screen.dart';
import 'settings.dart';
import 'ui/glass_nav.dart';

/// The four places of the app, keeping each one as it was left.
class Shell extends StatefulWidget {
  const Shell({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final reader = GlobalKey<ReaderScreenState>();
  var tab = 0;

  /// The verse the Connect tab starts from.
  late Passage focus;

  void _read(Passage passage) {
    setState(() => tab = 0);
    reader.currentState?.open(passage);
  }

  void _show(int next) => setState(() {
    if (next != 0) reader.currentState!.voice.stop();
    if (next == 2) focus = reader.currentState!.focus;
    tab = next;
  });

  @override
  Widget build(BuildContext context) {
    // Tabs other than the reader are only built while shown.
    Widget when(int index, Widget Function() screen) =>
        tab == index ? screen() : const SizedBox.shrink();
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => tab = 0);
      },
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: tab,
          children: [
            ReaderScreen(
              key: reader,
              repository: widget.repository,
              settings: widget.settings,
              userData: widget.userData,
            ),
            when(
              1,
              () => LibraryScreen(repository: widget.repository, onGo: _read),
            ),
            when(
              2,
              () => ConnectScreen(
                repository: widget.repository,
                start: focus,
                onGo: _read,
              ),
            ),
            when(
              3,
              () => GuideScreen(repository: widget.repository, onGo: _read),
            ),
          ],
        ),
        bottomNavigationBar: GlassNav(index: tab, onChanged: _show),
      ),
    );
  }
}
