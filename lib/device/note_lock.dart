import 'package:flutter/material.dart';

import '../i18n/i18n.dart';
import '../settings.dart';
import '../settings_scope.dart';
import 'device.dart';

/// Lock my notes: notes and highlights, the prayer journal and sermon notes
/// are shown only after the phone's own fingerprint, face or screen lock
/// (android_kotlin/NoteLock.kt). Once given, they stay open until the app
/// leaves the screen.
abstract final class NoteLock {
  /// Whether the notes have been unlocked since the app last came to the front.
  static final open = ValueNotifier(false);

  /// True while the phone is asking, which itself can send the app behind.
  static var _asking = false;

  /// The app left the screen: lock again, unless that was the phone asking.
  static void close() {
    if (!_asking) open.value = false;
  }

  /// Asks the phone. True once the reader has proved it is them.
  static Future<bool> ask(Device device) async {
    _asking = true;
    try {
      final ok = await device.unlock(
        t('Your notes are locked'),
        t('Use your fingerprint, face or screen lock'),
      );
      if (ok) open.value = true;
      return ok;
    } catch (_) {
      return false;
    } finally {
      _asking = false;
    }
  }

  /// Whether what is private should be hidden here and now.
  static bool hides(Settings? settings, Device? device) =>
      settings != null && device != null && settings.lockNotes && !open.value;
}

/// Shows [child] only once the notes are unlocked, where the lock is on.
class NoteGate extends StatefulWidget {
  const NoteGate({super.key, required this.child});

  final Widget child;

  @override
  State<NoteGate> createState() => _NoteGateState();
}

class _NoteGateState extends State<NoteGate> {
  var _asked = false;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: NoteLock.open,
    builder: (context, _, _) {
      final device = DeviceScope.of(context);
      if (!NoteLock.hides(SettingsScope.maybeOf(context), device)) {
        return widget.child;
      }
      // Ask straight away the first time; after that, on a tap.
      if (!_asked) {
        _asked = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) NoteLock.ask(device!);
        });
      }
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock_outline, size: 48),
                const SizedBox(height: 16),
                Text(
                  t('Your notes are locked'),
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  t('Use your fingerprint, face or screen lock'),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  icon: const Icon(Icons.fingerprint),
                  label: Text(t('Unlock')),
                  onPressed: () => NoteLock.ask(device!),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
