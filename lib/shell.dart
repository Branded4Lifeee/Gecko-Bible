import 'package:flutter/material.dart';

import 'connect/connect_screen.dart';
import 'data/bible_repository.dart';
import 'data/user_data.dart';
import 'device/device.dart';
import 'guide/guide_screen.dart';
import 'home_widgets/home_widgets.dart';
import 'library/library_screen.dart';
import 'reader/reader_screen.dart';
import 'settings.dart';
import 'today/today_screen.dart';
import 'ui/glass_nav.dart';
import 'update/update_views.dart';
import 'update/updates.dart';

/// The places of the app, keeping the reader as it was left.
class Shell extends StatefulWidget {
  const Shell({
    super.key,
    required this.repository,
    required this.settings,
    required this.userData,
    this.updates,
    this.homeWidgets,
  });

  final BibleRepository repository;
  final Settings settings;
  final UserData userData;
  final Updates? updates;
  final HomeWidgets? homeWidgets;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  static const _today = 0;
  static const _reader = 1;
  static const _library = 2;
  static const _connect = 3;
  static const _guide = 4;

  final reader = GlobalKey<ReaderScreenState>();
  var tab = _today;

  /// The verse the Connect tab starts from.
  late Passage focus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.settings.addListener(_syncWidgets);
    // After the first frame, so that opening the app never waits for these.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.homeWidgets?.listen(_openFromWidget);
      _syncWidgets();
      _keepReminder();
      _lookForUpdate();
    });
  }

  /// Sets the saved reminder again, in case the phone has dropped it.
  Future<void> _keepReminder() async {
    if (!mounted) return;
    try {
      await DeviceScope.of(
        context,
      )?.setReminder(widget.settings.reminderMinutes);
    } catch (_) {
      // The app works without it.
    }
  }

  @override
  void dispose() {
    widget.settings.removeListener(_syncWidgets);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _lookForUpdate();
    // The place in the reader changes quietly, so hand it over on leaving.
    if (state != AppLifecycleState.detached) _syncWidgets();
  }

  void _syncWidgets() => widget.homeWidgets?.sync();

  void _openFromWidget(WidgetTarget target) {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    switch (target.open) {
      case WidgetOpen.passage:
        _read(target.passage!);
      case WidgetOpen.resume:
        _show(_reader);
      case WidgetOpen.today:
        _show(_today);
    }
  }

  Future<void> _lookForUpdate() async {
    final updates = widget.updates;
    if (updates == null) return;
    await updates.checkQuietly();
    // The message opens only on Today, never over reading or another page.
    if (!mounted || tab != _today || !ModalRoute.of(context)!.isCurrent) return;
    final update = updates.announce();
    if (update != null) await showUpdate(context, updates, update);
  }

  void _read(Passage passage) {
    setState(() => tab = _reader);
    reader.currentState?.open(passage);
  }

  void _show(int next) => setState(() {
    if (next != _reader) reader.currentState!.voice.stop();
    if (next == _connect) focus = reader.currentState!.focus;
    tab = next;
  });

  @override
  Widget build(BuildContext context) {
    // Tabs other than the reader are only built while shown.
    Widget when(int index, Widget Function() screen) =>
        tab == index ? screen() : const SizedBox.shrink();
    return PopScope(
      canPop: tab == _today,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _show(_today);
      },
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(
          index: tab,
          children: [
            when(
              _today,
              () => TodayScreen(
                repository: widget.repository,
                settings: widget.settings,
                userData: widget.userData,
                updates: widget.updates,
                onGo: _read,
                onResume: () => _show(_reader),
              ),
            ),
            ReaderScreen(
              key: reader,
              repository: widget.repository,
              settings: widget.settings,
              userData: widget.userData,
            ),
            when(
              _library,
              () => LibraryScreen(repository: widget.repository, onGo: _read),
            ),
            when(
              _connect,
              () => ConnectScreen(
                repository: widget.repository,
                start: focus,
                onGo: _read,
              ),
            ),
            when(
              _guide,
              () => GuideScreen(repository: widget.repository, onGo: _read),
            ),
          ],
        ),
        bottomNavigationBar: GlassNav(index: tab, onChanged: _show),
      ),
    );
  }
}
